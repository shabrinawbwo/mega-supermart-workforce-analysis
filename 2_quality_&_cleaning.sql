
USE mega_supermart;
SET SQL_SAFE_UPDATES = 0;  

-- 1. DATA TYPES  (the raw table `supermart` is NEVER altered or updated)
DESCRIBE supermart;

-- 1a. Dates that cannot be parsed with the format "dd Mon yyyy"
SELECT 'BirthDate' AS field, BirthDate AS raw_value
FROM supermart
WHERE NULLIF(TRIM(BirthDate),'') IS NOT NULL
  AND STR_TO_DATE(TRIM(BirthDate), '%d %b %Y') IS NULL
UNION ALL
SELECT 'HireDate', HireDate
FROM supermart
WHERE NULLIF(TRIM(HireDate),'') IS NOT NULL
  AND STR_TO_DATE(TRIM(HireDate), '%d %b %Y') IS NULL
LIMIT 20;

-- 1b. A VIEW with the text dates converted to DATE. A view only reads from
-- supermart, so the raw data stays exactly as imported.
CREATE OR REPLACE VIEW supermart_typed AS
SELECT EmployeeID, StoreID, City, Province, BusinessUnit, Division, Department,
       JobTitle, Gender,
       STR_TO_DATE(TRIM(BirthDate), '%d %b %Y') AS BirthDate,
       STR_TO_DATE(TRIM(HireDate),  '%d %b %Y') AS HireDate,
       AgeYears, LengthOfServiceYears, EmploymentType,
       ScheduledHours2025, AbsentHours, AbsenceRate
FROM supermart;

SELECT * FROM supermart_typed LIMIT 10;
SELECT SUM(BirthDate IS NULL) AS birth_null, SUM(HireDate IS NULL) AS hire_null FROM supermart_typed;

-- 2. DATA QUALITY REVIEW (checks run on the raw data / typed view; nothing is changed)
-- 2a. Row count
SELECT COUNT(*) AS total_rows FROM supermart;

-- 2b. Missing values (NULL or empty text) per column
SELECT
  SUM(NULLIF(TRIM(EmployeeID),'')     IS NULL) AS employeeid_blank,
  SUM(NULLIF(TRIM(StoreID),'')        IS NULL) AS storeid_blank,
  SUM(NULLIF(TRIM(City),'')           IS NULL) AS city_blank,
  SUM(NULLIF(TRIM(Province),'')       IS NULL) AS province_blank,
  SUM(NULLIF(TRIM(BusinessUnit),'')   IS NULL) AS businessunit_blank,
  SUM(NULLIF(TRIM(Division),'')       IS NULL) AS division_blank,
  SUM(NULLIF(TRIM(Department),'')     IS NULL) AS department_blank,
  SUM(NULLIF(TRIM(JobTitle),'')       IS NULL) AS jobtitle_blank,
  SUM(NULLIF(TRIM(Gender),'')         IS NULL) AS gender_blank,
  SUM(BirthDate IS NULL)                       AS birthdate_blank,
  SUM(HireDate IS NULL)                        AS hiredate_blank,
  SUM(AgeYears IS NULL)                        AS age_blank,
  SUM(LengthOfServiceYears IS NULL)            AS tenure_blank,
  SUM(NULLIF(TRIM(EmploymentType),'') IS NULL) AS employmenttype_blank,
  SUM(ScheduledHours2025 IS NULL)              AS scheduled_blank,
  SUM(AbsentHours IS NULL)                     AS absent_blank,
  SUM(AbsenceRate IS NULL)                     AS absencerate_blank
FROM supermart_typed;

-- 2c. Duplicates
-- EmployeeIDs that appear more than once
SELECT EmployeeID, COUNT(*) AS amount
FROM supermart GROUP BY EmployeeID HAVING COUNT(*) > 1
ORDER BY amount DESC LIMIT 20;

-- number of repeated IDs, and number of fully identical rows
SELECT COUNT(*) AS ids_repeated FROM (
  SELECT EmployeeID FROM supermart GROUP BY EmployeeID HAVING COUNT(*) > 1
) AS di;

SELECT (SELECT COUNT(*) FROM supermart)
     - (SELECT COUNT(*) FROM (SELECT DISTINCT * FROM supermart) AS d) AS identical_rows;

