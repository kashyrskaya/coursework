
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

CREATE TABLE dwh.fact_quarterly_risk (
	quarter_fact_key serial4 NOT NULL,
	tracker_key int4 NULL,
	year_number int4 NOT NULL,
	quarter_number int4 NOT NULL,
	total_working_days int4 NULL,
	actual_office_days int4 NULL,
	run_rate_risk_index numeric(5, 2) NULL,
	quota_met_flag bool NULL,
	CONSTRAINT fact_quarterly_risk_pkey PRIMARY KEY (quarter_fact_key),
	CONSTRAINT fact_quarterly_risk_tracker_key_fkey FOREIGN KEY (tracker_key) REFERENCES dwh.dim_trackers(tracker_key)
);

CREATE TABLE Bridge_Attendance_Tags (
    Daily_Fact_Key INT REFERENCES Fact_Daily_Attendance(Daily_Fact_Key),
    Tag_Key INT REFERENCES Dim_Tags(Tag_Key),
    Weight DECIMAL(3,2) DEFAULT 1.00,
    PRIMARY KEY (Daily_Fact_Key, Tag_Key)
);