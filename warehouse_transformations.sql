-- CS 7050 Final Project
-- LLM-Based Skill Extraction and Job Market Analysis
-- Warehouse Transformations

-- Step 15.12.1: Validate Staging Table Records

SELECT
    COUNT(*) AS total_records,
    COUNT(DISTINCT job_link) AS unique_jobs,
    COUNT(*) - COUNT(DISTINCT job_link) AS duplicate_jobs,
    SUM(skill_count) AS total_skill_occurrences,
    ROUND(AVG(skill_count), 2) AS avg_skills_per_job,
    MIN(skill_count) AS min_skills,
    MAX(skill_count) AS max_skills
FROM job_market_dw.staging_job_postings;

-- Step 15.12.2: Validate Individual Skill Lists

SELECT COUNT(*) AS inconsistent_skill_counts
FROM job_market_dw.staging_job_postings
WHERE jsonb_array_length(skills_list) <> skill_count;

-- Step 15.13.1: Populate Company Dimension

INSERT INTO job_market_dw.dim_company (
    company_name
)
SELECT DISTINCT company
FROM job_market_dw.staging_job_postings
ON CONFLICT (company_name) DO NOTHING;

SELECT
    (SELECT COUNT(*)
     FROM job_market_dw.dim_company) AS total_companies,

    (SELECT COUNT(DISTINCT company)
     FROM job_market_dw.staging_job_postings) AS expected_companies;

	 -- Step 15.13.2: Populate Location Dimension

INSERT INTO job_market_dw.dim_location (
    job_location,
    country
)
SELECT DISTINCT
    job_location,
    search_country
FROM job_market_dw.staging_job_postings
ON CONFLICT (job_location, country) DO NOTHING;

SELECT
    (SELECT COUNT(*)
     FROM job_market_dw.dim_location) AS total_locations,

    (SELECT COUNT(DISTINCT (job_location, search_country))
     FROM job_market_dw.staging_job_postings) AS expected_locations;

-- Step 15.13.3: Populate Date Dimension

INSERT INTO job_market_dw.dim_date (
    first_seen_date,
    year,
    quarter,
    month,
    day
)
SELECT DISTINCT
    first_seen::DATE,
    EXTRACT(YEAR FROM first_seen)::INTEGER,
    EXTRACT(QUARTER FROM first_seen)::INTEGER,
    EXTRACT(MONTH FROM first_seen)::INTEGER,
    EXTRACT(DAY FROM first_seen)::INTEGER
FROM job_market_dw.staging_job_postings
ON CONFLICT (first_seen_date) DO NOTHING;

SELECT
    (SELECT COUNT(*)
     FROM job_market_dw.dim_date) AS total_dates,

    (SELECT COUNT(DISTINCT first_seen::DATE)
     FROM job_market_dw.staging_job_postings) AS expected_dates;

-- Step 15.13.4: Populate Skill Dimension

INSERT INTO job_market_dw.dim_skill (
    skill_name
)
SELECT DISTINCT skill.skill_name
FROM job_market_dw.staging_job_postings AS s
CROSS JOIN LATERAL
    jsonb_array_elements_text(s.skills_list)
    AS skill(skill_name)
ON CONFLICT (skill_name) DO NOTHING;

SELECT COUNT(*) AS total_unique_skills
FROM job_market_dw.dim_skill;

-- Step 15.14: Populate Fact Table

INSERT INTO job_market_dw.fact_job_posting (
    job_link,
    job_title,
    company_id,
    location_id,
    date_id,
    job_level,
    job_type,
    skill_count
)
SELECT
    s.job_link,
    s.job_title,
    c.company_id,
    l.location_id,
    d.date_id,
    s.job_level,
    s.job_type,
    s.skill_count
FROM job_market_dw.staging_job_postings AS s

JOIN job_market_dw.dim_company AS c
    ON s.company = c.company_name

JOIN job_market_dw.dim_location AS l
    ON s.job_location = l.job_location
    AND s.search_country = l.country

