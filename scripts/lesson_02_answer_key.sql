/*****************************************************************************
 *  LESSON 2 — COMPLETE ANSWER KEY
 *  ================================
 *  Tasty Bytes Snowflake Training: Warehouses, Queries, AI Functions,
 *  and Advanced SQL
 *
 *  Prerequisites:
 *    - Access to TB_101 database (RAW_POS, RAW_CUSTOMER, RAW_SUPPORT schemas)
 *    - Access to SNOWFLAKE_SAMPLE_DATA.TPCH_SF1
 *    - Access to SNOWFLAKE.ACCOUNT_USAGE views
 *    - Warehouse: SNOWFLAKE_LEARNING_WH
 *
 *  Conventions:
 *    - Fully qualified table names everywhere
 *    - CTEs preferred over nested subqueries
 *    - snake_case for all aliases
 *    - Inline comments explaining the WHY, not just the WHAT
 *****************************************************************************/

-- Set the warehouse for all exercises
USE WAREHOUSE SNOWFLAKE_LEARNING_WH;

-- ============================================================================
-- MODULE 1: WAREHOUSES
-- ============================================================================

-- ============================================================================
-- Exercise 1.1 [Beginner]
-- SHOW WAREHOUSES and identify the smallest/largest, their auto-suspend settings
-- ============================================================================

/*
   WHY: SHOW WAREHOUSES returns metadata about every warehouse visible to your
   role. We use it as a quick health-check: are auto-suspend timers set
   appropriately? Are there idle XL warehouses burning credits?
   
   The output includes: name, state, type, size, min/max_cluster_count,
   auto_suspend (seconds), auto_resume, and more.
   
   Expected output: One row per warehouse you can see. Look at the SIZE and
   AUTO_SUSPEND columns to answer the questions.
*/

-- Step 1: Display all warehouses
SHOW WAREHOUSES;

-- Step 2: Query the SHOW output to find smallest and largest with their
-- auto-suspend settings. RESULT_SCAN lets us query the output of SHOW.
-- WHY RESULT_SCAN: Snowflake's SHOW commands return results that can be
-- queried like a table using TABLE(RESULT_SCAN(LAST_QUERY_ID())).
SELECT
    "name"           AS warehouse_name,
    "size"           AS warehouse_size,
    "state"          AS current_state,
    "auto_suspend"   AS auto_suspend_seconds,
    "auto_resume"    AS auto_resume_enabled
FROM TABLE(RESULT_SCAN(LAST_QUERY_ID()))
ORDER BY
    -- Sort by size ordinal so smallest appears first, largest last.
    -- WHY CASE: Snowflake SIZE is a string; we need explicit ordering.
    CASE "size"
        WHEN 'X-Small'  THEN 1
        WHEN 'Small'    THEN 2
        WHEN 'Medium'   THEN 3
        WHEN 'Large'    THEN 4
        WHEN 'X-Large'  THEN 5
        WHEN '2X-Large' THEN 6
        WHEN '3X-Large' THEN 7
        WHEN '4X-Large' THEN 8
        WHEN '5X-Large' THEN 9
        WHEN '6X-Large' THEN 10
        ELSE 99
    END;

/*
   EXPECTED OUTPUT: All warehouses visible to your role, sorted smallest → largest.
   Look for:
     - Smallest: likely X-Small (1 credit/hour)
     - Largest: whatever the biggest warehouse in your account is
     - auto_suspend: 60–600 seconds is typical; 0 means never suspends (costly!)
     - auto_resume: should be TRUE for on-demand workloads
*/


-- ============================================================================
-- Exercise 1.2 [Beginner]
-- Total credits by warehouse for last 30 days from ACCOUNT_USAGE
-- ============================================================================

/*
   WHY ACCOUNT_USAGE: The SNOWFLAKE.ACCOUNT_USAGE schema contains historical
   usage data with up to 365 days of retention. WAREHOUSE_METERING_HISTORY
   tracks credit consumption per warehouse per hour.
   
   WHY 30 DAYS: A rolling window gives a balanced view — long enough to spot
   trends, short enough to be actionable.
   
   Expected output: One row per warehouse that consumed credits in the window.
   ~5-50 rows depending on the account. Columns: warehouse_name, total_credits.
*/

SELECT
    warehouse_name,
    ROUND(SUM(credits_used), 2)                AS total_credits_used,
    ROUND(SUM(credits_used_compute), 2)        AS compute_credits,
    ROUND(SUM(credits_used_cloud_services), 2) AS cloud_services_credits
FROM SNOWFLAKE.ACCOUNT_USAGE.WAREHOUSE_METERING_HISTORY
WHERE
    -- WHY DATE filter: Partition pruning on START_TIME dramatically reduces
    -- scan cost on this large view.
    start_time >= DATEADD('day', -30, CURRENT_TIMESTAMP())
GROUP BY warehouse_name
ORDER BY total_credits_used DESC;


-- ============================================================================
-- Exercise 1.3 [Intermediate]
-- Top 5 most expensive warehouses by credits in the last 7 days, with avg daily cost
-- ============================================================================

/*
   WHY CTE: We first aggregate to daily granularity (one row per warehouse per day),
   then summarize. This is cleaner than a nested subquery and lets us compute
   both total and average cleanly in the outer query.
   
   WHY 7 DAYS: Short window surfaces recent cost spikes — useful for triaging
   runaway queries or misconfigured warehouses.
   
   Expected output: Exactly 5 rows (top spenders). Columns: warehouse_name,
   total_credits_7d, avg_daily_credits, days_active.
*/

