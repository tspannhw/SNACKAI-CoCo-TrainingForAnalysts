/***********************************************************************
 * SNOWFLAKE FOR MODERN ANALYTICS — LESSON 2
 * Exercise Worksheet
 *
 * Instructions:
 * 1. Use SNOWFLAKE_LEARNING_WH warehouse
 * 2. Write your SQL below each exercise prompt
 * 3. Run each query to verify your results
 * 4. Check scripts/lesson_02_answer_key.sql for solutions
 *
 * Tables available:
 *   TB_101.RAW_POS.ORDER_HEADER   (248M rows)
 *   TB_101.RAW_POS.TRUCK          (450 rows)
 *   TB_101.RAW_POS.MENU           (100 rows)
 *   TB_101.RAW_POS.LOCATION       (13K rows)
 *   TB_101.RAW_POS.COUNTRY        (30 rows)
 *   TB_101.RAW_CUSTOMER.CUSTOMER_LOYALTY (222K rows)
 *   TB_101.RAW_SUPPORT.TRUCK_REVIEWS    (124K rows)
 *   SNOWFLAKE_SAMPLE_DATA.TPCH_SF1.ORDERS   (1.5M rows)
 *   SNOWFLAKE_SAMPLE_DATA.TPCH_SF1.CUSTOMER (150K rows)
 ***********************************************************************/

-- Setup
USE WAREHOUSE SNOWFLAKE_LEARNING_WH;


-- =============================================================================
-- MODULE 1: WAREHOUSES & RESOURCE MANAGEMENT
-- =============================================================================

-- -----------------------------------------------------------------------------
-- Exercise 1.1 [Beginner]: Show All Warehouses
-- -----------------------------------------------------------------------------
-- Write a query that lists every warehouse visible to your current role.
--
-- Expected output columns: name, state, size, type, auto_suspend, auto_resume
--
-- Hint: Use the SHOW command. You can also try wrapping the result with
--       a SELECT on the RESULT_SCAN(LAST_QUERY_ID()) table function.
-- -----------------------------------------------------------------------------
-- YOUR SQL HERE:



-- -----------------------------------------------------------------------------
-- Exercise 1.2 [Beginner]: Query Warehouse Credit Usage
-- -----------------------------------------------------------------------------
-- Query the Account Usage WAREHOUSE_METERING_HISTORY view to find
-- total credits consumed by each warehouse over the last 30 days.
--
-- Table: SNOWFLAKE.ACCOUNT_USAGE.WAREHOUSE_METERING_HISTORY
-- Expected output columns: WAREHOUSE_NAME, TOTAL_CREDITS_USED
--
-- Hint: Filter on START_TIME >= DATEADD('day', -30, CURRENT_TIMESTAMP()).
--       SUM the CREDITS_USED column and GROUP BY warehouse name.
--       Order by total credits descending.
-- -----------------------------------------------------------------------------
-- YOUR SQL HERE:



-- -----------------------------------------------------------------------------
-- Exercise 1.3 [Intermediate]: Top 5 Most Expensive Warehouses by Day
-- -----------------------------------------------------------------------------
-- Find the top 5 warehouse + date combinations that consumed the most
-- credits in the last 90 days. Include the date, warehouse name, and
-- total credits for that day.
--
-- Table: SNOWFLAKE.ACCOUNT_USAGE.WAREHOUSE_METERING_HISTORY
-- Expected output columns: USAGE_DATE, WAREHOUSE_NAME, DAILY_CREDITS
--
-- Hint: Cast START_TIME to DATE to get USAGE_DATE.
--       GROUP BY date and warehouse, then ORDER BY credits DESC
--       and LIMIT 5.
-- -----------------------------------------------------------------------------
-- YOUR SQL HERE:



-- =============================================================================
-- MODULE 2: QUERIES & PERFORMANCE
-- =============================================================================

