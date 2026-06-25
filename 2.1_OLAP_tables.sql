
CREATE TABLE Dim_Date (
    Date_Key INT PRIMARY KEY,
    Full_Date DATE NOT NULL,
    Year_Number INT NOT NULL,
    Quarter_Number INT NOT NULL,
    Month_Number INT NOT NULL,
    Is_Weekend BOOLEAN NOT NULL,
    Is_Holiday BOOLEAN NOT NULL
);

CREATE TABLE Dim_Users (
    User_Key SERIAL PRIMARY KEY,
    User_Email VARCHAR(150) UNIQUE,
    Timezone VARCHAR(50)
);

CREATE TABLE Dim_Trackers (
    Tracker_Key SERIAL PRIMARY KEY,
    User_Key INT REFERENCES Dim_Users(User_Key),
    Tracker_Name VARCHAR(100) NOT NULL,
    Target_Percentage DECIMAL(5,2),
    Valid_From DATE NOT NULL,
    Valid_To DATE,
    Is_Current BOOLEAN DEFAULT TRUE
);

CREATE TABLE Dim_Tags (
    Tag_Key SERIAL PRIMARY KEY,
    Tag_Name VARCHAR(50) NOT NULL UNIQUE
);

CREATE TABLE Fact_Daily_Attendance (
    Daily_Fact_Key SERIAL PRIMARY KEY,
    Date_Key INT REFERENCES dwh.Dim_Date(Date_Key),
    Tracker_Key INT REFERENCES dwh.Dim_Trackers(Tracker_Key),
    Is_Office_Day INT DEFAULT 0,
    Is_Remote_Day INT DEFAULT 0,
    Daily_Risk_Score DECIMAL(5,2),
    CONSTRAINT uq_fact_daily_tracker UNIQUE (Date_Key, Tracker_Key)
);

CREATE TABLE Fact_Quarterly_Risk (
    Quarter_Fact_Key SERIAL PRIMARY KEY,
    Tracker_Key INT REFERENCES Dim_Trackers(Tracker_Key),
    Year_Number INT NOT NULL,
    Quarter_Number INT NOT NULL,
    Total_Working_Days INT,
    Actual_Office_Days INT,
    Run_Rate_Risk_Index DECIMAL(5,2),
    Quota_Met_Flag BOOLEAN
);

CREATE TABLE Bridge_Attendance_Tags (
    Daily_Fact_Key INT REFERENCES Fact_Daily_Attendance(Daily_Fact_Key),
    Tag_Key INT REFERENCES Dim_Tags(Tag_Key),
    Weight DECIMAL(3,2) DEFAULT 1.00,
    PRIMARY KEY (Daily_Fact_Key, Tag_Key)
);