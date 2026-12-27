-- 00_run_all.sql : runs the whole pipeline in order. Run psql from the project folder.
\set ON_ERROR_STOP on
\ir 01_create_raw.sql
\ir 02_load_raw.sql
\ir 03_quality_checks.sql
\ir 04_clean.sql
\ir 05_star_schema.sql
\ir 06_reconcile.sql
\ir 07_export.sql