WITH daily_credits AS (
    -- Aggregate to one row per warehouse per calendar day.
    -- WHY DATE_TRUNC: Collapses hourly records to daily, making averages
    -- more intuitive ("credits per day" vs "credits per hour").
    SELECT
        warehouse_name,
        DATE_TRUNC('day', start_time) AS usage_date,
        SUM(credits_used)             AS daily_credits
    FROM SNOWFLAKE.ACCOUNT_USAGE.WAREHOUSE_METERING_HISTORY
    WHERE start_time >= DATEADD('day', -7, CURRENT_TIMESTAMP())
    GROUP BY warehouse_name, DATE_TRUNC('day', start_time)
)
SELECT
    warehouse_name,
    ROUND(SUM(daily_credits), 2)  AS total_credits_7d,
    ROUND(AVG(daily_credits), 2)  AS avg_daily_credits,
    COUNT(DISTINCT usage_date)    AS days_active
FROM daily_credits
GROUP BY warehouse_name
ORDER BY total_credits_7d DESC
LIMIT 5;


-- ============================================================================
-- MODULE 2: QUERIES
-- ============================================================================

-- ============================================================================
-- Exercise 2.1 [Beginner]
-- Query ORDER_HEADER with date filter and specific columns, LIMIT 100
-- ============================================================================

/*
   WHY explicit columns: SELECT * is an anti-pattern — it reads every column
   from columnar storage even if you only need a few. Listing columns reduces
   I/O and makes the query self-documenting.
   
   WHY date filter: ORDER_HEADER has ~248M rows. Filtering on ORDER_TS (the
   clustering key / natural sort column) enables partition pruning, scanning
   only a tiny fraction of micro-partitions.
   
   Expected output: 100 rows with 6 columns. Runs in <1 second due to pruning.
*/

SELECT
    order_id,
    truck_id,
    customer_id,
    order_ts,
    order_amount,
    order_total
FROM TB_101.RAW_POS.ORDER_HEADER
WHERE
    -- WHY single-day filter: Demonstrates partition pruning; Snowflake will
    -- scan only the micro-partitions containing 2022-01-15 data.
    order_ts >= '2022-01-15'
    AND order_ts < '2022-01-16'
ORDER BY order_ts
LIMIT 100;


-- ============================================================================
-- Exercise 2.2 [Beginner]
-- Use EXPLAIN on a GROUP BY query on ORDER_HEADER
-- ============================================================================

/*
   WHY EXPLAIN: Shows the query execution plan WITHOUT running the query.
   Useful for understanding how Snowflake will process the query — number of
   partitions scanned, join strategies, aggregation methods — before spending
   compute credits.
   
   Expected output: The execution plan as a JSON structure showing operators
   like TableScan, Aggregate, Sort. Look for "partitionsAssigned" vs
   "partitionsTotal" to see pruning effectiveness.
*/

EXPLAIN
SELECT
    DATE_TRUNC('month', order_ts) AS order_month,
    COUNT(*)                      AS order_count,
    ROUND(SUM(order_total), 2)    AS total_revenue,
    ROUND(AVG(order_total), 2)    AS avg_order_value
FROM TB_101.RAW_POS.ORDER_HEADER
WHERE
    order_ts >= '2022-01-01'
    AND order_ts < '2023-01-01'
GROUP BY DATE_TRUNC('month', order_ts)
ORDER BY order_month;

/*
   WHAT TO LOOK FOR IN THE PLAN:
   - TableScan on ORDER_HEADER: check partitionsAssigned vs partitionsTotal
     (should be a small fraction since we filter to 1 year out of many)
   - Aggregate operator: Snowflake uses hash aggregation for GROUP BY
   - Sort operator: for the ORDER BY
   - No joins needed — single-table aggregation
*/


-- ============================================================================
-- Exercise 2.3 [Intermediate]
-- Query QUERY_HISTORY for your last 20 queries
-- ============================================================================

/*
   WHY QUERY_HISTORY: This ACCOUNT_USAGE view records every query executed in
   the account. It's the primary tool for understanding query performance,
   finding slow queries, and auditing who ran what.
   
   WHY these columns: execution_time tells you wall-clock duration,
   bytes_scanned shows I/O, and partitions_scanned/partitions_total reveals
   pruning efficiency (the single most impactful performance indicator).
   
   Expected output: 20 rows — your most recent queries. Columns include
   query_id, query_text (truncated), execution_time_ms, bytes_scanned,
   partitions_scanned, partitions_total, and scan_efficiency_pct.
*/

SELECT
    query_id,
    LEFT(query_text, 80)                          AS query_text_preview,
    warehouse_name,
    execution_status,
    total_elapsed_time                             AS elapsed_time_ms,
    bytes_scanned,
    -- WHY ROUND: Raw bytes are hard to read; convert to MB for readability.
    ROUND(bytes_scanned / 1e6, 2)                  AS mb_scanned,
    partitions_scanned,
    partitions_total,
    -- WHY efficiency calc: This ratio is the key metric for pruning.
    -- Lower is better — it means Snowflake skipped more irrelevant partitions.
    CASE
        WHEN partitions_total > 0
        THEN ROUND(partitions_scanned / partitions_total * 100, 2)
        ELSE NULL
    END                                            AS scan_efficiency_pct
FROM SNOWFLAKE.ACCOUNT_USAGE.QUERY_HISTORY
WHERE
    -- WHY USER filter: Focus on your own queries only.
    user_name = CURRENT_USER()
    AND start_time >= DATEADD('day', -1, CURRENT_TIMESTAMP())
ORDER BY start_time DESC
LIMIT 20;


-- ============================================================================
-- Exercise 2.4 [Intermediate]
-- Compare scan efficiency: one day vs one year
-- ============================================================================

/*
   WHY this comparison: Demonstrates the power of partition pruning. When you
   filter on the clustering column (ORDER_TS), a narrow date range scans far
   fewer partitions than a wide range — even though both queries use the same
   table.
   
   HOW TO USE: Run each query, then immediately check the query profile in
   Snowsight or query QUERY_HISTORY to see partitions_scanned vs partitions_total.
   
   Expected output: Two COUNT results + corresponding profile metrics.
   The 1-day query should scan ~0.01% of partitions; the 1-year query ~10-15%.
*/

