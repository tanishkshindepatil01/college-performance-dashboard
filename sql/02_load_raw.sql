-- 02_load_raw.sql
-- Loads the CSV files. Run psql from the project folder so the paths work.
\set ON_ERROR_STOP on
\copy raw.courses              FROM 'data/raw/oulad/courses.csv'             WITH (FORMAT csv, HEADER true)
\copy raw.assessments          FROM 'data/raw/oulad/assessments.csv'         WITH (FORMAT csv, HEADER true)
\copy raw.vle                  FROM 'data/raw/oulad/vle.csv'                 WITH (FORMAT csv, HEADER true)
\copy raw.student_info         FROM 'data/raw/oulad/studentInfo.csv'         WITH (FORMAT csv, HEADER true)
\copy raw.student_registration FROM 'data/raw/oulad/studentRegistration.csv' WITH (FORMAT csv, HEADER true)
\copy raw.student_assessment   FROM 'data/raw/oulad/studentAssessment.csv'   WITH (FORMAT csv, HEADER true)
\copy raw.student_vle          FROM 'data/raw/oulad/studentVle.csv'          WITH (FORMAT csv, HEADER true)
\copy raw.fe_headline          FROM 'data/raw/dfe/fe_headline_full_year.csv' WITH (FORMAT csv, HEADER true)
ANALYZE;

-- Row counts. Compare with the number of lines in each CSV, minus 1 for the header.
SELECT 'courses' AS table_name, count(*) AS row_count FROM raw.courses
UNION ALL SELECT 'assessments', count(*) FROM raw.assessments
UNION ALL SELECT 'vle', count(*) FROM raw.vle
UNION ALL SELECT 'student_info', count(*) FROM raw.student_info
UNION ALL SELECT 'student_registration', count(*) FROM raw.student_registration
UNION ALL SELECT 'student_assessment', count(*) FROM raw.student_assessment
UNION ALL SELECT 'student_vle', count(*) FROM raw.student_vle
UNION ALL SELECT 'fe_headline', count(*) FROM raw.fe_headline;
