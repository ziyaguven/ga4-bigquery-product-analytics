-- 03_retention_by_cohort_week.sql
-- Question: Do new users come back the next day and a week later?
--           Is that getting better or worse from one weekly cohort to the next?
-- Cohort:   week (starting Monday) of the user's first_visit event.
-- Notes:    Day-N retention = user had any event exactly N days after their first day.
--           Users who first visited after 2021-01-24 are excluded, because their
--           day 7 falls outside the data and would drag the number down.
--           The first and last cohort weeks are partial weeks.

WITH first_seen AS (
  SELECT
    user_pseudo_id,
    MIN(PARSE_DATE('%Y%m%d', event_date)) AS first_day
  FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*`
  WHERE _TABLE_SUFFIX BETWEEN '20201101' AND '20210131'
    AND event_name = 'first_visit'
  GROUP BY user_pseudo_id
),

activity AS (
  SELECT DISTINCT
    user_pseudo_id,
    PARSE_DATE('%Y%m%d', event_date) AS active_day
  FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*`
  WHERE _TABLE_SUFFIX BETWEEN '20201101' AND '20210131'
),

user_retention AS (
  SELECT
    f.user_pseudo_id,
    f.first_day,
    LOGICAL_OR(DATE_DIFF(a.active_day, f.first_day, DAY) = 1) AS returned_d1,
    LOGICAL_OR(DATE_DIFF(a.active_day, f.first_day, DAY) = 7) AS returned_d7
  FROM first_seen AS f
  JOIN activity AS a
    ON a.user_pseudo_id = f.user_pseudo_id
  WHERE f.first_day <= DATE '2021-01-24'
  GROUP BY f.user_pseudo_id, f.first_day
)

SELECT
  DATE_TRUNC(first_day, WEEK(MONDAY)) AS cohort_week,
  COUNT(*) AS cohort_users,
  COUNTIF(returned_d1) AS d1_users,
  ROUND(100 * SAFE_DIVIDE(COUNTIF(returned_d1), COUNT(*)), 1) AS d1_retention_pct,
  COUNTIF(returned_d7) AS d7_users,
  ROUND(100 * SAFE_DIVIDE(COUNTIF(returned_d7), COUNT(*)), 1) AS d7_retention_pct
FROM user_retention
GROUP BY cohort_week
ORDER BY cohort_week;