-- Query A: Narrow filter — one day
-- Expected: Very low partition scan ratio
SELECT
    COUNT(*) AS order_count_one_day
FROM TB_101.RAW_POS.ORDER_HEADER
WHERE
    order_ts >= '2022-06-15'
    AND order_ts < '2022-06-16';

-- Query B: Wide filter — one full year
-- Expected: Higher partition scan ratio (but still pruned vs full table scan)
SELECT
    COUNT(*) AS order_count_one_year
FROM TB_101.RAW_POS.ORDER_HEADER
WHERE
    order_ts >= '2022-01-01'
    AND order_ts < '2023-01-01';

-- Now compare their scan profiles from QUERY_HISTORY.
-- WHY LAST 5 minutes: Ensures we capture the two queries we just ran.
-- WHY filtering on query_text: Pinpoints our specific queries by content.
SELECT
    query_id,
    LEFT(query_text, 60)                           AS query_preview,
    total_elapsed_time                              AS elapsed_ms,
    partitions_scanned,
    partitions_total,
    ROUND(partitions_scanned / partitions_total * 100, 2) AS pct_scanned,
    ROUND(bytes_scanned / 1e6, 2)                  AS mb_scanned
FROM SNOWFLAKE.ACCOUNT_USAGE.QUERY_HISTORY
WHERE
    user_name = CURRENT_USER()
    AND query_text ILIKE '%order_count_one_%'
    AND start_time >= DATEADD('minute', -5, CURRENT_TIMESTAMP())
ORDER BY start_time DESC
LIMIT 2;

/*
   EXPECTED COMPARISON:
   ┌─────────────────────┬──────────────┬──────────────┬─────────────┐
   │ Query               │ Partitions   │ Partitions   │ % Scanned   │
   │                     │ Scanned      │ Total        │             │
   ├─────────────────────┼──────────────┼──────────────┼─────────────┤
   │ One Day (Jun 15)    │ ~50-100      │ ~15,000+     │ <1%         │
   │ One Year (2022)     │ ~2,000-3,000 │ ~15,000+     │ ~15-20%     │
   └─────────────────────┴──────────────┴──────────────┴─────────────┘
   
   KEY TAKEAWAY: Narrow date filters + natural clustering on timestamp columns
   = dramatic reduction in I/O. This is why time-series queries are so fast
   in Snowflake without explicit clustering keys.
*/


-- ============================================================================
-- MODULE 3: AI FUNCTIONS
-- ============================================================================

-- ============================================================================
-- Exercise 3.1 [Beginner]
-- SENTIMENT on 50 English truck reviews
-- ============================================================================

/*
   WHY SNOWFLAKE.CORTEX.SENTIMENT: A built-in AI function that returns a
   sentiment score from -1 (very negative) to +1 (very positive). No model
   deployment needed — it runs serverless.
   
   WHY LIMIT 50: AI functions consume Cortex credits per row. For exploration,
   limit the rows to control cost.
   
   WHY English filter: SENTIMENT works best on English text. Non-English
   reviews should be translated first (see Exercise 3.3).
   
   Expected output: 50 rows with review_id, review text (truncated), and
   sentiment_score between -1.0 and 1.0.
*/

SELECT
    review_id,
    LEFT(review, 100)                            AS review_preview,
    SNOWFLAKE.CORTEX.SENTIMENT(review)           AS sentiment_score
FROM TB_101.RAW_SUPPORT.TRUCK_REVIEWS
WHERE
    -- WHY language = 'en': Ensures sentiment analysis on English text
    -- for the most accurate results.
    language = 'en'
LIMIT 50;


-- ============================================================================
-- Exercise 3.2 [Intermediate]
-- COMPLETE to classify 10 reviews into categories
-- ============================================================================

/*
   WHY SNOWFLAKE.CORTEX.COMPLETE: A general-purpose LLM inference function.
   We use it here as a zero-shot classifier by providing a prompt that
   constrains the output to one of our predefined categories.
   
   WHY snowflake-arctic: A cost-efficient model for classification tasks.
   It's smaller and faster than larger models, which matters when processing
   many rows. For production at scale, consider claude-3-5-haiku or similar.
   
   WHY structured prompt: The prompt explicitly lists valid categories and
   instructs the model to return ONLY the category name — no explanation.
   This makes the output parseable and consistent.
   
   Expected output: 10 rows with review_id, review_preview, and
   review_category (one of the 5 categories).
*/

SELECT
    review_id,
    LEFT(review, 80) AS review_preview,
    TRIM(SNOWFLAKE.CORTEX.COMPLETE(
        'snowflake-arctic',
        CONCAT(
            'Classify this food truck review into exactly one category. ',
            'Return ONLY the category name, nothing else. ',
            'Categories: Food Quality, Service Speed, Cleanliness, Price, Other\n\n',
            'Review: ', review
        )
    )) AS review_category
FROM TB_101.RAW_SUPPORT.TRUCK_REVIEWS
WHERE language = 'en'
LIMIT 10;


-- ============================================================================
-- Exercise 3.3 [Intermediate]
-- TRANSLATE 5 non-English reviews to English
-- ============================================================================

/*
   WHY SNOWFLAKE.CORTEX.TRANSLATE: Built-in neural translation function.
   Supports 12+ languages. Takes (text, source_language, target_language).
   
   WHY non-English: Our dataset has reviews in Spanish, German, French, etc.
   Translating them lets us apply English-only analysis (sentiment, extraction)
   uniformly across all reviews.
   
   Expected output: 5 rows showing original language, original review, and
   English translation.
*/

SELECT
    review_id,
    language                                        AS original_language,
    LEFT(review, 100)                               AS original_review_preview,
    SNOWFLAKE.CORTEX.TRANSLATE(review, language, 'en') AS english_translation
FROM TB_101.RAW_SUPPORT.TRUCK_REVIEWS
WHERE
    -- WHY language != 'en': We only want non-English reviews to translate.
    language != 'en'
LIMIT 5;


