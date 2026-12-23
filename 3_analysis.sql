
USE mega_supermart;

-- DESCRIPTIVE ANALYTICS
-- a. Summary statistics of the numeric fields (incl. median)
WITH x AS (
  SELECT 'AgeYears' AS kolom, AgeYears AS v FROM emp_clean
  UNION ALL SELECT 'LengthOfServiceYears', LengthOfServiceYears FROM emp_clean
  UNION ALL SELECT 'AbsentHours', AbsentHours FROM emp_clean WHERE AbsentHours IS NOT NULL
  UNION ALL SELECT 'AbsenceRate', AbsenceRate FROM emp_clean WHERE AbsenceRate IS NOT NULL
),
r AS (
  SELECT kolom, v,
         ROW_NUMBER() OVER (PARTITION BY kolom ORDER BY v) AS rn,
         COUNT(*)     OVER (PARTITION BY kolom)            AS n
  FROM x
)
SELECT kolom, COUNT(*) AS n,
       ROUND(AVG(v),3)         AS mean,
       ROUND(AVG(CASE WHEN rn IN (FLOOR((n+1)/2), CEIL((n+1)/2)) THEN v END),3) AS median,
       ROUND(STDDEV_SAMP(v),3) AS std_dev,
       MIN(v) AS minimum, MAX(v) AS maximum
FROM r GROUP BY kolom;

-- b. Frequency tables (count and % of employees)
SELECT Department, COUNT(*) AS total, ROUND(100.0*COUNT(*)/SUM(COUNT(*)) OVER (),1) AS pct
FROM emp_clean GROUP BY Department ORDER BY total DESC;

SELECT JobTitle, COUNT(*) AS total, ROUND(100.0*COUNT(*)/SUM(COUNT(*)) OVER (),1) AS pct
FROM emp_clean GROUP BY JobTitle ORDER BY total DESC;

SELECT StoreID, City, Province, COUNT(*) AS total, ROUND(100.0*COUNT(*)/SUM(COUNT(*)) OVER (),1) AS pct
FROM emp_clean GROUP BY StoreID, City, Province ORDER BY total DESC;

SELECT BusinessUnit, Division, COUNT(*) AS total, COUNT(DISTINCT StoreID) AS stores,
       ROUND(100.0*COUNT(*)/SUM(COUNT(*)) OVER (),1) AS pct
FROM emp_clean GROUP BY BusinessUnit, Division ORDER BY total DESC;

SELECT Gender, COUNT(*) AS total, ROUND(100.0*COUNT(*)/SUM(COUNT(*)) OVER (),1) AS pct
FROM emp_clean GROUP BY Gender ORDER BY total DESC;

SELECT EmploymentType, COUNT(*) AS total, ROUND(100.0*COUNT(*)/SUM(COUNT(*)) OVER (),1) AS pct
FROM emp_clean GROUP BY EmploymentType ORDER BY total DESC;

-- 1. BUSINESS QUESTION 1: WORKFORCE COMPOSITION AND STAFFING BALANCE
-- 1a. Gender mix per department
SELECT Department, COUNT(*) AS total,
       SUM(Gender='Woman') AS female, SUM(Gender='Man') AS male,
       SUM(Gender NOT IN ('Woman','Man')) AS other_or_unknown,
       ROUND(100.0*SUM(Gender='Woman')/COUNT(*),1) AS pct_female
FROM emp_clean GROUP BY Department ORDER BY total DESC;

-- 1b. Store x department headcount matrix (for the heat/stacked view)
SELECT StoreID, City, COUNT(*) AS total,
       SUM(Department='Sales')            AS Sales,
       SUM(Department='Inventory')        AS Inventory,
       SUM(Department='Customer Service') AS Customer_Service,
       SUM(Department='Operations')       AS Operations,
       SUM(Department='Management')       AS Management,
       SUM(Department='Human Resources')  AS Human_Resources
FROM emp_clean GROUP BY StoreID, City ORDER BY total DESC;

-- 1c. Inequality between stores
SELECT ROUND(AVG(headcount),1) AS average, MIN(headcount) AS smallest, MAX(headcount) AS biggest,
       ROUND(STDDEV_SAMP(headcount),1) AS std_dev
FROM (SELECT StoreID, COUNT(*) AS headcount FROM emp_clean GROUP BY StoreID) AS s;

-- 1d. Business unit / division profile
SELECT BusinessUnit, Division, COUNT(*) AS headcount,
       ROUND(AVG(AgeYears),1) AS avg_age, ROUND(AVG(LengthOfServiceYears),1) AS avg_tenure,
       ROUND(AVG(AbsentHours),1) AS avg_absent,
       ROUND(100.0*SUM(AbsentHours)/SUM(CASE WHEN AbsentHours IS NOT NULL THEN ScheduledHours2025 END),2) AS absence_rate_pct
