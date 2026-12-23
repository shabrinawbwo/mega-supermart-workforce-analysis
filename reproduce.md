# How to reproduce or review Task 1

## Software
- MySQL Workbench 8.0 CE, connected to a MySQL 8.0 or later server (the scripts require 8.0+ for window functions).
- Tableau Public 2026.3 to open the dashboard.
- Microsoft Excel to open the supplied workbook and export the employee sheet to CSV.

## Inputs
- RDAMP employee workbook (employee sheet and data dictionary). It is not included in this repository; see `../data/README.md`.
- Export the employee sheet to CSV with a semicolon separator, comma decimals and the `%` sign in the absence-rate column. The import script handles these.

## Ordered steps
1. Run `sql/01_import_data.sql`. It creates the database and the raw table `mega_supermart.supermart` (17 columns) and loads the CSV. The raw table is never altered afterwards.
2. Run `sql/02_quality_and_cleaning.sql`. It runs the data-quality checks and builds `emp_clean` (one row per employee record).
3. Run `sql/03_analysis.sql` for the composition, age, tenure and absence queries.
4. Run `sql/04_reconciliation_and_checks.sql` for the reconciliation and sensitivity checks, including Pearson and Spearman correlation.
5. Export `emp_clean` to CSV and connect it to Tableau Public to refresh the dashboard.

## Control totals to check after step 2
These values come from the exported cleaned table and should match `emp_clean`:

| Check | Expected value |
| --- | --- |
| Employee records | 1,200 |
| Distinct EmployeeIDs | 1,198 (two IDs appear twice) |
| Records with known absence total | 1,198 (2 unknown, kept as NULL) |
| Total known absent hours | 55,984 |
| Scheduled hours of the 1,198 known records | 2,221,024 |
| Aggregate absence ratio | 2.5206% |
| Mean absent hours per known record | 46.73 |

Sensitivity populations: excluding the 4 repeated-ID rows gives 1,196 records and 1,194 with known absence; excluding the 50 high-hours flags gives 1,150 records and 1,148 with known absence.

## Access limits
The raw course data cannot be redistributed. Reviewers need access through RDAMP to rerun the scripts. The Tableau Public dashboard is viewable without the raw data.