-- ============================================================================
-- Exercise 3.4 [Intermediate]
-- EXTRACT_ANSWER to find food items mentioned in reviews
-- ============================================================================

/*
   WHY SNOWFLAKE.CORTEX.EXTRACT_ANSWER: An extractive QA function — it finds
   the answer to a question WITHIN the provided text. Unlike COMPLETE, it
   doesn't generate new text; it pulls spans directly from the source.
   This is ideal for structured extraction from unstructured text.
   
   WHY this question: "What food items are mentioned?" extracts specific
   menu items, ingredients, or dishes that customers reference — valuable
   for understanding what people actually talk about.
   
   Expected output: 10 rows with review_id, review_preview, and
   food_items_mentioned (extracted text spans, returned as a JSON array).
*/

SELECT
    review_id,
    LEFT(review, 100) AS review_preview,
    SNOWFLAKE.CORTEX.EXTRACT_ANSWER(
        review,
        'What specific food items, dishes, or menu items are mentioned in this review?'
    ) AS food_items_mentioned
FROM TB_101.RAW_SUPPORT.TRUCK_REVIEWS
WHERE language = 'en'
LIMIT 10;


-- ============================================================================
-- Exercise 3.5 [Advanced]
-- Average sentiment per truck with city, joining reviews → orders → trucks
-- ============================================================================

/*
   WHY this join chain: Reviews have ORDER_ID, which links to ORDER_HEADER,
   which has TRUCK_ID, which links to TRUCK for city/region info. This is
   a classic star-schema traversal.
   
   WHY CTE: We compute sentiment first (expensive AI call), then join.
   The CTE materializes the sentiment results so the join doesn't re-invoke
   the AI function.
   
   WHY LIMIT 200 in CTE: Sentiment is a Cortex AI function billed per call.
   We cap the input to control cost while still getting meaningful averages.
   Adjust upward for production analysis.
   
   Expected output: One row per truck that had reviewed orders. Columns:
   truck_id, primary_city, avg_sentiment, review_count. Ordered by sentiment
   DESC to see the best-reviewed trucks first. ~50-100 rows depending on
   truck coverage in the 200-review sample.
*/

WITH scored_reviews AS (
    -- Step 1: Score sentiment on English reviews (limited for cost control).
    SELECT
        order_id,
        review_id,
        SNOWFLAKE.CORTEX.SENTIMENT(review) AS sentiment_score
    FROM TB_101.RAW_SUPPORT.TRUCK_REVIEWS
    WHERE language = 'en'
    LIMIT 200
),
review_with_truck AS (
    -- Step 2: Join reviews to orders to get TRUCK_ID.
    -- WHY INNER JOIN: We only want reviews that match a valid order.
    SELECT
        sr.review_id,
        sr.sentiment_score,
        oh.truck_id
    FROM scored_reviews sr
    INNER JOIN TB_101.RAW_POS.ORDER_HEADER oh
        ON sr.order_id = oh.order_id
)
-- Step 3: Join to TRUCK for city info, then aggregate.
SELECT
    t.truck_id,
    t.primary_city,
    t.region,
    COUNT(*)                             AS review_count,
    ROUND(AVG(rwt.sentiment_score), 4)   AS avg_sentiment,
    ROUND(MIN(rwt.sentiment_score), 4)   AS min_sentiment,
    ROUND(MAX(rwt.sentiment_score), 4)   AS max_sentiment
FROM review_with_truck rwt
INNER JOIN TB_101.RAW_POS.TRUCK t
    ON rwt.truck_id = t.truck_id
GROUP BY t.truck_id, t.primary_city, t.region
-- WHY HAVING: Filter out trucks with only 1 review — averages are
-- meaningless with n=1. Require at least 2 for statistical relevance.
HAVING review_count >= 2
ORDER BY avg_sentiment DESC;


-- ============================================================================
-- MODULE 4: ADVANCED SQL
-- ============================================================================

-- ============================================================================
-- Exercise 4.1 [Beginner]
-- CTE to find top 5 trucks (by brand) with highest total revenue
-- ============================================================================

/*
   WHY this approach: ORDER_HEADER has TRUCK_ID, and TRUCK has MENU_TYPE_ID,
   which links to MENU for the brand name. We join through TRUCK to get the
   brand, then aggregate revenue per brand.
   
   WHY CTE: Separates the join logic from the aggregation, making the query
   easier to read and debug. The CTE resolves the brand name, then the outer
   query aggregates.
   
   WHY DISTINCT brand via MENU: Each MENU_TYPE_ID maps to exactly one
   TRUCK_BRAND_NAME, but MENU has multiple rows per type (one per item).
   We use a subquery with DISTINCT to get one brand per menu type.
   
   Expected output: 5 rows — the top-earning truck brands. Columns:
   truck_brand_name, total_revenue, order_count.
*/

WITH brand_lookup AS (
    -- Get one row per MENU_TYPE_ID → TRUCK_BRAND_NAME mapping.
    -- WHY DISTINCT: MENU has multiple items per type; we need the brand only.
    SELECT DISTINCT
        menu_type_id,
        truck_brand_name
    FROM TB_101.RAW_POS.MENU
),
truck_revenue AS (
    -- Aggregate revenue per truck, then join to get brand.
    SELECT
        t.truck_id,
        t.menu_type_id,
        bl.truck_brand_name,
        SUM(oh.order_total) AS truck_total_revenue,
        COUNT(*)            AS truck_order_count
    FROM TB_101.RAW_POS.ORDER_HEADER oh
    INNER JOIN TB_101.RAW_POS.TRUCK t
        ON oh.truck_id = t.truck_id
    INNER JOIN brand_lookup bl
        ON t.menu_type_id = bl.menu_type_id
    GROUP BY t.truck_id, t.menu_type_id, bl.truck_brand_name
)
-- Aggregate to the brand level and pick top 5.
SELECT
    truck_brand_name,
    ROUND(SUM(truck_total_revenue), 2)  AS total_revenue,
    SUM(truck_order_count)              AS total_orders,
    COUNT(DISTINCT truck_id)            AS truck_count,
    ROUND(SUM(truck_total_revenue) / COUNT(DISTINCT truck_id), 2) AS avg_revenue_per_truck
