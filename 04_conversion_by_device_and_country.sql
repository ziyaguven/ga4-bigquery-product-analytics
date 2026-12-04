-- 04_conversion_by_device_and_country.sql
-- Question: Which device types and countries convert best, and where is revenue coming from?
-- Scope:    The 10 countries with the most users, split by device category.
-- Notes:    A user is counted once per (device, country) pair they were seen in.
--           Conversion = users with at least one purchase / users.
--           engaged_sessions uses the session_engaged event param.

WITH user_level AS (
  SELECT
    device.category AS device_category,
    geo.country AS country,
    user_pseudo_id,
    LOGICAL_OR(event_name = 'purchase') AS purchased,
    SUM(IF(event_name = 'purchase', IFNULL(ecommerce.purchase_revenue_in_usd, 0), 0)) AS revenue_usd,
    COUNT(DISTINCT IF(
      (SELECT value.string_value FROM UNNEST(event_params) WHERE key = 'session_engaged') = '1',
      (SELECT value.int_value FROM UNNEST(event_params) WHERE key = 'ga_session_id'),
      NULL)) AS engaged_sessions
  FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*`
  WHERE _TABLE_SUFFIX BETWEEN '20201101' AND '20210131'
  GROUP BY device_category, country, user_pseudo_id
),

segment AS (
  SELECT
    device_category,
    country,
    COUNT(*) AS users,
    SUM(engaged_sessions) AS engaged_sessions,
    COUNTIF(purchased) AS purchasers,
    ROUND(SUM(revenue_usd), 2) AS revenue_usd
  FROM user_level
  GROUP BY device_category, country
),

top_countries AS (
  SELECT country
  FROM segment
  WHERE country IS NOT NULL AND country NOT IN ('', '(not set)')
  GROUP BY country
  ORDER BY SUM(users) DESC
  LIMIT 10
)

SELECT
  s.country,
  s.device_category,
  s.users,
  s.engaged_sessions,
  s.purchasers,
  ROUND(100 * SAFE_DIVIDE(s.purchasers, s.users), 2) AS conversion_pct,
  s.revenue_usd,
  ROUND(SAFE_DIVIDE(s.revenue_usd, s.users), 2) AS revenue_per_user_usd
FROM segment AS s
JOIN top_countries AS t
  ON t.country = s.country
ORDER BY s.users DESC;
