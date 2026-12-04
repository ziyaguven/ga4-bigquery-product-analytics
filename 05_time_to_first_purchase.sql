-- 05_time_to_first_purchase.sql
-- Question: How long after their first visit do buyers make their first purchase?
--           Do most decide in the first session, or after coming back a few times?
-- Notes:    Only users with a first_visit inside the window are included, so the
--           clock starts at a real first visit. Users who never bought are left out.
--           session_number_at_purchase comes from the ga_session_number event param.
--           Two statements: the bucketed distribution, then percentiles.

-- Part A: distribution in time buckets
WITH first_visit AS (
  SELECT user_pseudo_id, MIN(event_timestamp) AS first_visit_ts
  FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*`
  WHERE _TABLE_SUFFIX BETWEEN '20201101' AND '20210131'
    AND event_name = 'first_visit'
  GROUP BY user_pseudo_id
),

purchases AS (
  SELECT
    user_pseudo_id,
    event_timestamp,
    (SELECT value.int_value FROM UNNEST(event_params) WHERE key = 'ga_session_number') AS session_number
  FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*`
  WHERE _TABLE_SUFFIX BETWEEN '20201101' AND '20210131'
    AND event_name = 'purchase'
),

first_purchase AS (
  SELECT
    f.user_pseudo_id,
    -- event_timestamp is in microseconds
    (MIN(p.event_timestamp) - f.first_visit_ts) / 3600000000 AS hours_to_purchase,
    ARRAY_AGG(p.session_number ORDER BY p.event_timestamp LIMIT 1)[OFFSET(0)] AS session_number_at_purchase
  FROM first_visit AS f
  JOIN purchases AS p
    ON p.user_pseudo_id = f.user_pseudo_id
   AND p.event_timestamp >= f.first_visit_ts
  GROUP BY f.user_pseudo_id, f.first_visit_ts
),

bucketed AS (
  SELECT
    CASE
      WHEN hours_to_purchase < 1 THEN 1
      WHEN hours_to_purchase < 24 THEN 2
      WHEN hours_to_purchase < 72 THEN 3
      WHEN hours_to_purchase < 168 THEN 4
      WHEN hours_to_purchase < 336 THEN 5
      WHEN hours_to_purchase < 720 THEN 6
      ELSE 7
    END AS bucket_order,
    session_number_at_purchase
  FROM first_purchase
)

SELECT
  bucket_order,
  CASE bucket_order
    WHEN 1 THEN 'under 1 hour'
    WHEN 2 THEN '1 to 24 hours'
    WHEN 3 THEN '1 to 3 days'
    WHEN 4 THEN '3 to 7 days'
    WHEN 5 THEN '7 to 14 days'
    WHEN 6 THEN '14 to 30 days'
    ELSE '30+ days'
  END AS time_to_first_purchase,
  COUNT(*) AS buyers,
  ROUND(100 * COUNT(*) / SUM(COUNT(*)) OVER (), 1) AS pct_of_buyers,
  ROUND(100 * SUM(COUNT(*)) OVER (ORDER BY bucket_order) / SUM(COUNT(*)) OVER (), 1) AS cumulative_pct,
  ROUND(AVG(session_number_at_purchase), 1) AS avg_session_number_at_purchase
FROM bucketed
GROUP BY bucket_order
ORDER BY bucket_order;


-- Part B: percentiles (hours from first visit to first purchase)
WITH first_visit AS (
  SELECT user_pseudo_id, MIN(event_timestamp) AS first_visit_ts
  FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*`
  WHERE _TABLE_SUFFIX BETWEEN '20201101' AND '20210131'
    AND event_name = 'first_visit'
  GROUP BY user_pseudo_id
),

first_purchase AS (
  SELECT
    f.user_pseudo_id,
    (MIN(e.event_timestamp) - f.first_visit_ts) / 3600000000 AS hours_to_purchase
  FROM first_visit AS f
  JOIN `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*` AS e
    ON e.user_pseudo_id = f.user_pseudo_id
   AND e.event_name = 'purchase'
   AND e.event_timestamp >= f.first_visit_ts
  WHERE e._TABLE_SUFFIX BETWEEN '20201101' AND '20210131'
  GROUP BY f.user_pseudo_id, f.first_visit_ts
)

SELECT
  COUNT(*) AS buyers,
  ROUND(APPROX_QUANTILES(hours_to_purchase, 100)[OFFSET(25)], 2) AS p25_hours,
  ROUND(APPROX_QUANTILES(hours_to_purchase, 100)[OFFSET(50)], 2) AS median_hours,
  ROUND(APPROX_QUANTILES(hours_to_purchase, 100)[OFFSET(75)], 2) AS p75_hours,
  ROUND(APPROX_QUANTILES(hours_to_purchase, 100)[OFFSET(90)], 2) AS p90_hours
FROM first_purchase;