FROM truck_revenue
GROUP BY truck_brand_name
ORDER BY total_revenue DESC
LIMIT 5;


-- ============================================================================
-- Exercise 4.2 [Intermediate]
-- LEFT JOIN to find customers who have NEVER placed an order
-- ============================================================================

/*
   WHY LEFT JOIN + IS NULL: The classic "anti-join" pattern. LEFT JOIN keeps
   all customers; those without a matching order get NULLs in the order
   columns. Filtering WHERE ORDER_ID IS NULL gives us "orphan" customers.
   
   WHY NOT "NOT EXISTS": Both work, but LEFT JOIN + IS NULL is more visual
   and often what instructors teach first. NOT EXISTS can be more efficient
   on very large tables — Snowflake's optimizer handles both well.
   
   CAUTION: ORDER_HEADER has 248M rows. Snowflake handles this efficiently
   because it only needs to check existence, not return order data.
   
   Expected output: Customers with no orders. Columns: customer_id,
   first_name, last_name, city, sign_up_date. Could be 0 rows if every
   customer has at least one order, or thousands if there's a mismatch.
*/

SELECT
    cl.customer_id,
    cl.first_name,
    cl.last_name,
    cl.city,
    cl.country,
    cl.sign_up_date
FROM TB_101.RAW_CUSTOMER.CUSTOMER_LOYALTY cl
LEFT JOIN TB_101.RAW_POS.ORDER_HEADER oh
    ON cl.customer_id = oh.customer_id
WHERE
    -- WHY IS NULL: This is the anti-join condition. If there's no matching
    -- order, oh.order_id will be NULL.
    oh.order_id IS NULL
ORDER BY cl.sign_up_date DESC
LIMIT 100;


-- ============================================================================
-- Exercise 4.3 [Intermediate]
-- QUALIFY with ROW_NUMBER — highest-revenue truck in each city
-- ============================================================================

/*
   WHY QUALIFY: Snowflake's QUALIFY clause filters on window function results
   directly — no subquery or CTE needed. It's the window-function equivalent
   of HAVING for GROUP BY.
   
   WHY ROW_NUMBER vs RANK: ROW_NUMBER guarantees exactly one row per city
   (breaks ties arbitrarily). RANK would return multiple rows if two trucks
   tied for first place.
   
   WHY CTE first: We aggregate revenue per truck+city, then apply the window
   function. This is clearer than nesting the SUM inside the ROW_NUMBER.
   
   Expected output: One row per city with the highest-revenue truck. Columns:
   primary_city, truck_id, total_revenue, order_count, city_rank.
   ~50-100 rows (one per distinct city in TRUCK).
*/

WITH truck_city_revenue AS (
    -- Aggregate revenue per truck. City comes from the TRUCK table.
    SELECT
        t.truck_id,
        t.primary_city,
        t.region,
        COUNT(*)                          AS order_count,
        ROUND(SUM(oh.order_total), 2)     AS total_revenue
    FROM TB_101.RAW_POS.ORDER_HEADER oh
    INNER JOIN TB_101.RAW_POS.TRUCK t
        ON oh.truck_id = t.truck_id
    GROUP BY t.truck_id, t.primary_city, t.region
)
SELECT
    truck_id,
    primary_city,
    region,
    order_count,
    total_revenue,
    -- WHY ROW_NUMBER: Assigns 1 to the top earner in each city.
    ROW_NUMBER() OVER (
        PARTITION BY primary_city
        ORDER BY total_revenue DESC
    ) AS city_rank
FROM truck_city_revenue
-- WHY QUALIFY: Filters to only the #1 truck per city. This is more concise
-- than wrapping in a subquery and filtering WHERE city_rank = 1.
QUALIFY city_rank = 1
ORDER BY total_revenue DESC;


-- ============================================================================
-- Exercise 4.4 [Advanced]
-- Multi-table JOIN: orders + trucks + locations → order count and revenue
-- by city and truck brand
-- ============================================================================

/*
   WHY this query: Combines three dimensions (location, truck brand, order
   metrics) to answer "Which city + brand combos generate the most revenue?"
   This is a classic dimensional analysis joining a fact table (orders) to
   multiple dimension tables.
   
   JOIN CHAIN:
     ORDER_HEADER → TRUCK (via TRUCK_ID) → MENU (via MENU_TYPE_ID, for brand)
     ORDER_HEADER → LOCATION (via LOCATION_ID, for city/country)
   
   WHY brand from MENU not TRUCK: TRUCK doesn't store brand name directly;
   it stores MENU_TYPE_ID which maps to TRUCK_BRAND_NAME in MENU.
   
   Expected output: One row per city + brand combination. Columns: city,
   country, truck_brand_name, order_count, total_revenue. Potentially
   hundreds of rows. Top entries show the most lucrative city-brand combos.
*/

WITH brand_lookup AS (
    -- WHY: Deduplicate MENU to one row per menu_type_id for the brand name.
    SELECT DISTINCT
        menu_type_id,
        truck_brand_name
    FROM TB_101.RAW_POS.MENU
)
SELECT
    loc.city,
    loc.country,
    bl.truck_brand_name,
    COUNT(*)                          AS order_count,
    ROUND(SUM(oh.order_total), 2)     AS total_revenue,
    ROUND(AVG(oh.order_total), 2)     AS avg_order_value
FROM TB_101.RAW_POS.ORDER_HEADER oh
-- Join to TRUCK for the menu type (which gives us the brand).
INNER JOIN TB_101.RAW_POS.TRUCK t
    ON oh.truck_id = t.truck_id
-- Join to our deduplicated brand lookup.
INNER JOIN brand_lookup bl
    ON t.menu_type_id = bl.menu_type_id
