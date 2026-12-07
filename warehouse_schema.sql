-- CS 7050 Final Project
-- LLM-Based Skill Extraction and Job Market Analysis

-- Step 15.3: Create Warehouse Schema

CREATE SCHEMA IF NOT EXISTS job_market_dw;

SELECT schema_name
FROM information_schema.schemata
WHERE schema_name = 'job_market_dw';

-- Step 15.4: Create Staging Table

CREATE TABLE IF NOT EXISTS job_market_dw.staging_job_postings (
    job_link TEXT PRIMARY KEY,
    job_title TEXT NOT NULL,
    company TEXT NOT NULL,
    job_location TEXT NOT NULL,
    first_seen TIMESTAMP NOT NULL,
    search_country TEXT NOT NULL,
    job_level TEXT NOT NULL,
    job_type TEXT NOT NULL,
    job_skills TEXT NOT NULL,
    skills_list JSONB NOT NULL,
    skill_count INTEGER NOT NULL CHECK (skill_count > 0)
);

-- Step 15.5: Create Dimension Tables

-- Company Dimension
CREATE TABLE IF NOT EXISTS job_market_dw.dim_company (
    company_id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    company_name TEXT NOT NULL UNIQUE
);

-- Location Dimension
CREATE TABLE IF NOT EXISTS job_market_dw.dim_location (
    location_id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    job_location TEXT NOT NULL,
    country TEXT NOT NULL,
    UNIQUE (job_location, country)
);

-- Date Dimension
CREATE TABLE IF NOT EXISTS job_market_dw.dim_date (
    date_id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    first_seen_date DATE NOT NULL UNIQUE,
    year INTEGER NOT NULL,
    quarter INTEGER NOT NULL,
    month INTEGER NOT NULL,
    day INTEGER NOT NULL
);

-- Skill Dimension
CREATE TABLE IF NOT EXISTS job_market_dw.dim_skill (
    skill_id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    skill_name TEXT NOT NULL UNIQUE
);

-- Step 15.6: Create Fact Table

CREATE TABLE IF NOT EXISTS job_market_dw.fact_job_posting (
    job_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    job_link TEXT NOT NULL UNIQUE,
    job_title TEXT NOT NULL,
    company_id INTEGER NOT NULL,
    location_id INTEGER NOT NULL,
    date_id INTEGER NOT NULL,
    job_level TEXT NOT NULL,
    job_type TEXT NOT NULL,
    skill_count INTEGER NOT NULL CHECK (skill_count > 0),

    FOREIGN KEY (company_id)
        REFERENCES job_market_dw.dim_company(company_id),

    FOREIGN KEY (location_id)
        REFERENCES job_market_dw.dim_location(location_id),

    FOREIGN KEY (date_id)
        REFERENCES job_market_dw.dim_date(date_id)
);

-- Step 15.7: Create Skill Bridge Table

CREATE TABLE IF NOT EXISTS job_market_dw.bridge_job_skill (
    job_id BIGINT NOT NULL,
    skill_id INTEGER NOT NULL,

    PRIMARY KEY (job_id, skill_id),

    FOREIGN KEY (job_id)
        REFERENCES job_market_dw.fact_job_posting(job_id),

    FOREIGN KEY (skill_id)
        REFERENCES job_market_dw.dim_skill(skill_id)
);

SELECT table_name
FROM information_schema.tables
WHERE table_schema = 'job_market_dw'
ORDER BY table_name;

SELECT current_user,
       current_database(),
       inet_server_port();