FROM emp_clean GROUP BY BusinessUnit, Division ORDER BY headcount DESC;

-- 1e. Full-time / part-time mix per store (part-timers have fewer scheduled hours)
SELECT StoreID, City, COUNT(*) AS total,
       ROUND(100.0*AVG(EmploymentType='Part-time'),1) AS pct_part_time
FROM emp_clean GROUP BY StoreID, City ORDER BY pct_part_time DESC;

-- 2. BUSINESS QUESTION 2: AGE AND TENURE
-- 2a. Profile per department
SELECT Department, COUNT(*) AS n,
       ROUND(AVG(AgeYears),1) AS avg_age, ROUND(AVG(LengthOfServiceYears),1) AS avg_tenure,
       ROUND(100.0*AVG(flag_retire='Retire Risk'),1) AS pct_retire_risk,
       ROUND(100.0*AVG(flag_turnover='New Tenure'),1) AS pct_new_tenure
FROM emp_clean GROUP BY Department ORDER BY avg_age DESC;

-- 2b. Retirement and turnover exposure per store
SELECT StoreID, City, COUNT(*) AS n,
       ROUND(100.0*AVG(flag_retire='Retire Risk'),1) AS pct_retire_risk,
       ROUND(100.0*AVG(flag_turnover='New Tenure'),1) AS pct_new_tenure
FROM emp_clean GROUP BY StoreID, City ORDER BY pct_new_tenure DESC;

-- 2c. Age group and tenure group distributions (with average absence)
SELECT age_group, COUNT(*) AS total, ROUND(AVG(AbsentHours),1) AS avg_absent
FROM emp_clean GROUP BY age_group ORDER BY age_group;
SELECT tenure_group, COUNT(*) AS total, ROUND(AVG(AbsentHours),1) AS avg_absent
FROM emp_clean GROUP BY tenure_group ORDER BY tenure_group;

-- 2d. Histogram bins (use as chart data): age 5 yrs, tenure 2 yrs, absence 25 hrs
SELECT FLOOR(AgeYears/5)*5 AS age_from, COUNT(*) AS employees
FROM emp_clean GROUP BY age_from ORDER BY age_from;
SELECT FLOOR(LengthOfServiceYears/2)*2 AS tenure_from, COUNT(*) AS employees
FROM emp_clean GROUP BY tenure_from ORDER BY tenure_from;
SELECT LEAST(FLOOR(AbsentHours/25)*25, 150) AS absent_from,   -- 150 = "150 and above"; known records only
       COUNT(*) AS employees
FROM emp_clean WHERE AbsentHours IS NOT NULL GROUP BY absent_from ORDER BY absent_from;

-- 3. BUSINESS QUESTION 3: ABSENTEEISM
-- absence_rate_pct = total absent hours / total scheduled hours (fairer
-- than raw hours when part-time and full-time staff are compared)
-- 3a. Per department
SELECT Department, COUNT(*) AS n, COUNT(AbsentHours) AS known_n, ROUND(AVG(AbsentHours),1) AS avg_absent, MAX(AbsentHours) AS max_absent,
       ROUND(100.0*SUM(AbsentHours)/SUM(CASE WHEN AbsentHours IS NOT NULL THEN ScheduledHours2025 END),2) AS absence_rate_pct,
       ROUND(100.0*AVG(flag_absen='High Absency'),1) AS pct_high_absence
FROM emp_clean GROUP BY Department ORDER BY avg_absent DESC;

-- 3b. Per job title
SELECT JobTitle, COUNT(*) AS n, COUNT(AbsentHours) AS known_n, ROUND(AVG(AbsentHours),1) AS avg_absent, MAX(AbsentHours) AS max_absent,
       ROUND(100.0*SUM(AbsentHours)/SUM(CASE WHEN AbsentHours IS NOT NULL THEN ScheduledHours2025 END),2) AS absence_rate_pct,
       ROUND(100.0*AVG(flag_absen='High Absency'),1) AS pct_high_absence
FROM emp_clean GROUP BY JobTitle ORDER BY avg_absent DESC;

-- 3c. Per store (also use for the map: City, Province)
SELECT StoreID, City, Province, BusinessUnit, Division, COUNT(*) AS n, COUNT(AbsentHours) AS known_n,
       ROUND(AVG(AbsentHours),1) AS avg_absent, MAX(AbsentHours) AS max_absent,
       ROUND(100.0*SUM(AbsentHours)/SUM(CASE WHEN AbsentHours IS NOT NULL THEN ScheduledHours2025 END),2) AS absence_rate_pct,
       ROUND(100.0*AVG(flag_absen='High Absency'),1) AS pct_high_absence
