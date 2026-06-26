-- Запрос к операционной базе (OLTP)
SELECT 
    u.Email,
    q.Tracker_Name,
    ROUND((
        SELECT COUNT(*) FROM hybrid_tracker.Calendar_Days 
        WHERE EXTRACT(YEAR FROM Calendar_Date) = 2025 AND EXTRACT(QUARTER FROM Calendar_Date) = 1
        AND Day_Type NOT IN ('Weekend', 'Public_Holiday')
    ) * (q.Target_Percentage / 100.0), 2) as Target_Days,
    
    COUNT(DISTINCT DATE(al.Check_In_Timestamp)) as Actual_Office_Days,
    
    ROUND((
        SELECT COUNT(*) FROM hybrid_tracker.Calendar_Days 
        WHERE EXTRACT(YEAR FROM Calendar_Date) = 2025 AND EXTRACT(QUARTER FROM Calendar_Date) = 1
        AND Day_Type NOT IN ('Weekend', 'Public_Holiday')
    ) * (q.Target_Percentage / 100.0) - COUNT(DISTINCT DATE(al.Check_In_Timestamp)), 2) as Run_Rate_Risk_Index

FROM hybrid_tracker.Users u
JOIN hybrid_tracker.Quotas q ON u.Email = q.User_Email
LEFT JOIN hybrid_tracker.Attendance_Logs al 
    ON u.Email = al.User_Email 
    AND q.Tracker_Name = al.Tracker_Name
    AND EXTRACT(YEAR FROM al.Check_In_Timestamp) = 2025
    AND EXTRACT(QUARTER FROM al.Check_In_Timestamp) = 1
WHERE q.Year_Number = 2025 AND q.Quarter_Number = 1
GROUP BY u.Email, q.Tracker_Name, q.Target_Percentage;

--(OLAP)
SELECT 
    du.User_Email,
    dt.Tracker_Name,
    f.Total_Working_Days,
    f.Actual_Office_Days,
    f.Run_Rate_Risk_Index,
    f.Quota_Met_Flag
FROM dwh.Fact_Quarterly_Risk f
JOIN dwh.Dim_Trackers dt ON f.Tracker_Key = dt.Tracker_Key
JOIN dwh.Dim_Users du ON dt.User_Key = du.User_Key
WHERE f.Year_Number = 2025 AND f.Quarter_Number = 1
ORDER BY f.Run_Rate_Risk_Index DESC;

-- динамика опозданий
-- (OLTP)
SELECT
    EXTRACT(MONTH FROM Check_In_Timestamp) as Month_Number,
    'Late Check-in' as Event_Type,
    COUNT(*) as Occurrences
FROM hybrid_tracker.Attendance_Logs
WHERE EXTRACT(HOUR FROM Check_In_Timestamp) >= 10
GROUP BY EXTRACT(MONTH FROM Check_In_Timestamp)
ORDER BY Month_Number;

-- (OLAP)
SELECT
    dd.Month_Number,
    t.Tag_Name,
    COUNT(b.Daily_Fact_Key) as Occurrences
FROM dwh.Bridge_Attendance_Tags b
JOIN dwh.Dim_Tags t ON b.Tag_Key = t.Tag_Key
JOIN dwh.Fact_Daily_Attendance f ON b.Daily_Fact_Key = f.Daily_Fact_Key
JOIN dwh.Dim_Date dd ON f.Date_Key = dd.Date_Key
WHERE t.Tag_Name = 'Late Check-in'
GROUP BY dd.Month_Number, t.Tag_Name
ORDER BY dd.Month_Number;


-- Анализ посещений с учетом изменения квоты
-- (OLTP)
SELECT
    al.User_Email,
    al.Tracker_Name,
    COUNT(al.Check_In_Timestamp) as Total_Office_Days,
    q.Target_Percentage as Applied_Quarterly_Quota
FROM hybrid_tracker.Attendance_Logs al
JOIN hybrid_tracker.Quotas q
    ON al.User_Email = q.User_Email
    AND al.Tracker_Name = q.Tracker_Name
    AND q.Year_Number = EXTRACT(YEAR FROM al.Check_In_Timestamp)
    AND q.Quarter_Number = EXTRACT(QUARTER FROM al.Check_In_Timestamp)
WHERE EXTRACT(MONTH FROM al.Check_In_Timestamp) = 5
  AND EXTRACT(YEAR FROM al.Check_In_Timestamp) = 2025
GROUP BY al.User_Email, al.Tracker_Name, q.Target_Percentage;

-- (OLAP)
SELECT
    du.User_Email,
    dt.Tracker_Name,
    SUM(f.Is_Office_Day) as Total_Office_Days,
    dt.Target_Percentage as Historical_Quota_Applied
FROM dwh.Fact_Daily_Attendance f
JOIN dwh.Dim_Trackers dt ON f.Tracker_Key = dt.Tracker_Key
JOIN dwh.Dim_Users du ON dt.User_Key = du.User_Key
JOIN dwh.Dim_Date dd ON f.Date_Key = dd.Date_Key
WHERE dd.Month_Number = 5 AND dd.Year_Number = 2025
GROUP BY du.User_Email, dt.Tracker_Name, dt.Target_Percentage;