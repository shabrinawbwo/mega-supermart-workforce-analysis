USE mega_supermart;

-- A. Reference checks (primary model: all 1,200 records)
SELECT COUNT(*) AS records, COUNT(DISTINCT EmployeeID) AS distinct_ids FROM emp_clean;        -- 1,200 / 1,198
SELECT COUNT(AbsentHours) AS known_absence, COUNT(*) - COUNT(AbsentHours) AS unknown_absence FROM emp_clean;  -- 1,198 / 2

WITH r AS (
  SELECT AbsentHours AS v,
         ROW_NUMBER() OVER (ORDER BY AbsentHours) AS rn,
         COUNT(*)     OVER ()                     AS n
  FROM emp_clean WHERE AbsentHours IS NOT NULL
)
SELECT SUM(v)                       AS known_hours,        -- 55,984
       ROUND(AVG(v),2)              AS mean_hours,         -- 46.73
       AVG(CASE WHEN rn IN (FLOOR((n+1)/2), CEIL((n+1)/2)) THEN v END) AS median_hours,  -- 32
       SUM(v = 0)                   AS zero_hour_records,  -- 214
       MAX(v)                       AS max_hours           -- 720
FROM r;

SELECT SUM(hour_iqr_flag = 'Y') AS iqr_high_hour_flags FROM emp_clean;                         -- 50 (above 142 hrs)
SELECT ROUND(100*MAX(AbsentHours/ScheduledHours2025),2) AS max_individual_ratio_pct FROM emp_clean;  -- 57.69

SELECT ROUND(AVG(AgeYears),2) AS mean_age, ROUND(AVG(LengthOfServiceYears),2) AS mean_service,
       SUM(LengthOfServiceYears < 1) AS service_under_1yr,   -- 247
       SUM(AgeYears >= 60)           AS age_60_plus          -- 40
FROM emp_clean;

-- B. Absence ratio: aggregate (matched exposure) vs mean of individual ratios
-- The denominator only counts scheduled hours of records with a known absence total.
SELECT SUM(AbsentHours) AS known_hours,
       SUM(CASE WHEN AbsentHours IS NOT NULL THEN ScheduledHours2025 END) AS matched_exposure_hours,  -- 2,221,024
       ROUND(100*SUM(AbsentHours)/SUM(CASE WHEN AbsentHours IS NOT NULL THEN ScheduledHours2025 END),4) AS aggregate_ratio_pct,  -- 2.5206
       ROUND(100*AVG(AbsentHours/ScheduledHours2025),4) AS mean_individual_ratio_pct                   -- 2.7054
FROM emp_clean;

-- C. Reconciliation of alternative populations
SELECT 'Primary model' AS population, COUNT(*) AS records, COUNT(AbsentHours) AS known_absence,
       ROUND(100*SUM(AbsentHours)/SUM(CASE WHEN AbsentHours IS NOT NULL THEN ScheduledHours2025 END),4) AS ratio_pct,
       ROUND(AVG(AbsentHours),2) AS mean_hours
FROM emp_clean
UNION ALL
SELECT 'Exclude conflicted-ID rows', COUNT(*), COUNT(AbsentHours),
       ROUND(100*SUM(AbsentHours)/SUM(CASE WHEN AbsentHours IS NOT NULL THEN ScheduledHours2025 END),4),
       ROUND(AVG(AbsentHours),2)
FROM emp_clean WHERE id_conflict = 'N'
UNION ALL
SELECT 'Exclude high-hour IQR flags', COUNT(*), COUNT(AbsentHours),
       ROUND(100*SUM(AbsentHours)/SUM(CASE WHEN AbsentHours IS NOT NULL THEN ScheduledHours2025 END),4),
       ROUND(AVG(AbsentHours),2)
FROM emp_clean WHERE hour_iqr_flag = 'N';
-- expected: 1,200 / 1,198 / 2.5206   |   1,196 / 1,194 / 2.5240   |   1,150 / 1,148 / 2.0662