FROM emp_clean GROUP BY StoreID, City, Province, BusinessUnit, Division ORDER BY avg_absent DESC;

-- 3d. Per business unit, division, province, employment type, gender
SELECT 'BusinessUnit' AS dimension, BusinessUnit AS category, COUNT(*) AS n,
       ROUND(AVG(AbsentHours),1) AS avg_absent,
       ROUND(100.0*SUM(AbsentHours)/SUM(CASE WHEN AbsentHours IS NOT NULL THEN ScheduledHours2025 END),2) AS absence_rate_pct,
       ROUND(100.0*AVG(flag_absen='High Absency'),1) AS pct_high_absence
FROM emp_clean GROUP BY BusinessUnit
UNION ALL
SELECT 'Division', Division, COUNT(*), ROUND(AVG(AbsentHours),1),
       ROUND(100.0*SUM(AbsentHours)/SUM(CASE WHEN AbsentHours IS NOT NULL THEN ScheduledHours2025 END),2), ROUND(100.0*AVG(flag_absen='High Absency'),1)
FROM emp_clean GROUP BY Division
UNION ALL
SELECT 'Province', Province, COUNT(*), ROUND(AVG(AbsentHours),1),
       ROUND(100.0*SUM(AbsentHours)/SUM(CASE WHEN AbsentHours IS NOT NULL THEN ScheduledHours2025 END),2), ROUND(100.0*AVG(flag_absen='High Absency'),1)
FROM emp_clean GROUP BY Province
UNION ALL
SELECT 'EmploymentType', EmploymentType, COUNT(*), ROUND(AVG(AbsentHours),1),
       ROUND(100.0*SUM(AbsentHours)/SUM(CASE WHEN AbsentHours IS NOT NULL THEN ScheduledHours2025 END),2), ROUND(100.0*AVG(flag_absen='High Absency'),1)
FROM emp_clean GROUP BY EmploymentType
UNION ALL
SELECT 'Gender', Gender, COUNT(*), ROUND(AVG(AbsentHours),1),
       ROUND(100.0*SUM(AbsentHours)/SUM(CASE WHEN AbsentHours IS NOT NULL THEN ScheduledHours2025 END),2), ROUND(100.0*AVG(flag_absen='High Absency'),1)
FROM emp_clean GROUP BY Gender;

-- 3e. Pearson correlations (MySQL has no CORR function, so it is built from AVG)
-- Uses the 1,198 records with a known absence total (rows with NULL absence are skipped)
DROP TABLE IF EXISTS korelasi;
CREATE TABLE korelasi AS
WITH s AS (
  SELECT AVG(AgeYears) AS ma, AVG(LengthOfServiceYears) AS mt, AVG(AbsentHours) AS mh, AVG(AbsenceRate) AS mr,
         AVG(AgeYears*AgeYears) AS aa, AVG(LengthOfServiceYears*LengthOfServiceYears) AS tt,
         AVG(AbsentHours*AbsentHours) AS hh, AVG(AbsenceRate*AbsenceRate) AS rr,
         AVG(AgeYears*LengthOfServiceYears) AS at_, AVG(AgeYears*AbsentHours) AS ah,
         AVG(AgeYears*AbsenceRate) AS ar, AVG(LengthOfServiceYears*AbsentHours) AS th,
         AVG(LengthOfServiceYears*AbsenceRate) AS tr, AVG(AbsentHours*AbsenceRate) AS hr
  FROM emp_clean WHERE AbsenceRate IS NOT NULL AND AbsentHours IS NOT NULL
),
p AS (
  SELECT 'Age' AS var_x, 'Tenure' AS var_y, (at_-ma*mt)/(SQRT(aa-ma*ma)*SQRT(tt-mt*mt)) AS r FROM s
  UNION ALL SELECT 'Age','AbsentHours',   (ah-ma*mh)/(SQRT(aa-ma*ma)*SQRT(hh-mh*mh)) FROM s
  UNION ALL SELECT 'Age','AbsenceRate',   (ar-ma*mr)/(SQRT(aa-ma*ma)*SQRT(rr-mr*mr)) FROM s
  UNION ALL SELECT 'Tenure','AbsentHours',(th-mt*mh)/(SQRT(tt-mt*mt)*SQRT(hh-mh*mh)) FROM s
  UNION ALL SELECT 'Tenure','AbsenceRate',(tr-mt*mr)/(SQRT(tt-mt*mt)*SQRT(rr-mr*mr)) FROM s
  UNION ALL SELECT 'AbsentHours','AbsenceRate',(hr-mh*mr)/(SQRT(hh-mh*mh)*SQRT(rr-mr*mr)) FROM s
)
SELECT var_x, var_y, ROUND(r,3) AS r FROM p
UNION ALL SELECT var_y, var_x, ROUND(r,3) FROM p
UNION ALL SELECT 'Age','Age',1.0 FROM s
UNION ALL SELECT 'Tenure','Tenure',1.0 FROM s
UNION ALL SELECT 'AbsentHours','AbsentHours',1.0 FROM s
UNION ALL SELECT 'AbsenceRate','AbsenceRate',1.0 FROM s;

