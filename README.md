# Workforce composition and absenteeism review

RDAMP educational case study using supplied simulation data. Not a paid client engagement.

## Business problem
Mega Supermart is an educational case organisation: a Western Canadian retailer with 11 stores. In this case study, human-resources and store-operations leaders need an exploratory view of an anonymised employee dataset to support decisions on staffing, scheduling and workforce risk. The questions were: how is the workforce composed, how do age and length of service differ across departments and stores, and where is absence concentrated?

## Scope and my role
- **Records:** 1,200 employee records across 11 stores (ST01 to ST11), measurement year 2025. Age and length of service are as at 31 December 2025.
- **Absence measures** use the 1,198 records with a known annual absence total.
- **Tools used:** MySQL (MySQL Workbench 8.0 CE) for import, cleaning and analysis queries; Tableau Public 2026.3 for the dashboard; Microsoft Excel for the source workbook and CSV export.
- **Individual project.** I completed it on my own. See "My contribution" for how AI assistance was used.

## Dashboard Preview
![Dashboard preview](dashboard_preview_task1.png)

## Data and preparation
- **Source:** supplied RDAMP simulation workbook (one employee sheet and one data-dictionary sheet). Raw data is not published here (see `data/README.md`).
- **Grain:** one row per employee record. Raw table `mega_supermart.supermart` has 17 columns; no joins were needed.
- **Import:** the first CSV import placed every field in one column. I re-loaded with a semicolon separator, converted comma decimals to points and converted the percentage text in `AbsenceRate`.
- **Dates** arrive as text (for example "17 Feb 1982") and were converted with `STR_TO_DATE`.
- **Raw table preserved.** All cleaning writes to a separate table, `emp_clean` (1,200 rows before and after cleaning, 26 columns after derived fields).
- **Data-quality findings on the raw data:**
  - 3 blank gender values (shown as "Not recorded").
  - 2 blank absent-hours values and 2 blank absence-rate values (kept as unknown, not set to 0).
  - Eight department labels collapsing to six after trimming and case fixes ("Customer service" and "sales" variants).
  - Two EmployeeIDs (ACE01142 and ACE01153) each appear twice. The rows differ in store, department, gender and birth date, so I kept both and flagged them (4 rows).
  - IQR outlier checks: 50 records above 142 absent hours; kept and flagged, not removed.
- **Derived fields:** `EmpKey` (EmployeeID plus StoreID), age group, tenure group, 55+ flag, under-2-years-service flag, high-absence flag (104 or more absent hours, the top 10% of known absence), missing-absence flag, ID-conflict flag and hours-outlier flag.
- **Control totals (source: `emp_clean` export):** 1,200 records; 1,198 distinct EmployeeIDs; 1,198 known and 2 unknown absence totals; 55,984 known absent hours; 2,221,024 scheduled hours for the same 1,198 records.

## Questions and method
1. **Composition:** headcount by department, job title, store, business unit, division, gender and employment type.
2. **Age and tenure:** age and length-of-service distributions, and which departments are older, younger or more tenured.
3. **Absenteeism:** distribution of absent hours; absence by store, department, job title and demographic group; correlation with age and length of service.
4. **Risk and data quality:** outliers, repeated IDs, missing values, small teams and high-absence clusters.
5. **Opportunities** for HR, store managers and operations leadership.

**Methods I used:**
- Descriptive SQL queries (counts, means, medians, ratios) and a data-quality review.
- Absence ratio = known absent hours divided by scheduled hours of the same records with known absence (a matched denominator).
- MySQL has no correlation function, so Pearson correlation is built from averages. Spearman correlation uses average ranks for ties.
- Sensitivity checks: results with and without the 4 repeated-ID rows and the 50 high-hours flags.
- Tableau Public dashboard: KPI tiles, department size by gender, absence by store, absence by department, correlation matrix, age, tenure and absence distributions and a location map.

## Findings
| Finding from my results | Evidence and scope | Why it matters |
| --- | --- | --- |
| Recorded absence is about 2.52% of scheduled hours, with a long tail of high-absence employees. | 55,984 absent hours divided by 2,221,024 scheduled hours = 2.5206%, 2025, 1,198 records with known absence, source `emp_clean`. Mean 46.73 and median 32 absent hours per employee. 128 records (10.7% of 1,198) are at 104 or more hours. | The mean is pulled up by a minority, so a company-wide average hides where absence actually sits. |
| Absence ratios differ by department and location, but the highest ratios sit in small teams. | Ratio of known absent hours to scheduled hours, 2025, `emp_clean`: Customer Service 3.38%, Sales 3.08%, Operations 1.43%. Division: Central 3.37% (173 records) vs West 2.38% (1,025 known records). Regina 5.09% rests on only 30 known records, Saskatoon 2.62% on 22. | Customer Service and Sales warrant review first. Regina and Saskatoon are thin teams to review, not proven problem stores: counts alone cannot show workload, demand or understaffing. |
| Many employees are new, and a smaller group is near retirement age. | 433 of 1,200 records (36.1%) have under 2 years of service, rising to 44.9% in Sales and 42.4% in Customer Service. 99 of 1,200 (8.25%) are aged 55 or over, including 20.6% of Human Resources. Mean absent hours fall with service: 56.3 for under 2 years vs 25.7 for 20 or more years (known records, 2025). Correlation of absent hours with length of service is weak (Pearson -0.121, Spearman -0.124, 1,198 pairs). | Sales and Customer Service depend on newer staff, which matters for training and scheduling. Human Resources has a concentration of staff near retirement age. The correlation is weak, so tenure alone is not a strong predictor. |

