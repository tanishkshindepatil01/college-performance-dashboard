# College Performance Dashboard

A SQL and Power BI project that shows how students are doing, who may need support early, and whether the numbers can be trusted.

**Tools:** PostgreSQL, SQL, Power Query, DAX, Power BI

![Overview page](powerbi_images/1_overview.png)

**[Read the 7-page report](report/College_Performance_Dashboard_Report.pdf)** · [User guide](docs/user_guide.md) · [SQL scripts](sql) · [DAX measures](powerbi/model_measures.tmdl)

## Key findings

- **31.2%** of enrolments ended in withdrawal, and **47.2%** ended in a pass.
- Only **10.5%** of enrolments marked high risk at week 6 later passed, compared with **68.3%** of those marked low risk.
- The pass rate was **35.2%** in the most deprived areas and **57.5%** in the least deprived.
- **1,050,700** adults were in further education and training in England in 2025/26, 15% fewer than in 2023/24.

> The student data is from The Open University, 2013 and 2014. It is used to show the method and does not describe any further education (FE) college.

## How it works

![Pipeline](diagrams/pipeline.png)

## Report pages

### Students at Risk
Who needed support by week 6? One point each for low online activity, a missed deadline or an average score below 40. Two or more points is High.

![Students at Risk page](powerbi_images/2_students_at_risk.png)

### Course Results
Which courses are better or worse than a year earlier?

![Course Results page](powerbi_images/3_course_results.png)

### Data Quality
Can the numbers be trusted? Clicking a check shows the records behind it.

![Data Quality page](powerbi_images/4_data_quality.png)

### National FE Trends
How is adult further education changing in England and the South West?

![National FE Trends page](powerbi_images/5_national_fe_trends.png)

## Data model

![Star schema](diagrams/star_schema.png)

- Count people with `DISTINCTCOUNT(student_id)`. 72 students have details that changed, so they have more than one row in `dim_student`.
- `fact_national_fe` holds totals beside their parts, so always filter to one provision type, provider type, area and level.
- `dq_summary` joins to `dq_errors` on `check_id`.

## Cleaning decisions

No rows were deleted.

| Found | Rows | Decision |
|---|---|---|
| Exactly repeated activity rows | 787,170 | Kept and added up. There is no row ID to prove they are errors |
| Activity after the leaving date | 29,440 | Kept, clicks counted in `clicks_after_leaving` |
| Deprivation band written `10-20` instead of `10-20%` | 3,516 | Fixed |
| Deprivation band missing | 1,111 | Shown as "Unknown" |
| Submitted work with no score | 173 | Kept as submitted, left out of averages |
| Withdrawn with no leaving date | 93 | Kept, date left blank |
| No registration date | 45 | Kept, date left blank |
| Assessments where every student is late | 28 | Late work is only counted for tutor marked assignments |
| Exam date missing | 11 | Course end date used and flagged |
| Leaving date but result is Fail | 9 | Final result treated as correct |

## Testing

| Test | Result |
|---|---|
| Known mistakes planted in a copy of the data | All 19 checks caught them |
| Totals in the star schema compared with the raw data | 15 of 15 match |
| DAX results compared with SQL | 20 of 20 match |
| Course Results table compared with SQL | 22 of 22 rows match |

One error was found by reading the finished report. Late work on Course BBB seemed to fall from about 55% to 12% in a year. The due dates on computer marked tests made every student look late. The rule was corrected, and a new check now finds this problem.

## Folders

| Folder | What is in it |
|---|---|
| `report/` | The 7-page PDF report and a slide version |
| `sql/` | Scripts to load, check, clean, model, reconcile and export the data |
| `data/clean/` | The 11 clean CSV files used by Power BI |
| `powerbi/` | Power Query code, DAX measures, DAX tests and the report file |
| `powerbi_images/` | Pictures of the five report pages |
| `diagrams/` | Pipeline and star schema |
| `docs/` | User guide and the source of the PDF report |

## How to run

1. Download the seven Open University files into `data/raw/oulad/`, and the Department for Education file as `data/raw/dfe/fe_headline_full_year.csv`. They are not in this repository because of their size.
2. Create a PostgreSQL 17 database called `college_performance`. This project used port 5433, so change it if yours is different.
3. From the main folder, run `psql -p 5433 -d college_performance -f sql/00_run_all.sql`.
4. Put the clean CSV files in OneDrive and add your own address to `LoadCsv` in `powerbi/power_query.m`.

`sql/03b_test_the_checks.sql` runs separately and tests the data quality checks. The `.pbix` file connects to a private online model, so it does not open without access. The pictures above show every page.

## Limits

- The risk level is a simple rule, not a prediction model. It shows a link with results, not a cause.
- Course GGG sets no early work, so its students cannot reach High.
- Exam results are only recorded for courses CCC and DDD.
- National achievements divided by learners is **not** the official achievement rate.

## Data sources

| Data | Source | Licence |
|---|---|---|
| Students, results, online activity | [Open University Learning Analytics Dataset](https://doi.org/10.1038/sdata.2017.171), from the UCI Machine Learning Repository | CC BY 4.0 |
| Adult (19+) further education figures, England, 2020/21 to 2025/26 | Department for Education, Further education and skills 2025/26 | Open Government Licence v3.0 |

Kuzilek J., Hlosta M., Zdrahal Z. *Open University Learning Analytics dataset*. Sci. Data 4:170171 (2017). The data was cleaned and summarised for this project.

## Author

**Tanishk Shinde** · [GitHub](https://github.com/tanishkshindepatil01)