-- D. Recorded ratios by group, with group size (known records shown)
SELECT Department, COUNT(*) AS records, COUNT(AbsentHours) AS known_n,
       ROUND(100*SUM(AbsentHours)/SUM(CASE WHEN AbsentHours IS NOT NULL THEN ScheduledHours2025 END),2) AS ratio_pct
FROM emp_clean GROUP BY Department ORDER BY ratio_pct DESC;

SELECT StoreID, City, COUNT(*) AS records, COUNT(AbsentHours) AS known_n,
       ROUND(100*SUM(AbsentHours)/SUM(CASE WHEN AbsentHours IS NOT NULL THEN ScheduledHours2025 END),2) AS ratio_pct
FROM emp_clean GROUP BY StoreID, City ORDER BY ratio_pct DESC;

SELECT JobTitle, COUNT(*) AS records, COUNT(AbsentHours) AS known_n,
       ROUND(100*SUM(AbsentHours)/SUM(CASE WHEN AbsentHours IS NOT NULL THEN ScheduledHours2025 END),2) AS ratio_pct
FROM emp_clean GROUP BY JobTitle ORDER BY ratio_pct DESC;

-- E. Median age and median service per department
WITH r AS (
  SELECT Department, AgeYears, LengthOfServiceYears,
         ROW_NUMBER() OVER (PARTITION BY Department ORDER BY LengthOfServiceYears) AS rs,
         ROW_NUMBER() OVER (PARTITION BY Department ORDER BY AgeYears)             AS ra,
         COUNT(*)     OVER (PARTITION BY Department)                               AS n
  FROM emp_clean
)
SELECT Department, COUNT(*) AS records,
       ROUND(AVG(CASE WHEN rs IN (FLOOR((n+1)/2), CEIL((n+1)/2)) THEN LengthOfServiceYears END),2) AS median_service_yrs,
       AVG(CASE WHEN ra IN (FLOOR((n+1)/2), CEIL((n+1)/2)) THEN AgeYears END)                      AS median_age
FROM r GROUP BY Department ORDER BY median_service_yrs;

-- F. Spearman rank correlation with absent hours (known records only).
-- Ties get the average rank: RANK() + (ties - 1) / 2. Pearson is in script 03 (3e).
WITH k AS (
  SELECT AgeYears AS a, LengthOfServiceYears AS t, AbsentHours AS h
  FROM emp_clean WHERE AbsentHours IS NOT NULL
),
rk AS (
  SELECT RANK() OVER (ORDER BY a) + (COUNT(*) OVER (PARTITION BY a) - 1) / 2.0 AS ra,
         RANK() OVER (ORDER BY t) + (COUNT(*) OVER (PARTITION BY t) - 1) / 2.0 AS rt,
         RANK() OVER (ORDER BY h) + (COUNT(*) OVER (PARTITION BY h) - 1) / 2.0 AS rh
  FROM k
),
s AS (
  SELECT AVG(ra) AS mra, AVG(rt) AS mrt, AVG(rh) AS mrh,
         AVG(ra*ra) AS aa, AVG(rt*rt) AS tt, AVG(rh*rh) AS hh,
         AVG(ra*rh) AS ah, AVG(rt*rh) AS th
  FROM rk
)
SELECT ROUND((ah - mra*mrh) / (SQRT(aa - mra*mra) * SQRT(hh - mrh*mrh)), 3) AS spearman_age_absent,      -- -0.062
       ROUND((th - mrt*mrh) / (SQRT(tt - mrt*mrt) * SQRT(hh - mrh*mrh)), 3) AS spearman_service_absent,  -- -0.124
       (SELECT COUNT(*) FROM k) AS known_pairs                                                           -- 1,198
FROM s;

-- G. Exposure check for late hires
-- Full-year scheduled hours (the maximum value) for people hired during 2025
-- means exposure may be overstated until eligible hours are verified.
SELECT COUNT(*) AS hired_in_2025,                                                          -- 248
       SUM(ScheduledHours2025 = (SELECT MAX(ScheduledHours2025) FROM emp_clean)) AS with_full_year_hours   -- 191