-- 2d. Impossible or inconsistent values
SELECT
  SUM(AgeYears < 16 OR AgeYears > 70)                              AS age_out_of_range,
  SUM(LengthOfServiceYears < 0)                                    AS tenure_negative,
  SUM(AbsentHours < 0)                                             AS absent_negative,
  SUM(LengthOfServiceYears > AgeYears - 14)                        AS tenure_exceeds_age,
  SUM(AbsentHours > ScheduledHours2025)                            AS absent_above_scheduled,
  SUM(TIMESTAMPDIFF(YEAR, BirthDate, '2025-12-31') <> AgeYears)    AS age_not_matching_birthdate,
  SUM(ABS(DATEDIFF('2025-12-31', HireDate)/365.25 - LengthOfServiceYears) > 0.1) AS tenure_not_matching_hiredate,
  SUM(TIMESTAMPDIFF(YEAR, BirthDate, HireDate) < 16)               AS hired_before_16,
  SUM(ABS(AbsenceRate - AbsentHours/NULLIF(ScheduledHours2025,0)) > 0.001) AS rate_not_matching
FROM supermart_typed;

-- 2e. Text consistency. BINARY makes the grouping case-sensitive; without it
-- MySQL merges 'sales' and 'Sales' and hides the inconsistency.
SELECT CONVERT(v USING utf8mb4) AS Department, n FROM (SELECT BINARY Department AS v, COUNT(*) AS n FROM supermart GROUP BY BINARY Department) AS t ORDER BY 1;
SELECT CONVERT(v USING utf8mb4) AS JobTitle, n FROM (SELECT BINARY JobTitle AS v, COUNT(*) AS n FROM supermart GROUP BY BINARY JobTitle) AS t ORDER BY 1;
SELECT CONVERT(v USING utf8mb4) AS City, n FROM (SELECT BINARY City AS v, COUNT(*) AS n FROM supermart GROUP BY BINARY City) AS t ORDER BY 1;
SELECT CONVERT(v USING utf8mb4) AS Province, n FROM (SELECT BINARY Province AS v, COUNT(*) AS n FROM supermart GROUP BY BINARY Province) AS t ORDER BY 1;
SELECT CONVERT(v USING utf8mb4) AS BusinessUnit, n FROM (SELECT BINARY BusinessUnit AS v, COUNT(*) AS n FROM supermart GROUP BY BINARY BusinessUnit) AS t ORDER BY 1;
SELECT CONVERT(v USING utf8mb4) AS Division, n FROM (SELECT BINARY Division AS v, COUNT(*) AS n FROM supermart GROUP BY BINARY Division) AS t ORDER BY 1;
SELECT CONVERT(v USING utf8mb4) AS Gender, n FROM (SELECT BINARY Gender AS v, COUNT(*) AS n FROM supermart GROUP BY BINARY Gender) AS t ORDER BY 1;
SELECT CONVERT(v USING utf8mb4) AS EmploymentType, n FROM (SELECT BINARY EmploymentType AS v, COUNT(*) AS n FROM supermart GROUP BY BINARY EmploymentType) AS t ORDER BY 1;

-- Each store should map to exactly one city / province / business unit / division
SELECT StoreID, COUNT(DISTINCT City) AS cities, COUNT(DISTINCT Province) AS provinces,
       COUNT(DISTINCT BusinessUnit) AS bus, COUNT(DISTINCT Division) AS divisions
FROM supermart GROUP BY StoreID
HAVING cities > 1 OR provinces > 1 OR bus > 1 OR divisions > 1;

-- 2f. Outliers with the IQR rule (1.5 x IQR)
WITH x AS (
  SELECT 'AbsentHours' AS kolom, AbsentHours AS v FROM supermart_typed WHERE AbsentHours IS NOT NULL
  UNION ALL SELECT 'AgeYears', AgeYears FROM supermart_typed WHERE AgeYears IS NOT NULL
  UNION ALL SELECT 'LengthOfServiceYears', LengthOfServiceYears FROM supermart_typed WHERE LengthOfServiceYears IS NOT NULL
  UNION ALL SELECT 'AbsenceRate', AbsenceRate FROM supermart_typed WHERE AbsenceRate IS NOT NULL
),
r AS (
  SELECT kolom, v,
         ROW_NUMBER() OVER (PARTITION BY kolom ORDER BY v) AS rn,
         COUNT(*)     OVER (PARTITION BY kolom)            AS n
  FROM x
),
q AS (
  SELECT kolom,
         MIN(CASE WHEN rn >= n*0.25 THEN v END) AS q1,
         MIN(CASE WHEN rn >= n*0.75 THEN v END) AS q3
  FROM r GROUP BY kolom
)
SELECT q.kolom, q1, q3, q3 - q1 AS iqr,
       q1 - 1.5*(q3-q1) AS limit_low,
       q3 + 1.5*(q3-q1) AS limit_up,
       (SELECT COUNT(*) FROM x
         WHERE x.kolom = q.kolom
           AND (x.v < q1 - 1.5*(q3-q1) OR x.v > q3 + 1.5*(q3-q1))) AS total_outlier
