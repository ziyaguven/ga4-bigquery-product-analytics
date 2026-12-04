-- 02_activation_funnel.sql
-- Question: Of the users who arrive, how many reach each step toward a purchase,
--           and where is the biggest drop?
-- Steps:    first_visit -> view_item -> add_to_cart -> begin_checkout -> purchase
-- Notes:    The funnel is strict and ordered: a step only counts if it happened
--           at or after the user's previous step. Users are counted once per step.

WITH ev AS (
  SELECT user_pseudo_id, event_name, event_timestamp
  FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*`
  WHERE _TABLE_SUFFIX BETWEEN '20201101' AND '20210131'
    AND event_name IN ('first_visit', 'view_item', 'add_to_cart', 'begin_checkout', 'purchase')
),

s1 AS (
  SELECT user_pseudo_id, MIN(event_timestamp) AS t
  FROM ev
  WHERE event_name = 'first_visit'
  GROUP BY user_pseudo_id
),
s2 AS (
  SELECT s1.user_pseudo_id, MIN(ev.event_timestamp) AS t
  FROM s1
  JOIN ev
    ON ev.user_pseudo_id = s1.user_pseudo_id
   AND ev.event_name = 'view_item'
   AND ev.event_timestamp >= s1.t
  GROUP BY s1.user_pseudo_id
),
s3 AS (
  SELECT s2.user_pseudo_id, MIN(ev.event_timestamp) AS t
  FROM s2
  JOIN ev
    ON ev.user_pseudo_id = s2.user_pseudo_id
   AND ev.event_name = 'add_to_cart'
   AND ev.event_timestamp >= s2.t
  GROUP BY s2.user_pseudo_id
),
s4 AS (
  SELECT s3.user_pseudo_id, MIN(ev.event_timestamp) AS t
  FROM s3
  JOIN ev
    ON ev.user_pseudo_id = s3.user_pseudo_id
   AND ev.event_name = 'begin_checkout'
   AND ev.event_timestamp >= s3.t
  GROUP BY s3.user_pseudo_id
),
s5 AS (
  SELECT s4.user_pseudo_id, MIN(ev.event_timestamp) AS t
  FROM s4
  JOIN ev
    ON ev.user_pseudo_id = s4.user_pseudo_id
   AND ev.event_name = 'purchase'
   AND ev.event_timestamp >= s4.t
  GROUP BY s4.user_pseudo_id
),

steps AS (
  SELECT 1 AS step_order, 'first_visit' AS step, COUNT(*) AS users FROM s1
  UNION ALL SELECT 2, 'view_item', COUNT(*) FROM s2
  UNION ALL SELECT 3, 'add_to_cart', COUNT(*) FROM s3
  UNION ALL SELECT 4, 'begin_checkout', COUNT(*) FROM s4
  UNION ALL SELECT 5, 'purchase', COUNT(*) FROM s5
)

SELECT
  step_order,
  step,
  users,
  ROUND(100 * SAFE_DIVIDE(users, LAG(users) OVER (ORDER BY step_order)), 1) AS step_conversion_pct,
  ROUND(100 * SAFE_DIVIDE(users, FIRST_VALUE(users) OVER (ORDER BY step_order)), 1) AS overall_conversion_pct
FROM steps
ORDER BY step_order;