-- -----------------------------------------------------------------------------
-- Exercise 2.1 [Beginner]: Filtered Query on ORDER_HEADER
-- -----------------------------------------------------------------------------
-- Write a query that returns the first 100 orders placed in January 2022.
-- Include the order ID, timestamp, order amount, and order total.
--
-- Table: TB_101.RAW_POS.ORDER_HEADER
-- Expected output columns: ORDER_ID, ORDER_TS, ORDER_AMOUNT, ORDER_TOTAL
--
-- Hint: Filter ORDER_TS with a date range for January 2022.
--       Use LIMIT 100 to cap the result set.
-- -----------------------------------------------------------------------------
-- YOUR SQL HERE:



-- -----------------------------------------------------------------------------
-- Exercise 2.2 [Beginner]: Use EXPLAIN to See the Execution Plan
-- -----------------------------------------------------------------------------
-- Take your query from Exercise 2.1 and prepend EXPLAIN to it
-- (do NOT execute the query — just view the plan).
-- Look at the output and note whether Snowflake plans a table scan
-- or a partition prune.
--
-- Expected output: An execution plan in JSON format
--
-- Hint: Simply write EXPLAIN followed by your SELECT statement.
-- -----------------------------------------------------------------------------
-- YOUR SQL HERE:



-- -----------------------------------------------------------------------------
-- Exercise 2.3 [Intermediate]: Query Your Own Query History
-- -----------------------------------------------------------------------------
-- Query the QUERY_HISTORY view to find the 10 most recent queries
-- you have executed. Return the query ID, query text (first 80 chars),
-- execution status, total elapsed time, and rows produced.
--
-- Table: SNOWFLAKE.ACCOUNT_USAGE.QUERY_HISTORY
-- Expected output columns: QUERY_ID, QUERY_TEXT_SHORT, EXECUTION_STATUS,
--                          TOTAL_ELAPSED_TIME, ROWS_PRODUCED
--
-- Hint: Filter on USER_NAME = CURRENT_USER().
--       Use LEFT(QUERY_TEXT, 80) to truncate the query text.
--       Order by START_TIME DESC and LIMIT 10.
-- -----------------------------------------------------------------------------
-- YOUR SQL HERE:



-- -----------------------------------------------------------------------------
-- Exercise 2.4 [Intermediate]: Compare Filtered vs. Unfiltered Performance
-- -----------------------------------------------------------------------------
-- Run TWO queries against TB_101.RAW_POS.ORDER_HEADER:
--   Query A: SELECT COUNT(*) with no filter (full table scan)
--   Query B: SELECT COUNT(*) WHERE ORDER_TS >= '2022-01-01'
--                                AND ORDER_TS < '2022-02-01'
--
-- After running both, query SNOWFLAKE.ACCOUNT_USAGE.QUERY_HISTORY
-- (or use the Query Profile in the UI) to compare:
--   - PARTITIONS_SCANNED vs. PARTITIONS_TOTAL
--   - BYTES_SCANNED
--   - TOTAL_ELAPSED_TIME
--
-- Table: TB_101.RAW_POS.ORDER_HEADER
-- Expected output: Two count results, then a comparison query from QUERY_HISTORY
--
-- Hint: The Information Schema function
--       TABLE(INFORMATION_SCHEMA.QUERY_HISTORY_BY_SESSION())
--       can also return recent session queries if Account Usage has latency.
-- -----------------------------------------------------------------------------
-- YOUR SQL HERE (Query A):


-- YOUR SQL HERE (Query B):


-- YOUR SQL HERE (Comparison):



-- =============================================================================
-- MODULE 3: CORTEX AI FUNCTIONS
-- =============================================================================

-- -----------------------------------------------------------------------------
-- Exercise 3.1 [Beginner]: Score Sentiment on 50 English Reviews
-- -----------------------------------------------------------------------------
-- Use the SNOWFLAKE.CORTEX.SENTIMENT function to score the sentiment
-- of 50 English-language truck reviews. Return the review text (first 80
-- characters), the full sentiment score, and an interpretation column
-- that labels scores > 0.3 as 'Positive', < -0.3 as 'Negative',
-- and everything else as 'Neutral'.
--
-- Table: TB_101.RAW_SUPPORT.TRUCK_REVIEWS
-- Expected output columns: REVIEW_SNIPPET, SENTIMENT_SCORE, INTERPRETATION
--
-- Hint: Filter WHERE LANGUAGE = 'en'.
--       SNOWFLAKE.CORTEX.SENTIMENT(review) returns a FLOAT from -1 to 1.
--       Use a CASE expression for the interpretation.
--       LIMIT 50.
-- -----------------------------------------------------------------------------
-- YOUR SQL HERE:



-- -----------------------------------------------------------------------------
-- Exercise 3.2 [Intermediate]: Classify Reviews Using COMPLETE
-- -----------------------------------------------------------------------------
-- Use SNOWFLAKE.CORTEX.COMPLETE to classify 20 English reviews into
-- one of these categories: 'Food Quality', 'Service Speed',
-- 'Cleanliness', 'Price', or 'Other'.
--
-- Return the review snippet (first 100 chars), and the AI classification.
--
-- Table: TB_101.RAW_SUPPORT.TRUCK_REVIEWS
-- Expected output columns: REVIEW_SNIPPET, CATEGORY
--
-- Hint: Use SNOWFLAKE.CORTEX.COMPLETE('snowflake-arctic', prompt).
--       Build the prompt by concatenating instructions with the REVIEW column.
--       Example prompt structure:
--         'Classify this review into exactly one category: Food Quality,
--          Service Speed, Cleanliness, Price, or Other. Return only the
--          category name. Review: ' || REVIEW
--       Filter WHERE LANGUAGE = 'en' and LIMIT 20.
-- -----------------------------------------------------------------------------
-- YOUR SQL HERE:



-- -----------------------------------------------------------------------------
-- Exercise 3.3 [Intermediate]: Translate Non-English Reviews
-- -----------------------------------------------------------------------------
-- Find 10 non-English reviews and translate them to English using
-- SNOWFLAKE.CORTEX.TRANSLATE. Show the original language, original
-- review text, and the English translation.
--
-- Table: TB_101.RAW_SUPPORT.TRUCK_REVIEWS
-- Expected output columns: LANGUAGE, ORIGINAL_REVIEW, ENGLISH_TRANSLATION
--
-- Hint: Filter WHERE LANGUAGE != 'en'.
--       SNOWFLAKE.CORTEX.TRANSLATE(text, source_language, 'en')
--       translates from source_language to English.
--       The LANGUAGE column contains ISO language codes (e.g., 'fr', 'de').
--       LIMIT 10.
-- -----------------------------------------------------------------------------
-- YOUR SQL HERE:



-- -----------------------------------------------------------------------------
-- Exercise 3.4 [Intermediate]: Extract Answers from Reviews
-- -----------------------------------------------------------------------------
-- Use SNOWFLAKE.CORTEX.EXTRACT_ANSWER to answer the question
-- "What food item was mentioned?" for 15 English reviews.
-- Return the review snippet and the extracted answer.
--
-- Table: TB_101.RAW_SUPPORT.TRUCK_REVIEWS
-- Expected output columns: REVIEW_SNIPPET, FOOD_ITEM_MENTIONED
--
-- Hint: SNOWFLAKE.CORTEX.EXTRACT_ANSWER(source_text, question) returns
--       a VARIANT array. Access the first answer with [0]['answer'].
--       Filter WHERE LANGUAGE = 'en' and LIMIT 15.
-- -----------------------------------------------------------------------------
-- YOUR SQL HERE:



-- -----------------------------------------------------------------------------
-- Exercise 3.5 [Advanced]: Average Sentiment per Truck
-- -----------------------------------------------------------------------------
-- Calculate the average sentiment score for each truck using English
-- reviews. Join reviews to order headers (on ORDER_ID) to get the
-- TRUCK_ID. Return the truck ID, number of reviews, and average
-- sentiment, ordered by average sentiment ascending (worst trucks first).
-- Only include trucks with at least 5 reviews.
--
-- Tables: TB_101.RAW_SUPPORT.TRUCK_REVIEWS
--         TB_101.RAW_POS.ORDER_HEADER
-- Expected output columns: TRUCK_ID, REVIEW_COUNT, AVG_SENTIMENT
--
-- Hint: JOIN TRUCK_REVIEWS to ORDER_HEADER on ORDER_ID.
--       Use SNOWFLAKE.CORTEX.SENTIMENT(review) inside AVG().
--       Filter WHERE LANGUAGE = 'en'.
--       GROUP BY TRUCK_ID, HAVING COUNT(*) >= 5.
--       ORDER BY AVG_SENTIMENT ASC.
--       Consider using LIMIT 20 to keep runtime manageable.
-- -----------------------------------------------------------------------------
-- YOUR SQL HERE:



-- =============================================================================
-- MODULE 4: ADVANCED SQL
-- =============================================================================

-- -----------------------------------------------------------------------------
-- Exercise 4.1 [Beginner]: CTE for Top 5 Menu Items by Total Sales
-- -----------------------------------------------------------------------------
-- Write a CTE called menu_sales that joins ORDER_HEADER to MENU
-- (through TRUCK using MENU_TYPE_ID) to calculate total sales per
-- menu item. Then SELECT from the CTE to show the top 5 menu items
-- by total ORDER_AMOUNT.
--
-- Tables: TB_101.RAW_POS.ORDER_HEADER
--         TB_101.RAW_POS.TRUCK
--         TB_101.RAW_POS.MENU
-- Expected output columns: MENU_ITEM_NAME, ITEM_CATEGORY, TOTAL_SALES
--
-- Hint: ORDER_HEADER has TRUCK_ID -> TRUCK has MENU_TYPE_ID -> MENU
--       has MENU_TYPE_ID. Use WITH menu_sales AS (...).
--       SUM ORDER_AMOUNT as TOTAL_SALES.
--       ORDER BY TOTAL_SALES DESC, LIMIT 5.
--       CAUTION: ORDER_HEADER is 248M rows. Consider adding a date
--       filter (e.g., one month of data) to keep the query fast.
-- -----------------------------------------------------------------------------
-- YOUR SQL HERE:



-- -----------------------------------------------------------------------------
-- Exercise 4.2 [Intermediate]: Customers with No Orders (LEFT JOIN)
-- -----------------------------------------------------------------------------
-- Find customers from CUSTOMER_LOYALTY who have NEVER placed an order
-- in ORDER_HEADER. Return their customer ID, first name, last name,
-- and sign-up date.
--
-- Tables: TB_101.RAW_CUSTOMER.CUSTOMER_LOYALTY
--         TB_101.RAW_POS.ORDER_HEADER
-- Expected output columns: CUSTOMER_ID, FIRST_NAME, LAST_NAME, SIGN_UP_DATE
--
-- Hint: Use a LEFT JOIN from CUSTOMER_LOYALTY to ORDER_HEADER
--       on CUSTOMER_ID. Filter WHERE ORDER_HEADER.ORDER_ID IS NULL.
--       This is an anti-join pattern.
--       An alternative approach uses NOT EXISTS — try both!
-- -----------------------------------------------------------------------------
-- YOUR SQL HERE:



-- -----------------------------------------------------------------------------
-- Exercise 4.3 [Intermediate]: Top Truck per City Using QUALIFY
-- -----------------------------------------------------------------------------
-- For each city that has trucks, find the single truck with the highest
-- total ORDER_AMOUNT. Use a window function with QUALIFY to filter
-- down to one truck per city.
--
-- Tables: TB_101.RAW_POS.ORDER_HEADER
--         TB_101.RAW_POS.TRUCK
-- Expected output columns: PRIMARY_CITY, TRUCK_ID, MAKE, MODEL, CITY_TOTAL_SALES
--
-- Hint: JOIN ORDER_HEADER to TRUCK on TRUCK_ID.
--       Use SUM(ORDER_AMOUNT) as CITY_TOTAL_SALES grouped by city and truck.
--       Apply ROW_NUMBER() OVER (PARTITION BY PRIMARY_CITY
--           ORDER BY CITY_TOTAL_SALES DESC) and QUALIFY it = 1.
--       Consider limiting to a date range to improve performance.
-- -----------------------------------------------------------------------------
-- YOUR SQL HERE:



-- -----------------------------------------------------------------------------
-- Exercise 4.4 [Advanced]: Multi-Table JOIN — Orders + Trucks + Menu + Location
-- -----------------------------------------------------------------------------
-- Build a query that joins four tables to answer: "What are the top 10
-- menu items sold in the United States, and from which cities?"
--
-- Return the menu item name, item category, city, country, and total
-- order amount. Filter to US orders only and a single recent month.
--
-- Tables: TB_101.RAW_POS.ORDER_HEADER
--         TB_101.RAW_POS.TRUCK
--         TB_101.RAW_POS.MENU
--         TB_101.RAW_POS.LOCATION
-- Expected output columns: MENU_ITEM_NAME, ITEM_CATEGORY, CITY, COUNTRY,
--                          TOTAL_ORDER_AMOUNT
--
-- Hint: JOIN path:
--         ORDER_HEADER -> TRUCK (on TRUCK_ID)
--         TRUCK -> MENU (on MENU_TYPE_ID)
--         ORDER_HEADER -> LOCATION (on LOCATION_ID)
--       Filter LOCATION.COUNTRY = 'United States'
--       and ORDER_TS within a single month (e.g., Jan 2022).
--       GROUP BY menu item, category, city, country.
--       ORDER BY TOTAL_ORDER_AMOUNT DESC, LIMIT 10.
-- -----------------------------------------------------------------------------
-- YOUR SQL HERE:



-- -----------------------------------------------------------------------------
-- Exercise 4.5 [Advanced]: CAPSTONE — CTE + JOIN + AI SENTIMENT + Window Funcs
-- -----------------------------------------------------------------------------
-- Build a comprehensive analysis that answers:
-- "For each truck brand, what is the average customer sentiment,
--  how does each truck rank within its brand, and what is the
--  running total of reviews?"
--
-- Requirements:
--   1. CTE 'review_sentiment': Join TRUCK_REVIEWS to ORDER_HEADER (ORDER_ID)
--      to TRUCK (TRUCK_ID) to MENU (MENU_TYPE_ID). Score each English
--      review with SNOWFLAKE.CORTEX.SENTIMENT. Include TRUCK_BRAND_NAME.
--
--   2. CTE 'truck_summary': From review_sentiment, calculate per truck:
--      AVG sentiment, COUNT of reviews. Include TRUCK_BRAND_NAME.
--
--   3. Final SELECT: From truck_summary, add:
--      - RANK() OVER (PARTITION BY TRUCK_BRAND_NAME
--            ORDER BY AVG_SENTIMENT DESC) as BRAND_RANK
--      - SUM(REVIEW_COUNT) OVER (PARTITION BY TRUCK_BRAND_NAME
--            ORDER BY AVG_SENTIMENT DESC
--            ROWS UNBOUNDED PRECEDING) as RUNNING_REVIEW_COUNT
--      Filter to trucks with at least 3 reviews.
--      Order by TRUCK_BRAND_NAME, BRAND_RANK.
--
-- Tables: TB_101.RAW_SUPPORT.TRUCK_REVIEWS
--         TB_101.RAW_POS.ORDER_HEADER
--         TB_101.RAW_POS.TRUCK
--         TB_101.RAW_POS.MENU
-- Expected output columns: TRUCK_BRAND_NAME, TRUCK_ID, AVG_SENTIMENT,
--                          REVIEW_COUNT, BRAND_RANK, RUNNING_REVIEW_COUNT
--
-- Hint: This query may take time because of the AI function on many rows.
--       Add LIMIT 500 inside the first CTE to keep it fast while developing.
--       Once your logic works, you can widen the data set.
--       Remember: QUALIFY can simplify window function filtering if needed.
-- -----------------------------------------------------------------------------
-- YOUR SQL HERE:



-- =============================================================================
-- MODULE 7: BEST PRACTICES
-- =============================================================================