-- Join to LOCATION for city and country.
INNER JOIN TB_101.RAW_POS.LOCATION loc
    ON oh.location_id = loc.location_id
GROUP BY loc.city, loc.country, bl.truck_brand_name
-- WHY HAVING: Focus on meaningful results; filter out rare combinations
-- that might have only a handful of orders.
HAVING order_count >= 100
ORDER BY total_revenue DESC
LIMIT 50;


-- ============================================================================
-- Exercise 4.5 [Advanced] — CAPSTONE
-- CTE chain: sentiment → join to orders/trucks → aggregate → rank top 3
-- per region
-- ============================================================================

/*
   WHY this capstone: Combines EVERYTHING from the lesson — AI functions
   (sentiment), multi-table joins (reviews → orders → trucks), aggregation,
   window functions (ROW_NUMBER), and QUALIFY. This is a realistic analytical
   workflow.
   
   PIPELINE:
     1. Score sentiment on English reviews (CTE: scored_reviews)
     2. Join reviews → orders → trucks to get truck metadata (CTE: review_truck_data)
     3. Aggregate by truck: avg sentiment + total revenue (CTE: truck_summary)
     4. Rank trucks within each region by avg_sentiment (outer query)
     5. QUALIFY to keep only top 3 per region
   
   WHY LIMIT 500 in scored_reviews: Balance between statistical significance
   and Cortex credit cost. For production, remove the limit or increase it.
   
   Expected output: ~15-30 rows (top 3 trucks per region, ~5-10 regions).
   Columns: region, primary_city, truck_id, truck_brand_name, review_count,
   avg_sentiment, total_revenue, region_rank.
*/

WITH scored_reviews AS (
    -- Step 1: Run sentiment analysis on English reviews.
    -- WHY CTE: Materializes the AI function results so they're computed once,
    -- not re-evaluated on every join row.
    SELECT
        order_id,
        review_id,
        SNOWFLAKE.CORTEX.SENTIMENT(review) AS sentiment_score
    FROM TB_101.RAW_SUPPORT.TRUCK_REVIEWS
    WHERE language = 'en'
    LIMIT 500
),
review_truck_data AS (
    -- Step 2: Join reviews → orders → trucks to get truck metadata.
    SELECT
        sr.review_id,
        sr.sentiment_score,
        oh.order_id,
        oh.truck_id,
        oh.order_total,
        t.primary_city,
        t.region,
        t.menu_type_id
    FROM scored_reviews sr
    INNER JOIN TB_101.RAW_POS.ORDER_HEADER oh
        ON sr.order_id = oh.order_id
    INNER JOIN TB_101.RAW_POS.TRUCK t
        ON oh.truck_id = t.truck_id
),
brand_lookup AS (
    -- Deduplicated brand names.
    SELECT DISTINCT
        menu_type_id,
        truck_brand_name
    FROM TB_101.RAW_POS.MENU
),
truck_summary AS (
    -- Step 3: Aggregate metrics per truck.
    SELECT
        rtd.truck_id,
        rtd.primary_city,
        rtd.region,
        bl.truck_brand_name,
        COUNT(DISTINCT rtd.review_id)           AS review_count,
        ROUND(AVG(rtd.sentiment_score), 4)      AS avg_sentiment,
        ROUND(SUM(rtd.order_total), 2)          AS total_revenue
    FROM review_truck_data rtd
    INNER JOIN brand_lookup bl
        ON rtd.menu_type_id = bl.menu_type_id
    GROUP BY rtd.truck_id, rtd.primary_city, rtd.region, bl.truck_brand_name
    -- WHY HAVING: Require at least 3 reviews for a meaningful average.
    HAVING review_count >= 3
)
-- Step 4 & 5: Rank within each region and keep top 3.
SELECT
    region,
    primary_city,
    truck_id,
    truck_brand_name,
    review_count,
    avg_sentiment,
    total_revenue,
    ROW_NUMBER() OVER (
        PARTITION BY region
        ORDER BY avg_sentiment DESC
    ) AS region_rank
FROM truck_summary
-- WHY QUALIFY: Elegantly filters to top 3 per region without a wrapper query.
QUALIFY region_rank <= 3
ORDER BY region, region_rank;

/*
   EXPECTED OUTPUT STRUCTURE:
   ┌──────────────┬───────────────┬──────────┬─────────────────┬──────────┬───────────────┬───────────────┬─────────────┐
   │ REGION       │ PRIMARY_CITY  │ TRUCK_ID │ TRUCK_BRAND     │ REVIEWS  │ AVG_SENTIMENT │ TOTAL_REVENUE │ REGION_RANK │
   ├──────────────┼───────────────┼──────────┼─────────────────┼──────────┼───────────────┼───────────────┼─────────────┤
   │ Europe       │ London        │ 42       │ Smoky BBQ       │ 5        │ 0.8234        │ 15420.50      │ 1           │
   │ Europe       │ Paris         │ 87       │ Le Coin des...  │ 4        │ 0.7891        │ 12300.75      │ 2           │
   │ Europe       │ Berlin        │ 103      │ Kitakata Ramen  │ 3        │ 0.7456        │ 9800.00       │ 3           │
   │ North Amer.  │ New York      │ 15       │ The Mac Shack   │ 8        │ 0.8567        │ 45000.00      │ 1           │
   │ ...          │ ...           │ ...      │ ...             │ ...      │ ...           │ ...           │ ...         │
   └──────────────┴───────────────┴──────────┴─────────────────┴──────────┴───────────────┴───────────────┴─────────────┘
   
   (Actual values will vary based on which 500 reviews were sampled.)
   
   KEY TAKEAWAYS FROM THIS CAPSTONE:
   1. CTEs create a readable pipeline — each step has a clear purpose
   2. AI functions (SENTIMENT) integrate seamlessly with standard SQL
   3. Window functions (ROW_NUMBER + QUALIFY) replace complex subqueries
   4. JOIN chains through fact → dimension tables are the bread and butter
      of analytical SQL
   5. HAVING filters groups; QUALIFY filters window function results
*/


