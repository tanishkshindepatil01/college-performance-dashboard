-- 03b_test_the_checks.sql
-- Proves the checks work: copy part of the data, plant known mistakes, and see if each one is caught.
-- Uses its own schema (raw_test). The real raw data is never changed.
\set ON_ERROR_STOP on
SET client_min_messages = warning;
DROP SCHEMA IF EXISTS raw_test CASCADE;
CREATE SCHEMA raw_test;
CREATE TABLE raw_test.courses              AS SELECT * FROM raw.courses              WHERE code_module = 'AAA';
CREATE TABLE raw_test.assessments          AS SELECT * FROM raw.assessments          WHERE code_module = 'AAA';
CREATE TABLE raw_test.vle                  AS SELECT * FROM raw.vle                  WHERE code_module = 'AAA';
CREATE TABLE raw_test.student_info         AS SELECT * FROM raw.student_info         WHERE code_module = 'AAA';
CREATE TABLE raw_test.student_registration AS SELECT * FROM raw.student_registration WHERE code_module = 'AAA';
CREATE TABLE raw_test.student_vle          AS SELECT * FROM raw.student_vle          WHERE code_module = 'AAA';
CREATE TABLE raw_test.student_assessment   AS
SELECT s.* FROM raw.student_assessment s JOIN raw.assessments a USING (id_assessment) WHERE a.code_module = 'AAA';

-- Pick the students who will carry the mistakes. Two need no activity, so clear it before the first count.
CREATE TEMP TABLE pick AS
SELECT id_student, row_number() OVER (ORDER BY id_student::int) AS n
FROM raw_test.student_info i JOIN raw_test.student_registration r USING (code_module, code_presentation, id_student)
WHERE code_presentation = '2013J' AND final_result = 'Pass' AND imd_band LIKE '%\%' AND date_registration <> '?'
  AND id_student IN (SELECT id_student FROM raw_test.student_assessment WHERE id_assessment = '1752' AND score <> '?');

DELETE FROM raw_test.student_vle WHERE code_presentation='2013J' AND id_student IN (SELECT id_student FROM pick WHERE n IN (11,12));

-- 1. Before: run the checks on the untouched copy
\set src raw_test
\set run test_before
\o /dev/null
\ir 03_quality_checks.sql
\o

-- 2. Plant mistakes. Each group uses different students, so one mistake does not hide another.
CREATE TEMP TABLE expected (check_id text, planted int);
INSERT INTO expected VALUES
('Q01',2),('Q02',1),('Q03',2),('Q04',3),('Q05',2),('Q06',2),('Q07',1),('Q08',2),('Q09',1),
('Q10',2),('Q11',3),('Q12',2),('Q13',1),('Q14',1),('Q15',1),('Q16',3),('Q17',1),('Q18',4),('Q19',1);

INSERT INTO raw_test.student_info SELECT i.* FROM raw_test.student_info i JOIN pick USING (id_student) WHERE code_presentation='2013J' AND n IN (1,2);            -- Q01
INSERT INTO raw_test.student_info VALUES ('AAA','2013J','99999901','M','Wales','HE Qualification','0-10%','0-35','0','60','N','Pass');                           -- Q02
INSERT INTO raw_test.student_assessment VALUES ('1752','99999902','10','0','50'), ('999999','11391','10','0','50');                                               -- Q03
UPDATE raw_test.student_assessment SET score = '150' WHERE id_assessment='1752' AND id_student = (SELECT id_student FROM pick WHERE n=3);                         -- Q04
UPDATE raw_test.student_assessment SET score = '-5'  WHERE id_assessment='1752' AND id_student = (SELECT id_student FROM pick WHERE n=4);                         -- Q04
UPDATE raw_test.student_assessment SET score = 'abc' WHERE id_assessment='1752' AND id_student = (SELECT id_student FROM pick WHERE n=5);                         -- Q04
INSERT INTO raw_test.student_vle SELECT 'AAA','2013J','99999903', min(id_site), '5','1' FROM raw_test.vle WHERE code_presentation='2013J';                        -- Q05
INSERT INTO raw_test.student_vle SELECT 'AAA','2013J', id_student, '99999999','5','1' FROM pick WHERE n=6;                                                        -- Q05
UPDATE raw_test.student_info SET final_result='Passed' WHERE code_presentation='2013J' AND id_student = (SELECT id_student FROM pick WHERE n=7);                  -- Q06
UPDATE raw_test.student_info SET gender='X'            WHERE code_presentation='2013J' AND id_student = (SELECT id_student FROM pick WHERE n=8);                  -- Q06
UPDATE raw_test.student_info SET final_result='Withdrawn' WHERE code_presentation='2013J' AND id_student IN (SELECT id_student FROM pick WHERE n IN (9,10,11));   -- Q08 (9, 10)
UPDATE raw_test.student_registration SET date_registration='-10', date_unregistration='-20'
  WHERE code_presentation='2013J' AND id_student = (SELECT id_student FROM pick WHERE n=11);                                                                     -- Q07
