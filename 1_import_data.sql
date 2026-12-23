CREATE DATABASE IF NOT EXISTS mega_supermart;
USE mega_supermart;

-- STEP 1. Raw table (same fields as the data dictionary)
DROP TABLE IF EXISTS supermart;
CREATE TABLE supermart (
  EmployeeID           VARCHAR(20),
  StoreID              VARCHAR(10),
  City                 VARCHAR(50),
  Province             VARCHAR(5),
  BusinessUnit         VARCHAR(50),
  Division             VARCHAR(50),
  Department           VARCHAR(50),
  JobTitle             VARCHAR(80),
  Gender               VARCHAR(30),
  BirthDate            VARCHAR(20),
  HireDate             VARCHAR(20),
  AgeYears             INT,
  LengthOfServiceYears DECIMAL(6,2),
  EmploymentType       VARCHAR(20),
  ScheduledHours2025   INT,
  AbsentHours          DECIMAL(8,2),
  AbsenceRate          DECIMAL(8,4)
);

-- ---------------------------------------------------------------------
-- STEP 2. Allow LOAD DATA LOCAL 
SHOW VARIABLES LIKE 'local_infile';
SET GLOBAL local_infile = 1;          -- needs an admin account

-- STEP 3. Import the CSV   
LOAD DATA LOCAL INFILE 'C:/Users/shabrina wibowo/Downloads/mega supermart_t1.csv'
INTO TABLE supermart
CHARACTER SET utf8mb4
FIELDS TERMINATED BY ';' OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\r\n'
IGNORE 1 LINES
(EmployeeID, StoreID, City, Province, BusinessUnit, Division, Department,
 JobTitle, Gender, BirthDate, HireDate,
 @age, @tenure, EmploymentType, @sched, @absent, @rate)
SET AgeYears             = NULLIF(TRIM(@age), ''),
    LengthOfServiceYears = NULLIF(REPLACE(TRIM(@tenure), ',', '.'), ''),
    ScheduledHours2025   = NULLIF(TRIM(@sched), ''),
    AbsentHours          = NULLIF(REPLACE(TRIM(@absent), ',', '.'), ''),
    AbsenceRate          = CASE
        WHEN NULLIF(TRIM(@rate), '') IS NULL THEN NULL
        WHEN @rate LIKE '%\%%' THEN REPLACE(REPLACE(TRIM(@rate), '%', ''), ',', '.') / 100
        ELSE REPLACE(TRIM(@rate), ',', '.') END;


-- STEP 4. Verify the import
SELECT COUNT(*) AS rows_imported FROM supermart;   -- compare with CSV rows minus the header
SELECT COUNT(DISTINCT EmployeeID) AS distinct_ids FROM supermart;
SELECT * FROM supermart LIMIT 10;
DESCRIBE supermart;