FROM emp_clean WHERE YEAR(HireDate) = 2025;

-- H. Before vs after cleaning (for the report table)
SELECT 'Total rows' AS metric, CAST((SELECT COUNT(*) FROM supermart) AS CHAR) AS before_cleaning, CAST((SELECT COUNT(*) FROM emp_clean) AS CHAR) AS after_cleaning
UNION ALL SELECT 'Distinct EmployeeID', CAST((SELECT COUNT(DISTINCT EmployeeID) FROM supermart) AS CHAR), CAST((SELECT COUNT(DISTINCT EmployeeID) FROM emp_clean) AS CHAR)
UNION ALL SELECT 'Distinct employee key (EmployeeID + StoreID)', CAST((SELECT COUNT(DISTINCT CONCAT(TRIM(EmployeeID),'-',TRIM(StoreID))) FROM supermart) AS CHAR), CAST((SELECT COUNT(DISTINCT EmpKey) FROM emp_clean) AS CHAR)
UNION ALL SELECT 'Department labels (case-sensitive)', CAST((SELECT COUNT(DISTINCT BINARY Department) FROM supermart) AS CHAR), CAST((SELECT COUNT(DISTINCT BINARY Department) FROM emp_clean) AS CHAR)
UNION ALL SELECT 'Blank gender', CAST((SELECT SUM(NULLIF(TRIM(Gender),'') IS NULL) FROM supermart) AS CHAR), CAST((SELECT SUM(NULLIF(TRIM(Gender),'') IS NULL) FROM emp_clean) AS CHAR)
UNION ALL SELECT 'Gender shown as Not recorded', '-', CAST((SELECT SUM(Gender = 'Not recorded') FROM emp_clean) AS CHAR)
UNION ALL SELECT 'Unknown AbsentHours (NULL)', CAST((SELECT SUM(AbsentHours IS NULL) FROM supermart) AS CHAR), CAST((SELECT SUM(AbsentHours IS NULL) FROM emp_clean) AS CHAR)
UNION ALL SELECT 'Mean absent hours (known records)', CAST((SELECT ROUND(AVG(AbsentHours),2) FROM supermart) AS CHAR), CAST((SELECT ROUND(AVG(AbsentHours),2) FROM emp_clean) AS CHAR)
UNION ALL SELECT 'Number of columns',
       CAST((SELECT COUNT(*) FROM information_schema.COLUMNS WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'supermart') AS CHAR),
       CAST((SELECT COUNT(*) FROM information_schema.COLUMNS WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'emp_clean') AS CHAR)
UNION ALL SELECT 'High-absence threshold (hours, top 10% of known)', '-', CAST((SELECT MIN(AbsentHours) FROM emp_clean WHERE flag_absen = 'High Absency') AS CHAR)
UNION ALL SELECT 'Flagged High Absency', '-', CAST((SELECT SUM(flag_absen = 'High Absency') FROM emp_clean) AS CHAR)
UNION ALL SELECT 'Flagged Retire Risk (age 55+)', '-', CAST((SELECT SUM(flag_retire = 'Retire Risk') FROM emp_clean) AS CHAR)
UNION ALL SELECT 'Flagged New Tenure (under 2 years)', '-', CAST((SELECT SUM(flag_turnover = 'New Tenure') FROM emp_clean) AS CHAR)
UNION ALL SELECT 'Repeated-ID rows flagged (id_conflict)', '-', CAST((SELECT SUM(id_conflict = 'Y') FROM emp_clean) AS CHAR)
UNION ALL SELECT 'High-hour IQR flags (hour_iqr_flag)', '-', CAST((SELECT SUM(hour_iqr_flag = 'Y') FROM emp_clean) AS CHAR);

-- ---------------------------------------------------------------------
-- I. Export for Tableau (use the result grid's Export button, CSV)
-- ---------------------------------------------------------------------
SELECT * FROM emp_clean;
SELECT * FROM korelasi;