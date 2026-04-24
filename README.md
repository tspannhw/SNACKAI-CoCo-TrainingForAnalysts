# Snowflake for Modern Analytics — Training Series

**Lesson 2: Warehouses, Queries, AI Functions & Advanced SQL**

A step-by-step training session for analysts learning Snowflake, built around the
TastyBytes food truck dataset (248M+ orders, 124K customer reviews, 450 trucks across
15 brands worldwide).

## Quick Start

```sql
-- 1. Set your context
USE WAREHOUSE SNOWFLAKE_LEARNING_WH;
USE DATABASE TB_101;

-- 2. Verify the environment (run the full test suite)
-- Open and execute: tests/lesson_02_validation.sql
```

## Deliverables

| File | Purpose | Lines |
|------|---------|-------|
| `docs/lesson_02_modern_analytics.md` | Full training guide with explanations, diagrams, and examples | 2,310 |
| `scripts/lesson_02_exercises.sql` | 23 exercise prompts (no solutions) for students | 575 |
| `scripts/lesson_02_answer_key.sql` | Complete solutions with inline comments explaining approach | 1,161 |
| `notebooks/lesson_02_modern_analytics.ipynb` | Interactive Snowflake Workspace notebook (44 cells) | — |
| `tests/lesson_02_validation.sql` | 12 automated pre-session environment checks | 193 |
| [Google Slides (Full, 59 slides)](https://docs.google.com/presentation/d/13KOjcz0xakC44jZQZ7ClQE8qyQTruAFnRafZZoeUD8w/edit) | 59-slide instructor presentation covering all 8 modules | — |
| [Google Slides (Original, 27 slides)](https://docs.google.com/presentation/d/1jYBKBPgSZHY_oZLvjQxavKiwL7NPdCT8iFQ74D-6Rzk/edit) | Original ~27-slide deck (Modules 1-4 only) | — |

## Curriculum

### Module 1: Warehouses
- What a warehouse is (compute cluster, separation from storage)
- Sizes and credit costs (X-Small at 1 credit/hr through 6X-Large at 512)
- Auto-suspend, auto-resume, multi-cluster scaling
- Resource monitors for cost governance
- Warehouse strategy pattern (ingest / transform / analytics / AI / dashboard)

### Module 2: Queries
- Query execution, micro-partitions, columnar storage
- Three-layer cache (result cache, local disk, remote disk)
- Partition pruning — how filters reduce data scanned
- EXPLAIN plans and Query Profile in Snowsight
- Query history for self-diagnosis

### Module 3: AI Functions
- `SNOWFLAKE.CORTEX.SENTIMENT()` — score text -1 to +1
- `SNOWFLAKE.CORTEX.COMPLETE()` — free-form LLM prompts (snowflake-arctic, claude-3-5-haiku, mistral-large2, llama3.1-70b)
- `SNOWFLAKE.CORTEX.TRANSLATE()` — language translation
- `SNOWFLAKE.CORTEX.SUMMARIZE()` — text summarization
- `SNOWFLAKE.CORTEX.EXTRACT_ANSWER()` — question answering over text
- Model selection guidance (always prefer smallest/cheapest model)

### Module 4: Advanced SQL
- CTEs — basic and chained (anomaly detection with z-scores)
- JOIN types — INNER, LEFT, FULL OUTER, CROSS (anti-join pattern)
- Window functions — ROW_NUMBER, RANK, LAG, LEAD, running SUM
- QUALIFY clause — filter on window functions without subqueries
- Capstone: CTE + JOIN + AI SENTIMENT + QUALIFY combined

### Module 5: Snowsight, Workspaces & Notebooks
- Snowsight navigation (Projects, Data, Monitoring, Admin)
- Worksheets vs Notebooks comparison
- Workspaces (private, shared, Git-integrated)
- Notebooks: cell types (SQL, Python, Markdown), cell referencing, interactive datagrid
- Developer tools (Terminal, Scratchpad, Variables Explorer)
- Scheduling with Notebook Project Objects (NPOs)

### Module 6: Cortex Code CLI
- Getting started (`cortex`, `cortex -p`, `cortex -r last`)
- Keyboard shortcuts and special syntax (`@file`, `#table`, `$skill`, `!cmd`)
- Slash commands (`/compact`, `/fork`, `/rewind`, `/plan`, `/sql`)
- Snowflake features (`cortex search`, `cortex semantic-views`, `cortex artifact`)
- Operational modes (Confirm, Plan, Bypass)

### Module 7: Best Practices for Snowflake Analytics
- Naming conventions (fully qualified names, snake_case, descriptive CTEs)
- Query efficiency (column selection, filtering, caching, EXPLAIN, clustering keys)
- Cost management (right-sizing, auto-suspend, resource monitors, AI function discipline)
- Security and governance (RBAC, masking policies, secure views, audit)
- Development workflow (explore, prototype, explain, execute, iterate, document, share)

### Module 8: Snowflake Platform Advantages
- Time Travel (`AT`, `BEFORE`, `UNDROP`, retention periods)
- Zero-Copy Cloning (instant dev/test environments, no storage cost)
- Separation of storage and compute (independent scaling, per-second billing)
- Secure Data Sharing (zero-copy, cross-account, Marketplace)
- Semi-structured data (VARIANT, dot notation, LATERAL FLATTEN)
- Automatic performance features (pruning, caching, encryption, auto-clustering)

## Exercises

23 exercises across 6 modules with progressive difficulty:

| Module | Exercises | Difficulty Range |
|--------|-----------|-----------------|
| 1: Warehouses | 1.1 – 1.3 | Beginner → Intermediate |
| 2: Queries | 2.1 – 2.4 | Beginner → Intermediate |
| 3: AI Functions | 3.1 – 3.5 | Beginner → Advanced |
| 4: Advanced SQL | 4.1 – 4.5 | Beginner → Advanced |
| 7: Best Practices | 7.1 – 7.2 | Beginner → Intermediate |
| 8: Platform Advantages | 8.1 – 8.4 | Beginner → Advanced |

The capstone (exercise 4.5) chains CTEs with AI sentiment scoring, multi-table JOINs, window functions, and QUALIFY.

## Dataset

All exercises use **TastyBytes (TB_101)** — a food truck business with operations in 30 countries:

| Table | Rows | Purpose |
|-------|------|---------|
| `TB_101.RAW_POS.ORDER_HEADER` | 248,201,269 | Sales transactions |
| `TB_101.RAW_POS.TRUCK` | 450 | Truck fleet details |
| `TB_101.RAW_POS.MENU` | 100 | Menu items and pricing |
| `TB_101.RAW_POS.LOCATION` | 13,093 | Operating locations |
| `TB_101.RAW_CUSTOMER.CUSTOMER_LOYALTY` | 222,540 | Customer profiles |
| `TB_101.RAW_SUPPORT.TRUCK_REVIEWS` | 124,593 | Customer reviews (11 languages) |

Language codes in `TRUCK_REVIEWS`: `en`, `es`, `fr`, `de`, `ja`, `ko`, `pt`, `it`, `ru`, `sv`, `pl`

## Pre-Session Validation

Run `tests/lesson_02_validation.sql` before each session. It checks:

1. Warehouse exists and is accessible
2. All 6 tables have expected row counts
3. Language codes are correct in TRUCK_REVIEWS
4. SENTIMENT, COMPLETE, TRANSLATE, EXTRACT_ANSWER all work
5. JOIN chain (ORDER_HEADER -> TRUCK -> MENU brand lookup) works
6. ACCOUNT_USAGE views are accessible
7. QUALIFY with ROW_NUMBER runs correctly
8. LEFT JOIN anti-pattern works

## Project Structure

```
traininganalysts/
├── AGENTS.md                                    # Project rules and conventions
├── README.md                                    # This file
├── .gitignore
├── docs/
│   └── lesson_02_modern_analytics.md            # Full training document
├── notebooks/
│   └── lesson_02_modern_analytics.ipynb         # Snowflake Workspace notebook
├── scripts/
│   ├── lesson_02_exercises.sql                  # Exercise prompts
│   └── lesson_02_answer_key.sql                 # Solutions with comments
├── tests/
│   └── lesson_02_validation.sql                 # Pre-session environment checks
├── dashboard/                                   # (future) Streamlit dashboards
├── app/                                         # (future) React application
├── diagrams/                                    # (future) Architecture diagrams
├── images/                                      # (future) Training images
└── agent_docs/                                  # (future) Reference docs
```

## Conventions

- **Fully qualified names**: `TB_101.RAW_POS.ORDER_HEADER` (never bare table names)
- **CTEs over subqueries**: Always prefer `WITH ... AS` for readability
- **snake_case**: All aliases and object names
- **Warehouse**: `SNOWFLAKE_LEARNING_WH` for all exercises
- **AI model preference**: Smallest/cheapest model first (snowflake-arctic for classification)
- **Cost awareness**: LIMIT on AI function queries, resource monitors on warehouses

## Next Steps with Cortex Code

After completing Lesson 2, extend your work:

- `/semantic-view` — Create semantic views over TastyBytes data
- `/cortex-agent` — Build a natural-language agent for analytics
- `/cost-intelligence` — Monitor warehouse spending
- `/data-quality` — Add data quality monitors to tables
- `/workload-performance-analysis` — Analyze query performance patterns

## Requirements

- Snowflake account with access to `TB_101` database
- `SNOWFLAKE_LEARNING_WH` warehouse (X-Small)
- Cortex AI functions enabled
- `SNOWFLAKE.ACCOUNT_USAGE` view access
- Snowsight web UI ([app.snowflake.com](https://app.snowflake.com))
- Snowflake Workspace access (for Notebooks, Module 5)
- Cortex Code CLI installed (for Module 6) — see [docs](https://docs.snowflake.com/en/user-guide/cortex-code/cortex-code-cli)

## Author

**Timothy Spann** — Senior Solution Engineer / Data Engineer
- GitHub: [github.com/tspannhw](https://github.com/tspannhw)

*Generated with [Cortex Code](https://docs.snowflake.com/en/user-guide/cortex-code/cortex-code)*
