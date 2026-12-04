-- 01_daily_active_and_new_users.sql
-- Question: How many people use the product each day, and how many of them are new?
-- Source:   bigquery-public-data.ga4_obfuscated_sample_ecommerce (GA4 export, Nov 2020 - Jan 2021)
-- Notes:    "active_users" here is any user with at least one event that day.
--           GA4's UI counts active users by engagement, so the numbers will not match the UI 1:1.
--           engaged_users uses the session_engaged event param to get closer to the UI definition.

SELECT
  PARSE_DATE('%Y%m%d', event_date) AS day,
  COUNT(DISTINCT user_pseudo_id) AS active_users,
  COUNT(DISTINCT IF(event_name = 'first_visit', user_pseudo_id, NULL)) AS new_users,
  COUNT(DISTINCT IF(
    (SELECT value.string_value FROM UNNEST(event_params) WHERE key = 'session_engaged') = '1',
    user_pseudo_id, NULL)) AS engaged_users,
  COUNT(DISTINCT CONCAT(
    user_pseudo_id, '-',
    CAST((SELECT value.int_value FROM UNNEST(event_params) WHERE key = 'ga_session_id') AS STRING)
  )) AS sessions
FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*`
WHERE _TABLE_SUFFIX BETWEEN '20201101' AND '20210131'
GROUP BY day
ORDER BY day;
