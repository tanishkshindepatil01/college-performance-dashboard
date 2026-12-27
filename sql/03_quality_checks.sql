-- 03_quality_checks.sql
-- Runs 19 data quality checks and saves what they find.
--   checks.run_results : one row per check (how many rows tested, how many failed)
--   checks.errors      : the detail behind each failure
-- Change the source with:  psql -v src=raw_test -v run=my_test -f sql/03_quality_checks.sql
\set ON_ERROR_STOP on
\if :{?src} \else \set src raw \endif
\if :{?run} \else \set run main \endif
SET client_min_messages = warning;

CREATE SCHEMA IF NOT EXISTS checks;
CREATE TABLE IF NOT EXISTS checks.rules (
  check_id text PRIMARY KEY, check_name text, table_name text, severity text, action_taken text);
CREATE TABLE IF NOT EXISTS checks.run_results (
  run_name text, check_id text, rows_tested bigint, rows_failed bigint, PRIMARY KEY (run_name, check_id));
CREATE TABLE IF NOT EXISTS checks.errors (
  run_name text, check_id text, code_module text, code_presentation text,
  record_key text, found_value text, affected_rows bigint);

TRUNCATE checks.rules;
INSERT INTO checks.rules VALUES
('Q01','Same student enrolled twice on one course run','student_info','Critical','Stop and investigate. None found in this load'),
('Q02','Enrolment has no registration record','student_info','Critical','Stop and investigate. None found in this load'),
('Q03','Assessment result has no matching enrolment or assessment','student_assessment','Critical','Stop and investigate. None found in this load'),
('Q04','Score is not a number from 0 to 100','student_assessment','Critical','Stop and investigate. None found in this load'),
('Q05','Online activity has no matching enrolment or page','student_vle','Critical','Stop and investigate. None found in this load'),
('Q06','Result, gender or disability code is not recognised','student_info','Critical','Stop and investigate. None found in this load'),
('Q07','Student left before they registered','student_registration','Critical','Stop and investigate. None found in this load'),
('Q08','Withdrawn student has no leaving date','student_info','Warning','Kept. Leaving date left blank'),
('Q09','Leaving date given but result is not Withdrawn','student_info','Warning','Kept. Final result treated as correct'),
('Q10','Registration date is missing','student_registration','Warning','Kept. Date left blank'),
('Q11','Submitted work has no score','student_assessment','Warning','Kept as submitted. Left out of averages'),
('Q12','Deprivation band is written in a different format','student_info','Warning','Fixed: 10-20 changed to 10-20%'),
('Q13','Assessment weights do not add up to 100','assessments','Warning','Kept. No weighted average is calculated'),
('Q14','Work submitted after the course ended','student_assessment','Warning','Kept and flagged'),
('Q15','Online activity recorded after the student left','student_vle','Warning','Kept. Counted in its own column'),
('Q16','Deprivation band is missing','student_info','Information','Shown as Unknown'),
('Q17','Exam date is missing','assessments','Information','Course end date used and flagged, as the data guide says'),
('Q18','Online activity rows that are exactly the same','student_vle','Information','Kept and added up. The source has no ID to prove they are errors'),
('Q19','Every student is late, so the due date looks wrong','assessments','Warning','Late work is only counted for tutor marked assignments');

DELETE FROM checks.errors      WHERE run_name = :'run';
DELETE FROM checks.run_results WHERE run_name = :'run';

-- The activity table has 10.6 million rows, so group it once and reuse it.
SET work_mem = '512MB';
DROP TABLE IF EXISTS pg_temp.vle_day;
CREATE TEMP TABLE vle_day AS
SELECT code_module, code_presentation, id_student, id_site, date, sum_click, count(*) AS n
FROM :src.student_vle GROUP BY 1,2,3,4,5,6;
ANALYZE vle_day;