-- -----------------------------------------------------------------------------
-- Exercise 7.1 [Beginner]: Identify Expensive Queries
-- -----------------------------------------------------------------------------
-- Find the 10 most expensive queries run by your user in the last 7 days.
-- Show: query_id, first 80 chars of query_text, warehouse_name,
--       total_elapsed_time (in seconds), bytes_scanned (in GB),
--       partitions_scanned, partitions_total, and pruning percentage.
--
-- Table: SNOWFLAKE.ACCOUNT_USAGE.QUERY_HISTORY
-- Filter: USER_NAME = CURRENT_USER(), last 7 days, elapsed > 1 second
-- Order: total_elapsed_time DESC
-- Expected output columns: QUERY_ID, QUERY_PREVIEW, WAREHOUSE_NAME,
--                          ELAPSED_SECONDS, GB_SCANNED, PARTITIONS_SCANNED,
--                          PARTITIONS_TOTAL, PRUNING_PCT
--
-- Hint: Use DATEADD('day', -7, CURRENT_TIMESTAMP()) for the date filter.
--       BYTES_SCANNED / 1e9 gives GB. Pruning % = (1 - scanned/total) * 100.
--       Use NULLIF(PARTITIONS_TOTAL, 0) to avoid division by zero.
-- -----------------------------------------------------------------------------
-- YOUR SQL HERE:



-- -----------------------------------------------------------------------------
-- Exercise 7.2 [Intermediate]: Weekly Credit Cost Report
-- -----------------------------------------------------------------------------
-- Build a report showing daily credit usage by warehouse for the last 7 days.
-- Use a CTE to aggregate daily credits, then in the final SELECT add:
--   - A running total of credits per warehouse (window function)
--   - The percentage each day represents of that warehouse's total 7-day credits
--
-- Table: SNOWFLAKE.ACCOUNT_USAGE.WAREHOUSE_METERING_HISTORY
-- Filter: last 7 days
-- Expected output columns: WAREHOUSE_NAME, USAGE_DATE, DAILY_CREDITS,
--                          RUNNING_TOTAL, PCT_OF_TOTAL
-- Order: WAREHOUSE_NAME, USAGE_DATE
--
-- Hint: CTE for daily aggregation with DATE_TRUNC('day', START_TIME).
--       Running total: SUM(DAILY_CREDITS) OVER (PARTITION BY WAREHOUSE_NAME
--                      ORDER BY USAGE_DATE ROWS UNBOUNDED PRECEDING)
--       Pct: DAILY_CREDITS / SUM(DAILY_CREDITS) OVER (PARTITION BY WAREHOUSE_NAME) * 100
-- -----------------------------------------------------------------------------
-- YOUR SQL HERE:



-- =============================================================================
-- MODULE 8: SNOWFLAKE PLATFORM ADVANTAGES
-- =============================================================================

-- -----------------------------------------------------------------------------
-- Exercise 8.1 [Beginner]: Time Travel — Query Historical Data
-- -----------------------------------------------------------------------------
-- Query the TRUCK table as it existed 1 hour ago using Time Travel.
-- Compare the row count now vs 1 hour ago.
-- Show both counts in a single result set using UNION ALL.
--
-- Table: TB_101.RAW_POS.TRUCK
-- Expected output columns: TIME_POINT, ROW_COUNT
--
-- Hint: Use AT(OFFSET => -3600) for the historical query.
--       First SELECT: 'CURRENT' as TIME_POINT, COUNT(*) as ROW_COUNT
--       UNION ALL
--       Second SELECT: '1_HOUR_AGO' as TIME_POINT, COUNT(*) ...AT(OFFSET => -3600)
-- -----------------------------------------------------------------------------
-- YOUR SQL HERE:



