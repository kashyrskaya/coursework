--------------------------------------------------------------------------------
-- 1. users
--------------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE hybrid_tracker.load_users(p_csv_path TEXT)
LANGUAGE plpgsql AS $$
BEGIN
    CREATE TEMP TABLE tmp_users (
        Email VARCHAR(150),
        First_Name VARCHAR(100),
        Registration_Date DATE,
        Timezone VARCHAR(50)
    ) ON COMMIT DROP;

    EXECUTE format('COPY tmp_users FROM %L WITH (FORMAT CSV, HEADER);', p_csv_path);

    INSERT INTO hybrid_tracker.Users (Email, First_Name, Registration_Date, Timezone)
    SELECT Email, First_Name, Registration_Date, Timezone FROM tmp_users
    ON CONFLICT (Email)
    DO UPDATE SET
        First_Name = EXCLUDED.First_Name,
        Timezone = EXCLUDED.Timezone;
    COMMIT;
END;
$$;

--------------------------------------------------------------------------------
-- 2. trackers
--------------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE hybrid_tracker.load_trackers(p_csv_path TEXT)
LANGUAGE plpgsql AS $$
BEGIN
    CREATE TEMP TABLE tmp_trackers (
        User_Email VARCHAR(150),
        Tracker_Name VARCHAR(100),
        Is_Active BOOLEAN
    ) ON COMMIT DROP;

    EXECUTE format('COPY tmp_trackers FROM %L WITH (FORMAT CSV, HEADER);', p_csv_path);

    INSERT INTO hybrid_tracker.Trackers (User_Email, Tracker_Name, Is_Active)
    SELECT User_Email, Tracker_Name, Is_Active FROM tmp_trackers
    ON CONFLICT (User_Email, Tracker_Name)
    DO UPDATE SET Is_Active = EXCLUDED.Is_Active;
    COMMIT;
END;
$$;

--------------------------------------------------------------------------------
-- 3. calendar
--------------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE hybrid_tracker.load_calendar(p_csv_path TEXT)
LANGUAGE plpgsql AS $$
BEGIN
    CREATE TEMP TABLE tmp_calendar_days (
        Calendar_Date DATE,
        Day_Type VARCHAR(20),
        Holiday_Name VARCHAR(150)
    ) ON COMMIT DROP;

    EXECUTE format('COPY tmp_calendar_days FROM %L WITH (FORMAT CSV, HEADER);', p_csv_path);

    INSERT INTO hybrid_tracker.Calendar_Days (Calendar_Date, Day_Type, Holiday_Name)
    SELECT Calendar_Date, Day_Type, Holiday_Name FROM tmp_calendar_days
    ON CONFLICT (Calendar_Date) DO NOTHING;
    COMMIT;
END;
$$;

--------------------------------------------------------------------------------
-- 4. quotas
--------------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE hybrid_tracker.load_quotas(p_csv_path TEXT)
LANGUAGE plpgsql AS $$
BEGIN
    CREATE TEMP TABLE tmp_quotas (
        User_Email VARCHAR(150),
        Tracker_Name VARCHAR(100),
        Year_Number INT,
        Quarter_Number INT,
        Target_Percentage DECIMAL(5,2)
    ) ON COMMIT DROP;

    EXECUTE format('COPY tmp_quotas FROM %L WITH (FORMAT CSV, HEADER);', p_csv_path);

    INSERT INTO hybrid_tracker.Quotas (User_Email, Tracker_Name, Year_Number, Quarter_Number, Target_Percentage)
    SELECT User_Email, Tracker_Name, Year_Number, Quarter_Number, Target_Percentage FROM tmp_quotas
    ON CONFLICT (User_Email, Tracker_Name, Year_Number, Quarter_Number)
    DO UPDATE SET Target_Percentage = EXCLUDED.Target_Percentage;
    COMMIT;
END;
$$;

--------------------------------------------------------------------------------
-- 5. attendance
--------------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE hybrid_tracker.load_attendance_logs(p_csv_path TEXT)
LANGUAGE plpgsql AS $$
BEGIN
    CREATE TEMP TABLE tmp_attendance_logs (
        User_Email VARCHAR(150),
        Tracker_Name VARCHAR(100),
        Check_In_Timestamp TIMESTAMP,
        Check_Out_Timestamp TIMESTAMP,
        Location_Verification VARCHAR(50)
    ) ON COMMIT DROP;

    EXECUTE format('COPY tmp_attendance_logs FROM %L WITH (FORMAT CSV, HEADER);', p_csv_path);

    INSERT INTO hybrid_tracker.Attendance_Logs (User_Email, Tracker_Name, Check_In_Timestamp, Check_Out_Timestamp, Location_Verification)
    SELECT User_Email, Tracker_Name, Check_In_Timestamp, Check_Out_Timestamp, Location_Verification FROM tmp_attendance_logs
    ON CONFLICT (User_Email, Tracker_Name, Check_In_Timestamp) DO NOTHING;
    COMMIT;
