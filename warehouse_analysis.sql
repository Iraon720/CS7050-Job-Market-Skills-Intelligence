-- CS 7050 Final Project
-- LLM-Based Skill Extraction and Job Market Analysis
-- OLAP and Job Market Analysis

-- Step 16.1: Top 20 Most Requested Skills

SELECT
    s.skill_name,
    COUNT(*) AS job_count,
    ROUND(
        COUNT(*) * 100.0 /
        (SELECT COUNT(*)
         FROM job_market_dw.fact_job_posting),
        2
    ) AS percentage_of_jobs

FROM job_market_dw.bridge_job_skill AS b

JOIN job_market_dw.dim_skill AS s
    ON b.skill_id = s.skill_id

GROUP BY s.skill_id, s.skill_name

ORDER BY job_count DESC, s.skill_name

LIMIT 20;

-- Step 16.2: Top 20 Most Common Job Titles

SELECT
    job_title,
    COUNT(*) AS job_count,
    ROUND(
        COUNT(*) * 100.0 /
        (SELECT COUNT(*)
         FROM job_market_dw.fact_job_posting),
        2
    ) AS percentage_of_jobs
FROM job_market_dw.fact_job_posting
GROUP BY job_title
ORDER BY job_count DESC, job_title
LIMIT 20;


-- Step 16.3: Top 20 Companies by Job Postings

SELECT
    c.company_name,
    COUNT(*) AS job_count,
    ROUND(
        COUNT(*) * 100.0 /
        (SELECT COUNT(*)
         FROM job_market_dw.fact_job_posting),
        2
    ) AS percentage_of_jobs
FROM job_market_dw.fact_job_posting AS f
JOIN job_market_dw.dim_company AS c
    ON f.company_id = c.company_id
GROUP BY c.company_id, c.company_name
ORDER BY job_count DESC, c.company_name
LIMIT 20;

-- Step 16.4: Job Distribution by Search Country

SELECT
    l.country AS search_country,
    COUNT(*) AS job_count,
    ROUND(
        COUNT(*) * 100.0 /
        (SELECT COUNT(*)
         FROM job_market_dw.fact_job_posting),
        2
    ) AS percentage_of_jobs
FROM job_market_dw.fact_job_posting AS f
JOIN job_market_dw.dim_location AS l
    ON f.location_id = l.location_id
GROUP BY l.country
ORDER BY job_count DESC, l.country;

-- Step 16.5: Skill Demand by Experience Level

WITH skill_demand AS (
    SELECT
        f.job_level,
        s.skill_name,
        COUNT(*) AS job_count
    FROM job_market_dw.fact_job_posting AS f

    JOIN job_market_dw.bridge_job_skill AS b
        ON f.job_id = b.job_id

    JOIN job_market_dw.dim_skill AS s
        ON b.skill_id = s.skill_id

    GROUP BY f.job_level, s.skill_name
),
ranked_skills AS (
    SELECT
        job_level,
        skill_name,
        job_count,
        ROW_NUMBER() OVER (
            PARTITION BY job_level
            ORDER BY job_count DESC, skill_name
        ) AS skill_rank
    FROM skill_demand
)
SELECT
    job_level,
    skill_rank,
    skill_name,
    job_count
FROM ranked_skills
WHERE skill_rank <= 10
ORDER BY job_level, skill_rank;

-- Step 16.6: Job Distribution by Work Arrangement

SELECT
    job_type,
    COUNT(*) AS job_count,
    ROUND(
        COUNT(*) * 100.0 /
        (SELECT COUNT(*)
         FROM job_market_dw.fact_job_posting),
        2
    ) AS percentage_of_jobs
FROM job_market_dw.fact_job_posting
GROUP BY job_type
ORDER BY job_count DESC, job_type;

-- Step 16.7: AI and Software Engineering Skills

SELECT
    s.skill_name,
    COUNT(*) AS job_count
FROM job_market_dw.fact_job_posting AS f

JOIN job_market_dw.bridge_job_skill AS b
    ON f.job_id = b.job_id

JOIN job_market_dw.dim_skill AS s
    ON b.skill_id = s.skill_id

WHERE f.job_title ILIKE '%software engineer%'
    OR f.job_title ILIKE '%software developer%'
    OR f.job_title ILIKE '%machine learning%'
    OR f.job_title ILIKE '%artificial intelligence%'
    OR f.job_title ILIKE '%ai engineer%'
    OR f.job_title ILIKE '%data scientist%'

GROUP BY s.skill_id, s.skill_name
ORDER BY job_count DESC, s.skill_name
LIMIT 20;

-- Step 16.8: Skill Co-occurrence Analysis

WITH top_skills AS (
    SELECT skill_id
    FROM job_market_dw.bridge_job_skill
    GROUP BY skill_id
    ORDER BY COUNT(*) DESC, skill_id
    LIMIT 20
),
filtered_skills AS (
    SELECT b.job_id, b.skill_id
    FROM job_market_dw.bridge_job_skill AS b
    JOIN top_skills AS t
        ON b.skill_id = t.skill_id
)
SELECT
    s1.skill_name AS skill_1,
    s2.skill_name AS skill_2,
    COUNT(*) AS co_occurrence_count,
    ROUND(
        COUNT(*) * 100.0 /
        (SELECT COUNT(*)
         FROM job_market_dw.fact_job_posting),
        2
    ) AS support_percentage
FROM filtered_skills AS a
JOIN filtered_skills AS b
    ON a.job_id = b.job_id
    AND a.skill_id < b.skill_id
JOIN job_market_dw.dim_skill AS s1
    ON a.skill_id = s1.skill_id
JOIN job_market_dw.dim_skill AS s2
    ON b.skill_id = s2.skill_id
GROUP BY s1.skill_name, s2.skill_name
ORDER BY co_occurrence_count DESC, skill_1, skill_2
LIMIT 20;

-- Step 16.9: Skill Demand by Work Arrangement

WITH skill_demand AS (
    SELECT
        f.job_type,
        s.skill_name,
        COUNT(*) AS job_count
    FROM job_market_dw.fact_job_posting AS f

    JOIN job_market_dw.bridge_job_skill AS b
        ON f.job_id = b.job_id

    JOIN job_market_dw.dim_skill AS s
        ON b.skill_id = s.skill_id

    GROUP BY f.job_type, s.skill_name
),
ranked_skills AS (
    SELECT
        job_type,
        skill_name,
        job_count,
        ROW_NUMBER() OVER (
            PARTITION BY job_type
            ORDER BY job_count DESC, skill_name
        ) AS skill_rank
    FROM skill_demand
),
type_totals AS (
    SELECT
        job_type,
        COUNT(*) AS total_jobs
    FROM job_market_dw.fact_job_posting
    GROUP BY job_type
)
SELECT
    r.job_type,
    r.skill_rank,
    r.skill_name,
    r.job_count,
    ROUND(
        r.job_count * 100.0 / t.total_jobs, 2
    ) AS percentage_of_jobs
FROM ranked_skills AS r
JOIN type_totals AS t
    ON r.job_type = t.job_type
WHERE r.skill_rank <= 10
ORDER BY r.job_type, r.skill_rank;

-- Step 16.10: Average Skills Required by Job Level

SELECT
    job_level,
    COUNT(*) AS total_jobs,
    SUM(skill_count) AS total_skill_occurrences,
    ROUND(AVG(skill_count), 2) AS avg_skills_per_job,
    MIN(skill_count) AS min_skills,
    MAX(skill_count) AS max_skills
FROM job_market_dw.fact_job_posting
GROUP BY job_level
ORDER BY avg_skills_per_job DESC;