-- -----------------------------------------------------------------------------
-- Exercise 8.2 [Intermediate]: Time Travel — Compare Data Across Time
-- -----------------------------------------------------------------------------
-- Write a query that compares the current MENU table with its version
-- from 2 hours ago. Show any rows where the SALE_PRICE_USD differs,
-- or rows that exist in one version but not the other.
--
-- Use a FULL OUTER JOIN between the current table and the AT(OFFSET) version,
-- joining on MENU_ID.
--
-- Table: TB_101.RAW_POS.MENU
-- Expected output columns: MENU_ID, CURRENT_PRICE, HISTORICAL_PRICE, CHANGE_TYPE
-- Where CHANGE_TYPE is 'PRICE_CHANGED', 'NEW_ROW', or 'DELETED_ROW'
--
-- Hint: FULL OUTER JOIN current c on c.MENU_ID = h.MENU_ID
--       Use CASE WHEN to classify: if historical is NULL → 'NEW_ROW',
--       if current is NULL → 'DELETED_ROW', if prices differ → 'PRICE_CHANGED'
--       Filter WHERE current price != historical price OR either side IS NULL.
-- -----------------------------------------------------------------------------
-- YOUR SQL HERE:



-- -----------------------------------------------------------------------------
-- Exercise 8.3 [Intermediate]: Query VARIANT / Semi-Structured Data
-- -----------------------------------------------------------------------------
-- The MENU table has a VARIANT column: MENU_ITEM_HEALTH_METRICS_OBJ.
-- Write a query that extracts from the nested JSON:
--   1. The menu item name
--   2. Whether the item is healthy (is_healthy_flag as BOOLEAN)
--   3. All individual ingredients (use LATERAL FLATTEN to expand the array)
--
-- Then aggregate: which ingredient appears in the most menu items?
-- Show the top 10 ingredients by frequency.
--
-- Table: TB_101.RAW_POS.MENU
-- Expected output columns: INGREDIENT, MENU_ITEM_COUNT
-- Order: MENU_ITEM_COUNT DESC
--
-- Hint: Path to ingredients:
--   MENU_ITEM_HEALTH_METRICS_OBJ:menu_item_health_metrics.ingredients
--   Use LATERAL FLATTEN(INPUT => ...) f, then f.VALUE::STRING as ingredient.
--   Use a CTE for the flatten, then GROUP BY ingredient in the final SELECT.
-- -----------------------------------------------------------------------------
-- YOUR SQL HERE:



-- -----------------------------------------------------------------------------
-- Exercise 8.4 [Advanced]: Zero-Copy Clone + Time Travel Analysis
-- -----------------------------------------------------------------------------
-- This is a conceptual exercise — write the SQL but review it with EXPLAIN
-- rather than executing (cloning large tables uses credits).
--
-- Write the DDL to:
--   1. Clone the ORDER_HEADER table as of 1 hour ago into
--      TB_101.ANALYTICS.ORDERS_SNAPSHOT
--   2. Write a query that compares the current ORDER_HEADER row count
--      to the cloned snapshot row count
--   3. Write a query to find any ORDER_IDs that exist in the current table
--      but not in the snapshot (new orders in the last hour) using
--      a LEFT JOIN anti-pattern
--
-- Tables: TB_101.RAW_POS.ORDER_HEADER, TB_101.ANALYTICS.ORDERS_SNAPSHOT
-- Expected: 3 SQL statements (clone DDL, count comparison, anti-join)
--
-- Hint: CREATE OR REPLACE TABLE ... CLONE ... AT(OFFSET => -3600);
--       Use UNION ALL for count comparison.
--       Anti-join: LEFT JOIN snapshot ON ORDER_ID WHERE snapshot.ORDER_ID IS NULL.
-- -----------------------------------------------------------------------------
-- YOUR SQL HERE:



/***********************************************************************
 * END OF LESSON 2 EXERCISES
 *
 * Next steps:
 *   - Check scripts/lesson_02_answer_key.sql to compare your solutions
 *   - Experiment with different LIMIT values on large table queries
 *   - Try the Query Profile in Snowsight to visualize execution plans
 *   - Explore SNOWFLAKE.CORTEX functions with your own prompts
 *   - Try Cortex Code: cortex --connection tspann1
 *   - Explore your data with #TB_101.RAW_POS.ORDER_HEADER in CoCo
 *   - Build a semantic view with $semantic-view in CoCo
 ***********************************************************************/
