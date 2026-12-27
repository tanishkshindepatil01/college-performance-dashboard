-- 04_clean.sql
-- Correct data types, real blanks (NULL) instead of '?', and consistent labels.
-- No rows are deleted. If a type or key is wrong, the script stops.
\set ON_ERROR_STOP on
SET client_min_messages = warning;
SET work_mem = '512MB';
DROP SCHEMA IF EXISTS clean CASCADE;
CREATE SCHEMA clean;

CREATE TABLE clean.course_run AS
SELECT code_module, code_presentation, module_presentation_length::int AS course_length_days
FROM raw.courses;
ALTER TABLE clean.course_run ADD PRIMARY KEY (code_module, code_presentation);

CREATE TABLE clean.assessment AS
SELECT a.id_assessment::int AS assessment_id, a.code_module, a.code_presentation, a.assessment_type,
       coalesce(nullif(a.date,'?')::int, c.course_length_days) AS due_day,   -- blank exam date = end of course
       (a.date = '?') AS is_due_day_estimated,
       a.weight::numeric(5,2) AS weight
FROM raw.assessments a JOIN clean.course_run c USING (code_module, code_presentation);
ALTER TABLE clean.assessment ADD PRIMARY KEY (assessment_id);

CREATE TABLE clean.enrolment AS
SELECT i.code_module, i.code_presentation, i.id_student::int AS student_id,
       CASE i.gender WHEN 'M' THEN 'Male' WHEN 'F' THEN 'Female' END AS gender,
       i.region, i.highest_education,
       CASE WHEN i.imd_band = '?' THEN 'Unknown'
            WHEN i.imd_band NOT LIKE '%\%' THEN i.imd_band || '%'
            ELSE i.imd_band END AS deprivation_band,
       CASE i.age_band WHEN '0-35' THEN 'Up to 35' WHEN '55<=' THEN '55 and over' ELSE i.age_band END AS age_band,
       CASE i.disability WHEN 'Y' THEN 'Yes' WHEN 'N' THEN 'No' END AS disability,
       i.num_of_prev_attempts::int AS previous_attempts,
       i.studied_credits::int AS studied_credits,
       nullif(r.date_registration,'?')::int   AS registration_day,
       nullif(r.date_unregistration,'?')::int AS leaving_day,
       i.final_result
FROM raw.student_info i JOIN raw.student_registration r USING (code_module, code_presentation, id_student);
ALTER TABLE clean.enrolment ADD PRIMARY KEY (code_module, code_presentation, student_id);
ALTER TABLE clean.enrolment
  ALTER gender SET NOT NULL, ALTER disability SET NOT NULL, ALTER final_result SET NOT NULL,
  ADD CHECK (final_result IN ('Pass','Distinction','Fail','Withdrawn'));

CREATE TABLE clean.assessment_result AS
SELECT s.id_assessment::int AS assessment_id, s.id_student::int AS student_id,
       s.date_submitted::int AS submitted_day,
       (s.is_banked = '1') AS is_carried_over,        -- result carried over from an earlier attempt
       nullif(s.score,'?')::numeric(5,2) AS score
FROM raw.student_assessment s;
ALTER TABLE clean.assessment_result ADD PRIMARY KEY (assessment_id, student_id),
  ADD CHECK (score BETWEEN 0 AND 100);

-- One row per student, course run and day. Day 0 is the first day of the course.
CREATE TABLE clean.daily_activity AS
SELECT code_module, code_presentation, id_student::int AS student_id, date::int AS activity_day,
       sum(sum_click::int) AS clicks
FROM raw.student_vle GROUP BY 1,2,3,4;
ALTER TABLE clean.daily_activity ADD PRIMARY KEY (code_module, code_presentation, student_id, activity_day);

-- National figures. "low" means the number was too small to publish, so it becomes blank, not 0.
CREATE TABLE clean.national_fe AS
SELECT left(time_period,4) || '/' || right(time_period,2) AS academic_year,
       left(time_period,4)::int AS year_start,
       geographic_level,
       CASE WHEN geographic_level = 'National' THEN 'England' ELSE region_name END AS area,
       provision_type, provider_type, regulated_status,
       CASE WHEN level = 'Level 4p' THEN 'Level 4+' ELSE level END AS level,
       CASE WHEN participation        <> 'low' THEN participation::int END        AS participation,
       CASE WHEN learner_achievements <> 'low' THEN learner_achievements::int END AS achievements,
       (participation = 'low')        AS is_participation_hidden,
       (learner_achievements = 'low') AS is_achievements_hidden
FROM raw.fe_headline;
ALTER TABLE clean.national_fe ADD PRIMARY KEY
  (year_start, area, provision_type, provider_type, regulated_status, level);
ANALYZE;
