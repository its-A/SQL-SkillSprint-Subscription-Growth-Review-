# SQL-SkillSprint-Subscription-Growth-Review

In SQL, we can transform raw, uncleaned data into structured analytical tables that surface meaningful business insights. In this project, we complete a full end-to-end analytics workflow using SQL (**SQLite**) and **Tableau**—covering **data collection, preprocessing, storage, exploratory data analysis (EDA), data visualization, and dual-audience data storytelling**—to evaluate a subscription growth campaign.

---

## Table of Contents

- [Project Overview](#project-overview)
- [Business Problem](#business-problem)
- [Dataset Overview](#dataset-overview)
- [Data Collection & Inspection](#data-collection--inspection)
- [Data Cleaning & Preprocessing](#data-cleaning--preprocessing)
- [Key Business Analysis](#key-business-analysis)
  - [Overall Revenue & Conversion Performance](#overall-revenue--conversion-performance)
  - [Regional Performance](#regional-performance)
  - [Peak Single-Week Performance](#peak-single-week-performance)
  - [Weekly Revenue Trends (EDA)](#weekly-revenue-trends-eda)
  - [Support Ticket Outlier Analysis (EDA)](#support-ticket-outlier-analysis-eda)
- [Data Visualizations (Tableau)](#data-visualizations-tableau)
- [Stakeholder Reports](#stakeholder-reports)
  - [Technical Report (Product Analytics Team)](#technical-report-product-analytics-team)
  - [Non-Technical Report (Executive Leadership Team)](#non-technical-report-executive-leadership-team)
- [Conclusions](#conclusions)

---

## Project Overview

This project analyzes weekly performance data from **SkillSprint**, an online learning platform that offers short subscription-based courses. Using **SQL** and **Tableau**, the goal is to inspect raw CSV records, clean data quality issues directly in the database, engineer conversion metrics, visualize campaign performance, and produce actionable findings for both technical and non-technical stakeholders.

---

## Business Problem
SkillSprint recently launched a new weekend promotion to increase paid subscriptions. At the end of the quarter, the business team wants a clear review of how the campaign performed.

However, raw weekly records alone contain data quality issues—inconsistent text casing, a missing support ticket value, and an exact duplicate row—that distort aggregate reporting. The company needs a cleaned analytical view of its data to evaluate revenue growth, regional performance, conversion efficiency, and customer support impact.

---

## Dataset Overview

| Table | Purpose |
| :--- | :--- |
| `weekly_growth_raw` | Staging table holding the 13 raw records imported from `weekly_growth.csv` |
| `weekly_growth_cleaned` | Cleaned analytical table (12 deduplicated records) with standardized regions, median-imputed support tickets, and engineered conversion rates |

### Schema Details (`weekly_growth_cleaned`)

| Column | Data Type | Purpose |
| :--- | :--- | :--- |
| `week` | `TEXT` | Reporting week identifier (`2025-W01` through `2025-W06`) |
| `region` | `TEXT` | Geographic market standardized to Title Case (`North`, `South`, `East`, `West`) |
| `signups` | `INTEGER` | Weekly new user signups |
| `active_users` | `INTEGER` | Weekly active platform users |
| `paid_subscriptions` | `INTEGER` | Weekly paid subscription conversions |
| `revenue` | `INTEGER` | Weekly subscription revenue (`$`) |
| `support_tickets` | `INTEGER` | Weekly customer support tickets (missing value imputed with median = `18`) |
| `conversion_rate` | `REAL` | Engineered metric: `ROUND((CAST(paid_subscriptions AS REAL) / CAST(signups AS REAL)) * 100.0, 2)` |

---

## Data Collection & Inspection

```sql
-- Inspect raw record count and data quality issues
SELECT 
    COUNT(*) AS total_raw_rows,
    COUNT(DISTINCT region) AS case_sensitive_regions,
    SUM(CASE WHEN support_tickets = '' OR support_tickets IS NULL THEN 1 ELSE 0 END) AS missing_ticket_rows
FROM weekly_growth_raw;
```

| total_raw_rows | case_sensitive_regions | missing_ticket_rows |
| :--- | :--- | :--- |
| 13 | 5 (`North`, `north`, `South`, `East`, `West`) | 1 |

**Inspection Findings:**
1. **Inconsistent Capitalization:** Row 3 (`2025-W02`) contains `'north'` in lowercase instead of `'North'`.
2. **Missing Value:** Row 10 (`2025-W05`, `South`) has a blank value (`''`) in `support_tickets`.
3. **Exact Duplicate Row:** Rows 12 and 13 (`2025-W06`, `West`) are identical (`123` signups, `$2,600` revenue).

---

## Data Cleaning & Preprocessing

```sql
-- Clean, standardize, impute missing support_tickets with the median (18),
-- remove exact duplicates via SELECT DISTINCT, and engineer conversion_rate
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
```

### Cleaned Dataset (`weekly_growth_cleaned` — 12 Rows)

| week | region | signups | active_users | paid_subscriptions | revenue | support_tickets | conversion_rate |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| 2025-W01 | North | 120 | 410 | 24 | $2,400 | 18 | 20.00% |
| 2025-W01 | South | 95 | 360 | 19 | $1,900 | 15 | 20.00% |
| 2025-W02 | North | 130 | 430 | 27 | $2,700 | 20 | 20.77% |
| 2025-W02 | South | 102 | 372 | 18 | $1,800 | 17 | 17.65% |
| 2025-W03 | East | 88 | 300 | 14 | $1,400 | 14 | 15.91% |
| 2025-W03 | West | 110 | 395 | 25 | $2,500 | 19 | 22.73% |
| 2025-W04 | East | 92 | 315 | 16 | $1,600 | 16 | 17.39% |
| 2025-W04 | West | 118 | 402 | 24 | $2,400 | 35 | 20.34% |
| 2025-W05 | North | 140 | 455 | 31 | $3,100 | 21 | 22.14% |
| 2025-W05 | South | 108 | 380 | 20 | $2,000 | 18 *(imputed)* | 18.52% |
| 2025-W06 | East | 97 | 320 | 17 | $1,700 | 15 | 17.53% |
| 2025-W06 | West | 123 | 418 | 26 | $2,600 | 18 | 21.14% |

---

## Key Business Analysis

### Overall Revenue & Conversion Performance

```sql
-- What is the overall revenue and average conversion rate across the cleaned dataset?
SELECT 
    COUNT(*) AS total_records,
    SUM(signups) AS total_signups,
    SUM(paid_subscriptions) AS total_paid_subscriptions,
    SUM(revenue) AS total_revenue,
    ROUND(AVG(conversion_rate), 2) AS avg_conversion_rate
FROM weekly_growth_cleaned;
```

| total_records | total_signups | total_paid_subscriptions | total_revenue | avg_conversion_rate |
| :--- | :--- | :--- | :--- | :--- |
| 12 | 1,323 | 261 | $26,100 | 19.51% |

### Regional Performance

```sql
-- Which region generates the highest total revenue?
SELECT 
    region,
    SUM(signups) AS total_signups,
    SUM(paid_subscriptions) AS total_paid_subscriptions,
    SUM(revenue) AS total_revenue,
    ROUND(AVG(conversion_rate), 2) AS avg_conversion_rate
FROM weekly_growth_cleaned
GROUP BY region
ORDER BY total_revenue DESC;
```

| region | total_signups | total_paid_subscriptions | total_revenue | avg_conversion_rate |
| :--- | :--- | :--- | :--- | :--- |
| North | 390 | 82 | $8,200 | 20.97% |
| West | 351 | 75 | $7,500 | 21.40% |
| South | 305 | 57 | $5,700 | 18.72% |
| East | 277 | 47 | $4,700 | 16.94% |

![Total Revenue by Region](images/total_revenue_by_region.png)

### Peak Single-Week Performance

```sql
-- Which single weekly regional record generated the highest revenue?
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
```

| week | region | signups | paid_subscriptions | revenue | conversion_rate |
| :--- | :--- | :--- | :--- | :--- | :--- |
| 2025-W05 | North | 140 | 31 | $3,100 | 22.14% |

### Weekly Revenue Trends (EDA)

```sql
-- How did total revenue, signups, and support tickets trend week over week?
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
```

| week | weekly_signups | weekly_paid_subscriptions | weekly_revenue | avg_weekly_conversion_rate | weekly_support_tickets |
| :--- | :--- | :--- | :--- | :--- | :--- |
| 2025-W01 | 215 | 43 | $4,300 | 20.00% | 33 |
| 2025-W02 | 232 | 45 | $4,500 | 19.21% | 37 |
| 2025-W03 | 198 | 39 | $3,900 | 19.32% | 33 |
| 2025-W04 | 210 | 40 | $4,000 | 18.87% | 51 |
| 2025-W05 | 248 | 51 | $5,100 | 20.33% | 39 |
| 2025-W06 | 220 | 43 | $4,300 | 19.34% | 33 |

![Weekly Revenue Trend](images/weekly_revenue_trend.png)

### Support Ticket Outlier Analysis (EDA)

```sql
-- Which record experienced the highest customer support ticket volume?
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
```

| week | region | signups | paid_subscriptions | revenue | support_tickets | conversion_rate |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| 2025-W04 | West | 118 | 24 | $2,400 | 35 | 20.34% |

---

## Data Visualizations (Tableau)

Below is the combined **SkillSprint Subscription Growth Review Dashboard** built in Tableau using the cleaned SQL dataset (`weekly_growth_cleaned.csv`):

![SkillSprint Subscription Growth Review Dashboard](images/dashboard.png)

---

## Stakeholder Reports

### Technical Report (Product Analytics Team)

- **Objective:** Review weekly subscription performance after the weekend promotion.
- **Data Preparation:**
  - The raw dataset (`13` rows) contained inconsistent region capitalization (`'north'` vs. `'North'`), one missing `support_tickets` value (`2025-W05` in `South`), and one exact duplicate row (`2025-W06` in `West`).
  - Using SQL, `region` values were standardized to Title Case, the missing `support_tickets` value was imputed with the median of available ticket values (`18`), and `SELECT DISTINCT` removed the duplicate row, yielding `12` clean records.
- **Key Metrics:**
  - **Total Revenue:** `$26,100`
  - **Top Revenue Region:** `North` (`$8,200`)
  - **Highest Revenue Week:** `2025-W05` (`$3,100` single-region peak in `North`; `$5,100` combined weekly total)
  - **Average Conversion Rate:** `19.51%`
- **EDA Notes:**
  - Revenue appears stronger in the later weeks (`2025-W05` reaches the campaign peak of `$5,100`).
  - One **West-region** record (`2025-W04`) has the highest support ticket value (`35` tickets—nearly double the `18`-ticket median) and should be reviewed as a possible outlier or customer friction point.
- **Recommendation:** Continue tracking revenue and conversion rate, and segment support tickets by issue type to determine whether higher promotional activity is creating new user onboarding or billing issues.

### Non-Technical Report (Executive Leadership Team)

> We reviewed weekly performance after the weekend promotion to understand how subscription growth changed over the quarter. The strongest result is that revenue and conversions improved over time, reaching **$26,100 in total revenue** with an average **19.51% conversion rate**, led by the **North ($8,200)** and **West ($7,500)** regions. This matters because it suggests the campaign is helping turn new signups into paid subscribers. However, one part of the data (**West region in Week 4**, with **35 support tickets**) also shows unusually high support demand, so growth should be reviewed together with user experience. As a next step, the company should continue the campaign while investigating support ticket causes. For the presentation, I would recommend:
> 1. **A Line Chart showing revenue by week (`2025-W01` to `2025-W06`)** to highlight campaign growth peaking in Week 5 (`$5,100`).
> 2. **A Bar Chart comparing total revenue by region** to show regional performance across `North`, `West`, `South`, and `East`.

---

## Conclusions

Based on this project:

- There are **12 valid weekly records** and **$26,100 in total revenue** across **261 paid subscriptions** after data cleaning.
- **North** is the region that generates the strongest total revenue performance (**$8,200**), while **West** achieves the highest average conversion rate (**21.40%**).
- **2025-W05** is the highest-performing week, generating **$3,100** in single-region revenue (`North`) and **$5,100** in combined weekly revenue.
- **19.51%** is the average signup-to-paid conversion rate across the quarter.
- **West (`2025-W04`)** experienced the highest support ticket activity (**35 tickets**), underscoring the need to monitor customer support volume alongside promotional growth.
