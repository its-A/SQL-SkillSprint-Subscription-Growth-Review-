/* ============================================================================
   SkillSprint — Subscription Growth Review (SQL Data Analysis Project)
   Database: SQLite (skillsprint.db)
   Workflow: Data Collection, Inspection, Cleaning, Analysis, & EDA
   ============================================================================ */

-- ============================================================================
-- TASK 1: LOAD & INSPECT THE RAW DATA
-- ============================================================================
-- (After importing weekly_growth.csv into weekly_growth_raw)

-- View all raw records
SELECT rowid, *
FROM weekly_growth_raw;

-- Inspect data quality issues (row count, case-sensitive regions, missing values)
SELECT 
    COUNT(*) AS total_raw_rows,
    COUNT(DISTINCT region) AS case_sensitive_regions,
    SUM(CASE WHEN support_tickets = '' OR support_tickets IS NULL THEN 1 ELSE 0 END) AS missing_ticket_rows
FROM weekly_growth_raw;


-- ============================================================================
-- TASK 2: CLEAN, PREPROCESS & STORE THE DATA
-- ============================================================================
-- Fixes:
-- 1. Deduplicates exact duplicate rows via SELECT DISTINCT
-- 2. Standardizes region names to Title Case ('north' -> 'North')
-- 3. Imputes missing support_tickets with the median of valid rows (18)
-- 4. Casts numeric columns to INTEGER
-- 5. Engineers conversion_rate = ROUND((paid_subscriptions / signups) * 100.0, 2)

DROP TABLE IF EXISTS weekly_growth_cleaned;

CREATE TABLE weekly_growth_cleaned AS
WITH valid_tickets AS (
    SELECT 
        CAST(support_tickets AS INTEGER) AS tickets,
        ROW_NUMBER() OVER (ORDER BY CAST(support_tickets AS INTEGER)) AS rn,
        COUNT(*) OVER () AS cnt
    FROM weekly_growth_raw
    WHERE support_tickets != '' AND support_tickets IS NOT NULL
),
median_calc AS (
    SELECT CAST(AVG(tickets) AS INTEGER) AS median_tickets
    FROM valid_tickets
    WHERE rn IN ((cnt + 1) / 2, (cnt + 2) / 2)
)
SELECT DISTINCT
    week,
    UPPER(SUBSTR(TRIM(region), 1, 1)) || LOWER(SUBSTR(TRIM(region), 2)) AS region,
    CAST(signups AS INTEGER) AS signups,
    CAST(active_users AS INTEGER) AS active_users,
    CAST(paid_subscriptions AS INTEGER) AS paid_subscriptions,
    CAST(revenue AS INTEGER) AS revenue,
    CASE 
        WHEN support_tickets = '' OR support_tickets IS NULL 
        THEN (SELECT median_tickets FROM median_calc)
        ELSE CAST(support_tickets AS INTEGER)
    END AS support_tickets,
    ROUND((CAST(paid_subscriptions AS REAL) / CAST(signups AS REAL)) * 100.0, 2) AS conversion_rate
FROM weekly_growth_raw;

-- Verify cleaned dataset (12 rows)
SELECT *
FROM weekly_growth_cleaned
ORDER BY week ASC, region ASC;


-- ============================================================================
-- TASK 3: PERFORM BUSINESS ANALYSIS
-- ============================================================================

-- 3.1 Overall Performance: What is the total revenue and average conversion rate?
SELECT 
    COUNT(*) AS total_records,
    SUM(signups) AS total_signups,
    SUM(paid_subscriptions) AS total_paid_subscriptions,
    SUM(revenue) AS total_revenue,
    ROUND(AVG(conversion_rate), 2) AS avg_conversion_rate
FROM weekly_growth_cleaned;

-- 3.2 Regional Performance: Which region generates the highest total revenue?
SELECT 
    region,
    SUM(signups) AS total_signups,
    SUM(paid_subscriptions) AS total_paid_subscriptions,
    SUM(revenue) AS total_revenue,
    ROUND(AVG(conversion_rate), 2) AS avg_conversion_rate
FROM weekly_growth_cleaned
GROUP BY region
ORDER BY total_revenue DESC;

-- 3.3 Peak Single-Week Performance: Which single record had the highest revenue?
SELECT 
    week,
    region,
    signups,
    paid_subscriptions,
    revenue,
    conversion_rate
FROM weekly_growth_cleaned
ORDER BY revenue DESC
LIMIT 1;


-- ============================================================================
-- TASK 4: EXPLORATORY DATA ANALYSIS (EDA) REVIEW
-- ============================================================================

-- 4.1 Weekly Revenue Trend: How did revenue and conversions trend week over week?
SELECT 
    week,
    SUM(signups) AS weekly_signups,
    SUM(paid_subscriptions) AS weekly_paid_subscriptions,
    SUM(revenue) AS weekly_revenue,
    ROUND(AVG(conversion_rate), 2) AS avg_weekly_conversion_rate,
    SUM(support_tickets) AS weekly_support_tickets
FROM weekly_growth_cleaned
GROUP BY week
ORDER BY week ASC;

-- 4.2 Support Ticket Outlier: Which record experienced the highest support ticket volume?
SELECT 
    week,
    region,
    signups,
    paid_subscriptions,
    revenue,
    support_tickets,
    conversion_rate
FROM weekly_growth_cleaned
ORDER BY support_tickets DESC
LIMIT 1;