SELECT * FROM korelasi ORDER BY var_x, var_y;

-- 4. BUSINESS QUESTION 4: RISK IDENTIFICATION
-- 4a. Store-department teams with 3 people or fewer (understaffing risk)
SELECT StoreID, City, Department, COUNT(*) AS headcount
FROM emp_clean GROUP BY StoreID, City, Department
HAVING COUNT(*) <= 3 ORDER BY headcount, StoreID;

-- 4b. Stores above the company average absence
SELECT StoreID, City, COUNT(*) AS n, COUNT(AbsentHours) AS known_n, ROUND(AVG(AbsentHours),1) AS avg_absent
FROM emp_clean GROUP BY StoreID, City
HAVING AVG(AbsentHours) > (SELECT AVG(AbsentHours) FROM emp_clean)
ORDER BY avg_absent DESC;

-- 4c. High-absence clusters: store-department teams (5+ people) at least 25% above the company average
SELECT StoreID, City, Department, COUNT(*) AS n, COUNT(AbsentHours) AS known_n, ROUND(AVG(AbsentHours),1) AS avg_absent,
       ROUND(100.0*AVG(flag_absen='High Absency'),1) AS pct_high_absence
FROM emp_clean GROUP BY StoreID, City, Department
HAVING COUNT(*) >= 5 AND AVG(AbsentHours) > 1.25 * (SELECT AVG(AbsentHours) FROM emp_clean)
ORDER BY avg_absent DESC LIMIT 15;

-- 4d. Double-risk segment: age 55+ and high absence
SELECT Department, COUNT(*) AS total
FROM emp_clean WHERE flag_retire='Retire Risk' AND flag_absen='High Absency'
GROUP BY Department ORDER BY total DESC;

-- 4e. Departments and stores with many new hires (turnover-prone)
SELECT Department, ROUND(100.0*AVG(flag_turnover='New Tenure'),1) AS pct_new_tenure
FROM emp_clean GROUP BY Department ORDER BY pct_new_tenure DESC;

-- 4f. Most extreme absence records (check with HR before using them)
SELECT EmployeeID, StoreID, City, Department, JobTitle, EmploymentType, ScheduledHours2025, AbsentHours, AbsenceRate
FROM emp_clean ORDER BY AbsentHours DESC LIMIT 20;

-- 5. BUSINESS QUESTION 5: STRATEGIC OPPORTUNITIES
-- Excess hours = absent hours above what the store would have at the company average rate
SELECT StoreID, City, COUNT(*) AS n, SUM(AbsentHours) AS total_absent_hours,
       ROUND(100.0*SUM(AbsentHours)/(SELECT SUM(AbsentHours) FROM emp_clean),1) AS pct_of_all_absent_hours,
       ROUND(100.0*COUNT(*)/(SELECT COUNT(*) FROM emp_clean),1)               AS pct_of_records,
       ROUND(SUM(AbsentHours) - COUNT(AbsentHours)*(SELECT AVG(AbsentHours) FROM emp_clean),0) AS excess_hours_vs_avg
FROM emp_clean GROUP BY StoreID, City ORDER BY excess_hours_vs_avg DESC;

SELECT Department, SUM(AbsentHours) AS total_absent_hours,
       ROUND(100.0*SUM(AbsentHours)/(SELECT SUM(AbsentHours) FROM emp_clean),1) AS pct_of_all_absent_hours,
       ROUND(100.0*COUNT(*)/(SELECT COUNT(*) FROM emp_clean),1)               AS pct_of_headcount
FROM emp_clean GROUP BY Department ORDER BY total_absent_hours DESC;

-- 6. EXPORT FOR TABLEAU / EXCEL
-- Run each query, then use the result grid's "Export" button (CSV).
SELECT * FROM emp_clean;
SELECT * FROM korelasi;