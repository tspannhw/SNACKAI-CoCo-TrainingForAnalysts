# Snowflake for Modern Analytics — Lesson 2

**Warehouses, Queries, AI Functions & Advanced SQL**

**Author:** Timothy Spann, Senior Solution Engineer / Data Engineer
**Dataset:** TastyBytes (TB_101) — 248M+ orders, 124K reviews, 450 trucks, 15 food brands
**Supplemental Dataset:** SNOWFLAKE_SAMPLE_DATA.TPCH_SF1 — 6M line items, 1.5M orders
**Level:** Intermediate — for experienced analysts new to Snowflake

---

## Table of Contents

1. [Prerequisites & Setup](#prerequisites--setup)
2. [Module 1: Warehouses](#module-1-warehouses)
3. [Module 2: Queries](#module-2-queries)
4. [Module 3: AI Functions](#module-3-ai-functions)
5. [Module 4: Advanced SQL](#module-4-advanced-sql)
6. [Exercises](#exercises)
7. [Cortex Code Activities](#cortex-code-activities)
8. [Module 5: Snowsight, Workspaces & Notebooks](#module-5-snowsight-workspaces--notebooks)
9. [Module 6: Cortex Code CLI](#module-6-cortex-code-cli)
10. [Module 7: Best Practices for Snowflake Analytics](#module-7-best-practices-for-snowflake-analytics)
11. [Module 8: Snowflake Platform Advantages](#module-8-snowflake-platform-advantages)
12. [Appendix](#appendix)

---

## Prerequisites & Setup

Before starting this lesson, confirm the following:

- **Snowflake account access** — Log in to [Snowsight](https://app.snowflake.com) (the web UI)
- **Role** — You should be using a role that has access to `TB_101` and `SNOWFLAKE_SAMPLE_DATA`
- **Warehouse** — `SNOWFLAKE_LEARNING_WH` must be available to your role

### Set Your Session Context

Run this at the start of every session:

```sql
USE WAREHOUSE SNOWFLAKE_LEARNING_WH;
USE DATABASE TB_101;
USE SCHEMA RAW_POS;
```

### Verify Your Setup

```sql
-- Confirm your active context
SELECT CURRENT_WAREHOUSE(), CURRENT_DATABASE(), CURRENT_SCHEMA(), CURRENT_ROLE();
```

You should see `SNOWFLAKE_LEARNING_WH`, `TB_101`, `RAW_POS`, and your role name.

### Explore What's Available

```sql
-- List all schemas in TastyBytes
SHOW SCHEMAS IN DATABASE TB_101;

-- List tables in the point-of-sale schema
SHOW TABLES IN SCHEMA TB_101.RAW_POS;

-- Quick row counts
SELECT 'ORDER_HEADER' AS table_name, COUNT(*) AS row_count FROM TB_101.RAW_POS.ORDER_HEADER
UNION ALL
SELECT 'TRUCK_REVIEWS', COUNT(*) FROM TB_101.RAW_SUPPORT.TRUCK_REVIEWS
UNION ALL
SELECT 'CUSTOMER_LOYALTY', COUNT(*) FROM TB_101.RAW_CUSTOMER.CUSTOMER_LOYALTY
UNION ALL
SELECT 'MENU', COUNT(*) FROM TB_101.RAW_POS.MENU;
```

Expected output:

| table_name       | row_count   |
|------------------|-------------|
| ORDER_HEADER     | 248,201,269 |
| TRUCK_REVIEWS    | 124,593     |
| CUSTOMER_LOYALTY | 222,540     |
| MENU             | 100         |

---

## Module 1: Warehouses

### What Is a Warehouse?

In Snowflake, a **warehouse** is a **compute cluster** — a group of virtual machines that execute your queries. It is completely separate from your data storage.

```
┌─────────────────────────────────────────────────────────┐
│                    SNOWFLAKE ARCHITECTURE                │
│                                                         │
│  ┌──────────┐  ┌──────────┐  ┌──────────┐              │
│  │ INGEST   │  │ ANALYTICS│  │    AI     │  ← Warehouses│
│  │ WH (XS)  │  │ WH (M)   │  │ WH (L)   │    (Compute) │
│  └────┬─────┘  └────┬─────┘  └────┬─────┘              │
│       │              │              │                    │
│  ─────┴──────────────┴──────────────┴─────  ← Services  │
│                                                Layer     │
│  ┌────────────────────────────────────────┐             │
│  │         CLOUD STORAGE (S3/Azure/GCS)   │  ← Storage  │
│  │    Micro-partitions (columnar, compressed)│           │
│  └────────────────────────────────────────┘             │
└─────────────────────────────────────────────────────────┘
```

**Key concept:** You can scale compute up/down/out independently of storage. Running a bigger warehouse does NOT change your data — it just throws more CPUs at the problem.

### Warehouse Sizes

Warehouses follow a **doubling rule** — each size up doubles the compute and cost:

| Size      | Credits/Hour | Servers | Use Case                          |
|-----------|-------------|---------|-----------------------------------|
| X-Small   | 1           | 1       | Development, light queries        |
| Small     | 2           | 2       | Single-user analytics             |
| Medium    | 4           | 4       | Team analytics, BI dashboards     |
| Large     | 8           | 8       | Complex transforms, large JOINs   |
| X-Large   | 16          | 16      | Heavy ETL, data science           |
| 2X-Large  | 32          | 32      | Large-scale processing            |
| 3X-Large  | 64          | 64      | Very large workloads              |
| 4X-Large  | 128         | 128     | Enterprise-scale processing       |
| 5X-Large  | 256         | 256     | Massive parallel processing       |
| 6X-Large  | 512         | 512     | Maximum single-cluster compute    |

**Rule of thumb:** Start with X-Small. Only scale up if queries are too slow. Doubling the warehouse size roughly halves the execution time for compute-bound queries.

### Auto-Suspend and Auto-Resume

Warehouses bill **per-second** (60-second minimum). When nobody is querying, you want the warehouse **suspended** (off) to stop burning credits.

```sql
-- Create a warehouse with auto-suspend after 5 minutes of idle
CREATE OR REPLACE WAREHOUSE ANALYST_DEMO_WH
    WAREHOUSE_SIZE = 'X-SMALL'
    AUTO_SUSPEND = 300          -- seconds (5 minutes)
    AUTO_RESUME = TRUE          -- starts automatically on next query
    INITIALLY_SUSPENDED = TRUE  -- don't start until first query
    COMMENT = 'Demo warehouse for Lesson 2';
```

- **AUTO_SUSPEND = 300** — Suspends after 300 seconds (5 min) of no queries
- **AUTO_RESUME = TRUE** — Automatically starts when a query arrives (adds ~1-2s latency)

**Best practice:** Set `AUTO_SUSPEND` between 60–300 seconds. For dashboards with frequent queries, use 300. For ad-hoc dev work, use 60.

### Multi-Cluster Warehouses

When many users hit the same warehouse simultaneously, queries queue up. Multi-cluster warehouses solve this by **scaling out** — adding identical clusters to handle the load:

```sql
CREATE OR REPLACE WAREHOUSE DASHBOARD_WH
    WAREHOUSE_SIZE = 'SMALL'
    MIN_CLUSTER_COUNT = 1       -- start with 1 cluster
    MAX_CLUSTER_COUNT = 4       -- scale up to 4 clusters
    SCALING_POLICY = 'STANDARD' -- add clusters aggressively
    AUTO_SUSPEND = 120
    AUTO_RESUME = TRUE;
```

```
  SCALING POLICIES
  ────────────────
  STANDARD: Adds a cluster as soon as a query queues.
            Best for: dashboards, user-facing apps.
            Trade-off: Higher cost, lower latency.

  ECONOMY:  Waits until the queue is sustained (~6 minutes).
            Best for: batch jobs, internal analytics.
            Trade-off: Lower cost, may queue briefly.
```

### Resource Monitors for Cost Governance

Resource monitors set **spending limits** on warehouses:

```sql
-- Create a monitor that warns at 75% and suspends at 100% of 50 credits
CREATE OR REPLACE RESOURCE MONITOR analyst_monitor
    WITH
        CREDIT_QUOTA = 50
        FREQUENCY = MONTHLY
        START_TIMESTAMP = IMMEDIATELY
    TRIGGERS
        ON 75 PERCENT DO NOTIFY          -- email alert at 75%
        ON 100 PERCENT DO SUSPEND        -- stop warehouse at 100%
        ON 110 PERCENT DO SUSPEND_IMMEDIATE; -- kill running queries at 110%
```

```sql
-- Attach the monitor to a warehouse
ALTER WAREHOUSE ANALYST_DEMO_WH SET RESOURCE_MONITOR = analyst_monitor;
```

### Warehouse Strategy Pattern

Production Snowflake accounts separate workloads into dedicated warehouses:

```
┌─────────────────────────────────────────────────┐
│             WAREHOUSE STRATEGY                   │
│                                                  │
│  INGEST_WH (XS)      ← Snowpipe, streaming      │
│  TRANSFORM_WH (M)    ← dbt, stored procedures   │
│  ANALYTICS_WH (S)    ← Analysts, ad-hoc SQL      │
│  DASHBOARD_WH (S-M)  ← Streamlit, BI tools      │
│  AI_WH (L)           ← Cortex AI functions       │
│  DEV_WH (XS)         ← Development, testing      │
└─────────────────────────────────────────────────┘
```

**Why separate?** Isolation. A runaway ETL job on `TRANSFORM_WH` won't slow down your CEO's dashboard on `DASHBOARD_WH`.

### Inspect Your Account's Warehouses

```sql
-- See all warehouses you have access to
SHOW WAREHOUSES;
```

### Monitor Credit Usage

```sql
-- Credit consumption by warehouse over the last 7 days
SELECT
    WAREHOUSE_NAME,
    ROUND(SUM(CREDITS_USED), 2)              AS total_credits,
    ROUND(SUM(CREDITS_USED_COMPUTE), 2)      AS compute_credits,
    ROUND(SUM(CREDITS_USED_CLOUD_SERVICES), 2) AS cloud_credits,
    COUNT(*)                                   AS metering_intervals
FROM SNOWFLAKE.ACCOUNT_USAGE.WAREHOUSE_METERING_HISTORY
WHERE START_TIME >= DATEADD('day', -7, CURRENT_TIMESTAMP())
GROUP BY WAREHOUSE_NAME
ORDER BY total_credits DESC;
```

```sql
-- Hourly credit trend for a specific warehouse
SELECT
    DATE_TRUNC('hour', START_TIME) AS hour,
    ROUND(SUM(CREDITS_USED), 2)   AS credits
FROM SNOWFLAKE.ACCOUNT_USAGE.WAREHOUSE_METERING_HISTORY
WHERE WAREHOUSE_NAME = 'SNOWFLAKE_LEARNING_WH'
  AND START_TIME >= DATEADD('day', -3, CURRENT_TIMESTAMP())
GROUP BY 1
ORDER BY 1;
```

### Warehouse Best Practices Summary

| Practice                         | Why                                           |
|----------------------------------|-----------------------------------------------|
| Always set AUTO_SUSPEND          | Idle warehouses burn credits for nothing       |
| Start with X-Small for dev       | You can always scale up; you can't un-spend    |
| Use separate warehouses per workload | Isolation prevents noisy-neighbor issues    |
| Set resource monitors            | Hard stop before budget overruns               |
| Monitor WAREHOUSE_METERING_HISTORY | Know where credits go before the bill arrives |
| Prefer STANDARD scaling for user-facing | Users shouldn't wait in queues            |

---

## Module 2: Queries

### How Queries Execute

When you run a SQL statement, Snowflake follows this path:

```
┌──────────────┐    ┌──────────────┐    ┌──────────────┐
│   CLOUD      │    │  VIRTUAL     │    │   CLOUD      │
│   SERVICES   │───▶│  WAREHOUSE   │───▶│   STORAGE    │
│              │    │  (Compute)   │    │  (Data)      │
│ • Parse SQL  │    │ • Execute    │    │ • Micro-     │
│ • Optimize   │    │ • Filter     │    │   partitions │
│ • Compile    │    │ • Aggregate  │    │ • Columnar   │
│ • Check cache│    │ • JOIN       │    │ • Compressed │
└──────────────┘    └──────────────┘    └──────────────┘
```

1. **Cloud Services** parses, optimizes, and compiles your SQL
2. If the result cache has the answer, it returns immediately (free)
3. Otherwise, the **warehouse** reads micro-partitions from **cloud storage**
4. The warehouse processes the data and returns results

### Micro-Partitions and Columnar Storage

Snowflake stores data in **micro-partitions** — immutable, compressed, columnar files of 50–500 MB each.

```
  TABLE: ORDER_HEADER (248M rows)
  ─────────────────────────────────
  ┌─────────┐ ┌─────────┐ ┌─────────┐
  │ Part 1  │ │ Part 2  │ │ Part N  │  ← Thousands of
  │ ~16M    │ │ ~16M    │ │ ~16M    │    micro-partitions
  │ rows    │ │ rows    │ │ rows    │
  │ [cols]  │ │ [cols]  │ │ [cols]  │
  └─────────┘ └─────────┘ └─────────┘

  Inside each partition:
  ┌──────────┬──────────┬──────────┐
  │ ORDER_ID │ ORDER_TS │ ORDER_   │  ← Columns stored
  │ (NUMBER) │ (TS_NTZ) │ AMOUNT   │    separately
  │ min: 100 │ min: ... │ min: 1.5 │  ← Metadata tracks
  │ max: 9999│ max: ... │ max: 450 │    min/max per col
  └──────────┴──────────┴──────────┘
```

**Why it matters:** Snowflake only reads the columns and partitions it needs. A query on `ORDER_AMOUNT` with a `WHERE ORDER_TS > '2023-01-01'` skips partitions where `max(ORDER_TS) < '2023-01-01'` and never reads `CUSTOMER_ID`, `DISCOUNT_ID`, etc.

### The Three-Layer Cache

Snowflake has three caching layers. Understanding them saves credits and time:

```
  CACHE HIERARCHY (checked in order)
  ───────────────────────────────────
  1. RESULT CACHE          ← Exact same query + same data = instant
     • FREE (no warehouse needed)
     • Persists 24 hours
     • Invalidated if underlying data changes

  2. LOCAL DISK CACHE       ← Warehouse SSD stores recently read partitions
     • Warehouse must be running (same size)
     • Faster than reading from cloud storage
     • Lost when warehouse suspends

  3. REMOTE DISK CACHE      ← Cloud storage (S3/Azure/GCS)
     • Always available
     • Slowest layer
     • Compressed columnar reads
```

**Demo — see the result cache in action:**

```sql
-- First run: warehouse does the work (note execution time)
SELECT
    TRUCK_ID,
    COUNT(*)       AS order_count,
    SUM(ORDER_TOTAL) AS total_revenue
FROM TB_101.RAW_POS.ORDER_HEADER
WHERE ORDER_TS >= '2022-01-01'
GROUP BY TRUCK_ID
ORDER BY total_revenue DESC
LIMIT 20;

-- Second run (IMMEDIATELY after): result cache returns instantly
-- Run the exact same query — check the Query Profile, it should say "QUERY RESULT REUSE"
SELECT
    TRUCK_ID,
    COUNT(*)       AS order_count,
    SUM(ORDER_TOTAL) AS total_revenue
FROM TB_101.RAW_POS.ORDER_HEADER
WHERE ORDER_TS >= '2022-01-01'
GROUP BY TRUCK_ID
ORDER BY total_revenue DESC
LIMIT 20;
```

### Partition Pruning

Partition pruning is Snowflake's most important optimization. Filters on well-ordered columns (like dates) let Snowflake skip entire partitions:

```sql
-- BAD: Full table scan — reads all 248M rows
SELECT COUNT(*) FROM TB_101.RAW_POS.ORDER_HEADER;

-- GOOD: Pruned scan — reads only partitions for one month
SELECT COUNT(*)
FROM TB_101.RAW_POS.ORDER_HEADER
WHERE ORDER_TS BETWEEN '2022-06-01' AND '2022-06-30';
```

Check the **Query Profile** for both queries. Look for:
- **Partitions scanned** vs **Partitions total** — the ratio tells you pruning efficiency
- A well-pruned query might scan 200 of 15,000 partitions (98.7% pruned)

### EXPLAIN — Read Before You Run

Before running an expensive query, use `EXPLAIN` to see the execution plan:

```sql
EXPLAIN
SELECT
    oh.TRUCK_ID,
    t.MAKE,
    t.MODEL,
    COUNT(*) AS order_count
FROM TB_101.RAW_POS.ORDER_HEADER oh
JOIN TB_101.RAW_POS.TRUCK t ON oh.TRUCK_ID = t.TRUCK_ID
WHERE oh.ORDER_TS >= '2022-01-01'
GROUP BY oh.TRUCK_ID, t.MAKE, t.MODEL
ORDER BY order_count DESC;
```

The output shows you the execution tree — table scans, filters, JOINs, aggregations, and sorts — without actually running the query.

### Query Profile in Snowsight

After running a query:

1. Click the **Query ID** in the results panel
2. Select the **Profile** tab
3. You see a **visual DAG** (directed acyclic graph) of execution steps

Key things to look for:
- **TableScan** nodes — how many partitions scanned vs total?
- **Filter** nodes — are they pushing down to the scan?
- **JoinFilter** nodes — is the join strategy hash, merge, or nested loop?
- **Spillage** — any node spilling to local/remote disk means the warehouse may be too small

### Query History for Self-Diagnosis

```sql
-- Your most expensive queries in the last 24 hours
SELECT
    QUERY_ID,
    QUERY_TEXT,
    WAREHOUSE_NAME,
    EXECUTION_STATUS,
    TOTAL_ELAPSED_TIME / 1000     AS elapsed_seconds,
    BYTES_SCANNED / 1e9           AS gb_scanned,
    ROWS_PRODUCED,
    PARTITIONS_SCANNED,
    PARTITIONS_TOTAL,
    ROUND(
        (1 - PARTITIONS_SCANNED / NULLIF(PARTITIONS_TOTAL, 0)) * 100, 1
    ) AS pruning_pct
FROM SNOWFLAKE.ACCOUNT_USAGE.QUERY_HISTORY
WHERE USER_NAME = CURRENT_USER()
  AND START_TIME >= DATEADD('hour', -24, CURRENT_TIMESTAMP())
  AND TOTAL_ELAPSED_TIME > 5000  -- longer than 5 seconds
ORDER BY TOTAL_ELAPSED_TIME DESC
LIMIT 10;
```

### Query Best Practices

| Practice                         | Why                                             |
|----------------------------------|--------------------------------------------------|
| Filter early with WHERE          | Reduces data before JOINs and aggregations       |
| SELECT specific columns          | Avoids reading unnecessary columnar data          |
| Use LIMIT for exploration        | Don't scan 248M rows to see what data looks like |
| Leverage result cache            | Re-run the same query = free                     |
| Check Query Profile              | Find bottlenecks before optimizing blindly        |
| Avoid SELECT *                   | Forces reading every column from storage          |
| Put filters on date columns      | Natural partition pruning (dates are well-ordered)|

### Example: Filtered vs Unfiltered Comparison

```sql
-- SLOW: No filter, scans entire 248M-row table
SELECT
    DATE_TRUNC('month', ORDER_TS)  AS order_month,
    COUNT(*)                        AS order_count,
    SUM(ORDER_TOTAL)               AS revenue
FROM TB_101.RAW_POS.ORDER_HEADER
GROUP BY 1
ORDER BY 1;

-- FAST: Filter to 2022 only — prunes most partitions
SELECT
    DATE_TRUNC('month', ORDER_TS)  AS order_month,
    COUNT(*)                        AS order_count,
    SUM(ORDER_TOTAL)               AS revenue
FROM TB_101.RAW_POS.ORDER_HEADER
WHERE ORDER_TS >= '2022-01-01'
  AND ORDER_TS <  '2023-01-01'
GROUP BY 1
ORDER BY 1;
```

Run both, then compare in Query Profile:
- Partitions scanned
- Bytes scanned
- Elapsed time

---

## Module 3: AI Functions

### Overview

Snowflake Cortex AI lets you run **large language models (LLMs) directly inside Snowflake SQL**. No data leaves Snowflake. No external APIs. No infrastructure to manage. Just SQL.

```
  TRADITIONAL ML PIPELINE              SNOWFLAKE CORTEX AI
  ─────────────────────                ──────────────────────
  Data → Export → API → Model →        Data → SQL Function → Result
  Result → Import → Analysis           (all inside Snowflake)
                                       
  5 steps, data movement               1 step, zero data movement
```

All AI functions live under `SNOWFLAKE.CORTEX.*` and work on text columns.

### Our Review Dataset

We'll use the TastyBytes truck reviews — 124,593 real customer reviews across multiple languages:

```sql
-- Explore the reviews
SELECT
    ORDER_ID,
    LANGUAGE,
    SOURCE,
    LEFT(REVIEW, 100) AS review_preview
FROM TB_101.RAW_SUPPORT.TRUCK_REVIEWS
LIMIT 10;
```

### SENTIMENT — Detect Positive/Negative Tone

Returns a score from **-1** (very negative) to **+1** (very positive):

```sql
-- Sentiment on a few reviews (use LIMIT to control costs)
SELECT
    REVIEW_ID,
    LEFT(REVIEW, 80)                       AS review_preview,
    SNOWFLAKE.CORTEX.SENTIMENT(REVIEW)     AS sentiment_score
FROM TB_101.RAW_SUPPORT.TRUCK_REVIEWS
WHERE LANGUAGE = 'en'
LIMIT 10;
```

**Aggregate sentiment by source:**

```sql
SELECT
    SOURCE,
    COUNT(*)                                            AS review_count,
    ROUND(AVG(SNOWFLAKE.CORTEX.SENTIMENT(REVIEW)), 3)  AS avg_sentiment
FROM TB_101.RAW_SUPPORT.TRUCK_REVIEWS
WHERE LANGUAGE = 'en'
LIMIT 500;  -- limit total rows processed for cost control
```

### COMPLETE — Free-Form LLM Prompts

Call any supported model with a custom prompt. **Always prefer the smallest, cheapest model that meets your needs.**

| Model                | Speed   | Cost    | Best For                        |
|----------------------|---------|---------|----------------------------------|
| snowflake-arctic     | Fastest | Lowest  | Simple extraction, classification|
| llama3.1-70b         | Fast    | Low     | General text tasks               |
| mistral-large2       | Medium  | Medium  | Nuanced analysis                 |
| claude-3-5-haiku     | Medium  | Higher  | Complex reasoning, long text     |

```sql
-- Extract the main complaint from a review (cheapest model first)
SELECT
    REVIEW_ID,
    LEFT(REVIEW, 80) AS review_preview,
    SNOWFLAKE.CORTEX.COMPLETE(
        'llama3.1-70b',
        'Extract the single main complaint from this food truck review in 10 words or less: '
        || REVIEW
    ) AS main_complaint
FROM TB_101.RAW_SUPPORT.TRUCK_REVIEWS
WHERE LANGUAGE = 'en'
LIMIT 5;
```

```sql
-- Generate a one-sentence response to a negative review
SELECT
    REVIEW_ID,
    SNOWFLAKE.CORTEX.COMPLETE(
        'llama3.1-70b',
        'You are a customer service manager for a food truck company. '
        || 'Write a brief, empathetic one-sentence response to this review: '
        || REVIEW
    ) AS suggested_response
FROM TB_101.RAW_SUPPORT.TRUCK_REVIEWS
WHERE LANGUAGE = 'en'
  AND SNOWFLAKE.CORTEX.SENTIMENT(REVIEW) < -0.5
LIMIT 5;
```

### TRANSLATE — Language Translation

```sql
-- Translate non-English reviews to English
SELECT
    REVIEW_ID,
    LANGUAGE                                                   AS original_lang,
    LEFT(REVIEW, 60)                                          AS original_preview,
    LEFT(SNOWFLAKE.CORTEX.TRANSLATE(REVIEW, LANGUAGE, 'en'), 60) AS english_preview
FROM TB_101.RAW_SUPPORT.TRUCK_REVIEWS
WHERE LANGUAGE != 'en'
LIMIT 5;
```

### SUMMARIZE — Text Summarization

```sql
-- Summarize long reviews into a single sentence
SELECT
    REVIEW_ID,
    LENGTH(REVIEW)                              AS original_length,
    SNOWFLAKE.CORTEX.SUMMARIZE(REVIEW)         AS summary
FROM TB_101.RAW_SUPPORT.TRUCK_REVIEWS
WHERE LANGUAGE = 'en'
  AND LENGTH(REVIEW) > 300  -- only long reviews
LIMIT 5;
```

### EXTRACT_ANSWER — Question Answering Over Text

```sql
-- Ask specific questions about each review
SELECT
    REVIEW_ID,
    SNOWFLAKE.CORTEX.EXTRACT_ANSWER(
        REVIEW,
        'What food item did the customer order?'
    ) AS food_mentioned
FROM TB_101.RAW_SUPPORT.TRUCK_REVIEWS
WHERE LANGUAGE = 'en'
LIMIT 5;
```

### CLASSIFY_TEXT — Text Classification

```sql
-- Classify reviews into categories
SELECT
    REVIEW_ID,
    LEFT(REVIEW, 60) AS review_preview,
    SNOWFLAKE.CORTEX.CLASSIFY_TEXT(
        REVIEW,
        ['Food Quality', 'Service', 'Cleanliness', 'Price', 'Wait Time']
    ) AS category
FROM TB_101.RAW_SUPPORT.TRUCK_REVIEWS
WHERE LANGUAGE = 'en'
LIMIT 10;
```

### Combining AI Functions with SQL

This is where it gets powerful — AI functions are just SQL functions, so they compose with GROUP BY, JOINs, CTEs, etc.

```sql
-- Sentiment analysis per truck brand
-- NOTE: TRUCK_BRAND_NAME lives in MENU, not TRUCK.
-- Join path: TRUCK.MENU_TYPE_ID → MENU.MENU_TYPE_ID
-- Use DISTINCT on brand to avoid fanout (MENU has multiple items per type).
WITH truck_brands AS (
    -- De-duplicate: one row per TRUCK_ID → TRUCK_BRAND_NAME
    SELECT DISTINCT
        t.TRUCK_ID,
        m.TRUCK_BRAND_NAME
    FROM TB_101.RAW_POS.TRUCK t
    JOIN TB_101.RAW_POS.MENU m
        ON t.MENU_TYPE_ID = m.MENU_TYPE_ID
),
review_sentiments AS (
    SELECT
        oh.TRUCK_ID,
        tr.REVIEW_ID,
        tr.REVIEW,
        SNOWFLAKE.CORTEX.SENTIMENT(tr.REVIEW) AS sentiment
    FROM TB_101.RAW_SUPPORT.TRUCK_REVIEWS tr
    JOIN TB_101.RAW_POS.ORDER_HEADER oh
        ON tr.ORDER_ID = oh.ORDER_ID
    WHERE tr.LANGUAGE = 'en'
    LIMIT 1000  -- cost control
),
brand_sentiment AS (
    SELECT
        tb.TRUCK_BRAND_NAME,
        COUNT(*)                        AS review_count,
        ROUND(AVG(rs.sentiment), 3)     AS avg_sentiment,
        MIN(rs.sentiment)               AS worst_sentiment,
        MAX(rs.sentiment)               AS best_sentiment
    FROM review_sentiments rs
    JOIN truck_brands tb ON rs.TRUCK_ID = tb.TRUCK_ID
    GROUP BY tb.TRUCK_BRAND_NAME
)
SELECT *
FROM brand_sentiment
ORDER BY avg_sentiment ASC;
```

### AI Function Cost Awareness

| Tip                                  | Why                                          |
|--------------------------------------|----------------------------------------------|
| Always use LIMIT when experimenting  | AI functions process every row — 124K rows = real cost |
| Start with the cheapest model        | `snowflake-arctic` or `llama3.1-70b` first   |
| Pre-filter with WHERE                | Don't run AI on rows you'll discard later    |
| Store results in a table             | Run AI once, query results many times        |
| Use resource monitors on AI warehouses | Hard cost caps prevent surprises           |

```sql
-- Pattern: Run AI once, store results, query cheaply forever
CREATE OR REPLACE TABLE TB_101.ANALYTICS.REVIEW_SENTIMENTS AS
SELECT
    REVIEW_ID,
    ORDER_ID,
    REVIEW,
    SNOWFLAKE.CORTEX.SENTIMENT(REVIEW) AS sentiment_score
FROM TB_101.RAW_SUPPORT.TRUCK_REVIEWS
WHERE LANGUAGE = 'en';
```

---

## Module 4: Advanced SQL

### CTEs (Common Table Expressions)

CTEs make complex queries readable by breaking them into named building blocks using the `WITH` clause.

**Why CTEs over subqueries?**
- Readable — each block has a descriptive name
- Debuggable — you can run each CTE independently
- Chainable — later CTEs can reference earlier ones
- Snowflake optimizes them the same as subqueries

#### Basic CTE — Top Trucks by Revenue

```sql
WITH truck_revenue AS (
    SELECT
        oh.TRUCK_ID,
        t.MAKE,
        t.MODEL,
        t.PRIMARY_CITY,
        COUNT(*)         AS order_count,
        SUM(oh.ORDER_TOTAL) AS total_revenue
    FROM TB_101.RAW_POS.ORDER_HEADER oh
    JOIN TB_101.RAW_POS.TRUCK t
        ON oh.TRUCK_ID = t.TRUCK_ID
    WHERE oh.ORDER_TS >= '2022-01-01'
      AND oh.ORDER_TS <  '2023-01-01'
    GROUP BY oh.TRUCK_ID, t.MAKE, t.MODEL, t.PRIMARY_CITY
)
SELECT *
FROM truck_revenue
ORDER BY total_revenue DESC
LIMIT 15;
```

#### Chained CTEs — Daily Sales Anomaly Detection (Z-Score)

```sql
WITH daily_sales AS (
    -- Step 1: Aggregate daily revenue
    SELECT
        DATE_TRUNC('day', ORDER_TS)::DATE AS sale_date,
        SUM(ORDER_TOTAL)                   AS daily_revenue,
        COUNT(*)                            AS daily_orders
    FROM TB_101.RAW_POS.ORDER_HEADER
    WHERE ORDER_TS >= '2022-01-01'
      AND ORDER_TS <  '2023-01-01'
    GROUP BY 1
),
stats AS (
    -- Step 2: Compute mean and standard deviation
    SELECT
        AVG(daily_revenue)    AS mean_revenue,
        STDDEV(daily_revenue) AS stddev_revenue
    FROM daily_sales
),
anomalies AS (
    -- Step 3: Calculate z-score for each day
    SELECT
        ds.sale_date,
        ds.daily_revenue,
        ds.daily_orders,
        ROUND((ds.daily_revenue - s.mean_revenue) / NULLIF(s.stddev_revenue, 0), 2) AS z_score
    FROM daily_sales ds
    CROSS JOIN stats s
)
-- Step 4: Flag anomalies (z-score outside ±2)
SELECT
    sale_date,
    daily_revenue,
    daily_orders,
    z_score,
    CASE
        WHEN z_score > 2  THEN 'UNUSUALLY HIGH'
        WHEN z_score < -2 THEN 'UNUSUALLY LOW'
        ELSE 'NORMAL'
    END AS anomaly_flag
FROM anomalies
WHERE ABS(z_score) > 2
ORDER BY z_score DESC;
```

### JOIN Logic

JOINs combine rows from two or more tables based on a related column.

```
  JOIN TYPES (visual)
  ───────────────────

  INNER JOIN          LEFT JOIN           FULL OUTER JOIN
  ┌───┐ ┌───┐        ┌───┐ ┌───┐        ┌───┐ ┌───┐
  │ A │ │ B │        │ A │ │ B │        │ A │ │ B │
  │   ├─┤   │        │   ├─┤   │        │   ├─┤   │
  │   │█│   │        │███│█│   │        │███│█│███│
  │   ├─┤   │        │   ├─┤   │        │   ├─┤   │
  └───┘ └───┘        └───┘ └───┘        └───┘ └───┘
  Only matching       All A +            All A + All B
  rows                matching B          (NULLs fill gaps)

  CROSS JOIN: Every row in A × every row in B (cartesian product)
```

#### INNER JOIN — Only Matching Rows

```sql
-- Orders with their truck details (only orders that have a matching truck)
SELECT
    oh.ORDER_ID,
    oh.ORDER_TS,
    oh.ORDER_TOTAL,
    t.MAKE,
    t.MODEL,
    t.PRIMARY_CITY
FROM TB_101.RAW_POS.ORDER_HEADER oh
INNER JOIN TB_101.RAW_POS.TRUCK t
    ON oh.TRUCK_ID = t.TRUCK_ID
WHERE oh.ORDER_TS >= '2022-06-01'
  AND oh.ORDER_TS <  '2022-07-01'
LIMIT 20;
```

#### LEFT JOIN — All Left + Matches (Customers With or Without Orders)

```sql
-- Customer lifetime value — include customers with zero orders
SELECT
    cl.CUSTOMER_ID,
    cl.FIRST_NAME,
    cl.LAST_NAME,
    cl.CITY,
    cl.SIGN_UP_DATE,
    COALESCE(COUNT(oh.ORDER_ID), 0)       AS lifetime_orders,
    COALESCE(SUM(oh.ORDER_TOTAL), 0)      AS lifetime_spend,
    DATEDIFF('day', cl.SIGN_UP_DATE, CURRENT_DATE()) AS days_since_signup
FROM TB_101.RAW_CUSTOMER.CUSTOMER_LOYALTY cl
LEFT JOIN TB_101.RAW_POS.ORDER_HEADER oh
    ON cl.CUSTOMER_ID = oh.CUSTOMER_ID
GROUP BY cl.CUSTOMER_ID, cl.FIRST_NAME, cl.LAST_NAME,
         cl.CITY, cl.SIGN_UP_DATE
ORDER BY lifetime_spend DESC
LIMIT 20;
```

`COALESCE` replaces NULL with 0 for customers who never ordered.

#### Multi-Table JOIN — Orders + Trucks + Menu Items

```sql
-- Full order detail: who ordered what, from which truck, at what price
SELECT
    oh.ORDER_ID,
    oh.ORDER_TS,
    t.TRUCK_ID,
    t.MAKE || ' ' || t.MODEL  AS truck,
    m.MENU_ITEM_NAME,
    m.ITEM_CATEGORY,
    m.SALE_PRICE_USD,
    m.COST_OF_GOODS_USD,
    m.SALE_PRICE_USD - m.COST_OF_GOODS_USD AS margin_usd
FROM TB_101.RAW_POS.ORDER_HEADER oh
JOIN TB_101.RAW_POS.TRUCK t
    ON oh.TRUCK_ID = t.TRUCK_ID
JOIN TB_101.RAW_POS.MENU m
    ON t.MENU_TYPE_ID = m.MENU_TYPE_ID
WHERE oh.ORDER_TS >= '2022-06-01'
  AND oh.ORDER_TS <  '2022-06-02'
ORDER BY oh.ORDER_TS
LIMIT 20;
```

#### JOIN Best Practices

| Practice                              | Why                                            |
|---------------------------------------|------------------------------------------------|
| Always specify ON condition           | CROSS JOINs without ON create cartesian explosions |
| Watch for fanout on one-to-many       | JOINing orders (248M) to menu (100) is fine; joining to a table with duplicates creates multiplication |
| Filter early (WHERE before JOIN)      | Snowflake optimizes this, but be explicit       |
| Use table aliases (oh, t, m)          | Readability when 3+ tables are joined           |
| Check cardinality before JOINing      | `SELECT COUNT(DISTINCT key) FROM table` first   |

### Filtering: WHERE vs HAVING vs QUALIFY

```
  FILTER EXECUTION ORDER
  ──────────────────────
  FROM / JOIN           ← tables combined
       │
  WHERE                 ← filter ROWS before aggregation
       │
  GROUP BY              ← aggregate
       │
  HAVING                ← filter GROUPS after aggregation
       │
  Window Functions      ← ROW_NUMBER, RANK, etc.
       │
  QUALIFY               ← filter on WINDOW FUNCTION results
       │
  ORDER BY / LIMIT      ← sort and truncate
```

#### WHERE — Filter Rows Before Aggregation

```sql
-- Only orders from 2022
SELECT TRUCK_ID, COUNT(*) AS orders
FROM TB_101.RAW_POS.ORDER_HEADER
WHERE ORDER_TS >= '2022-01-01' AND ORDER_TS < '2023-01-01'
GROUP BY TRUCK_ID;
```

#### HAVING — Filter Groups After Aggregation

```sql
-- Only trucks with more than 500,000 orders
SELECT TRUCK_ID, COUNT(*) AS orders
FROM TB_101.RAW_POS.ORDER_HEADER
WHERE ORDER_TS >= '2022-01-01' AND ORDER_TS < '2023-01-01'
GROUP BY TRUCK_ID
HAVING COUNT(*) > 500000
ORDER BY orders DESC;
```

#### Window Functions

Window functions compute values across a set of rows related to the current row — **without collapsing rows** like GROUP BY does.

```sql
-- Rank trucks by total revenue within each city
SELECT
    t.PRIMARY_CITY,
    t.TRUCK_ID,
    t.MAKE,
    SUM(oh.ORDER_TOTAL)                                          AS total_revenue,
    RANK() OVER (PARTITION BY t.PRIMARY_CITY ORDER BY SUM(oh.ORDER_TOTAL) DESC) AS city_rank,
    SUM(oh.ORDER_TOTAL) / SUM(SUM(oh.ORDER_TOTAL)) OVER (PARTITION BY t.PRIMARY_CITY)
        AS pct_of_city_revenue
FROM TB_101.RAW_POS.ORDER_HEADER oh
JOIN TB_101.RAW_POS.TRUCK t ON oh.TRUCK_ID = t.TRUCK_ID
WHERE oh.ORDER_TS >= '2022-01-01' AND oh.ORDER_TS < '2023-01-01'
GROUP BY t.PRIMARY_CITY, t.TRUCK_ID, t.MAKE
ORDER BY t.PRIMARY_CITY, city_rank
LIMIT 30;
```

**Common window functions:**

| Function                     | What It Does                                         |
|------------------------------|------------------------------------------------------|
| `ROW_NUMBER() OVER (...)`    | Unique sequential number (1, 2, 3...) per partition  |
| `RANK() OVER (...)`         | Rank with gaps for ties (1, 2, 2, 4)                |
| `DENSE_RANK() OVER (...)`   | Rank without gaps (1, 2, 2, 3)                      |
| `LAG(col, n) OVER (...)`    | Value from n rows before                             |
| `LEAD(col, n) OVER (...)`   | Value from n rows after                              |
| `SUM(col) OVER (...)`       | Running or partitioned sum                           |
| `AVG(col) OVER (...)`       | Running or partitioned average                       |

#### LAG/LEAD — Compare with Previous/Next Row

```sql
-- Month-over-month revenue change
WITH monthly_revenue AS (
    SELECT
        DATE_TRUNC('month', ORDER_TS)::DATE AS month,
        SUM(ORDER_TOTAL)                     AS revenue
    FROM TB_101.RAW_POS.ORDER_HEADER
    WHERE ORDER_TS >= '2022-01-01' AND ORDER_TS < '2023-01-01'
    GROUP BY 1
)
SELECT
    month,
    revenue,
    LAG(revenue) OVER (ORDER BY month)                          AS prev_month_revenue,
    revenue - LAG(revenue) OVER (ORDER BY month)                AS mom_change,
    ROUND(
        (revenue - LAG(revenue) OVER (ORDER BY month))
        / NULLIF(LAG(revenue) OVER (ORDER BY month), 0) * 100,
        1
    ) AS mom_change_pct
FROM monthly_revenue
ORDER BY month;
```

#### QUALIFY — Filter on Window Functions (Snowflake Extension)

`QUALIFY` is Snowflake's clean alternative to wrapping window functions in a subquery. It filters rows based on the result of a window function.

```sql
-- Top 3 trucks by revenue in each city (Top-N per group pattern)
SELECT
    t.PRIMARY_CITY,
    t.TRUCK_ID,
    t.MAKE,
    SUM(oh.ORDER_TOTAL) AS total_revenue
FROM TB_101.RAW_POS.ORDER_HEADER oh
JOIN TB_101.RAW_POS.TRUCK t ON oh.TRUCK_ID = t.TRUCK_ID
WHERE oh.ORDER_TS >= '2022-01-01' AND oh.ORDER_TS < '2023-01-01'
GROUP BY t.PRIMARY_CITY, t.TRUCK_ID, t.MAKE
QUALIFY ROW_NUMBER() OVER (
    PARTITION BY t.PRIMARY_CITY
    ORDER BY SUM(oh.ORDER_TOTAL) DESC
) <= 3
ORDER BY t.PRIMARY_CITY, total_revenue DESC;
```

Without QUALIFY, you'd need a subquery:

```sql
-- Equivalent without QUALIFY (more verbose)
SELECT * FROM (
    SELECT
        t.PRIMARY_CITY,
        t.TRUCK_ID,
        t.MAKE,
        SUM(oh.ORDER_TOTAL) AS total_revenue,
        ROW_NUMBER() OVER (
            PARTITION BY t.PRIMARY_CITY
            ORDER BY SUM(oh.ORDER_TOTAL) DESC
        ) AS rn
    FROM TB_101.RAW_POS.ORDER_HEADER oh
    JOIN TB_101.RAW_POS.TRUCK t ON oh.TRUCK_ID = t.TRUCK_ID
    WHERE oh.ORDER_TS >= '2022-01-01' AND oh.ORDER_TS < '2023-01-01'
    GROUP BY t.PRIMARY_CITY, t.TRUCK_ID, t.MAKE
)
WHERE rn <= 3
ORDER BY PRIMARY_CITY, total_revenue DESC;
```

### Capstone Query: CTE + JOIN + AI SENTIMENT + QUALIFY

This query combines everything from Module 4 into one analytical query:

```sql
-- Find the top-3 worst-reviewed trucks per city,
-- with AI sentiment analysis and revenue context
WITH truck_reviews_scored AS (
    -- CTE 1: Score each review with AI sentiment
    SELECT
        tr.ORDER_ID,
        tr.REVIEW_ID,
        tr.REVIEW,
        SNOWFLAKE.CORTEX.SENTIMENT(tr.REVIEW) AS sentiment
    FROM TB_101.RAW_SUPPORT.TRUCK_REVIEWS tr
    WHERE tr.LANGUAGE = 'en'
    LIMIT 2000  -- cost control for training
),
truck_metrics AS (
    -- CTE 2: Aggregate sentiment and revenue per truck
    SELECT
        oh.TRUCK_ID,
        t.MAKE,
        t.MODEL,
        t.PRIMARY_CITY,
        COUNT(DISTINCT trs.REVIEW_ID)    AS review_count,
        ROUND(AVG(trs.sentiment), 3)     AS avg_sentiment,
        SUM(oh.ORDER_TOTAL)              AS total_revenue,
        COUNT(DISTINCT oh.ORDER_ID)      AS order_count
    FROM truck_reviews_scored trs
    -- JOIN: Connect reviews to orders to trucks
    JOIN TB_101.RAW_POS.ORDER_HEADER oh
        ON trs.ORDER_ID = oh.ORDER_ID
    JOIN TB_101.RAW_POS.TRUCK t
        ON oh.TRUCK_ID = t.TRUCK_ID
    GROUP BY oh.TRUCK_ID, t.MAKE, t.MODEL, t.PRIMARY_CITY
    HAVING COUNT(DISTINCT trs.REVIEW_ID) >= 3  -- HAVING: minimum reviews
)
SELECT
    PRIMARY_CITY,
    TRUCK_ID,
    MAKE || ' ' || MODEL AS truck,
    review_count,
    avg_sentiment,
    total_revenue,
    order_count,
    ROUND(total_revenue / NULLIF(order_count, 0), 2) AS avg_order_value
FROM truck_metrics
-- QUALIFY: Top 3 worst-sentiment trucks per city
QUALIFY ROW_NUMBER() OVER (
    PARTITION BY PRIMARY_CITY
    ORDER BY avg_sentiment ASC
) <= 3
ORDER BY PRIMARY_CITY, avg_sentiment ASC;
```

**What this query demonstrates:**

| Technique           | Where Used                                     |
|---------------------|-------------------------------------------------|
| CTE (WITH)          | `truck_reviews_scored`, `truck_metrics`          |
| AI Function         | `SNOWFLAKE.CORTEX.SENTIMENT()`                   |
| INNER JOIN          | Reviews → Orders → Trucks                       |
| GROUP BY + HAVING   | Aggregate per truck, filter min reviews          |
| Window Function     | `ROW_NUMBER() OVER (PARTITION BY ... ORDER BY ...)` |
| QUALIFY             | Top-N per group without subquery                 |

---

## Exercises

### Module 1 Exercises: Warehouses

**Exercise 1.1 — Inspect Warehouses** (Beginner)
> Run `SHOW WAREHOUSES;` and answer: How many warehouses exist in the account? What is the largest warehouse size? Which warehouses have `AUTO_SUSPEND` set to more than 600 seconds?
>
> *Hint:* Look at the `auto_suspend` and `size` columns in the output.

**Exercise 1.2 — Credit Usage Analysis** (Intermediate)
> Write a query against `SNOWFLAKE.ACCOUNT_USAGE.WAREHOUSE_METERING_HISTORY` that shows the top 5 warehouses by total credits consumed in the last 30 days. Include the warehouse name, total credits, and average daily credits.
>
> *Hint:* Use `DATEADD('day', -30, CURRENT_TIMESTAMP())` for the date filter. Divide total credits by 30 for daily average.

**Exercise 1.3 — Design a Warehouse Strategy** (Intermediate)
> Your team has four workloads: (1) Snowpipe streaming ingestion, (2) nightly dbt transforms, (3) 20 analysts running ad-hoc queries, (4) a Streamlit dashboard refreshing every 10 seconds. Design warehouse configurations for each. Write the `CREATE WAREHOUSE` DDL for all four, including size, auto-suspend, and multi-cluster settings.
>
> *Hint:* The dashboard needs fast resume and multi-cluster for concurrency. Ingestion should be X-Small. Transforms need more compute but only run at night.

**Exercise 1.4 — Resource Monitor** (Advanced)
> Create a resource monitor called `team_monthly_monitor` that allows 200 credits per month. It should notify at 50%, notify AND suspend new queries at 90%, and immediately kill all queries at 100%. Attach it to the warehouse you created in Exercise 1.3 for analysts.
>
> *Hint:* Use `ON 50 PERCENT DO NOTIFY`, `ON 90 PERCENT DO SUSPEND`, `ON 100 PERCENT DO SUSPEND_IMMEDIATE`.

---

### Module 2 Exercises: Queries

**Exercise 2.1 — Partition Pruning** (Beginner)
> Run this query and check the Query Profile for partitions scanned vs total:
> ```sql
> SELECT COUNT(*), SUM(ORDER_TOTAL)
> FROM TB_101.RAW_POS.ORDER_HEADER
> WHERE ORDER_TS BETWEEN '2022-06-15' AND '2022-06-16';
> ```
> Now run it without the WHERE clause. What percentage of partitions were pruned in the filtered version?
>
> *Hint:* In Query Profile, look for the TableScan node. Pruning % = (1 - scanned/total) × 100.

**Exercise 2.2 — Result Cache** (Beginner)
> Run the same query twice in a row (any query on ORDER_HEADER). On the second run, check the Query Profile. What does it say about "QUERY RESULT REUSE"? How long did the second run take compared to the first?
>
> *Hint:* The second run should be near-instant. Look for the result reuse indicator in the profile.

**Exercise 2.3 — Query Diagnosis** (Intermediate)
> Write a query against `SNOWFLAKE.ACCOUNT_USAGE.QUERY_HISTORY` to find your 5 most recent queries that scanned more than 1 GB of data. Show the query text (first 100 chars), bytes scanned, execution time, and pruning percentage.
>
> *Hint:* `BYTES_SCANNED / 1e9 AS gb_scanned`. Filter with `WHERE BYTES_SCANNED > 1e9`.

**Exercise 2.4 — EXPLAIN Plan** (Advanced)
> Use EXPLAIN on a query that joins ORDER_HEADER to TRUCK with a date filter. Read the execution plan. What join strategy does Snowflake choose (hash join, merge join, or broadcast)? Why?
>
> *Hint:* TRUCK has only 450 rows. Snowflake will likely broadcast it to all nodes because it's tiny.

---

### Module 3 Exercises: AI Functions

**Exercise 3.1 — Sentiment Exploration** (Beginner)
> Find the 10 most negative English reviews using `SNOWFLAKE.CORTEX.SENTIMENT()`. Show the review ID, sentiment score, and first 100 characters of the review.
>
> *Hint:* Use `ORDER BY sentiment_score ASC LIMIT 10`. Filter `WHERE LANGUAGE = 'en'`. Use LIMIT in a subquery for cost control.

**Exercise 3.2 — Translation Pipeline** (Intermediate)
> Find all non-English reviews (`LANGUAGE != 'en'`), translate them to English with `SNOWFLAKE.CORTEX.TRANSLATE()`, then run sentiment on the translated text. Show the original language, original review preview, translated preview, and sentiment. Limit to 20 rows.
>
> *Hint:* Chain: `TRANSLATE(REVIEW, LANGUAGE, 'en')` then pass the result to `SENTIMENT()`.

**Exercise 3.3 — Classification and Aggregation** (Intermediate)
> Use `SNOWFLAKE.CORTEX.CLASSIFY_TEXT()` to categorize 100 English reviews into `['Food Quality', 'Service', 'Cleanliness', 'Price', 'Atmosphere']`. Then aggregate: which category has the most reviews? The worst average sentiment?
>
> *Hint:* Use a CTE to classify, then GROUP BY the classification result.

**Exercise 3.4 — Actionable Insights with COMPLETE** (Advanced)
> For the 5 worst-sentiment English reviews, use `SNOWFLAKE.CORTEX.COMPLETE('llama3.1-70b', ...)` to generate: (a) a one-sentence root cause, and (b) a recommended action for the truck manager. Present both in the same query.
>
> *Hint:* Use two separate COMPLETE calls with different prompts in the same SELECT. Use a CTE to first identify the worst reviews, then enrich them.

---

### Module 4 Exercises: Advanced SQL

**Exercise 4.1 — CTE: Revenue Trend** (Beginner)
> Write a CTE-based query that shows monthly revenue for 2022 from ORDER_HEADER. Include month, revenue, and cumulative revenue (running total).
>
> *Hint:* Use `SUM(revenue) OVER (ORDER BY month ROWS UNBOUNDED PRECEDING)` for running total.

**Exercise 4.2 — JOIN: Customer Analysis** (Intermediate)
> Join CUSTOMER_LOYALTY to ORDER_HEADER to find the top 10 customers by total spend. Include their name, city, favourite brand, number of orders, and total spend. Use LEFT JOIN so customers with no orders show 0.
>
> *Hint:* GROUP BY customer fields, use COALESCE for NULLs, ORDER BY total_spend DESC.

**Exercise 4.3 — QUALIFY: Top-N Per Group** (Intermediate)
> Find the top 2 best-selling menu items per ITEM_CATEGORY using TPCH data:
> ```sql
> -- Use SNOWFLAKE_SAMPLE_DATA.TPCH_SF1 for this exercise
> -- Find the top 2 parts (P_NAME) per P_TYPE by total quantity sold (L_QUANTITY)
> ```
> Use QUALIFY with ROW_NUMBER.
>
> *Hint:* JOIN LINEITEM to PART on L_PARTKEY = P_PARTKEY. GROUP BY P_TYPE, P_NAME. QUALIFY ROW_NUMBER() OVER (PARTITION BY P_TYPE ORDER BY SUM(L_QUANTITY) DESC) <= 2.

**Exercise 4.4 — Capstone: Full Analytical Query** (Advanced)
> Build a single query that:
> 1. Uses a CTE to calculate daily revenue per truck for June 2022
> 2. JOINs to TRUCK for city and make/model
> 3. Uses LAG() to compute day-over-day revenue change per truck
> 4. Uses QUALIFY to keep only the day with the biggest single-day revenue drop per truck
> 5. Orders by largest drop first
>
> *Hint:* Chain 3 CTEs: daily_truck_revenue → with_lag → ranked. QUALIFY on ROW_NUMBER OVER (PARTITION BY TRUCK_ID ORDER BY day_change ASC) = 1.

---

### Module 7 Exercises: Best Practices

**Exercise 7.1 — Identify Expensive Queries** (Beginner)
> Query `SNOWFLAKE.ACCOUNT_USAGE.QUERY_HISTORY` to find your 10 most expensive queries in the last 7 days. Show query ID, query text preview (80 chars), warehouse, elapsed time in seconds, GB scanned, partitions scanned vs total, and pruning percentage.
>
> *Hint:* Filter with `USER_NAME = CURRENT_USER()` and `DATEADD('day', -7, ...)`. Use `NULLIF(PARTITIONS_TOTAL, 0)` to avoid division by zero.

**Exercise 7.2 — Weekly Credit Cost Report** (Intermediate)
> Build a CTE-based report showing daily credit usage by warehouse for the last 7 days. In the final SELECT, add a running total of credits per warehouse (window function) and the percentage each day represents of that warehouse's 7-day total.
>
> *Hint:* CTE for daily aggregation. Running total: `SUM(...) OVER (PARTITION BY warehouse_name ORDER BY usage_date ROWS UNBOUNDED PRECEDING)`.

---

### Module 8 Exercises: Platform Advantages

**Exercise 8.1 — Time Travel: Compare Row Counts** (Beginner)
> Query the TRUCK table's current row count and its row count from 1 hour ago using Time Travel. Show both in a single result set with UNION ALL.
>
> *Hint:* Use `AT(OFFSET => -3600)` for the historical query.

**Exercise 8.2 — Time Travel: Compare Data Across Time** (Intermediate)
> FULL OUTER JOIN the current MENU table to its version from 2 hours ago. Show rows where SALE_PRICE_USD differs, or rows that exist in only one version. Classify each as `PRICE_CHANGED`, `NEW_ROW`, or `DELETED_ROW`.
>
> *Hint:* `FULL OUTER JOIN ... AT(OFFSET => -7200) h ON c.menu_id = h.menu_id`. Use CASE WHEN to classify.

**Exercise 8.3 — Query VARIANT Data with FLATTEN** (Intermediate)
> The MENU table has a VARIANT column `MENU_ITEM_HEALTH_METRICS_OBJ`. Use LATERAL FLATTEN to expand the ingredients array into rows, then aggregate to find the top 10 most common ingredients by menu item count.
>
> *Hint:* Path: `MENU_ITEM_HEALTH_METRICS_OBJ:menu_item_health_metrics.ingredients`. Use `f.VALUE::STRING` after FLATTEN.

**Exercise 8.4 — Zero-Copy Clone + Time Travel** (Advanced)
> Write SQL (conceptual — review with EXPLAIN) to: (1) Clone ORDER_HEADER as of 1 hour ago into ANALYTICS.ORDERS_SNAPSHOT, (2) Compare current vs snapshot row counts, (3) Find new ORDER_IDs using a LEFT JOIN anti-pattern.
>
> *Hint:* `CREATE OR REPLACE TABLE ... CLONE ... AT(OFFSET => -3600)`. Anti-join: LEFT JOIN snapshot WHERE snapshot.order_id IS NULL.

---

## Cortex Code Activities

Extend what you've learned with these Cortex Code (CoCo) activities:

### Build a Semantic View Over TastyBytes

Use `/semantic-view` to create a business-friendly semantic layer over ORDER_HEADER, TRUCK, MENU, and CUSTOMER_LOYALTY. This enables natural-language queries over your data.

### Create a Cortex Agent for Natural-Language Analytics

Use `/cortex-agent` to build an agent that lets users ask questions like "What's our best-selling truck in San Mateo?" and get SQL-backed answers automatically.

### Monitor Warehouse Spending

Use `/cost-intelligence` to set up dashboards and alerts that track credit consumption by warehouse, user, and query pattern.

### Add Data Quality Monitors

Use `/data-quality` to attach Data Metric Functions (DMFs) to ORDER_HEADER and TRUCK_REVIEWS to monitor for freshness, row count anomalies, and null spikes.

### Explore Query Performance

Use `/workload-performance-analysis` to find queries that are spilling to disk, missing partition pruning, or could benefit from clustering keys or Search Optimization Service (SOS).

---

## Module 5: Snowsight, Workspaces & Notebooks

### Snowsight — The Snowflake Web UI

Snowsight is Snowflake's web-based interface at [app.snowflake.com](https://app.snowflake.com). It replaces the legacy "Classic Console" and is the primary way most analysts interact with Snowflake.

```
┌──────────────────────────────────────────────────────────┐
│  SNOWSIGHT NAVIGATION (left sidebar)                      │
│                                                           │
│  ┌──────────────┐                                         │
│  │ 🏠 Home       │  ← Dashboards, recent activity         │
│  ├──────────────┤                                         │
│  │ 📁 Projects   │  ← Worksheets, Workspaces, Streamlit   │
│  │   Worksheets  │     SQL editor with auto-complete       │
│  │   Workspaces  │     Notebooks, files, folders           │
│  │   Streamlit   │     Streamlit in Snowflake apps         │
│  ├──────────────┤                                         │
│  │ 📊 Data       │  ← Databases, schemas, tables           │
│  │   Databases   │     Browse and explore objects           │
│  │   Marketplace │     Find shared data products           │
│  ├──────────────┤                                         │
│  │ 📈 Monitoring │  ← Query History, Warehouses, etc.      │
│  │   Qry History │     Review past queries and profiles    │
│  │   Warehouses  │     Monitor compute usage               │
│  ├──────────────┤                                         │
│  │ ⚙️ Admin      │  ← Users, Roles, Resource Monitors      │
│  └──────────────┘                                         │
└──────────────────────────────────────────────────────────┘
```

#### Key Snowsight Features for Analysts

| Feature | Where to Find It | What It Does |
|---------|-----------------|--------------|
| **Worksheets** | Projects > Worksheets | SQL editor with syntax highlighting, auto-complete, and inline results |
| **Query Profile** | Click Query ID in results | Visual DAG of execution steps (scans, joins, filters, sorts) |
| **Query History** | Monitoring > Query History | Review all queries — filter by user, warehouse, status, duration |
| **Database Explorer** | Data > Databases | Browse schemas, tables, columns — preview data without writing SQL |
| **Warehouse Monitor** | Monitoring > Warehouses | Real-time view of warehouse status, queued queries, credit usage |
| **Dashboards** | Home > Dashboards | Pin worksheet tiles into visual dashboards |

#### Worksheets vs Notebooks

| Capability | Worksheets | Notebooks (Workspaces) |
|-----------|------------|----------------------|
| SQL execution | Yes | Yes |
| Python execution | No | Yes |
| Markdown/documentation | No | Yes (Markdown cells) |
| Visualizations | Basic charts | matplotlib, plotly, built-in charts |
| Cell-by-cell execution | No (runs full sheet) | Yes |
| Version control (Git) | No | Yes (Git-integrated workspaces) |
| Scheduling | No | Yes (Notebook Project Objects) |
| Sharing results | Share worksheet | Export as HTML, share workspace |

**Rule of thumb:** Use **Worksheets** for quick ad-hoc SQL. Use **Notebooks** for multi-step analysis that mixes SQL, Python, and documentation.

### Workspaces

Workspaces are file-based environments inside Snowsight where you organize notebooks, SQL files, Python scripts, and data files.

#### Workspace Types

```
WORKSPACE TYPES
───────────────
Private Workspace     ← Personal, only you can see it
                        Best for: exploration, development

Shared Workspace      ← Multiple users, role-based access
                        Best for: team projects, shared analysis

Git-Integrated        ← Connected to a Git repo (GitHub, etc.)
                        Best for: production pipelines, version control
```

#### Creating a Workspace

1. Navigate to **Projects > Workspaces** in the left sidebar
2. Click **+ Workspace** (top right)
3. Choose workspace type (Private, Shared, or Git-integrated)
4. Name your workspace and select a database/schema context

#### Workspace File Management

- **Create folders** to organize notebooks by topic or module
- **Upload files** (CSV, Parquet, JSON, Python scripts) directly into the workspace
- **Create new files**: Notebooks (.ipynb), SQL files, Python files
- Files persist across sessions — your workspace is always available

### Notebooks in Workspaces

Snowflake Notebooks in Workspaces provide a Jupyter-compatible notebook environment directly inside Snowflake. No external tools, no data export — everything runs where your data lives.

#### Creating a Notebook

1. Open your workspace in **Projects > Workspaces**
2. Click **+ > Notebook** (or **File > New Notebook**)
3. Set your execution context:

```sql
USE DATABASE TB_101;
USE SCHEMA RAW_POS;
USE WAREHOUSE SNOWFLAKE_LEARNING_WH;
```

#### Cell Types

| Cell Type | Purpose | Example |
|-----------|---------|---------|
| **SQL** | Query data, DDL/DML | `SELECT * FROM TB_101.RAW_POS.TRUCK LIMIT 10;` |
| **Python** | Transform, visualize, ML | `import pandas as pd` |
| **Markdown** | Documentation, headers | `## Analysis Results` |

#### Cell Referencing (SQL ↔ Python)

One of the most powerful features — SQL and Python cells can reference each other:

```python
# Python cell — reference a SQL cell result as a pandas DataFrame
# Each SQL cell exposes its result as dataframe_1, dataframe_2, etc.
df = dataframe_1  # pandas DataFrame from the first SQL cell
df.describe()
```

```sql
-- SQL cell — reference a Python variable
-- Wrap Python variables in double curly braces
SELECT * FROM {{uploaded_df}} WHERE "price" > 100;
```

#### Interactive Datagrid

SQL cell results appear in an interactive datagrid that supports:
- **Scrolling** through large result sets
- **Search** across all columns
- **Filtering** and **sorting** without writing SQL
- **Chart builder** — create visualizations directly from results (bar, line, scatter)

#### Developer Tools

Access via the **Tools** icon in the notebook toolbar:

| Tool | What It Does |
|------|-------------|
| **Terminal** | Full shell access — `pip install`, `ls`, run scripts |
| **Scratchpad** | Quick SQL/Python experiments without adding cells |
| **Variables Explorer** | Inspect all variables in your session (name, type, shape, preview) |

#### Scheduling Notebooks

Notebooks can be deployed as **Notebook Project Objects (NPOs)** for production scheduling:

```sql
-- Schedule a notebook to run daily at 6 AM PT
CREATE OR REPLACE TASK tb_101.analytics.daily_analysis
    WAREHOUSE = SNOWFLAKE_LEARNING_WH
    SCHEDULE = 'USING CRON 0 6 * * * America/Los_Angeles'
AS
    EXECUTE NOTEBOOK PROJECT "TB_101"."ANALYTICS"."MY_NOTEBOOK_PROJECT"
        MAIN_FILE = 'analysis.ipynb'
        QUERY_WAREHOUSE = 'SNOWFLAKE_LEARNING_WH';

-- Activate the schedule
ALTER TASK tb_101.analytics.daily_analysis RESUME;
```

#### Notebook Best Practices

| Practice | Why |
|----------|-----|
| Use fully qualified table names | Notebooks don't inherit worksheet context automatically |
| Set `USE DATABASE` / `USE SCHEMA` in the first cell | Establishes execution context for all subsequent cells |
| Name your cells descriptively | Easier navigation via the minimap table of contents |
| Use Markdown cells to document your analysis | Creates a readable narrative alongside code |
| Export as HTML to share results | Recipients don't need Snowflake access to view outputs |

---

## Module 6: Cortex Code CLI

### What Is Cortex Code?

Cortex Code (CoCo) is Snowflake's **AI-powered command-line interface**. It combines a conversational AI assistant with direct access to your Snowflake account — you can write SQL, explore data, build pipelines, and manage objects using natural language or direct commands.

```
┌──────────────────────────────────────────────────────────┐
│                  CORTEX CODE (CoCo)                       │
│                                                           │
│  ┌─────────────┐  ┌──────────────┐  ┌─────────────────┐  │
│  │ AI Assistant │  │ SQL Executor │  │ File Editor     │  │
│  │ (LLM-backed)│  │ (Snowflake)  │  │ (read/write)    │  │
│  └──────┬──────┘  └──────┬───────┘  └────────┬────────┘  │
│         │                │                    │           │
│  ┌──────┴────────────────┴────────────────────┴────────┐  │
│  │              Interactive REPL                        │  │
│  │  > Ask questions in natural language                 │  │
│  │  > Run SQL with /sql or #table syntax               │  │
│  │  > Explore files with @path syntax                  │  │
│  │  > Invoke skills with $skill-name                   │  │
│  └─────────────────────────────────────────────────────┘  │
└──────────────────────────────────────────────────────────┘
```

### Getting Started

```bash
# Start interactive REPL
cortex

# Start with a specific Snowflake connection
cortex --connection tspann1

# Non-interactive: ask a question and get an answer
cortex -p "What tables are in TB_101.RAW_POS?"

# Resume your last session (preserves full conversation context)
cortex --resume last

# Resume a specific session by ID
cortex -r <session_id>
```

### Essential Keyboard Shortcuts

| Shortcut | Action |
|----------|--------|
| `Enter` | Submit your message |
| `Ctrl+J` | Insert a newline (for multi-line input) |
| `Ctrl+C` | Cancel current operation / exit |
| `Shift+Tab` | Cycle between Confirm and Bypass modes |
| `Ctrl+P` | Toggle Plan mode (review before execute) |
| `Ctrl+O` | Cycle display mode (compact / expanded / transcript) |
| `Ctrl+B` | Background a long-running bash process |
| `Ctrl+R` | Search prompt history |
| `Ctrl+D` | Open fullscreen task/todo view |
| `Escape` | Cancel streaming response |

### Special Syntax

CoCo uses special prefix characters to provide context or execute commands inline:

| Syntax | What It Does | Example |
|--------|-------------|---------|
| `@path` | Include a file as context | `@scripts/lesson_02_exercises.sql` |
| `@path$10-50` | Include specific lines of a file | `@src/app.py$10-50` |
| `#table` | Include Snowflake table schema + sample rows | `#TB_101.RAW_POS.ORDER_HEADER` |
| `$skill` | Invoke a skill | `$semantic-view help` |
| `!cmd` | Run a bash command | `!git status` |
| `/cmd` | Run a slash command | `/help` |
| `?` | Quick help overlay | `?` |

### Key Slash Commands

#### Session Management

| Command | Description |
|---------|-------------|
| `/help` | Show help |
| `/status` | Current session status |
| `/compact` | Summarize context and free up space |
| `/fork` | Branch the conversation (try alternatives safely) |
| `/rewind` | Roll back to a previous state |
| `/resume` | Browse and resume previous sessions |
| `/rename my-analysis` | Name the current session for easy recall |

#### Development

| Command | Description |
|---------|-------------|
| `/sql SELECT 1` | Execute SQL directly |
| `/diff` | Fullscreen git diff viewer |
| `/model claude-opus-4-6` | Switch AI model |
| `/plan` | Enter plan mode (review actions before execution) |
| `/bypass` | Auto-approve all actions (use carefully) |
| `/connections` | Manage Snowflake connections |

### Snowflake-Specific Features

```bash
# Search for Snowflake objects (tables, views, etc.)
cortex search object "order header"

# Search Snowflake documentation
cortex search docs "time travel"

# Discover semantic views in your account
cortex semantic-views discover

# Describe a semantic view (dimensions, facts, metrics)
cortex semantic-views describe ANALYTICS.CORE.REVENUE_METRICS

# Upload a notebook to your Snowflake Workspace
cortex artifact create notebook my_notebook notebooks/lesson_02_modern_analytics.ipynb

# Query data using natural language via Cortex Analyst
cortex analyst query "total revenue by month" --view=ANALYTICS.CORE.REVENUE_METRICS
```

### Operational Modes

| Mode | How to Activate | Behavior |
|------|----------------|----------|
| **Confirm Actions** | Default | CoCo asks permission before running tools |
| **Plan Mode** | `/plan` or `Ctrl+P` | CoCo explores and plans, then asks for approval before executing |
| **Bypass** | `/bypass` or `Shift+Tab` | Auto-approves all tool calls (use for trusted, repetitive tasks) |

### CoCo for Analysts — Practical Examples

```
> "Show me the top 10 trucks by revenue in June 2022"
  → CoCo writes and runs the SQL, returns results in a table

> "What columns does TB_101.RAW_SUPPORT.TRUCK_REVIEWS have?"
  → CoCo runs DESCRIBE TABLE and shows the schema

> "Create a semantic view over ORDER_HEADER and TRUCK"
  → CoCo invokes the semantic-view skill and walks you through creation

> "Why is my query slow? Here's the query ID: 01b5..."
  → CoCo analyzes the Query Profile and explains bottlenecks

> "Upload this notebook to my workspace"
  → CoCo uses cortex artifact to deploy the .ipynb file
```

---

## Module 7: Best Practices for Snowflake Analytics

### Naming Conventions

| Convention | Example | Why |
|-----------|---------|-----|
| **Fully qualified names** | `TB_101.RAW_POS.ORDER_HEADER` | Avoids ambiguity, works across contexts |
| **snake_case** | `order_count`, `avg_sentiment` | Snowflake convention, readable |
| **Descriptive aliases** | `oh` for ORDER_HEADER, `cl` for CUSTOMER_LOYALTY | Short but recognizable in multi-table JOINs |
| **CTE names describe content** | `daily_revenue`, `scored_reviews` | Self-documenting queries |

### Query Efficiency

```
QUERY OPTIMIZATION CHECKLIST
─────────────────────────────
✓ SELECT only the columns you need (never SELECT *)
✓ Filter early with WHERE on date/partition columns
✓ Use LIMIT when exploring data (don't scan 248M rows to check format)
✓ Re-run the same query? Result cache returns it free in <100ms
✓ Check EXPLAIN before running expensive queries
✓ Review Query Profile after — look for partition pruning % and spillage
✓ Use CTEs to break complex queries into debuggable steps
✓ Prefer QUALIFY over subquery wrappers for top-N per group
```

#### Clustering Keys

For very large tables queried with predictable filters, **clustering keys** improve partition pruning:

```sql
-- Check current clustering info on a table
SELECT SYSTEM$CLUSTERING_INFORMATION('TB_101.RAW_POS.ORDER_HEADER', '(ORDER_TS)');
```

Clustering is most valuable when:
- Table has hundreds of millions+ rows
- Queries consistently filter on the same columns (e.g., date ranges)
- Natural ordering doesn't match query patterns

**Don't over-cluster.** Snowflake's automatic micro-partition organization works well for most tables. Only add explicit clustering keys when Query Profile consistently shows poor pruning on a specific column.

#### Search Optimization Service (SOS)

For point-lookup queries (equality filters, IN lists) on large tables:

```sql
-- Enable SOS on a table (costs credits for maintenance)
ALTER TABLE TB_101.RAW_POS.ORDER_HEADER ADD SEARCH OPTIMIZATION;

-- Check SOS status
SHOW TABLES LIKE 'ORDER_HEADER' IN SCHEMA TB_101.RAW_POS;
-- Look for the SEARCH_OPTIMIZATION column
```

### Cost Management

```
COST CONTROL HIERARCHY
──────────────────────
1. RIGHT-SIZE WAREHOUSES
   • Start X-Small, scale only when needed
   • Per-second billing (60s minimum)

2. AUTO-SUSPEND
   • 60s for dev/ad-hoc
   • 300s for dashboards with frequent queries
   • Never leave warehouses running idle

3. RESOURCE MONITORS
   • Monthly credit caps per warehouse
   • Alert at 75%, suspend at 100%

4. AI FUNCTION DISCIPLINE
   • Always use LIMIT when experimenting
   • Store results in tables (run AI once, query forever)
   • Start with cheapest model (snowflake-arctic)

5. QUERY AWARENESS
   • Check WAREHOUSE_METERING_HISTORY weekly
   • Review QUERY_HISTORY for expensive patterns
   • Use EXPLAIN before large-scale queries
```

### Security & Governance

| Practice | Implementation |
|----------|---------------|
| **Never query production directly** | Use dev databases or clones (see Module 8) |
| **Use roles, not user grants** | RBAC: grant privileges to roles, grant roles to users |
| **Mask sensitive data** | Masking policies on PII columns (email, phone, name) |
| **Share via secure views** | Never share raw tables — use secure views that filter by account |
| **Audit access** | Monitor `SNOWFLAKE.ACCOUNT_USAGE.ACCESS_HISTORY` and `LOGIN_HISTORY` |
| **Use key-pair auth** | Prefer key-pair or PAT over passwords for programmatic access |

### Development Workflow

```
RECOMMENDED ANALYST WORKFLOW
────────────────────────────
1. EXPLORE     → Use Snowsight Database Explorer or #table in CoCo
2. PROTOTYPE   → Write SQL in a Worksheet or Notebook (with LIMIT)
3. EXPLAIN     → Run EXPLAIN to check the execution plan
4. EXECUTE     → Run the query; check Query Profile for surprises
5. ITERATE     → Refine based on profile (add filters, adjust JOINs)
6. DOCUMENT    → Add to a Notebook with Markdown context
7. SHARE       → Export HTML, create a semantic view, or build a dashboard
```

### Collaboration Patterns

| Audience | Tool | How |
|----------|------|-----|
| Other analysts | Shared Workspaces | Collaborate on notebooks with RBAC |
| Business users | Semantic Views | Natural-language queries via Cortex Analyst |
| Executives | Streamlit Dashboards | Interactive visualizations, no SQL required |
| External partners | Secure Data Sharing | Zero-copy sharing via listings or Marketplace |
| AI assistants | Cortex Agents | LLM-powered agents that query semantic views |

---

## Module 8: Snowflake Platform Advantages

### Time Travel

Snowflake automatically maintains historical versions of your data. You can query data **as it existed at any point in the past** — without backups, snapshots, or restore jobs.

```
TIME TRAVEL
───────────
     Past ◄──────────────────────────────► Present
     
     ┌──────┐   ┌──────┐   ┌──────┐   ┌──────┐
     │ T-90 │   │ T-7  │   │ T-1  │   │ NOW  │
     │ days │   │ days │   │ day  │   │      │
     └──────┘   └──────┘   └──────┘   └──────┘
     
     SELECT ... AT(TIMESTAMP => '2025-12-01 09:00:00')
     SELECT ... AT(OFFSET => -3600)  -- 1 hour ago
     SELECT ... BEFORE(STATEMENT => '<query_id>')
```

#### Retention Periods

| Edition | Default Retention | Maximum |
|---------|------------------|---------|
| Standard | 1 day | 1 day |
| Enterprise | 1 day | 90 days |

```sql
-- Set retention on a table (Enterprise edition)
ALTER TABLE TB_101.RAW_POS.ORDER_HEADER SET DATA_RETENTION_TIME_IN_DAYS = 30;
```

#### Querying Historical Data

```sql
-- Query the TRUCK table as it was 1 hour ago
SELECT * FROM TB_101.RAW_POS.TRUCK
AT(OFFSET => -3600)
LIMIT 10;

-- Query as of a specific timestamp (must be within retention period)
SELECT COUNT(*) FROM TB_101.RAW_POS.TRUCK
AT(TIMESTAMP => DATEADD('hour', -2, CURRENT_TIMESTAMP())::TIMESTAMP_NTZ);

-- Query as it was just before a specific query ran
SELECT * FROM TB_101.RAW_POS.MENU
BEFORE(STATEMENT => '01b5f3a2-0000-4c2f-0000-000000000001');
```

#### UNDROP — Recover Deleted Objects

Accidentally dropped a table? Time Travel has your back:

```sql
-- Oops — dropped the wrong table
-- DROP TABLE TB_101.ANALYTICS.MY_ANALYSIS;

-- Recover it (within the retention period)
UNDROP TABLE TB_101.ANALYTICS.MY_ANALYSIS;

-- Also works for schemas and databases
-- UNDROP SCHEMA TB_101.ANALYTICS;
-- UNDROP DATABASE TB_101;
```

#### Practical Use Cases

| Use Case | How |
|----------|-----|
| **Undo a bad UPDATE/DELETE** | Query the table AT a timestamp before the mistake, then re-insert |
| **Compare today vs yesterday** | JOIN current data to `AT(OFFSET => -86400)` version |
| **Audit what changed** | Compare row counts or specific values across time points |
| **Recover dropped objects** | `UNDROP TABLE/SCHEMA/DATABASE` |

### Zero-Copy Cloning

`CREATE ... CLONE` creates an **instant copy** of a database, schema, or table — with **zero additional storage cost** until data diverges.

```
ZERO-COPY CLONING
──────────────────
     Original Table          Cloned Table
     ┌─────────┐             ┌─────────┐
     │ Part 1  │◄────────────│ Part 1  │  ← Shared (no copy)
     │ Part 2  │◄────────────│ Part 2  │  ← Shared (no copy)
     │ Part 3  │◄────────────│ Part 3  │  ← Shared (no copy)
     └─────────┘             └─────────┘
     
     After INSERT into clone:
     ┌─────────┐             ┌─────────┐
     │ Part 1  │◄────────────│ Part 1  │  ← Still shared
     │ Part 2  │◄────────────│ Part 2  │  ← Still shared
     │ Part 3  │             │ Part 3' │  ← New version (only this costs storage)
     └─────────┘             │ Part 4  │  ← New data (costs storage)
                             └─────────┘
```

```sql
-- Clone an entire database (instant, regardless of size)
CREATE OR REPLACE DATABASE TB_101_DEV CLONE TB_101;

-- Clone a single table
CREATE OR REPLACE TABLE TB_101.ANALYTICS.ORDERS_TEST
    CLONE TB_101.RAW_POS.ORDER_HEADER;

-- Clone a schema
CREATE OR REPLACE SCHEMA TB_101.ANALYTICS_DEV
    CLONE TB_101.ANALYTICS;

-- Clone with Time Travel (clone as of a past point in time)
CREATE OR REPLACE TABLE TB_101.ANALYTICS.ORDERS_YESTERDAY
    CLONE TB_101.RAW_POS.ORDER_HEADER
    AT(OFFSET => -86400);
```

#### When to Use Cloning

| Scenario | Benefit |
|----------|---------|
| **Development/testing** | Clone production into dev — test safely without affecting real data |
| **What-if analysis** | Clone a table, run experimental transforms, discard if wrong |
| **Training environments** | Clone the dataset for each trainee — instant, no extra storage |
| **Backup before migration** | Clone before running ALTER or large UPDATEs |
| **Time Travel + Clone** | Recover to a past state by cloning at a historical timestamp |

### Separation of Storage and Compute

This is Snowflake's foundational architectural advantage:

```
TRADITIONAL DATA WAREHOUSE          SNOWFLAKE
─────────────────────────           ──────────────────────
┌─────────────────────┐             ┌──────┐  ┌──────┐  ┌──────┐
│ Fixed Cluster       │             │ WH-1 │  │ WH-2 │  │ WH-3 │
│ ┌─────┐  ┌───────┐ │             │ (XS) │  │ (L)  │  │ (M)  │
│ │ CPU │  │ Disk  │ │             └──┬───┘  └──┬───┘  └──┬───┘
│ │     │──│ (data)│ │                │         │         │
│ └─────┘  └───────┘ │             ┌──┴─────────┴─────────┴──┐
│ Scale = buy more HW │             │   CLOUD STORAGE          │
└─────────────────────┘             │   (unlimited, separate)  │
                                    └──────────────────────────┘
                                    Scale compute and storage
                                    INDEPENDENTLY
```

**What this means for analysts:**
- **Scale compute instantly** — resize a warehouse from XS to 4XL in seconds
- **Pay per-second** — compute costs stop when your warehouse suspends
- **Unlimited concurrency** — spin up separate warehouses for different workloads
- **No data movement** — all warehouses read from the same storage layer

### Secure Data Sharing

Share data across Snowflake accounts **without copying data**. The consumer reads directly from the provider's storage.

```sql
-- Create a share (provider side)
CREATE OR REPLACE SHARE tastybytes_share;

-- Grant access to specific objects
GRANT USAGE ON DATABASE TB_101 TO SHARE tastybytes_share;
GRANT USAGE ON SCHEMA TB_101.RAW_POS TO SHARE tastybytes_share;
GRANT SELECT ON TABLE TB_101.RAW_POS.ORDER_HEADER TO SHARE tastybytes_share;

-- Add consumer accounts
ALTER SHARE tastybytes_share ADD ACCOUNTS = consumer_account;
```

**Key benefits:**
- **Zero data movement** — no ETL, no file transfers, no sync jobs
- **Real-time** — consumers see changes immediately
- **No storage cost for consumers** — only pay for compute to query
- **Revocable** — remove access instantly by removing accounts from the share
- **Marketplace** — publish data products for any Snowflake customer to discover

### Semi-Structured Data (VARIANT)

Snowflake natively stores and queries JSON, Avro, Parquet, and XML using the `VARIANT` data type:

```sql
-- The MENU table has a VARIANT column with health metrics
SELECT
    MENU_ITEM_NAME,
    MENU_ITEM_HEALTH_METRICS_OBJ:menu_item_health_metrics  AS health_metrics
FROM TB_101.RAW_POS.MENU
LIMIT 5;

-- Access nested fields with dot notation or bracket notation
SELECT
    MENU_ITEM_NAME,
    MENU_ITEM_HEALTH_METRICS_OBJ:menu_item_health_metrics.is_healthy_flag::BOOLEAN AS is_healthy,
    MENU_ITEM_HEALTH_METRICS_OBJ:menu_item_health_metrics.ingredients::VARIANT AS ingredients
FROM TB_101.RAW_POS.MENU
WHERE MENU_ITEM_HEALTH_METRICS_OBJ:menu_item_health_metrics.is_healthy_flag::BOOLEAN = TRUE
LIMIT 10;
```

```sql
-- FLATTEN expands arrays into rows
SELECT
    m.MENU_ITEM_NAME,
    f.VALUE::STRING AS ingredient
FROM TB_101.RAW_POS.MENU m,
    LATERAL FLATTEN(
        INPUT => m.MENU_ITEM_HEALTH_METRICS_OBJ:menu_item_health_metrics.ingredients
    ) f
LIMIT 20;
```

### Automatic Performance Features

Snowflake handles many optimizations that other platforms require manual tuning for:

| Feature | What Snowflake Does Automatically | Traditional Warehouse Equivalent |
|---------|----------------------------------|--------------------------------|
| **Micro-partition pruning** | Skips irrelevant partitions using min/max metadata | Manual partitioning, index creation |
| **Result caching** | Returns identical queries instantly (24h, free) | Manual result cache management |
| **Auto-clustering** | Maintains cluster order as data changes (if configured) | Manual VACUUM, REINDEX, REBUILD |
| **Columnar compression** | Stores columns separately with automatic encoding | Manual column stores, compression tuning |
| **Encryption** | AES-256 at rest, TLS in transit — always on | Manual encryption setup, key rotation |
| **Auto-scaling** | Multi-cluster warehouses add/remove clusters on demand | Manual cluster provisioning |

### Platform Advantages Summary

```
WHY SNOWFLAKE FOR ANALYTICS
────────────────────────────
1. TIME TRAVEL        → Undo mistakes, audit changes, compare over time
2. ZERO-COPY CLONE    → Instant dev/test environments, no storage cost
3. STORAGE/COMPUTE    → Independent scaling, per-second billing
4. DATA SHARING       → Zero-copy, real-time, cross-cloud
5. SEMI-STRUCTURED    → JSON/Parquet/Avro native, no ETL to flatten
6. AUTO-OPTIMIZATION  → Pruning, caching, compression — no DBA needed
7. CORTEX AI          → LLMs inside SQL — no data export required
8. GOVERNANCE         → RBAC, masking, auditing, secure sharing built in
```

---

## Appendix

### A. Warehouse Size and Credit Reference

```
┌────────────┬────────────────┬──────────┬────────────────────────────────────┐
│ Size       │ Credits/Hour   │ Servers  │ Typical Use Case                   │
├────────────┼────────────────┼──────────┼────────────────────────────────────┤
│ X-Small    │ 1              │ 1        │ Dev, light queries, testing        │
│ Small      │ 2              │ 2        │ Single-analyst workloads           │
│ Medium     │ 4              │ 4        │ Team analytics, BI                 │
│ Large      │ 8              │ 8        │ Complex transforms, large JOINs    │
│ X-Large    │ 16             │ 16       │ Heavy ETL, data science            │
│ 2X-Large   │ 32             │ 32       │ Large-scale batch processing       │
│ 3X-Large   │ 64             │ 64       │ Very large workloads               │
│ 4X-Large   │ 128            │ 128      │ Enterprise-scale                   │
│ 5X-Large   │ 256            │ 256      │ Massive parallel                   │
│ 6X-Large   │ 512            │ 512      │ Maximum single-cluster             │
└────────────┴────────────────┴──────────┴────────────────────────────────────┘

  Doubling rule: Each size up = 2× credits, 2× servers, ~2× performance.
  Billing: Per-second, 60-second minimum on resume.
```

### B. AI Function Quick Reference

```
┌──────────────────────────────┬──────────────────────────────────────────────┐
│ Function                     │ Syntax                                       │
├──────────────────────────────┼──────────────────────────────────────────────┤
│ Sentiment Analysis           │ SNOWFLAKE.CORTEX.SENTIMENT(text)             │
│                              │ Returns: FLOAT (-1 to +1)                    │
├──────────────────────────────┼──────────────────────────────────────────────┤
│ LLM Completion               │ SNOWFLAKE.CORTEX.COMPLETE(model, prompt)     │
│                              │ Returns: TEXT                                 │
│                              │ Models: snowflake-arctic, llama3.1-70b,      │
│                              │   mistral-large2, claude-3-5-haiku           │
├──────────────────────────────┼──────────────────────────────────────────────┤
│ Translation                  │ SNOWFLAKE.CORTEX.TRANSLATE(text, src, tgt)   │
│                              │ Returns: TEXT                                 │
├──────────────────────────────┼──────────────────────────────────────────────┤
│ Summarization                │ SNOWFLAKE.CORTEX.SUMMARIZE(text)             │
│                              │ Returns: TEXT                                 │
├──────────────────────────────┼──────────────────────────────────────────────┤
│ Question Answering           │ SNOWFLAKE.CORTEX.EXTRACT_ANSWER(text, q)     │
│                              │ Returns: VARIANT (array of answers)          │
├──────────────────────────────┼──────────────────────────────────────────────┤
│ Text Classification          │ SNOWFLAKE.CORTEX.CLASSIFY_TEXT(text, arr)    │
│                              │ Returns: VARIANT (label + confidence)        │
└──────────────────────────────┴──────────────────────────────────────────────┘

  Cost tip: Always use LIMIT when experimenting. Store results in tables
  for repeated analysis. Prefer the cheapest model that meets your needs.
```

### C. SQL Keyword Cheat Sheet

#### CTEs (Common Table Expressions)

```sql
WITH cte_name AS (
    SELECT ... FROM ...
),
another_cte AS (
    SELECT ... FROM cte_name  -- can reference earlier CTEs
)
SELECT * FROM another_cte;
```

#### JOINs

```sql
-- INNER: only matching rows
SELECT * FROM a INNER JOIN b ON a.id = b.id;

-- LEFT: all rows from a, matching from b (NULLs where no match)
SELECT * FROM a LEFT JOIN b ON a.id = b.id;

-- RIGHT: all rows from b, matching from a
SELECT * FROM a RIGHT JOIN b ON a.id = b.id;

-- FULL OUTER: all rows from both (NULLs where no match)
SELECT * FROM a FULL OUTER JOIN b ON a.id = b.id;

-- CROSS: cartesian product (every row × every row)
SELECT * FROM a CROSS JOIN b;
```

#### Window Functions

```sql
-- General syntax
function_name(args) OVER (
    [PARTITION BY col1, col2]       -- reset per group
    [ORDER BY col3 ASC|DESC]        -- order within group
    [ROWS BETWEEN ... AND ...]      -- window frame
)

-- ROW_NUMBER: unique sequential number per partition
ROW_NUMBER() OVER (PARTITION BY city ORDER BY revenue DESC)

-- RANK: rank with gaps (1, 2, 2, 4)
RANK() OVER (ORDER BY score DESC)

-- DENSE_RANK: rank without gaps (1, 2, 2, 3)
DENSE_RANK() OVER (ORDER BY score DESC)

-- LAG/LEAD: previous/next row value
LAG(revenue, 1) OVER (ORDER BY month)    -- previous month
LEAD(revenue, 1) OVER (ORDER BY month)   -- next month

-- Running total
SUM(revenue) OVER (ORDER BY month ROWS UNBOUNDED PRECEDING)
```

#### QUALIFY

```sql
-- Filter on window function results (Snowflake extension)
SELECT city, truck_id, revenue
FROM ...
GROUP BY city, truck_id
QUALIFY ROW_NUMBER() OVER (PARTITION BY city ORDER BY revenue DESC) <= 3;
-- Keeps only top 3 per city
```

#### Filter Order of Operations

```sql
SELECT ...
FROM ...
WHERE ...           -- 1. Filter rows before aggregation
GROUP BY ...        -- 2. Aggregate
HAVING ...          -- 3. Filter groups after aggregation
QUALIFY ...         -- 4. Filter on window function results
ORDER BY ...        -- 5. Sort
LIMIT ...;          -- 6. Truncate output
```

### D. TastyBytes Schema Reference

```
TB_101
├── RAW_POS
│   ├── ORDER_HEADER (248M rows)
│   │   ├── ORDER_ID (NUMBER, PK)
│   │   ├── TRUCK_ID (NUMBER, FK → TRUCK)
│   │   ├── LOCATION_ID (FLOAT, FK → LOCATION)
│   │   ├── CUSTOMER_ID (NUMBER, FK → CUSTOMER_LOYALTY)
│   │   ├── ORDER_TS (TIMESTAMP_NTZ)
│   │   ├── ORDER_AMOUNT (NUMBER)
│   │   ├── ORDER_TOTAL (NUMBER)
│   │   └── ... (ORDER_CHANNEL, SHIFT_ID, DISCOUNT_ID, etc.)
│   │
│   ├── TRUCK (450 rows)
│   │   ├── TRUCK_ID (NUMBER, PK)
│   │   ├── MENU_TYPE_ID (NUMBER, FK → MENU)
│   │   ├── PRIMARY_CITY, REGION, COUNTRY
│   │   ├── MAKE, MODEL, YEAR
│   │   ├── FRANCHISE_FLAG, EV_FLAG
│   │   └── TRUCK_OPENING_DATE (DATE)
│   │
│   ├── MENU (100 rows)
│   │   ├── MENU_ID (NUMBER, PK)
│   │   ├── MENU_TYPE_ID (NUMBER, FK ← TRUCK.MENU_TYPE_ID)
│   │   ├── TRUCK_BRAND_NAME (15 brands)
│   │   │   ⚠ Brand lives HERE, not in TRUCK!
│   │   │   Join: TRUCK.MENU_TYPE_ID → MENU.MENU_TYPE_ID
│   │   │   Use SELECT DISTINCT to avoid fanout (multiple items per brand)
│   │   ├── MENU_ITEM_NAME, ITEM_CATEGORY, ITEM_SUBCATEGORY
│   │   ├── COST_OF_GOODS_USD, SALE_PRICE_USD
│   │   └── MENU_ITEM_HEALTH_METRICS_OBJ (VARIANT)
│   │
│   ├── LOCATION (13K rows)
│   ├── COUNTRY (30 rows)
│   └── FRANCHISE (335 rows)
│
├── RAW_CUSTOMER
│   └── CUSTOMER_LOYALTY (222K rows)
│       ├── CUSTOMER_ID (NUMBER, PK)
│       ├── FIRST_NAME, LAST_NAME
│       ├── CITY, COUNTRY, POSTAL_CODE
│       ├── PREFERRED_LANGUAGE, GENDER
│       ├── FAVOURITE_BRAND, MARITAL_STATUS
│       ├── SIGN_UP_DATE, BIRTHDAY_DATE
│       └── E_MAIL, PHONE_NUMBER
│
├── RAW_SUPPORT
│   └── TRUCK_REVIEWS (124K rows)
│       ├── ORDER_ID (NUMBER, FK → ORDER_HEADER)
│       ├── REVIEW_ID (NUMBER)
│       ├── LANGUAGE (en, fr, de, ja, ko, etc.)
│       ├── SOURCE (1-6)
│       └── REVIEW (TEXT — full review text)
│
├── ANALYTICS (empty — for your derived tables)
├── HARMONIZED (empty — for your harmonized layer)
└── SEMANTIC_LAYER (for semantic views)
```

### E. Truck Brands in TastyBytes

| Brand                | Cuisine Type           |
|----------------------|------------------------|
| Amped Up Franks      | Hot Dogs               |
| Better Off Bread     | Sandwiches             |
| Cheeky Greek         | Greek                  |
| Freezing Point       | Ice Cream              |
| Guac n' Roll         | Mexican                |
| Kitakata Ramen Bar   | Ramen                  |
| Le Coin des Crêpes   | French Crêpes          |
| Nani's Kitchen       | Indian                 |
| Peking Truck         | Chinese                |
| Plant Palace         | Vegan                  |
| Revenge of the Curds | Mac & Cheese           |
| Smoky BBQ            | Barbecue               |
| Tasty Tibs           | Ethiopian              |
| The Mac Shack        | Mac & Cheese           |
| The Mega Melt        | Grilled Cheese         |

### F. Validation Test Results (2026-04-22)

All training data and AI functions were validated against the live Snowflake account.

**Table Row Count Verification:**

| Table | Row Count | Status |
|-------|-----------|--------|
| `TB_101.RAW_POS.ORDER_HEADER` | 248,201,269 | PASS |
| `TB_101.RAW_POS.TRUCK` | 450 | PASS |
| `TB_101.RAW_POS.MENU` | 100 | PASS |
| `TB_101.RAW_POS.LOCATION` | 13,093 | PASS |
| `TB_101.RAW_CUSTOMER.CUSTOMER_LOYALTY` | 222,540 | PASS |
| `TB_101.RAW_SUPPORT.TRUCK_REVIEWS` | 124,593 | PASS |

**Language Codes in TRUCK_REVIEWS:** `en, es, fr, de, ja, ko, pt, it, ru, sv, pl` (ISO codes, NOT full names)

**AI Function Tests:**

| Function | Test Input | Result | Status |
|----------|-----------|--------|--------|
| SENTIMENT | "The food was absolutely delicious..." | 0.844 | PASS |
| COMPLETE | Classification prompt (snowflake-arctic) | "Food Quality" returned | PASS |
| TRANSLATE | Spanish → English | Correct translation | PASS |
| EXTRACT_ANSWER | "What food item?" on review text | Extracted answer returned | PASS |

**SQL Pattern Tests:**

| Pattern | Test | Status |
|---------|------|--------|
| Brand lookup JOIN | ORDER_HEADER → TRUCK → MENU (MENU_TYPE_ID) | PASS |
| QUALIFY + ROW_NUMBER | Top truck per city | PASS |
| LEFT JOIN anti-join | Customers with no orders | PASS |
| CTE chain + aggregate | Chained CTEs with z-score anomaly detection | PASS |
| ACCOUNT_USAGE access | WAREHOUSE_METERING_HISTORY, QUERY_HISTORY | PASS |

**Compile Verification:** All 17 answer key SQL queries compile successfully against Snowflake.

Run `tests/lesson_02_validation.sql` before each training session to re-verify.

### G. Snowsight Navigation Quick Reference

```
┌────────────────────────────────────────────────────────────────────┐
│ PATH                              │ WHAT YOU'LL FIND               │
├────────────────────────────────────┼────────────────────────────────┤
│ Projects > Worksheets              │ SQL editor, saved worksheets   │
│ Projects > Workspaces              │ Notebooks, files, folders      │
│ Projects > Streamlit               │ Streamlit in Snowflake apps    │
│ Data > Databases                   │ Browse schemas, tables, views  │
│ Data > Marketplace                 │ Third-party data products      │
│ Monitoring > Query History         │ Past queries, profiles, stats  │
│ Monitoring > Warehouses            │ Running/suspended WH status    │
│ Monitoring > Resource Monitors     │ Credit usage vs limits         │
│ Admin > Users & Roles              │ RBAC management                │
│ Admin > Cost Management            │ Budgets and spending           │
└────────────────────────────────────┴────────────────────────────────┘
```

### H. Cortex Code Command Reference

```
┌─────────────────────────────────────────────────────────────────────┐
│ CORTEX CODE — ESSENTIAL COMMANDS                                     │
├──────────────────────┬──────────────────────────────────────────────┤
│ CLI                  │                                               │
│  cortex              │ Start interactive REPL                        │
│  cortex -p "query"   │ Non-interactive mode                         │
│  cortex -r last      │ Resume last session                          │
│  cortex -c tspann1   │ Use specific Snowflake connection            │
├──────────────────────┼──────────────────────────────────────────────┤
│ SLASH COMMANDS       │                                               │
│  /help               │ Show help                                    │
│  /status             │ Session status                               │
│  /compact            │ Summarize + free context space               │
│  /fork               │ Branch conversation                          │
│  /rewind             │ Roll back to earlier state                   │
│  /resume             │ Browse previous sessions                     │
│  /plan               │ Enter plan mode                              │
│  /bypass             │ Auto-approve mode                            │
│  /sql <query>        │ Execute SQL inline                           │
│  /diff               │ Git diff viewer                              │
│  /model <name>       │ Switch AI model                              │
│  /connections        │ Manage Snowflake connections                  │
├──────────────────────┼──────────────────────────────────────────────┤
│ SPECIAL SYNTAX       │                                               │
│  @path               │ Include file as context                      │
│  @path$10-50         │ Include specific lines                       │
│  #DB.SCHEMA.TABLE    │ Include table schema + sample data           │
│  $skill-name         │ Invoke a skill                               │
│  !command            │ Run bash command                              │
│  ?                   │ Quick help                                   │
├──────────────────────┼──────────────────────────────────────────────┤
│ SHORTCUTS            │                                               │
│  Enter               │ Submit message                               │
│  Ctrl+J              │ Insert newline                               │
│  Ctrl+C              │ Cancel / exit                                │
│  Ctrl+P              │ Toggle plan mode                             │
│  Ctrl+O              │ Cycle display mode                           │
│  Ctrl+R              │ Search prompt history                        │
│  Shift+Tab           │ Cycle Confirm ↔ Bypass                      │
│  Escape              │ Cancel streaming                             │
└──────────────────────┴──────────────────────────────────────────────┘
```

---

**End of Lesson 2**

Next: Lesson 3 — "Data Engineering: Streams, Tasks, Dynamic Tables & Snowpipe Streaming"

*Author: Timothy Spann | Generated with [Cortex Code](https://docs.snowflake.com/en/user-guide/cortex-code/cortex-code)*
