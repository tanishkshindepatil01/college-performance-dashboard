-- 06_reconcile.sql
-- Proves nothing was lost or changed between the raw files and the star schema.
-- Stops with an error if any total does not match, so bad data is never exported.
\set ON_ERROR_STOP on
SET client_min_messages = warning;
DROP TABLE IF EXISTS checks.reconciliation;
CREATE TABLE checks.reconciliation AS
SELECT row_number() OVER ()::int AS test_no, t.*, CASE WHEN raw_value = model_value THEN 'PASS' ELSE 'FAIL' END AS result
FROM (
  SELECT 'Enrolments' AS test_name, (SELECT count(*) FROM raw.student_info)::numeric AS raw_value, (SELECT count(*) FROM mart.fact_enrolment)::numeric AS model_value
  UNION ALL SELECT 'Different students', (SELECT count(DISTINCT id_student) FROM raw.student_info), (SELECT count(DISTINCT student_id) FROM mart.dim_student)
  UNION ALL SELECT 'Passed (with distinctions)', (SELECT count(*) FROM raw.student_info WHERE final_result IN ('Pass','Distinction')), (SELECT sum(is_passed) FROM mart.fact_enrolment)
  UNION ALL SELECT 'Failed', (SELECT count(*) FROM raw.student_info WHERE final_result = 'Fail'), (SELECT sum(is_failed) FROM mart.fact_enrolment)
  UNION ALL SELECT 'Withdrawn', (SELECT count(*) FROM raw.student_info WHERE final_result = 'Withdrawn'), (SELECT sum(is_withdrawn) FROM mart.fact_enrolment)
  UNION ALL SELECT 'Assessment results', (SELECT count(*) FROM raw.student_assessment), (SELECT count(*) FROM mart.fact_assessment)
  UNION ALL SELECT 'Sum of scores', (SELECT sum(nullif(score,'?')::numeric) FROM raw.student_assessment), (SELECT sum(score) FROM mart.fact_assessment)
  UNION ALL SELECT 'Results with no score', (SELECT count(*) FROM raw.student_assessment WHERE score = '?'), (SELECT count(*) FROM mart.fact_assessment WHERE score IS NULL)
  UNION ALL SELECT 'Total clicks', (SELECT sum(sum_click::bigint) FROM raw.student_vle), (SELECT sum(clicks) FROM mart.fact_weekly_activity)
  UNION ALL SELECT 'Clicks after leaving',
    (SELECT sum(v.sum_click::int) FROM raw.student_vle v JOIN raw.student_registration r USING (code_module, code_presentation, id_student)
      WHERE r.date_unregistration <> '?' AND v.date::int > r.date_unregistration::int),
    (SELECT sum(clicks_after_leaving) FROM mart.fact_weekly_activity)
  UNION ALL SELECT 'Assessments', (SELECT count(*) FROM raw.assessments), (SELECT count(*) FROM mart.dim_assessment)
  UNION ALL SELECT 'National FE rows (regulated status = Total)', (SELECT count(*) FROM raw.fe_headline WHERE regulated_status = 'Total'), (SELECT count(*) FROM mart.fact_national_fe)
  UNION ALL SELECT 'National FE learners, England, all years',
    (SELECT sum(participation::int) FROM raw.fe_headline WHERE geographic_level='National' AND provision_type='Further Education and Skills' AND provider_type='Total' AND regulated_status='Total' AND level='Total'),
    (SELECT sum(participation) FROM mart.fact_national_fe WHERE geographic_level='National' AND provision_type='Further Education and Skills' AND provider_type='Total' AND level='Total')
  UNION ALL SELECT 'Data quality checks reported', (SELECT count(*) FROM checks.rules), (SELECT count(*) FROM mart.dq_summary)
  UNION ALL SELECT 'Data quality failures', (SELECT sum(rows_failed) FROM checks.run_results WHERE run_name='main'), (SELECT sum(affected_rows) FROM mart.dq_errors)
) t;
SELECT * FROM checks.reconciliation ORDER BY test_no;
DO $$ BEGIN
  IF EXISTS (SELECT 1 FROM checks.reconciliation WHERE result IS DISTINCT FROM 'PASS') THEN RAISE EXCEPTION 'Totals do not match the raw data. Export stopped.'; END IF;
END $$;