INSERT INTO checks.errors
SELECT :'run', x.* FROM (
  SELECT 'Q01', code_module, code_presentation, 'student ' || id_student, count(*) || ' rows', count(*) - 1
  FROM :src.student_info GROUP BY code_module, code_presentation, id_student HAVING count(*) > 1

  UNION ALL
  SELECT 'Q02', i.code_module, i.code_presentation, 'student ' || i.id_student, 'no registration', 1
  FROM :src.student_info i
  WHERE NOT EXISTS (SELECT 1 FROM :src.student_registration r
     WHERE (r.code_module, r.code_presentation, r.id_student) = (i.code_module, i.code_presentation, i.id_student))

  UNION ALL
  SELECT 'Q03', a.code_module, a.code_presentation, 'assessment ' || s.id_assessment || ', student ' || s.id_student,
         CASE WHEN a.id_assessment IS NULL THEN 'unknown assessment' ELSE 'not enrolled' END, 1
  FROM :src.student_assessment s
  LEFT JOIN :src.assessments a USING (id_assessment)
  WHERE NOT EXISTS (SELECT 1 FROM :src.student_info i
     WHERE (i.code_module, i.code_presentation, i.id_student) = (a.code_module, a.code_presentation, s.id_student))

  UNION ALL
  -- The nested CASE stops text being converted to a number before it has been tested.
  SELECT 'Q04', a.code_module, a.code_presentation, 'assessment ' || s.id_assessment || ', student ' || s.id_student, s.score, 1
  FROM :src.student_assessment s LEFT JOIN :src.assessments a USING (id_assessment)
  WHERE s.score <> '?'
    AND CASE WHEN s.score ~ '^-?[0-9]+(\.[0-9]+)?$' THEN s.score::numeric NOT BETWEEN 0 AND 100 ELSE true END

  UNION ALL
  SELECT 'Q05', v.code_module, v.code_presentation, 'student ' || v.id_student || ', page ' || v.id_site,
         'no matching enrolment or page', sum(v.n)
  FROM vle_day v
  LEFT JOIN (SELECT DISTINCT code_module, code_presentation, id_student FROM :src.student_info) i USING (code_module, code_presentation, id_student)
  LEFT JOIN (SELECT DISTINCT code_module, code_presentation, id_site FROM :src.vle) p USING (code_module, code_presentation, id_site)
  WHERE i.id_student IS NULL OR p.id_site IS NULL
  GROUP BY v.code_module, v.code_presentation, v.id_student, v.id_site

  UNION ALL
  SELECT 'Q06', code_module, code_presentation, 'student ' || id_student, concat_ws(' / ', final_result, gender, disability), 1
  FROM :src.student_info
  WHERE final_result NOT IN ('Pass','Distinction','Fail','Withdrawn') OR gender NOT IN ('M','F') OR disability NOT IN ('Y','N')

  UNION ALL
  SELECT 'Q07', code_module, code_presentation, 'student ' || id_student,
         'registered day ' || date_registration || ', left day ' || date_unregistration, 1
  FROM :src.student_registration
  WHERE nullif(date_unregistration,'?')::int < nullif(date_registration,'?')::int

  UNION ALL
  SELECT 'Q08', i.code_module, i.code_presentation, 'student ' || i.id_student, 'no leaving date', 1
  FROM :src.student_info i JOIN :src.student_registration r USING (code_module, code_presentation, id_student)
  WHERE i.final_result = 'Withdrawn' AND r.date_unregistration = '?'

  UNION ALL
  SELECT 'Q09', i.code_module, i.code_presentation, 'student ' || i.id_student,
         i.final_result || ', left day ' || r.date_unregistration, 1
  FROM :src.student_info i JOIN :src.student_registration r USING (code_module, code_presentation, id_student)
  WHERE i.final_result <> 'Withdrawn' AND r.date_unregistration <> '?'

  UNION ALL
  SELECT 'Q10', code_module, code_presentation, 'student ' || id_student, 'no registration date', 1
  FROM :src.student_registration WHERE date_registration = '?'

  UNION ALL
  SELECT 'Q11', a.code_module, a.code_presentation, 'assessment ' || s.id_assessment || ', student ' || s.id_student, 'no score', 1
  FROM :src.student_assessment s LEFT JOIN :src.assessments a USING (id_assessment) WHERE s.score = '?'

  UNION ALL
  SELECT 'Q12', code_module, code_presentation, 'student ' || id_student, imd_band, 1
  FROM :src.student_info WHERE imd_band <> '?' AND imd_band NOT LIKE '%\%'

  UNION ALL
  SELECT 'Q13', code_module, code_presentation, kind, 'adds up to ' || sum(weight::numeric)::float, count(*)
  FROM (SELECT *, CASE WHEN assessment_type = 'Exam' THEN 'exams' ELSE 'coursework' END AS kind FROM :src.assessments) a
  GROUP BY code_module, code_presentation, kind HAVING sum(weight::numeric) <> 100

  UNION ALL
  SELECT 'Q14', a.code_module, a.code_presentation, 'assessment ' || s.id_assessment || ', student ' || s.id_student,
         'day ' || s.date_submitted || ', course ended day ' || c.module_presentation_length, 1
  FROM :src.student_assessment s JOIN :src.assessments a USING (id_assessment)
  JOIN :src.courses c USING (code_module, code_presentation)
  WHERE s.date_submitted::int > c.module_presentation_length::int

  UNION ALL
  SELECT 'Q15', v.code_module, v.code_presentation, 'student ' || v.id_student,
         'left day ' || r.date_unregistration || ', last active day ' || max(v.date::int), sum(v.n)
  FROM vle_day v JOIN :src.student_registration r USING (code_module, code_presentation, id_student)
  WHERE r.date_unregistration <> '?' AND v.date::int > r.date_unregistration::int
  GROUP BY v.code_module, v.code_presentation, v.id_student, r.date_unregistration

  UNION ALL
  SELECT 'Q16', code_module, code_presentation, 'student ' || id_student, 'no deprivation band', 1
  FROM :src.student_info WHERE imd_band = '?'

  UNION ALL
  SELECT 'Q17', code_module, code_presentation, 'assessment ' || id_assessment, assessment_type, 1
  FROM :src.assessments WHERE date = '?'

  UNION ALL
  -- One line per course run here, because there are hundreds of thousands of rows.
  SELECT 'Q18', code_module, code_presentation, 'all students', 'exact repeats', sum(n - 1)
  FROM vle_day WHERE n > 1 GROUP BY code_module, code_presentation

  UNION ALL
  SELECT 'Q19', a.code_module, a.code_presentation, 'assessment ' || a.id_assessment,
         a.assessment_type || ', due day ' || a.date || ', first submitted day ' || min(s.date_submitted::int), 1
  FROM :src.assessments a JOIN :src.student_assessment s USING (id_assessment)
  WHERE a.date <> '?' AND s.is_banked = '0'
  GROUP BY a.code_module, a.code_presentation, a.id_assessment, a.assessment_type, a.date
  HAVING count(*) >= 20 AND min(s.date_submitted::int) > a.date::int
) x;

INSERT INTO checks.run_results
SELECT :'run', r.check_id, t.n, coalesce(e.failed, 0)
FROM checks.rules r
JOIN (SELECT 'student_info' AS table_name, count(*) AS n FROM :src.student_info
      UNION ALL SELECT 'student_registration', count(*) FROM :src.student_registration
      UNION ALL SELECT 'student_assessment', count(*) FROM :src.student_assessment
      UNION ALL SELECT 'assessments', count(*) FROM :src.assessments
      UNION ALL SELECT 'student_vle', sum(n) FROM vle_day) t USING (table_name)
LEFT JOIN (SELECT check_id, sum(affected_rows) AS failed FROM checks.errors
           WHERE run_name = :'run' GROUP BY check_id) e USING (check_id);

SELECT r.check_id, r.severity, r.check_name, x.rows_tested, x.rows_failed
FROM checks.run_results x JOIN checks.rules r USING (check_id)
WHERE x.run_name = :'run' ORDER BY r.check_id;
