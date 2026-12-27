-- 05_star_schema.sql
-- Facts and dimensions for Power BI.
\set ON_ERROR_STOP on
SET client_min_messages = warning;
SET work_mem = '512MB';
DROP SCHEMA IF EXISTS mart CASCADE;
CREATE SCHEMA mart;

-- ---------- Dimensions ----------
CREATE TABLE mart.dim_course AS
SELECT row_number() OVER (ORDER BY code_module)::int AS course_key, code_module AS course_code,
       'Course ' || code_module AS course_name
FROM (SELECT DISTINCT code_module FROM clean.course_run) x;
ALTER TABLE mart.dim_course ADD PRIMARY KEY (course_key);

-- B = starts in February, J = starts in October
CREATE TABLE mart.dim_course_start AS
SELECT row_number() OVER (ORDER BY code_presentation)::int AS course_start_key, code_presentation AS start_code,
       left(code_presentation,4)::int AS start_year,
       CASE right(code_presentation,1) WHEN 'B' THEN 'February' WHEN 'J' THEN 'October' END AS start_month,
       CASE right(code_presentation,1) WHEN 'B' THEN 'Feb ' WHEN 'J' THEN 'Oct ' END || left(code_presentation,4) AS start_name
FROM (SELECT DISTINCT code_presentation FROM clean.course_run) x;
ALTER TABLE mart.dim_course_start ADD PRIMARY KEY (course_start_key);

-- 72 students have details that changed between courses, so they have more than one row.
-- To count people, use DISTINCTCOUNT(student_id), not the number of rows.
CREATE TABLE mart.dim_student AS
SELECT row_number() OVER (ORDER BY student_id, region, highest_education, deprivation_band, age_band, disability)::int AS student_key, x.*
FROM (SELECT DISTINCT student_id, gender, age_band, region, highest_education, deprivation_band, disability FROM clean.enrolment) x;
ALTER TABLE mart.dim_student ADD PRIMARY KEY (student_key);

CREATE TABLE mart.dim_assessment AS
SELECT a.assessment_id AS assessment_key, c.course_code, s.start_name, a.assessment_type,
       CASE a.assessment_type WHEN 'TMA' THEN 'Tutor marked' WHEN 'CMA' THEN 'Computer marked' ELSE 'Exam' END AS assessment_type_name,
       a.due_day, floor(a.due_day / 7.0)::int + 1 AS due_week, a.is_due_day_estimated::int AS is_due_day_estimated, a.weight
FROM clean.assessment a
JOIN mart.dim_course c ON c.course_code = a.code_module
JOIN mart.dim_course_start s ON s.start_code = a.code_presentation;
ALTER TABLE mart.dim_assessment ADD PRIMARY KEY (assessment_key);

-- Week 0 is everything before the course started. Week 1 is days 0 to 6.
CREATE TABLE mart.dim_week AS
SELECT w AS week_key, CASE WHEN w = 0 THEN 'Before start' ELSE 'Week ' || w END AS week_name
FROM generate_series(0, (SELECT max(activity_day) / 7 + 1 FROM clean.daily_activity)) w;
ALTER TABLE mart.dim_week ADD PRIMARY KEY (week_key);

