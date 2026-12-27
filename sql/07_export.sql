-- 07_export.sql
-- Saves the star schema as clean CSV files for Power BI. Run psql from the project folder.
\set ON_ERROR_STOP on
\copy (SELECT * FROM mart.dim_course ORDER BY 1) TO 'data/clean/dim_course.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')
\copy (SELECT * FROM mart.dim_course_start ORDER BY 1) TO 'data/clean/dim_course_start.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')
\copy (SELECT * FROM mart.dim_student ORDER BY 1) TO 'data/clean/dim_student.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')
\copy (SELECT * FROM mart.dim_assessment ORDER BY 1) TO 'data/clean/dim_assessment.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')
\copy (SELECT * FROM mart.dim_week ORDER BY 1) TO 'data/clean/dim_week.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')
\copy (SELECT * FROM mart.fact_enrolment ORDER BY 1) TO 'data/clean/fact_enrolment.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')
\copy (SELECT * FROM mart.fact_assessment ORDER BY enrolment_key, assessment_key) TO 'data/clean/fact_assessment.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')
\copy (SELECT * FROM mart.fact_weekly_activity ORDER BY enrolment_key, week_key) TO 'data/clean/fact_weekly_activity.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')
\copy (SELECT * FROM mart.fact_national_fe ORDER BY year_start, geographic_level, area, provision_type, provider_type, level) TO 'data/clean/fact_national_fe.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')
\copy (SELECT * FROM mart.dq_summary ORDER BY 1) TO 'data/clean/dq_summary.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')
\copy (SELECT * FROM mart.dq_errors ORDER BY check_id, course_code, start_code, record_key) TO 'data/clean/dq_errors.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')