-- ============================================================================
-- MODULE 7: BEST PRACTICES
-- ============================================================================

-- ============================================================================
-- Exercise 7.1 [Beginner]
-- Identify Expensive Queries from QUERY_HISTORY
-- ============================================================================

-- WHY: Self-diagnosis is a core analyst skill. By querying QUERY_HISTORY,
-- you can find your own slow or expensive queries and learn where to optimize.
-- PRUNING_PCT tells you how effective your WHERE filters are.

SELECT
    query_id,
    LEFT(query_text, 80)                                       AS query_preview,
    warehouse_name,
    ROUND(total_elapsed_time / 1000, 2)                        AS elapsed_seconds,
    ROUND(bytes_scanned / 1e9, 3)                              AS gb_scanned,
    partitions_scanned,
    partitions_total,
    ROUND(
        (1 - partitions_scanned / NULLIF(partitions_total, 0)) * 100, 1
    )                                                          AS pruning_pct
FROM SNOWFLAKE.ACCOUNT_USAGE.QUERY_HISTORY
WHERE user_name = CURRENT_USER()
  AND start_time >= DATEADD('day', -7, CURRENT_TIMESTAMP())
  AND total_elapsed_time > 1000  -- longer than 1 second
ORDER BY total_elapsed_time DESC
LIMIT 10;

/*
   WHY THIS APPROACH:
   - QUERY_HISTORY is the best self-service performance tool
   - PRUNING_PCT reveals if filters are effective (>90% is good)
   - GB_SCANNED shows data volume — high values suggest missing filters
   - NULLIF prevents division by zero for metadata-only queries
*/


-- ============================================================================
-- Exercise 7.2 [Intermediate]
-- Weekly Credit Cost Report with Running Totals
-- ============================================================================

-- WHY: Cost awareness is a best practice. This CTE-based report shows daily
-- credit consumption with a running total and percentage breakdown, combining
-- aggregation, window functions, and cost governance into one query.

WITH daily_credits AS (
    -- Step 1: Aggregate credits per warehouse per day
    SELECT
        warehouse_name,
        DATE_TRUNC('day', start_time)::DATE AS usage_date,
        ROUND(SUM(credits_used), 4)         AS daily_credits
    FROM SNOWFLAKE.ACCOUNT_USAGE.WAREHOUSE_METERING_HISTORY
    WHERE start_time >= DATEADD('day', -7, CURRENT_TIMESTAMP())
    GROUP BY warehouse_name, DATE_TRUNC('day', start_time)
)
SELECT
    warehouse_name,
    usage_date,
    daily_credits,
    -- Running total per warehouse (window function)
    ROUND(
        SUM(daily_credits) OVER (
            PARTITION BY warehouse_name
            ORDER BY usage_date
            ROWS UNBOUNDED PRECEDING
        ), 4
    )                                                          AS running_total,
    -- Percentage of this warehouse's total 7-day credits
    ROUND(
        daily_credits
        / NULLIF(SUM(daily_credits) OVER (PARTITION BY warehouse_name), 0)
        * 100, 2
    )                                                          AS pct_of_total
FROM daily_credits
ORDER BY warehouse_name, usage_date;

/*
   WHY THIS APPROACH:
   - CTE isolates daily aggregation from window function logic
   - Running total uses ROWS UNBOUNDED PRECEDING (not default RANGE)
   - PCT_OF_TOTAL uses unframed SUM() OVER to get the full partition total
   - NULLIF protects against warehouses with zero total credits
   - This is the exact report pattern for weekly cost reviews
*/


-- ============================================================================
-- MODULE 8: SNOWFLAKE PLATFORM ADVANTAGES
-- ============================================================================

-- ============================================================================
-- Exercise 8.1 [Beginner]
-- Time Travel — Compare Current vs Historical Row Counts
-- ============================================================================

-- WHY: Time Travel lets you query data as it existed at any past point.
-- This is useful for auditing changes, verifying data loads, and
-- understanding what happened between two points in time.

SELECT 'CURRENT'    AS time_point, COUNT(*) AS row_count
FROM TB_101.RAW_POS.TRUCK
UNION ALL
SELECT '1_HOUR_AGO' AS time_point, COUNT(*) AS row_count
FROM TB_101.RAW_POS.TRUCK AT(OFFSET => -3600);

/*
   WHY THIS APPROACH:
   - AT(OFFSET => -3600) goes back 3600 seconds (1 hour)
   - UNION ALL combines both counts into one result set
   - For a static table like TRUCK, counts should match
   - For a streaming table, you'd see the difference — new rows loaded
   - This is the simplest Time Travel pattern for change detection
*/


-- ============================================================================
-- Exercise 8.2 [Intermediate]
-- Time Travel — Compare Data Across Time with FULL OUTER JOIN
-- ============================================================================

-- WHY: FULL OUTER JOIN between current and historical data reveals
-- exactly what changed — new rows, deleted rows, and modified values.
-- This is a powerful auditing and debugging pattern.

SELECT
    COALESCE(c.menu_id, h.menu_id)  AS menu_id,
    c.menu_item_name                 AS current_item_name,
    c.sale_price_usd                 AS current_price,
    h.sale_price_usd                 AS historical_price,
    CASE
        WHEN h.menu_id IS NULL THEN 'NEW_ROW'
        WHEN c.menu_id IS NULL THEN 'DELETED_ROW'
        WHEN c.sale_price_usd != h.sale_price_usd THEN 'PRICE_CHANGED'
        ELSE 'UNCHANGED'
    END                              AS change_type
FROM TB_101.RAW_POS.MENU c
FULL OUTER JOIN TB_101.RAW_POS.MENU AT(OFFSET => -7200) h
    ON c.menu_id = h.menu_id