FROM q;

-- 3. DATA CLEANING -> table emp_clean
-- Decisions:
--  * EmployeeID is shared by different people in a few cases (e.g. ACE01142), so
--    both rows are kept and EmpKey = EmployeeID-StoreID is added as a unique key
--  * TRIM all text; standardise Department capitalisation with an explicit map
--  * blank Gender -> 'Not recorded' (display category)
--  * unknown AbsentHours stays NULL (never set to 0): absence measures then use the
--    known records only; absent_missing = 'Y' marks them
--  * AbsenceRate = AbsentHours / ScheduledHours2025, NULL when AbsentHours is NULL
--  * rows outside valid ranges are excluded (listed first for the record)
--  * outliers are kept (flagged later), not deleted
-- 3a. Rows that will be excluded
SELECT * FROM supermart_typed
WHERE COALESCE(AgeYears,-1) NOT BETWEEN 16 AND 75
   OR COALESCE(LengthOfServiceYears,-1) < 0
   OR NULLIF(TRIM(Department),'') IS NULL;

-- 3b. Build emp_clean
DROP TABLE IF EXISTS emp_clean;
CREATE TABLE emp_clean AS
SELECT DISTINCT
  TRIM(EmployeeID)    AS EmployeeID,
  CONCAT(TRIM(EmployeeID), '-', TRIM(StoreID)) AS EmpKey,   -- unique key (EmployeeID alone is reused by different people)
  TRIM(StoreID)       AS StoreID,
  TRIM(City)          AS City,
  TRIM(Province)      AS Province,
  TRIM(BusinessUnit)  AS BusinessUnit,
  TRIM(Division)      AS Division,
  CASE LOWER(TRIM(Department))
       WHEN 'sales'            THEN 'Sales'
       WHEN 'inventory'        THEN 'Inventory'
       WHEN 'customer service' THEN 'Customer Service'
       WHEN 'operations'       THEN 'Operations'
       WHEN 'management'       THEN 'Management'
       WHEN 'human resources'  THEN 'Human Resources'
       ELSE TRIM(Department) END                         AS Department,
  TRIM(JobTitle)      AS JobTitle,
  COALESCE(NULLIF(TRIM(Gender),''), 'Not recorded')      AS Gender,
  BirthDate,
  HireDate,
  AgeYears,
  LengthOfServiceYears,
  TRIM(EmploymentType) AS EmploymentType,
  ScheduledHours2025,
  AbsentHours,                                            -- NULL stays NULL
  CASE WHEN AbsentHours IS NULL THEN 'Y' ELSE 'N' END    AS absent_missing,
  ROUND(AbsentHours / NULLIF(ScheduledHours2025,0), 4)   AS AbsenceRate,
  CASE WHEN AgeYears < 25 THEN '1. <25'
       WHEN AgeYears < 35 THEN '2. 25-34'
       WHEN AgeYears < 45 THEN '3. 35-44'
       WHEN AgeYears < 55 THEN '4. 45-54'
       WHEN AgeYears < 65 THEN '5. 55-64'
       ELSE '6. 65+' END                                 AS age_group,
  CASE WHEN LengthOfServiceYears < 2  THEN '1. <2 Yrs'
       WHEN LengthOfServiceYears < 5  THEN '2. 2-4 Yrs'
       WHEN LengthOfServiceYears < 10 THEN '3. 5-9 Yrs'
       WHEN LengthOfServiceYears < 20 THEN '4. 10-19 Yrs'
       ELSE '5. 20+ Yrs' END                             AS tenure_group,
  CASE WHEN AgeYears >= 55 THEN 'Retire Risk' ELSE 'Normal' END          AS flag_retire,
  CASE WHEN LengthOfServiceYears < 2 THEN 'New Tenure' ELSE 'Normal' END AS flag_turnover
FROM supermart_typed
WHERE COALESCE(AgeYears,-1) BETWEEN 16 AND 75
  AND COALESCE(LengthOfServiceYears,-1) >= 0
  AND NULLIF(TRIM(Department),'') IS NOT NULL;
  
