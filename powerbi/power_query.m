// LoadCsv
(fileName as text) as table =>
let
  Site = SharePoint.Contents("https://YOUR-TENANT-my.sharepoint.com/personal/YOUR-ACCOUNT", [ApiVersion = 15]),
  Documents = Site{[Name = "Documents"]}[Content],
  Folder = Documents{[Name = "College_Performance_Dashboard"]}[Content],
  File = Folder{[Name = fileName]}[Content],
  Csv = Csv.Document(File, [Delimiter = ",", Encoding = 65001, QuoteStyle = QuoteStyle.Csv]),
  Headers = Table.PromoteHeaders(Csv, [PromoteAllScalars = true])
in
  Headers

// dim_assessment
let
  Source = LoadCsv("dim_assessment.csv"),
  Blanks = Table.ReplaceValue(Source, "", null, Replacer.ReplaceValue, Table.ColumnNames(Source)),
  Types = Table.TransformColumnTypes(Blanks, {{"assessment_key", Int64.Type}, {"course_code", type text}, {"start_name", type text}, {"assessment_type", type text}, {"assessment_type_name", type text}, {"due_day", Int64.Type}, {"due_week", Int64.Type}, {"is_due_day_estimated", Int64.Type}, {"weight", type number}}, "en-GB")
in
  Types

// dim_course
let
  Source = LoadCsv("dim_course.csv"),
  Blanks = Table.ReplaceValue(Source, "", null, Replacer.ReplaceValue, Table.ColumnNames(Source)),
  Types = Table.TransformColumnTypes(Blanks, {{"course_key", Int64.Type}, {"course_code", type text}, {"course_name", type text}}, "en-GB")
in
  Types

// dim_course_start
let
  Source = LoadCsv("dim_course_start.csv"),
  Blanks = Table.ReplaceValue(Source, "", null, Replacer.ReplaceValue, Table.ColumnNames(Source)),
  Types = Table.TransformColumnTypes(Blanks, {{"course_start_key", Int64.Type}, {"start_code", type text}, {"start_year", Int64.Type}, {"start_month", type text}, {"start_name", type text}}, "en-GB")
in
  Types

// dim_student
let
  Source = LoadCsv("dim_student.csv"),
  Blanks = Table.ReplaceValue(Source, "", null, Replacer.ReplaceValue, Table.ColumnNames(Source)),
  Types = Table.TransformColumnTypes(Blanks, {{"student_key", Int64.Type}, {"student_id", Int64.Type}, {"gender", type text}, {"age_band", type text}, {"region", type text}, {"highest_education", type text}, {"deprivation_band", type text}, {"disability", type text}}, "en-GB")
in
  Types

// dim_week
let
  Source = LoadCsv("dim_week.csv"),
  Blanks = Table.ReplaceValue(Source, "", null, Replacer.ReplaceValue, Table.ColumnNames(Source)),
  Types = Table.TransformColumnTypes(Blanks, {{"week_key", Int64.Type}, {"week_name", type text}}, "en-GB")
in
  Types

// dq_errors
let
  Source = LoadCsv("dq_errors.csv"),
  Blanks = Table.ReplaceValue(Source, "", null, Replacer.ReplaceValue, Table.ColumnNames(Source)),
  Types = Table.TransformColumnTypes(Blanks, {{"check_id", type text}, {"course_code", type text}, {"start_code", type text}, {"record_key", type text}, {"found_value", type text}, {"affected_rows", Int64.Type}}, "en-GB")
in
  Types

// dq_summary
let
  Source = LoadCsv("dq_summary.csv"),
  Blanks = Table.ReplaceValue(Source, "", null, Replacer.ReplaceValue, Table.ColumnNames(Source)),
  Types = Table.TransformColumnTypes(Blanks, {{"check_id", type text}, {"check_name", type text}, {"table_name", type text}, {"severity", type text}, {"severity_order", Int64.Type}, {"rows_tested", Int64.Type}, {"rows_failed", Int64.Type}, {"percent_failed", type number}, {"action_taken", type text}}, "en-GB")
in
  Types

// fact_assessment
let
  Source = LoadCsv("fact_assessment.csv"),
  Blanks = Table.ReplaceValue(Source, "", null, Replacer.ReplaceValue, Table.ColumnNames(Source)),
  Types = Table.TransformColumnTypes(Blanks, {{"enrolment_key", Int64.Type}, {"student_key", Int64.Type}, {"course_key", Int64.Type}, {"course_start_key", Int64.Type}, {"assessment_key", Int64.Type}, {"submitted_day", Int64.Type}, {"score", type number}, {"is_carried_over", Int64.Type}, {"is_late", Int64.Type}, {"is_after_course_end", Int64.Type}}, "en-GB")
in
  Types

// fact_enrolment
let
  Source = LoadCsv("fact_enrolment.csv"),
  Blanks = Table.ReplaceValue(Source, "", null, Replacer.ReplaceValue, Table.ColumnNames(Source)),
  Types = Table.TransformColumnTypes(Blanks, {{"enrolment_key", Int64.Type}, {"student_key", Int64.Type}, {"course_key", Int64.Type}, {"course_start_key", Int64.Type}, {"student_id", Int64.Type}, {"previous_attempts", Int64.Type}, {"studied_credits", Int64.Type}, {"course_length_days", Int64.Type}, {"registration_day", Int64.Type}, {"leaving_day", Int64.Type}, {"final_result", type text}, {"is_passed", Int64.Type}, {"is_distinction", Int64.Type}, {"is_failed", Int64.Type}, {"is_withdrawn", Int64.Type}, {"is_withdrawn_before_start", Int64.Type}, {"is_active_at_week_6", Int64.Type}, {"clicks_to_week_6", Int64.Type}, {"has_low_activity", Int64.Type}, {"has_missed_work", Int64.Type}, {"has_low_score", Int64.Type}, {"risk_level", type text}}, "en-GB")
in
  Types

// fact_national_fe
let
  Source = LoadCsv("fact_national_fe.csv"),
  Blanks = Table.ReplaceValue(Source, "", null, Replacer.ReplaceValue, Table.ColumnNames(Source)),
  Types = Table.TransformColumnTypes(Blanks, {{"academic_year", type text}, {"year_start", Int64.Type}, {"geographic_level", type text}, {"area", type text}, {"provision_type", type text}, {"provider_type", type text}, {"level", type text}, {"is_total_level", Int64.Type}, {"is_part_of_another_level", Int64.Type}, {"participation", Int64.Type}, {"achievements", Int64.Type}, {"is_participation_hidden", Int64.Type}, {"is_achievements_hidden", Int64.Type}}, "en-GB")
in
  Types

// fact_weekly_activity
let
  Source = LoadCsv("fact_weekly_activity.csv"),
  Blanks = Table.ReplaceValue(Source, "", null, Replacer.ReplaceValue, Table.ColumnNames(Source)),
  Types = Table.TransformColumnTypes(Blanks, {{"enrolment_key", Int64.Type}, {"student_key", Int64.Type}, {"course_key", Int64.Type}, {"course_start_key", Int64.Type}, {"week_key", Int64.Type}, {"clicks", Int64.Type}, {"active_days", Int64.Type}, {"clicks_after_leaving", Int64.Type}}, "en-GB")
in
  Types