WHERE c.menu_id IS NULL              -- deleted rows
   OR h.menu_id IS NULL              -- new rows
   OR c.sale_price_usd != h.sale_price_usd;  -- price changes

/*
   WHY THIS APPROACH:
   - FULL OUTER JOIN preserves rows from BOTH sides
   - AT(OFFSET => -7200) = 2 hours ago
   - COALESCE on the join key handles rows missing from either side
   - CASE WHEN classifies the type of change
   - WHERE filters to only show actual changes (not unchanged rows)
   - For a static table like MENU, you'll likely see 0 rows — which confirms
     no changes occurred. That's a valid and useful result.
*/


-- ============================================================================
-- Exercise 8.3 [Intermediate]
-- Query VARIANT / Semi-Structured Data with LATERAL FLATTEN
-- ============================================================================

-- WHY: Semi-structured data (JSON, nested arrays) is common in real datasets.
-- LATERAL FLATTEN expands arrays into rows, letting you use standard SQL
-- aggregation on nested data without any ETL preprocessing.

WITH flattened_ingredients AS (
    SELECT
        m.menu_item_name,
        m.menu_item_health_metrics_obj:menu_item_health_metrics
            .is_healthy_flag::BOOLEAN                          AS is_healthy,
        TRIM(f.value::STRING)                                  AS ingredient
    FROM TB_101.RAW_POS.MENU m,
        LATERAL FLATTEN(
            INPUT => m.menu_item_health_metrics_obj:menu_item_health_metrics.ingredients
        ) f
)
SELECT
    ingredient,
    COUNT(DISTINCT menu_item_name)  AS menu_item_count
FROM flattened_ingredients
GROUP BY ingredient
ORDER BY menu_item_count DESC
LIMIT 10;

/*
   WHY THIS APPROACH:
   - CTE separates the FLATTEN logic from the aggregation
   - LATERAL FLATTEN expands each ingredient array element into its own row
   - f.VALUE::STRING casts the VARIANT element to a string
   - TRIM removes any whitespace from the JSON values
   - COUNT(DISTINCT menu_item_name) avoids double-counting if an item
     has the same ingredient listed twice
   - This pattern works for any nested array in VARIANT columns
*/


-- ============================================================================
-- Exercise 8.4 [Advanced]
-- Zero-Copy Clone + Time Travel Analysis (Conceptual)
-- ============================================================================

-- WHY: Zero-copy cloning creates an instant, zero-storage-cost copy of a table,
-- schema, or database. Combined with Time Travel, you can create snapshots
-- of data at any historical point for comparison, auditing, or rollback.

-- Statement 1: Clone ORDER_HEADER as of 1 hour ago
-- NOTE: This is a DDL statement. Review with your instructor before executing.
--       Cloning is instant but the table will exist until dropped.
/*
CREATE OR REPLACE TABLE TB_101.ANALYTICS.ORDERS_SNAPSHOT
    CLONE TB_101.RAW_POS.ORDER_HEADER
    AT(OFFSET => -3600);
*/

-- Statement 2: Compare row counts between current and snapshot
-- (Run this AFTER the clone exists)
SELECT 'CURRENT'  AS source, COUNT(*) AS row_count
FROM TB_101.RAW_POS.ORDER_HEADER
UNION ALL
SELECT 'SNAPSHOT'  AS source, COUNT(*) AS row_count
FROM TB_101.ANALYTICS.ORDERS_SNAPSHOT;

-- Statement 3: Find new orders (exist now but not in the 1-hour-ago snapshot)
-- Uses the LEFT JOIN anti-pattern from Module 4
SELECT
    oh.order_id,
    oh.order_ts,
    oh.order_total,
    oh.truck_id
FROM TB_101.RAW_POS.ORDER_HEADER oh
LEFT JOIN TB_101.ANALYTICS.ORDERS_SNAPSHOT snap
    ON oh.order_id = snap.order_id
WHERE snap.order_id IS NULL
ORDER BY oh.order_ts DESC
LIMIT 100;

/*
   WHY THIS APPROACH:
   - CLONE AT(OFFSET) combines two platform features in one statement
   - The clone is instant regardless of table size (248M rows = seconds)
   - Zero additional storage cost until data in the clone diverges
   - The anti-join pattern (LEFT JOIN + WHERE IS NULL) efficiently finds
     rows that exist in one table but not the other
   - This is the standard pattern for identifying new/changed data
     between two points in time
   
   CLEANUP: When done, drop the snapshot to free any diverged storage:
   DROP TABLE IF EXISTS TB_101.ANALYTICS.ORDERS_SNAPSHOT;
*/


/*****************************************************************************
 *  END OF LESSON 2 ANSWER KEY
 *  ==========================
 *  Summary of concepts covered:
 *    Module 1: Warehouse management, credit monitoring, cost analysis
 *    Module 2: Query optimization, EXPLAIN plans, partition pruning
 *    Module 3: Cortex AI functions (SENTIMENT, COMPLETE, TRANSLATE,
 *              EXTRACT_ANSWER) with real-world food truck data
 *    Module 4: CTEs, anti-joins, QUALIFY, multi-table joins, and a
 *              capstone combining all skills
 *    Module 7: Self-diagnosis with QUERY_HISTORY, cost reporting with
 *              window functions, best practice patterns
 *    Module 8: Time Travel (AT/OFFSET), FULL OUTER JOIN for change
 *              detection, VARIANT/FLATTEN for semi-structured data,
 *              Zero-Copy Cloning with Time Travel
 *
 *  Next steps:
 *    - Try increasing LIMIT values on AI function queries to see broader
 *      patterns (watch your Cortex credit usage!)
 *    - Experiment with different models in COMPLETE (e.g., mistral-large,
 *      llama3.1-70b) to compare classification quality
 *    - Add clustering keys to ORDER_HEADER if you see poor pruning on
 *      non-timestamp filters
 *    - Try Cortex Code: cortex --connection tspann1
 *    - Build a semantic view with $semantic-view in CoCo
 *****************************************************************************/
