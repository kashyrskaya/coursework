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
    CREATE TEMP TABLE stage_trackers ON COMMIT DROP AS
    WITH Calculated_Dates AS (
        SELECT DISTINCT
            du.User_Key, 
            q.Tracker_Name, 
            q.Target_Percentage,
            DATE_TRUNC('quarter', TO_DATE(q.year_number::text || '-' || (q.quarter_number*3-2)::text || '-01', 'YYYY-MM-DD'))::DATE as start_date
        FROM hybrid_tracker.Quotas q
        JOIN dwh.Dim_Users du ON q.User_Email = du.User_Email
    )
    SELECT c.* 
    FROM Calculated_Dates c
    WHERE NOT EXISTS (
        SELECT 1 FROM dwh.Dim_Trackers dt 
        WHERE dt.User_Key = c.User_Key 
          AND dt.Tracker_Name = c.Tracker_Name 
          AND dt.Valid_From = c.start_date
    );

    UPDATE dwh.Dim_Trackers dt
    SET 
        Valid_To = s.start_date - INTERVAL '1 day',
        Is_Current = FALSE
    FROM stage_trackers s
    WHERE dt.User_Key = s.User_Key 
      AND dt.Tracker_Name = s.Tracker_Name
      AND dt.Is_Current = TRUE
      AND dt.Valid_From < s.start_date; 

    INSERT INTO dwh.Dim_Trackers (User_Key, Tracker_Name, Target_Percentage, Valid_From, Valid_To, Is_Current)
    SELECT 
        User_Key, Tracker_Name, Target_Percentage, start_date, NULL, TRUE
    FROM stage_trackers;

    COMMIT;
END;
$$;

--------------------------------------------------------------------------------
-- 3. ETL: Load Facts 
--------------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE dwh.etl_load_facts()
LANGUAGE plpgsql
AS $$
BEGIN
    INSERT INTO dwh.Fact_Daily_Attendance (Date_Key, Tracker_Key, Is_Office_Day, Is_Remote_Day, Daily_Risk_Score)
    SELECT 
        CAST(TO_CHAR(al.Check_In_Timestamp, 'YYYYMMDD') AS INT),
        dt.Tracker_Key,
        1, 0,
        CASE WHEN cd.Day_Type = 'Weekend' THEN -1.00 ELSE 0.00 END
    FROM hybrid_tracker.Attendance_Logs al
    JOIN dwh.Dim_Users du ON al.User_Email = du.User_Email
    JOIN dwh.Dim_Trackers dt ON du.User_Key = dt.User_Key AND dt.Is_Current = TRUE AND dt.Tracker_Name = al.Tracker_Name
    JOIN hybrid_tracker.Calendar_Days cd ON DATE(al.Check_In_Timestamp) = cd.Calendar_Date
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
    INSERT INTO dwh.Bridge_Attendance_Tags (Daily_Fact_Key, Tag_Key)
    SELECT f.Daily_Fact_Key, t.Tag_Key
    FROM dwh.Fact_Daily_Attendance f
    JOIN dwh.Dim_Trackers dt ON f.Tracker_Key = dt.Tracker_Key
    JOIN dwh.Dim_Users du ON dt.User_Key = du.User_Key
    JOIN hybrid_tracker.Attendance_Logs al 
        ON CAST(TO_CHAR(al.Check_In_Timestamp, 'YYYYMMDD') AS INT) = f.Date_Key
        AND al.User_Email = du.User_Email AND al.Tracker_Name = dt.Tracker_Name
    JOIN dwh.Dim_Tags t ON t.Tag_Name = 'Late Check-in'
    WHERE EXTRACT(HOUR FROM al.Check_In_Timestamp) >= 10
      AND NOT EXISTS (
          SELECT 1 FROM dwh.Bridge_Attendance_Tags b 
          WHERE b.Daily_Fact_Key = f.Daily_Fact_Key AND b.Tag_Key = t.Tag_Key
      );

    INSERT INTO dwh.Bridge_Attendance_Tags (Daily_Fact_Key, Tag_Key)
    SELECT f.Daily_Fact_Key, t.Tag_Key
    FROM dwh.Fact_Daily_Attendance f
    JOIN dwh.Dim_Trackers dt ON f.Tracker_Key = dt.Tracker_Key
    JOIN dwh.Dim_Users du ON dt.User_Key = du.User_Key
    JOIN hybrid_tracker.Attendance_Logs al 
        ON CAST(TO_CHAR(al.Check_In_Timestamp, 'YYYYMMDD') AS INT) = f.Date_Key
        AND al.User_Email = du.User_Email AND al.Tracker_Name = dt.Tracker_Name
    JOIN hybrid_tracker.Calendar_Days cd ON DATE(al.Check_In_Timestamp) = cd.Calendar_Date
    JOIN dwh.Dim_Tags t ON t.Tag_Name = 'Weekend Overtime'
    WHERE cd.Day_Type = 'Weekend'
      AND NOT EXISTS (
          SELECT 1 FROM dwh.Bridge_Attendance_Tags b 
          WHERE b.Daily_Fact_Key = f.Daily_Fact_Key AND b.Tag_Key = t.Tag_Key
      );

    COMMIT;