## Recommendations
These are proposed actions, not achieved results.
1. **Review absence recording and eligible scheduled hours.** Owner: HR analytics lead with payroll. Review period: next reporting cycle. Success measure: scheduled hours adjusted for 2025 hires so the ratio uses eligible hours (248 records were hired in 2025, and 191 of them carry full-year scheduled hours).
2. **Review Customer Service and Sales absence patterns, starting with the highest-absence store-department teams** (for example Winnipeg Customer Service, 10 records, mean 151 absent hours). Owner: regional store operations manager with HR business partner. Review period: one quarter. Success measure: a documented reason breakdown for the high-absence group and a decision on whether cover or scheduling needs to change.
3. **Prepare a succession and knowledge-transfer review for roles near retirement age, starting with Human Resources, Operations and Inventory.** Owner: HR lead. Review period: next planning cycle. Success measure: a list of roles with named cover.
4. **Add absence dates and reasons to future data extracts.** Owner: HR data owner. Success measure: monthly absence available for trend analysis.

## Limitations
- Absence is a single 2025 total per person with no dates, so monthly trends and seasonality cannot be shown.
- Scheduled hours are annual and not adjusted for eligibility, so ratios are provisional and may be understated for people hired part-way through 2025.
- No departure history exists, so the 55+ and under-2-years flags are planning screens, not predictions of who will leave. No individual turnover is predicted.
- No demand, footfall or shift data exist, so headcount alone cannot show understaffing.
- Absence reasons are not recorded. IQR flags are for review and are not proven errors.
- Small teams (for example Regina, 30 known records; Saskatoon, 22) give unstable ratios. A small store or group is not a "problem" because of a raw count.
- The age-55 threshold and the top-10% high-absence rule are definitions I chose.
- Two unknown absence totals were excluded from absence measures.

## My contribution
- I wrote the original SQL, loaded the data into MySQL, ran the cleaning and analysis queries, reviewed the outputs and built the Tableau Public dashboard.
- I used AI assistance (Claude) to restructure the final SQL scripts, draft the report deck and independently recalculate control totals from the cleaned export. I reviewed the results and I am responsible for the final analysis and its interpretation.
- This is an individual project; no teammates contributed.

## How to reproduce or review
See [reproduction steps](reproduce.md).
- Report: [`reports/Task 1_Report`](reports/Shabrina_Wibowo_Task1_EDA_Report.pdf)
- SQL: [`sql/importing`](1_import_data.sql ) 
[`sql/preparation`](2_quality_&_cleaning.sql) 
[`sql/analysis`](3_analysis.sql) 
[`sql/reconciliation`](4_reconciliation.sql) 
(scripts 01 to 04)
- Dashboard: [Tableau Public](https://public.tableau.com/views/Shabrina_Task1_DashboardWorkforcePerformanceandAbsenteeism/Dashboard1)
- Raw data is not publicly available. See [`data/README.md`](mnt_user-data_outputs_task1-repo_data_README.md).

## What I improved after feedback
I did not retain written feedback for this task, so I make no claim about mentor comments. These are revisions I made during my own review:
- **Unknown absence stays unknown.** An earlier cleaning pass set the 2 missing absence totals to 0, which added two unsupported zero values. I changed it to NULL, and the mean absent hours stays at 46.73.
- **Matched denominator.** The absence ratio now uses scheduled hours only from records with known absence.
- **Repeated IDs kept and flagged.** I confirmed the rows under each repeated ID are different people, and I counted records with `EmpKey` instead of EmployeeID.
- **Raw table preserved.** I moved all cleaning into a new table.
- **Columns restored.** My first cleaning script had dropped Business Unit and Division; I restored them and rebuilt the outputs.
- **Wording.** I softened "understaffing" claims to "thin teams to review".

## Credits and data access
Case provided through Realcare Data Analytics Mentorship Programme (RDAMP).
Source materials and the data dictionary were supplied by RDAMP. No instructor solutions are included. The supplied raw data is not published in this repository; an authorised reviewer can obtain the inputs through RDAMP. No open-data licence is claimed.