JOIN job_market_dw.dim_date AS d
    ON s.first_seen::DATE = d.first_seen_date

ON CONFLICT (job_link) DO NOTHING;

-- Validate Fact Table

SELECT
    COUNT(*) AS total_jobs,
    COUNT(DISTINCT job_link) AS unique_jobs,
    SUM(skill_count) AS total_skill_occurrences,
    ROUND(AVG(skill_count), 2) AS avg_skills_per_job
FROM job_market_dw.fact_job_posting;

-- Step 15.15: Populate Skill Bridge Table

INSERT INTO job_market_dw.bridge_job_skill (
    job_id,
    skill_id
)
SELECT
    f.job_id,
    d.skill_id
FROM job_market_dw.staging_job_postings AS s

JOIN job_market_dw.fact_job_posting AS f
    ON s.job_link = f.job_link

CROSS JOIN LATERAL
    jsonb_array_elements_text(s.skills_list)
    AS skill(skill_name)

JOIN job_market_dw.dim_skill AS d
    ON skill.skill_name = d.skill_name

ON CONFLICT (job_id, skill_id) DO NOTHING;

-- Validate Skill Bridge Table

SELECT
    COUNT(*) AS total_job_skill_associations
FROM job_market_dw.bridge_job_skill;

-- Step 15.16.1: Validate Job-Skill Relationships

WITH bridge_counts AS (
    SELECT
        job_id,
        COUNT(*) AS actual_skill_count
    FROM job_market_dw.bridge_job_skill
    GROUP BY job_id
)
SELECT COUNT(*) AS inconsistent_jobs
FROM job_market_dw.fact_job_posting AS f
LEFT JOIN bridge_counts AS b
    ON f.job_id = b.job_id
WHERE f.skill_count <> COALESCE(b.actual_skill_count, 0);

-- Step 15.16.2: Validate Referential Integrity

SELECT
    COUNT(*) FILTER (
        WHERE c.company_id IS NULL
    ) AS missing_companies,

    COUNT(*) FILTER (
        WHERE l.location_id IS NULL
    ) AS missing_locations,

    COUNT(*) FILTER (
        WHERE d.date_id IS NULL
    ) AS missing_dates

FROM job_market_dw.fact_job_posting AS f

LEFT JOIN job_market_dw.dim_company AS c
    ON f.company_id = c.company_id

LEFT JOIN job_market_dw.dim_location AS l
    ON f.location_id = l.location_id

LEFT JOIN job_market_dw.dim_date AS d
    ON f.date_id = d.date_id;

-- Step 15.17.1: Create Warehouse Indexes

CREATE INDEX IF NOT EXISTS idx_fact_company
ON job_market_dw.fact_job_posting (company_id);

CREATE INDEX IF NOT EXISTS idx_fact_location
ON job_market_dw.fact_job_posting (location_id);

CREATE INDEX IF NOT EXISTS idx_fact_date
ON job_market_dw.fact_job_posting (date_id);

CREATE INDEX IF NOT EXISTS idx_fact_job_level
ON job_market_dw.fact_job_posting (job_level);

CREATE INDEX IF NOT EXISTS idx_fact_job_type
ON job_market_dw.fact_job_posting (job_type);

CREATE INDEX IF NOT EXISTS idx_bridge_skill
ON job_market_dw.bridge_job_skill (skill_id);

-- Step 15.17.2: Update PostgreSQL Statistics

ANALYZE job_market_dw.staging_job_postings;

ANALYZE job_market_dw.dim_company;

ANALYZE job_market_dw.dim_location;

ANALYZE job_market_dw.dim_date;

ANALYZE job_market_dw.dim_skill;

ANALYZE job_market_dw.fact_job_posting;

ANALYZE job_market_dw.bridge_job_skill;

-- Verify Warehouse Statistics

SELECT
    relname AS table_name,
    n_live_tup AS estimated_records,
    last_analyze
FROM pg_stat_user_tables
WHERE schemaname = 'job_market_dw'
ORDER BY relname;