-- ---------- Students at risk: what we knew at the end of week 6 (days 0 to 41) ----------
-- Uses only information available by then. The final result is NOT used.
-- Week 6 was chosen because every course that sets early work has had a deadline by then (course GGG sets none).
CREATE TEMP TABLE risk AS
WITH active AS (          -- students still enrolled when the course reached day 42
  SELECT * FROM clean.enrolment
  WHERE (leaving_day IS NULL OR leaving_day >= 42) AND (registration_day IS NULL OR registration_day < 42)
), clicks AS (
  SELECT a.code_module, a.code_presentation, a.student_id, coalesce(sum(d.clicks),0) AS clicks_to_week_6
  FROM active a LEFT JOIN clean.daily_activity d
    ON (d.code_module, d.code_presentation, d.student_id) = (a.code_module, a.code_presentation, a.student_id)
   AND d.activity_day BETWEEN 0 AND 41
  GROUP BY 1,2,3
), low_line AS (          -- the lowest quarter is worked out within each course run
  SELECT code_module, code_presentation, percentile_cont(0.25) WITHIN GROUP (ORDER BY clicks_to_week_6) AS q1
  FROM clicks GROUP BY 1,2
), work AS (
  SELECT a.code_module, a.code_presentation, a.student_id,
         count(s.assessment_id) FILTER (WHERE r.assessment_id IS NULL) AS missed,
         avg(r.score) AS avg_score
  FROM active a
  LEFT JOIN clean.assessment s ON (s.code_module, s.code_presentation) = (a.code_module, a.code_presentation) AND s.due_day <= 41
  LEFT JOIN clean.assessment_result r ON r.assessment_id = s.assessment_id AND r.student_id = a.student_id AND r.submitted_day <= 41
  GROUP BY 1,2,3
)
SELECT c.code_module, c.code_presentation, c.student_id, c.clicks_to_week_6,
       (c.clicks_to_week_6 <= l.q1)         AS has_low_activity,
       (w.missed > 0)                       AS has_missed_work,
       (coalesce(w.avg_score, 100) < 40)    AS has_low_score
FROM clicks c JOIN low_line l USING (code_module, code_presentation)
JOIN work w USING (code_module, code_presentation, student_id);

-- ---------- Facts ----------
CREATE TABLE mart.fact_enrolment AS
SELECT row_number() OVER (ORDER BY e.code_module, e.code_presentation, e.student_id)::int AS enrolment_key,
       st.student_key, c.course_key, s.course_start_key, e.student_id,
       e.previous_attempts, e.studied_credits, cr.course_length_days, e.registration_day, e.leaving_day, e.final_result,
       (e.final_result IN ('Pass','Distinction'))::int AS is_passed,
       (e.final_result = 'Distinction')::int           AS is_distinction,
       (e.final_result = 'Fail')::int                  AS is_failed,
       (e.final_result = 'Withdrawn')::int             AS is_withdrawn,
       (e.final_result = 'Withdrawn' AND coalesce(e.leaving_day,1) <= 0)::int AS is_withdrawn_before_start,
       (r.student_id IS NOT NULL)::int AS is_active_at_week_6,
       r.clicks_to_week_6,
       r.has_low_activity::int AS has_low_activity, r.has_missed_work::int AS has_missed_work, r.has_low_score::int AS has_low_score,
       CASE WHEN r.student_id IS NULL THEN 'Not assessed'
            WHEN r.has_low_activity::int + r.has_missed_work::int + r.has_low_score::int >= 2 THEN 'High'
            WHEN r.has_low_activity OR r.has_missed_work OR r.has_low_score THEN 'Medium'
            ELSE 'Low' END AS risk_level
FROM clean.enrolment e
JOIN clean.course_run cr USING (code_module, code_presentation)
JOIN mart.dim_course c ON c.course_code = e.code_module
JOIN mart.dim_course_start s ON s.start_code = e.code_presentation
JOIN mart.dim_student st USING (student_id, gender, age_band, region, highest_education, deprivation_band, disability)
LEFT JOIN risk r USING (code_module, code_presentation, student_id);
ALTER TABLE mart.fact_enrolment ADD PRIMARY KEY (enrolment_key),
  ADD UNIQUE (course_key, course_start_key, student_id),
  ADD FOREIGN KEY (student_key) REFERENCES mart.dim_student,
  ADD FOREIGN KEY (course_key) REFERENCES mart.dim_course,
  ADD FOREIGN KEY (course_start_key) REFERENCES mart.dim_course_start;