UPDATE raw_test.student_registration SET date_unregistration='100' WHERE code_presentation='2013J' AND id_student = (SELECT id_student FROM pick WHERE n=12);     -- Q09
INSERT INTO raw_test.student_vle SELECT 'AAA','2013J', id_student, (SELECT min(id_site) FROM raw_test.vle WHERE code_presentation='2013J'),'150','3'
  FROM pick WHERE n=12;                                                                                                                                           -- Q15
UPDATE raw_test.student_registration SET date_registration='?' WHERE code_presentation='2013J' AND id_student IN (SELECT id_student FROM pick WHERE n IN (13,14)); -- Q10
UPDATE raw_test.student_assessment SET score='?' WHERE id_assessment='1752' AND id_student IN (SELECT id_student FROM pick WHERE n IN (15,16,17));                 -- Q11
UPDATE raw_test.student_info SET imd_band='30-40' WHERE code_presentation='2013J' AND id_student IN (SELECT id_student FROM pick WHERE n IN (18,19));              -- Q12
UPDATE raw_test.student_info SET imd_band='?'     WHERE code_presentation='2013J' AND id_student IN (SELECT id_student FROM pick WHERE n IN (20,21,22));           -- Q16
UPDATE raw_test.student_assessment SET date_submitted='900' WHERE id_assessment='1752' AND id_student = (SELECT id_student FROM pick WHERE n=23);                 -- Q14
INSERT INTO raw_test.assessments VALUES ('AAA','2014J','999998','Exam','?','50');                                                                                -- Q13 and Q17
INSERT INTO raw_test.student_vle SELECT v.* FROM (SELECT * FROM raw_test.student_vle WHERE code_presentation='2014J' AND date='5' LIMIT 1) v, generate_series(1,4); -- Q18
UPDATE raw_test.assessments SET date='-50' WHERE id_assessment='1753';                                                                                              -- Q19

-- 3. After: run the checks again
\set run test_after
\o /dev/null
\ir 03_quality_checks.sql
\o

-- 4. Compare. Q13 counts course runs, because one bad weight affects the whole group.
CREATE TEMP TABLE test_result AS
WITH c AS (
  SELECT run_name, check_id, CASE WHEN check_id = 'Q13' THEN count(*) ELSE sum(affected_rows) END AS n
  FROM checks.errors WHERE run_name IN ('test_before','test_after') GROUP BY 1,2)
SELECT e.check_id, coalesce(b.n,0) AS before, coalesce(a.n,0) AS after, e.planted,
       CASE WHEN coalesce(a.n,0) - coalesce(b.n,0) = e.planted THEN 'PASS' ELSE 'FAIL' END AS result
FROM expected e
LEFT JOIN c b ON b.check_id = e.check_id AND b.run_name = 'test_before'
LEFT JOIN c a ON a.check_id = e.check_id AND a.run_name = 'test_after';
SELECT * FROM test_result ORDER BY check_id;
DO $$ BEGIN
  IF EXISTS (SELECT 1 FROM test_result WHERE result = 'FAIL') THEN RAISE EXCEPTION 'At least one check missed a planted mistake'; END IF;
END $$;
