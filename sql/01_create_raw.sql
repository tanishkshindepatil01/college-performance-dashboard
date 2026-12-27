-- 01_create_raw.sql
-- Landing tables. Every column is text, so nothing is changed or rejected on load.
-- WARNING: rebuilds the raw schema from scratch.
\set ON_ERROR_STOP on
SET client_min_messages = warning;
DROP SCHEMA IF EXISTS raw CASCADE;
CREATE SCHEMA raw;

CREATE TABLE raw.courses (
  code_module text, code_presentation text, module_presentation_length text);

CREATE TABLE raw.assessments (
  code_module text, code_presentation text, id_assessment text,
  assessment_type text, date text, weight text);

CREATE TABLE raw.vle (
  id_site text, code_module text, code_presentation text,
  activity_type text, week_from text, week_to text);

CREATE TABLE raw.student_info (
  code_module text, code_presentation text, id_student text, gender text,
  region text, highest_education text, imd_band text, age_band text,
  num_of_prev_attempts text, studied_credits text, disability text, final_result text);

CREATE TABLE raw.student_registration (
  code_module text, code_presentation text, id_student text,
  date_registration text, date_unregistration text);

CREATE TABLE raw.student_assessment (
  id_assessment text, id_student text, date_submitted text, is_banked text, score text);

CREATE TABLE raw.student_vle (
  code_module text, code_presentation text, id_student text,
  id_site text, date text, sum_click text);

CREATE TABLE raw.fe_headline (
  time_period text, time_identifier text, geographic_level text,
  country_code text, country_name text, region_code text, region_name text,
  provision_type text, provider_type text, regulated_status text, level text,
  participation text, learner_achievements text);