CREATE TABLE mart.fact_assessment AS
SELECT e.enrolment_key, e.student_key, e.course_key, e.course_start_key, r.assessment_id AS assessment_key,
       r.submitted_day, r.score, r.is_carried_over::int AS is_carried_over,
       -- Tutor marked work only: due dates for computer marked tests are not reliable (check Q19).
       CASE WHEN r.is_carried_over OR a.assessment_type <> 'TMA' THEN NULL
            ELSE (r.submitted_day > a.due_day)::int END AS is_late,
       (r.submitted_day > cr.course_length_days)::int AS is_after_course_end
FROM clean.assessment_result r
JOIN clean.assessment a USING (assessment_id)
JOIN clean.course_run cr USING (code_module, code_presentation)
JOIN mart.dim_course c ON c.course_code = a.code_module
JOIN mart.dim_course_start s ON s.start_code = a.code_presentation
JOIN mart.fact_enrolment e ON (e.course_key, e.course_start_key, e.student_id) = (c.course_key, s.course_start_key, r.student_id);
ALTER TABLE mart.fact_assessment ADD PRIMARY KEY (enrolment_key, assessment_key),
  ADD FOREIGN KEY (enrolment_key) REFERENCES mart.fact_enrolment,
  ADD FOREIGN KEY (assessment_key) REFERENCES mart.dim_assessment;

CREATE TABLE mart.fact_weekly_activity AS
SELECT e.enrolment_key, e.student_key, e.course_key, e.course_start_key,
       CASE WHEN d.activity_day < 0 THEN 0 ELSE d.activity_day / 7 + 1 END AS week_key,
       sum(d.clicks)::int AS clicks, count(*)::int AS active_days,
       coalesce(sum(d.clicks) FILTER (WHERE d.activity_day > e.leaving_day), 0)::int AS clicks_after_leaving
FROM clean.daily_activity d
JOIN mart.dim_course c ON c.course_code = d.code_module
JOIN mart.dim_course_start s ON s.start_code = d.code_presentation
JOIN mart.fact_enrolment e ON (e.course_key, e.course_start_key, e.student_id) = (c.course_key, s.course_start_key, d.student_id)
GROUP BY 1,2,3,4,5;
ALTER TABLE mart.fact_weekly_activity ADD PRIMARY KEY (enrolment_key, week_key),
  ADD FOREIGN KEY (enrolment_key) REFERENCES mart.fact_enrolment,
  ADD FOREIGN KEY (week_key) REFERENCES mart.dim_week;

-- Kept separate from the student facts on purpose: different people, different years.
-- The rows overlap (totals sit beside their parts), so always filter to one level and one provider type.
CREATE TABLE mart.fact_national_fe AS
SELECT academic_year, year_start, geographic_level, area, provision_type, provider_type, level,
       (level = 'Total')::int AS is_total_level,
       (level LIKE 'Full level%')::int AS is_part_of_another_level,
       participation, achievements, is_participation_hidden::int AS is_participation_hidden, is_achievements_hidden::int AS is_achievements_hidden
FROM clean.national_fe WHERE regulated_status = 'Total';

-- ---------- Data quality page ----------
CREATE TABLE mart.dq_summary AS
SELECT r.check_id, r.check_name, r.table_name, r.severity,
       CASE r.severity WHEN 'Critical' THEN 1 WHEN 'Warning' THEN 2 ELSE 3 END AS severity_order,
       x.rows_tested, x.rows_failed, round(100.0 * x.rows_failed / x.rows_tested, 3) AS percent_failed, r.action_taken
FROM checks.rules r JOIN checks.run_results x USING (check_id) WHERE x.run_name = 'main';
ALTER TABLE mart.dq_summary ADD PRIMARY KEY (check_id);
CREATE TABLE mart.dq_errors AS
SELECT check_id, code_module AS course_code, code_presentation AS start_code, record_key, found_value, affected_rows
FROM checks.errors WHERE run_name = 'main';
ANALYZE;
