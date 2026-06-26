CREATE SCHEMA hybrid_tracker;

CREATE TABLE Users (
    Email VARCHAR(150) PRIMARY KEY,
    First_Name VARCHAR(100) NOT NULL,
    Registration_Date DATE NOT NULL,
    Timezone VARCHAR(50) DEFAULT 'UTC'
);


CREATE TABLE Trackers (
    User_Email VARCHAR(150),
    Tracker_Name VARCHAR(100),
    Is_Active BOOLEAN DEFAULT TRUE,
    PRIMARY KEY (User_Email, Tracker_Name),
    FOREIGN KEY (User_Email) REFERENCES Users(Email) ON DELETE CASCADE
);


CREATE TABLE Calendar_Days (
    Calendar_Date DATE PRIMARY KEY,
    Day_Type VARCHAR(20) NOT NULL CHECK (Day_Type IN ('Working', 'Weekend', 'Public_Holiday')),
    Holiday_Name VARCHAR(150)
);


CREATE TABLE Tracker_Schedules (
    User_Email VARCHAR(150),
    Tracker_Name VARCHAR(100),
    Day_Of_Week INT CHECK (Day_Of_Week BETWEEN 1 AND 7),
    Default_Work_Mode VARCHAR(20) NOT NULL CHECK (Default_Work_Mode IN ('Office', 'Remote')),
    PRIMARY KEY (User_Email, Tracker_Name, Day_Of_Week),
    FOREIGN KEY (User_Email, Tracker_Name) REFERENCES Trackers(User_Email, Tracker_Name) ON DELETE CASCADE
);


CREATE TABLE Quotas (
    User_Email VARCHAR(150),
    Tracker_Name VARCHAR(100),
    Year_Number INT NOT NULL CHECK (Year_Number >= 2020),
    Quarter_Number INT NOT NULL CHECK (Quarter_Number BETWEEN 1 AND 4),
    Target_Percentage DECIMAL(5,2) NOT NULL CHECK (Target_Percentage BETWEEN 0.00 AND 100.00),
    PRIMARY KEY (User_Email, Tracker_Name, Year_Number, Quarter_Number),
    FOREIGN KEY (User_Email, Tracker_Name) REFERENCES Trackers(User_Email, Tracker_Name) ON DELETE CASCADE
);


CREATE TABLE Attendance_Logs (
    User_Email VARCHAR(150),
    Tracker_Name VARCHAR(100),
    Check_In_Timestamp TIMESTAMP NOT NULL,
    Check_Out_Timestamp TIMESTAMP,
    Location_Verification VARCHAR(50) DEFAULT 'Manual',
    PRIMARY KEY (User_Email, Tracker_Name, Check_In_Timestamp),
    FOREIGN KEY (User_Email, Tracker_Name) REFERENCES Trackers(User_Email, Tracker_Name) ON DELETE CASCADE
);


CREATE TABLE Absence_Logs (
    User_Email VARCHAR(150),
    Tracker_Name VARCHAR(100),
    Absence_Date DATE NOT NULL,
    Absence_Type VARCHAR(30) NOT NULL CHECK (Absence_Type IN ('Remote_Approved', 'Sick_Leave', 'Vacation')),
    PRIMARY KEY (User_Email, Tracker_Name, Absence_Date),
    FOREIGN KEY (User_Email, Tracker_Name) REFERENCES Trackers(User_Email, Tracker_Name) ON DELETE CASCADE,
    FOREIGN KEY (Absence_Date) REFERENCES Calendar_Days(Calendar_Date)
);


CREATE TABLE User_Notes (
    User_Email VARCHAR(150),
    Tracker_Name VARCHAR(100),
    Note_Date DATE NOT NULL,
    Note_Text TEXT NOT NULL,
    Updated_At_Timestamp TIMESTAMP NOT NULL,
    PRIMARY KEY (User_Email, Tracker_Name, Note_Date),
    FOREIGN KEY (User_Email, Tracker_Name) REFERENCES Trackers(User_Email, Tracker_Name) ON DELETE CASCADE
);