END;
$$;

--------------------------------------------------------------------------------
-- 6. absence
--------------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE hybrid_tracker.load_absence_logs(p_csv_path TEXT)
LANGUAGE plpgsql AS $$
BEGIN
    CREATE TEMP TABLE tmp_absence_logs (
        User_Email VARCHAR(150),
        Tracker_Name VARCHAR(100),
        Absence_Date DATE,
        Absence_Type VARCHAR(30)
    ) ON COMMIT DROP;

    EXECUTE format('COPY tmp_absence_logs FROM %L WITH (FORMAT CSV, HEADER);', p_csv_path);

    INSERT INTO hybrid_tracker.Absence_Logs (User_Email, Tracker_Name, Absence_Date, Absence_Type)
    SELECT User_Email, Tracker_Name, Absence_Date, Absence_Type FROM tmp_absence_logs
    ON CONFLICT (User_Email, Tracker_Name, Absence_Date)
    DO UPDATE SET Absence_Type = EXCLUDED.Absence_Type;
    COMMIT;
END;
$$;

--------------------------------------------------------------------------------
-- 7. user_notes
--------------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE hybrid_tracker.load_user_notes(p_csv_path TEXT)
LANGUAGE plpgsql AS $$
BEGIN
    CREATE TEMP TABLE tmp_user_notes (
        User_Email VARCHAR(150),
        Tracker_Name VARCHAR(100),
        Note_Date DATE,
        Note_Text TEXT,
        Updated_At_Timestamp TIMESTAMP
    ) ON COMMIT DROP;

    EXECUTE format('COPY tmp_user_notes FROM %L WITH (FORMAT CSV, HEADER);', p_csv_path);

    INSERT INTO hybrid_tracker.User_Notes (User_Email, Tracker_Name, Note_Date, Note_Text, Updated_At_Timestamp)
    SELECT User_Email, Tracker_Name, Note_Date, Note_Text, Updated_At_Timestamp FROM tmp_user_notes
    ON CONFLICT (User_Email, Tracker_Name, Note_Date)
    DO UPDATE SET
        Note_Text = EXCLUDED.Note_Text,
        Updated_At_Timestamp = EXCLUDED.Updated_At_Timestamp;
    COMMIT;
END;
$$;

--------------------------------------------------------------------------------
-- 8. tracker schedules
--------------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE hybrid_tracker.load_tracker_schedules(p_csv_path TEXT)
LANGUAGE plpgsql AS $$
BEGIN
    CREATE TEMP TABLE tmp_tracker_schedules (
        User_Email VARCHAR(150),
        Tracker_Name VARCHAR(100),
        Day_Of_Week INT,
        Default_Work_Mode VARCHAR(20)
    ) ON COMMIT DROP;

    EXECUTE format('COPY tmp_tracker_schedules FROM %L WITH (FORMAT CSV, HEADER);', p_csv_path);

    INSERT INTO hybrid_tracker.Tracker_Schedules (User_Email, Tracker_Name, Day_Of_Week, Default_Work_Mode)
    SELECT User_Email, Tracker_Name, Day_Of_Week, Default_Work_Mode FROM tmp_tracker_schedules
    ON CONFLICT (User_Email, Tracker_Name, Day_Of_Week)
    DO UPDATE SET Default_Work_Mode = EXCLUDED.Default_Work_Mode;
    COMMIT;
END;
$$;

--------------------------------------------------------------------------------
-- 9. master
--------------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE hybrid_tracker.run_full_oltp_etl(
    p_users_csv TEXT,
    p_calendar_csv TEXT,
    p_trackers_csv TEXT,
    p_schedules_csv TEXT,
    p_quotas_csv TEXT,
    p_attendance_csv TEXT,
    p_absence_csv TEXT,
    p_notes_csv TEXT
)
LANGUAGE plpgsql AS $$
BEGIN
    CALL hybrid_tracker.load_users(p_users_csv);
    CALL hybrid_tracker.load_calendar(p_calendar_csv);
    CALL hybrid_tracker.load_trackers(p_trackers_csv);
    CALL hybrid_tracker.load_tracker_schedules(p_schedules_csv);
    CALL hybrid_tracker.load_quotas(p_quotas_csv);
    CALL hybrid_tracker.load_attendance_logs(p_attendance_csv);
    CALL hybrid_tracker.load_absence_logs(p_absence_csv);
    CALL hybrid_tracker.load_user_notes(p_notes_csv);
END;
$$;