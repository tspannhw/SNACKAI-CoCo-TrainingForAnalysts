/*****************************************************************************
 *  LESSON 2 — VALIDATION TEST SUITE
 *  ==================================
 *  Automated checks to verify the training environment is correctly set up
 *  and all exercise data is accessible.
 *
 *  Run this BEFORE the training session to confirm everything works.
 *  Every query should return results; any empty result or error indicates
 *  a setup issue that must be resolved before students begin.
 *
 *  Warehouse: SNOWFLAKE_LEARNING_WH
 *  Connection: tspann1
 *  Last validated: 2026-04-23
 *****************************************************************************/

USE WAREHOUSE SNOWFLAKE_LEARNING_WH;


-- ============================================================================
-- TEST 1: Warehouse exists and is accessible
-- Expected: SNOWFLAKE_LEARNING_WH appears in results
-- ============================================================================
SHOW WAREHOUSES LIKE 'SNOWFLAKE_LEARNING_WH';

SELECT "name", "size", "state", "auto_suspend"
FROM TABLE(RESULT_SCAN(LAST_QUERY_ID()))
WHERE "name" = 'SNOWFLAKE_LEARNING_WH';


-- ============================================================================
-- TEST 2: All required tables exist and have expected row counts
-- Expected: 6 rows, all with row counts > 0
-- ============================================================================
SELECT 'TB_101.RAW_POS.ORDER_HEADER' AS table_name, COUNT(*) AS row_count,
       CASE WHEN COUNT(*) > 200000000 THEN 'PASS' ELSE 'FAIL' END AS status
FROM TB_101.RAW_POS.ORDER_HEADER
UNION ALL
SELECT 'TB_101.RAW_POS.TRUCK', COUNT(*),
       CASE WHEN COUNT(*) >= 450 THEN 'PASS' ELSE 'FAIL' END
FROM TB_101.RAW_POS.TRUCK
UNION ALL
SELECT 'TB_101.RAW_POS.MENU', COUNT(*),
       CASE WHEN COUNT(*) >= 100 THEN 'PASS' ELSE 'FAIL' END
FROM TB_101.RAW_POS.MENU
UNION ALL
SELECT 'TB_101.RAW_POS.LOCATION', COUNT(*),
       CASE WHEN COUNT(*) > 10000 THEN 'PASS' ELSE 'FAIL' END
FROM TB_101.RAW_POS.LOCATION
UNION ALL
SELECT 'TB_101.RAW_CUSTOMER.CUSTOMER_LOYALTY', COUNT(*),
       CASE WHEN COUNT(*) > 200000 THEN 'PASS' ELSE 'FAIL' END
FROM TB_101.RAW_CUSTOMER.CUSTOMER_LOYALTY
UNION ALL
SELECT 'TB_101.RAW_SUPPORT.TRUCK_REVIEWS', COUNT(*),
       CASE WHEN COUNT(*) > 100000 THEN 'PASS' ELSE 'FAIL' END
FROM TB_101.RAW_SUPPORT.TRUCK_REVIEWS;


-- ============================================================================
-- TEST 3: TRUCK_REVIEWS has English reviews with expected language codes
-- Expected: 'en' language exists with significant count
-- ============================================================================
SELECT LANGUAGE, COUNT(*) AS review_count
FROM TB_101.RAW_SUPPORT.TRUCK_REVIEWS
GROUP BY LANGUAGE
ORDER BY review_count DESC;


-- ============================================================================
-- TEST 4: Cortex AI SENTIMENT function works
-- Expected: 1 row with a numeric sentiment score between -1 and 1
-- ============================================================================
SELECT SNOWFLAKE.CORTEX.SENTIMENT('The food was absolutely delicious and the service was fast!') AS test_sentiment,
       CASE
           WHEN test_sentiment BETWEEN -1 AND 1 THEN 'PASS'
           ELSE 'FAIL'
       END AS status;


-- ============================================================================
-- TEST 5: Cortex AI COMPLETE function works with snowflake-arctic
-- Expected: 1 row with a non-empty text response
-- ============================================================================
SELECT TRIM(SNOWFLAKE.CORTEX.COMPLETE('snowflake-arctic', 'Say hello in exactly three words')) AS test_complete,
       CASE
           WHEN LENGTH(test_complete) > 0 THEN 'PASS'
           ELSE 'FAIL'
       END AS status;


-- ============================================================================
-- TEST 6: Cortex AI TRANSLATE function works
-- Expected: 1 row with English translation
-- ============================================================================
SELECT SNOWFLAKE.CORTEX.TRANSLATE('La comida estuvo deliciosa', 'es', 'en') AS test_translate,
       CASE
           WHEN LENGTH(test_translate) > 0 THEN 'PASS'
           ELSE 'FAIL'
       END AS status;


