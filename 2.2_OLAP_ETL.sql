--------------------------------------------------------------------------------
-- 1. ETL: Load Dimensions
--------------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE dwh.etl_load_dimensions()
LANGUAGE plpgsql
AS $$
BEGIN
    INSERT INTO dwh.Dim_Date (Date_Key, Full_Date, Year_Number, Quarter_Number, Month_Number, Is_Weekend, Is_Holiday)
    SELECT
        CAST(TO_CHAR(Calendar_Date, 'YYYYMMDD') AS INT) AS Date_Key,
        Calendar_Date AS Full_Date,
        EXTRACT(YEAR FROM Calendar_Date) AS Year_Number,
        EXTRACT(QUARTER FROM Calendar_Date) AS Quarter_Number,
        EXTRACT(MONTH FROM Calendar_Date) AS Month_Number,
        CASE WHEN Day_Type = 'Weekend' THEN TRUE ELSE FALSE END AS Is_Weekend,
        CASE WHEN Holiday_Name IS NOT NULL THEN TRUE ELSE FALSE END AS Is_Holiday
    FROM hybrid_tracker.Calendar_Days
    ON CONFLICT (Date_Key) DO NOTHING;

    INSERT INTO dwh.Dim_Users (User_Email, Timezone)
    SELECT Email, Timezone FROM hybrid_tracker.Users
    ON CONFLICT (User_Email)
    DO UPDATE SET Timezone = EXCLUDED.Timezone;

    INSERT INTO dwh.Dim_Tags (Tag_Name) VALUES
    ('Late Check-in'),
    ('Weekend Overtime'),
    ('Has Manual Note'),
    ('Remote Work')
    ON CONFLICT (Tag_Name) DO NOTHING;

    COMMIT;
END;
$$;

--------------------------------------------------------------------------------
-- 2. ETL: Load Dim trackers
--------------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE dwh.etl_load_scd2_trackers()
LANGUAGE plpgsql
AS $$
BEGIN
    UPDATE dwh.Dim_Trackers dt
    SET
        Valid_To = CURRENT_DATE - INTERVAL '1 day',
        Is_Current = FALSE
    FROM hybrid_tracker.Quotas q
    JOIN dwh.Dim_Users du ON q.User_Email = du.User_Email
    WHERE dt.User_Key = du.User_Key
      AND dt.Tracker_Name = q.Tracker_Name
      AND dt.Is_Current = TRUE
      AND dt.Target_Percentage <> q.Target_Percentage;

    INSERT INTO dwh.Dim_Trackers (User_Key, Tracker_Name, Target_Percentage, Valid_From, Valid_To, Is_Current)
    SELECT
        du.User_Key,
        q.Tracker_Name,
        q.Target_Percentage,
        CURRENT_DATE,
        NULL,
        TRUE
    FROM hybrid_tracker.Quotas q
    JOIN dwh.Dim_Users du ON q.User_Email = du.User_Email
    WHERE NOT EXISTS (
        SELECT 1 FROM dwh.Dim_Trackers dt
        WHERE dt.User_Key = du.User_Key
          AND dt.Tracker_Name = q.Tracker_Name
          AND dt.Target_Percentage = q.Target_Percentage
          AND dt.Is_Current = TRUE
    );

    COMMIT;
END;
$$;

--------------------------------------------------------------------------------
-- 3. ETL: Load Facts (Исправлено с использованием DISTINCT ON)
--------------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE dwh.etl_load_facts()
LANGUAGE plpgsql
AS $$
BEGIN
    INSERT INTO dwh.Fact_Daily_Attendance (Date_Key, Tracker_Key, Is_Office_Day, Is_Remote_Day, Daily_Risk_Score)
    SELECT DISTINCT ON (
        CAST(TO_CHAR(al.Check_In_Timestamp, 'YYYYMMDD') AS INT),
        dt.Tracker_Key
    )
        CAST(TO_CHAR(al.Check_In_Timestamp, 'YYYYMMDD') AS INT) AS Date_Key,
        dt.Tracker_Key,
        1 AS Is_Office_Day,
        0 AS Is_Remote_Day,
        CASE WHEN cd.Day_Type = 'Weekend' THEN -1.00 ELSE 0.00 END AS Daily_Risk_Score
    FROM hybrid_tracker.Attendance_Logs al
    JOIN dwh.Dim_Users du ON al.User_Email = du.User_Email
    JOIN dwh.Dim_Trackers dt ON du.User_Key = dt.User_Key AND dt.Is_Current = TRUE AND dt.Tracker_Name = al.Tracker_Name
    JOIN hybrid_tracker.Calendar_Days cd ON DATE(al.Check_In_Timestamp) = cd.Calendar_Date
    ORDER BY
        CAST(TO_CHAR(al.Check_In_Timestamp, 'YYYYMMDD') AS INT),
        dt.Tracker_Key,
        al.Check_In_Timestamp ASC -- В случае нескольких чекинов берем первый
    ON CONFLICT (Date_Key, Tracker_Key)
    DO UPDATE SET
        Is_Office_Day = EXCLUDED.Is_Office_Day,
        Daily_Risk_Score = EXCLUDED.Daily_Risk_Score;

    COMMIT;
END;
$$;

--------------------------------------------------------------------------------
-- 4. ETL: Generate Bridge table
--------------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE dwh.etl_load_bridge()
LANGUAGE plpgsql
AS $$
BEGIN
    DELETE FROM dwh.Bridge_Attendance_Tags
    WHERE Daily_Fact_Key IN (
        SELECT Daily_Fact_Key
        FROM dwh.Fact_Daily_Attendance
        WHERE Date_Key >= CAST(TO_CHAR(CURRENT_DATE - INTERVAL '7 days', 'YYYYMMDD') AS INT)
    );

    INSERT INTO dwh.Bridge_Attendance_Tags (Daily_Fact_Key, Tag_Key)
    SELECT DISTINCT f.Daily_Fact_Key, t.Tag_Key
    FROM dwh.Fact_Daily_Attendance f
    JOIN dwh.Dim_Trackers dt ON f.Tracker_Key = dt.Tracker_Key
    JOIN dwh.Dim_Users du ON dt.User_Key = du.User_Key
    JOIN hybrid_tracker.Attendance_Logs al
        ON CAST(TO_CHAR(al.Check_In_Timestamp, 'YYYYMMDD') AS INT) = f.Date_Key
        AND al.User_Email = du.User_Email
        AND al.Tracker_Name = dt.Tracker_Name
    JOIN dwh.Dim_Tags t ON t.Tag_Name = 'Late Check-in'
    WHERE EXTRACT(HOUR FROM al.Check_In_Timestamp) >= 10
      AND f.Date_Key >= CAST(TO_CHAR(CURRENT_DATE - INTERVAL '7 days', 'YYYYMMDD') AS INT);

    COMMIT;
END;
$$;

--------------------------------------------------------------------------------
-- 5. MASTER Proceedure
--------------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE dwh.run_full_dwh_etl()
LANGUAGE plpgsql
AS $$
BEGIN
    CALL dwh.etl_load_dimensions();
    CALL dwh.etl_load_scd2_trackers();

    CALL dwh.etl_load_facts();

    CALL dwh.etl_load_bridge();
END;
$$;