END;
$$;

--------------------------------------------------------------------------------
-- 5. ETL: Load Quarterly Risk 
--------------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE dwh.etl_load_quarterly_risk()
LANGUAGE plpgsql
AS $$
BEGIN
    INSERT INTO dwh.Fact_Quarterly_Risk (
        tracker_key, year_number, quarter_number, total_working_days, 
        actual_office_days, run_rate_risk_index, quota_met_flag
    )
    WITH Quarter_Working_Days AS (
        SELECT 
            year_number, 
            quarter_number, 
            COUNT(*) as total_days
        FROM dwh.dim_date
        WHERE is_weekend = FALSE 
          AND is_holiday = FALSE
        GROUP BY year_number, quarter_number
    ),
    Calculated_Metrics AS (
        SELECT 
            dt.tracker_key,
            dd.year_number,
            dd.quarter_number,
            dt.target_percentage,
            COUNT(DISTINCT f.date_key) AS actual_office_days
        FROM dwh.Fact_Daily_Attendance f
        JOIN dwh.dim_date dd ON f.date_key = dd.date_key
        JOIN dwh.Dim_Trackers dt ON f.tracker_key = dt.tracker_key
        WHERE dt.is_current = TRUE
        GROUP BY dt.tracker_key, dd.year_number, dd.quarter_number, dt.target_percentage
    )
    SELECT 
        cm.tracker_key,
        cm.year_number,
        cm.quarter_number,
        qwd.total_days,
        cm.actual_office_days,
        ROUND((qwd.total_days * (cm.target_percentage / 100.0)) - cm.actual_office_days, 2) AS run_rate_risk_index,
        cm.actual_office_days >= (qwd.total_days * (cm.target_percentage / 100.0)) AS quota_met_flag
    FROM Calculated_Metrics cm
    JOIN Quarter_Working_Days qwd 
      ON cm.year_number = qwd.year_number 
      AND cm.quarter_number = qwd.quarter_number
    ON CONFLICT (tracker_key, year_number, quarter_number) 
    DO UPDATE SET 
        total_working_days = EXCLUDED.total_working_days,
        actual_office_days = EXCLUDED.actual_office_days,
        run_rate_risk_index = EXCLUDED.run_rate_risk_index,
        quota_met_flag = EXCLUDED.quota_met_flag;

    COMMIT;
END;
$$;
--------------------------------------------------------------------------------
-- 6. MASTER Proceedure
--------------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE dwh.run_full_dwh_etl()
LANGUAGE plpgsql
AS $$
BEGIN
    CALL dwh.etl_load_dimensions();
    CALL dwh.etl_load_scd2_trackers();
    CALL dwh.etl_load_facts();
    CALL dwh.etl_load_bridge();
    CALL dwh.etl_load_quarterly_risk();
END;
$$;