-- 3c. High-absence flag = top 10% of AbsentHours (P90 by row rank)
ALTER TABLE emp_clean ADD COLUMN flag_absen VARCHAR(20);

SET @p90 = (
  SELECT MIN(AbsentHours) FROM (
    SELECT AbsentHours,
           ROW_NUMBER() OVER (ORDER BY AbsentHours) AS rn,
           COUNT(*)     OVER ()                     AS n
    FROM emp_clean
    WHERE AbsentHours IS NOT NULL
  ) AS x
  WHERE rn >= n * 0.9
);
SELECT @p90 AS high_absence_threshold_hours;

UPDATE emp_clean
SET flag_absen = CASE WHEN AbsentHours IS NULL THEN NULL
                      WHEN AbsentHours >= @p90 THEN 'High Absency'
                      ELSE 'Normal' END;

-- Repeated EmployeeID: both profiles are kept and flagged
ALTER TABLE emp_clean ADD COLUMN id_conflict CHAR(1) DEFAULT 'N';
UPDATE emp_clean e
JOIN (SELECT EmployeeID FROM emp_clean GROUP BY EmployeeID HAVING COUNT(*) > 1) r
  ON e.EmployeeID = r.EmployeeID
SET e.id_conflict = 'Y';

-- High-hour records by the IQR rule (flag for review, not removal)
SET @q1 = (SELECT MIN(AbsentHours) FROM (
             SELECT AbsentHours, ROW_NUMBER() OVER (ORDER BY AbsentHours) AS rn, COUNT(*) OVER () AS n
             FROM emp_clean WHERE AbsentHours IS NOT NULL) x WHERE rn >= n*0.25);
SET @q3 = (SELECT MIN(AbsentHours) FROM (
             SELECT AbsentHours, ROW_NUMBER() OVER (ORDER BY AbsentHours) AS rn, COUNT(*) OVER () AS n
             FROM emp_clean WHERE AbsentHours IS NOT NULL) x WHERE rn >= n*0.75);
SET @iqr_upper = @q3 + 1.5 * (@q3 - @q1);
SELECT @iqr_upper AS iqr_upper_limit_hours;   -- 142 in this dataset

ALTER TABLE emp_clean ADD COLUMN hour_iqr_flag CHAR(1) DEFAULT 'N';
UPDATE emp_clean SET hour_iqr_flag = CASE WHEN AbsentHours > @iqr_upper THEN 'Y' ELSE 'N' END;

-- 3d. Checks on the result
SELECT (SELECT COUNT(*) FROM supermart) AS rows_before,
       (SELECT COUNT(*) FROM emp_clean) AS rows_after;
SELECT COUNT(*) - COUNT(DISTINCT EmployeeID) AS ids_shared_by_different_people FROM emp_clean;  -- 2 in this dataset (ACE01142, ACE01153)
SELECT COUNT(*) - COUNT(DISTINCT EmpKey)     AS repeated_keys_left              FROM emp_clean;  -- expect 0
SELECT CONVERT(v USING utf8mb4) AS Department, n FROM (SELECT BINARY Department AS v, COUNT(*) AS n FROM emp_clean GROUP BY BINARY Department) AS t ORDER BY 1;  -- expect 6 labels
SELECT flag_absen, COUNT(*) AS total,
       ROUND(100.0 * COUNT(*) / (SELECT COUNT(AbsentHours) FROM emp_clean), 1) AS pct_of_known   -- NULL row = unknown absence
FROM emp_clean GROUP BY flag_absen;
SELECT absent_missing, COUNT(*) AS total FROM emp_clean GROUP BY absent_missing;   -- expect N 1198, Y 2
SELECT id_conflict, COUNT(*) AS total FROM emp_clean GROUP BY id_conflict;         -- expect Y 4
SELECT hour_iqr_flag, COUNT(*) AS total FROM emp_clean GROUP BY hour_iqr_flag;     -- expect Y 50

SET SQL_SAFE_UPDATES = 1;
-- Data types before vs after (for the "incorrect data types" point)
SELECT COLUMN_NAME, TABLE_NAME, COLUMN_TYPE
FROM information_schema.COLUMNS
WHERE TABLE_SCHEMA = DATABASE()
  AND TABLE_NAME IN ('supermart', 'emp_clean')
  AND COLUMN_NAME IN ('BirthDate','HireDate','LengthOfServiceYears','AbsentHours','AbsenceRate')
ORDER BY COLUMN_NAME, TABLE_NAME;