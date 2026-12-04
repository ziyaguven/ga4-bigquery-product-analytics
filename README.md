# GA4 product analytics in BigQuery

Five SQL queries on Google's public GA4 sample export, written the way I'd write them against a real app's GA4 export: wildcard tables filtered by `_TABLE_SUFFIX`, event parameters pulled out with `UNNEST(event_params)`, and user-level logic built on `user_pseudo_id`.

The dataset is a web shop (the Google Merchandise Store), not a mobile app. The questions are the same ones I'd ask about a subscription app, though, so each section below says how the query carries over.

## Data

- Table: `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*`
- Dates: 1 Nov 2020 to 31 Jan 2021
- Google obfuscated parts of this sample, so some values look odd (placeholder strings, a few events that don't line up perfectly). I checked the fields these queries use, but revenue values in particular should be read as illustrative.

## The queries

### 01. Daily active and new users
`01_daily_active_and_new_users.sql`

How many people show up each day, and how many of them are brand new? It also counts engaged users (from the `session_engaged` param) and sessions (`user_pseudo_id` + `ga_session_id`).

In a subscription app this is the baseline view. If new users go up and active users stay flat, the problem is retention, not acquisition.

### 02. Activation funnel
`02_activation_funnel.sql`

first_visit, then view_item, add_to_cart, begin_checkout, purchase. For each step it shows the number of users, the conversion from the step before, and the conversion from the top. A step only counts if it happened after the user's previous step. Users who skipped a step are left out from that point on.

In a subscription app the steps would be something like first_open, onboarding_complete, first core action (first generated image, first chat message), paywall_view, trial_start, subscription_purchase. The query shape doesn't change, only the event names. The step with the biggest drop is the one to work on first.

### 03. Day-1 and Day-7 retention by weekly cohort
`03_retention_by_cohort_week.sql`

Users are grouped by the week of their first visit. For each cohort: what share came back exactly 1 day later, and exactly 7 days later. Cohorts whose day 7 falls after the end of the data are dropped so they don't make the number look worse than it is. The first and last weeks are partial.

For a mobile app, D1 tells you whether onboarding and the first session worked. D7 tells you whether the product has a habit loop. Looking at it by cohort week shows whether a release or a campaign changed things.

### 04. Conversion by device and country
`04_conversion_by_device_and_country.sql`

For the 10 countries with the most users, split by device category: users, engaged sessions, buyers, conversion rate, revenue and revenue per user.

In a subscription app this is where you'd look at paywall conversion by market and platform. It is the starting point for questions like whether to localize pricing for a country or whether iOS and Android need different paywalls. Deciding where to pay for users would also need acquisition cost and LTV.

### 05. Time from first visit to first purchase
`05_time_to_first_purchase.sql`

Two statements. The first puts buyers into time buckets (under 1 hour, 1 to 24 hours, up to 30+ days) with the share and running total for each, plus the average session number at purchase (from `ga_session_number`). The second gives percentiles in hours.

For a subscription app this helps decide when to show paywalls and offers. If most people who convert do it in the first session, the onboarding paywall matters most. If many convert after day 3, a well-timed offer or a reminder notification around then is worth testing. It also tells you how long to wait before judging a new cohort's conversion.

## Results (run in the BigQuery sandbox, Dec 2026)

All five queries were run against the public sample. Numbers below are from that run.

**01. Daily users (92 days, Nov 2020 to Jan 2021).** On average 3,468 active users, 2,798 new users and 3,924 sessions a day. The busiest day was 8 Dec 2020 with 6,689 active users. About 80% of daily users are new, which is normal for a merch store but worth knowing before reading the retention numbers.

**02. Activation funnel (strict, ordered)**

| Step | Users | From previous step | From first visit |
|---|---|---|---|
| first_visit | 257,314 | | 100% |
| view_item | 55,749 | 21.7% | 21.7% |
| add_to_cart | 11,255 | 20.2% | 4.4% |
| begin_checkout | 4,380 | 38.9% | 1.7% |
| purchase | 2,399 | 54.8% | 0.9% |

In absolute numbers the biggest loss is at the top (about 4 in 5 new users never open a product), though view_item to add_to_cart loses a similar share. Once someone starts checkout, more than half finish. The funnel is strict: a user only counts at a step if they reached it after the previous one, so people who skipped steps are not counted. This is a merch store, so it says nothing direct about subscription apps. The habit it shows is the one I'd use there: find where the drop is first, before changing the paywall.

**03. Retention by weekly cohort.** Day-N means a user had any event exactly N calendar days after their first day (event_date). Day-1 retention sits between 2.9% and 6.0%, day-7 between 0.4% and 1.3%. The best cohorts are early to mid November (D1 5.2% to 6.0%). Cohorts from mid December to early January drop to around 3% D1 and 0.4% D7, possibly holiday gift traffic with little reason to return (the data alone can't confirm this).

**04. Conversion by device and country (top 10 countries).** Conversion is close everywhere, mostly 1.3% to 1.9%. The US is the largest market (69.8K desktop and 47.8K mobile users); the mobile vs desktop gap there (1.69% vs 1.62%) is within noise. Smaller segments such as Canada mobile (1.87%) and all tablet rows are too small to read much into.

**05. Time to first purchase.** 3,509 buyers. 49% buy within the first hour and 67% within a day; the median is 1.1 hours. The tail is long: the 90th percentile is about 15 days. One caveat: users who arrived in late January had little time to buy, so the split leans toward short times. A fixed 30-day window per user would be the stricter version. As a hypothesis for an app paywall: the first session matters most, with a second chance for people who return later.

Note: query 05 counts every buyer with a first visit in the window, while the funnel in 02 only counts buyers who went through every step in order, so the buyer totals differ (3,509 vs 2,399).