-- ============================================================================
-- TEST 7: EXTRACT_ANSWER function works
-- Expected: 1 row with extracted answer
-- ============================================================================
SELECT SNOWFLAKE.CORTEX.EXTRACT_ANSWER(
         'I ordered the pepperoni pizza and it was amazing. The crust was crispy.',
         'What food did the customer order?'
       ) AS test_extract,
       CASE
           WHEN test_extract IS NOT NULL THEN 'PASS'
           ELSE 'FAIL'
       END AS status;


-- ============================================================================
-- TEST 8: JOIN chain works (ORDER_HEADER → TRUCK → MENU brand lookup)
-- Expected: Rows with truck_brand_name populated
-- ============================================================================
WITH brand_lookup AS (
    SELECT DISTINCT menu_type_id, truck_brand_name
    FROM TB_101.RAW_POS.MENU
)
SELECT t.TRUCK_ID, bl.truck_brand_name, COUNT(*) AS order_count
FROM TB_101.RAW_POS.ORDER_HEADER oh
INNER JOIN TB_101.RAW_POS.TRUCK t ON oh.truck_id = t.truck_id
INNER JOIN brand_lookup bl ON t.menu_type_id = bl.menu_type_id
WHERE oh.ORDER_TS >= '2022-01-01' AND oh.ORDER_TS < '2022-01-02'
GROUP BY t.TRUCK_ID, bl.truck_brand_name
ORDER BY order_count DESC
LIMIT 5;


-- ============================================================================
-- TEST 9: ACCOUNT_USAGE views are accessible
-- Expected: At least 1 row from WAREHOUSE_METERING_HISTORY
-- ============================================================================
SELECT COUNT(*) AS metering_rows,
       CASE WHEN COUNT(*) > 0 THEN 'PASS' ELSE 'FAIL' END AS status
FROM SNOWFLAKE.ACCOUNT_USAGE.WAREHOUSE_METERING_HISTORY
WHERE START_TIME >= DATEADD('day', -30, CURRENT_TIMESTAMP());


-- ============================================================================
-- TEST 10: QUERY_HISTORY is accessible for current user
-- Expected: At least 1 row
-- ============================================================================
SELECT COUNT(*) AS history_rows,
       CASE WHEN COUNT(*) > 0 THEN 'PASS' ELSE 'FAIL' END AS status
FROM SNOWFLAKE.ACCOUNT_USAGE.QUERY_HISTORY
WHERE USER_NAME = CURRENT_USER()
  AND START_TIME >= DATEADD('day', -1, CURRENT_TIMESTAMP());


-- ============================================================================
-- TEST 11: QUALIFY with ROW_NUMBER compiles and runs
-- Expected: One truck per city with highest revenue
-- ============================================================================
SELECT t.PRIMARY_CITY, t.TRUCK_ID, SUM(oh.ORDER_TOTAL) AS total_revenue,
       ROW_NUMBER() OVER (PARTITION BY t.PRIMARY_CITY ORDER BY SUM(oh.ORDER_TOTAL) DESC) AS rn
FROM TB_101.RAW_POS.ORDER_HEADER oh
JOIN TB_101.RAW_POS.TRUCK t ON oh.TRUCK_ID = t.TRUCK_ID
WHERE oh.ORDER_TS >= '2022-01-01' AND oh.ORDER_TS < '2022-01-02'
GROUP BY t.PRIMARY_CITY, t.TRUCK_ID
QUALIFY rn = 1
ORDER BY total_revenue DESC
LIMIT 5;


-- ============================================================================
-- TEST 12: LEFT JOIN anti-pattern works (customers with no orders)
-- Expected: Query runs without error (may return 0 or more rows)
-- ============================================================================
SELECT cl.CUSTOMER_ID, cl.FIRST_NAME, cl.LAST_NAME
FROM TB_101.RAW_CUSTOMER.CUSTOMER_LOYALTY cl
LEFT JOIN TB_101.RAW_POS.ORDER_HEADER oh ON cl.CUSTOMER_ID = oh.CUSTOMER_ID
WHERE oh.ORDER_ID IS NULL
LIMIT 5;


/*****************************************************************************
 *  VALIDATION SUMMARY
 *  ==================
 *  If all 12 tests return results with PASS status, the environment is
 *  ready for the training session.
 *
 *  Common issues:
 *  - "Object does not exist": Check database/schema permissions
 *  - "Warehouse does not exist": Confirm SNOWFLAKE_LEARNING_WH is created
 *  - AI function errors: Check Cortex AI is enabled for the account
 *  - ACCOUNT_USAGE empty: Views have up to 45-minute latency
 *****************************************************************************/
