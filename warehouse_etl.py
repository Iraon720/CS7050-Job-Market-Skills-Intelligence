# CS 7050 Final Project
# LLM-Based Skill Extraction and Job Market Analysis
# PostgreSQL Warehouse ETL

import psycopg
from getpass import getpass

# Step 15.9: PostgreSQL Connection

connection = psycopg.connect(
    host="localhost",
    port=5432,
    dbname="job_market_intelligence",
    user="postgres",
    password=getpass("Enter PostgreSQL password: ")
)

with connection.cursor() as cursor:
    cursor.execute("SELECT current_database(), current_user;")
    result = cursor.fetchone()

    print("PostgreSQL Connection Successful!")
    print("Database:", result[0])
    print("User:", result[1])


# Step 15.10: Read and Validate Parquet Dataset

import pyarrow.parquet as pq
from pathlib import Path

dataset_path = Path(
    r"C:\Users\dedtravius.jones.adm\Documents\DataWarehouseMining\cleaned_job_market.parquet"

)

assert dataset_path.exists(), "Dataset file not found!"

parquet_file = pq.ParquetFile(dataset_path)

print("\nParquet Dataset Verification")
print("----------------------------")
print("Total records:", parquet_file.metadata.num_rows)
print("Total attributes:", len(parquet_file.schema_arrow.names))
print("Row groups:", parquet_file.num_row_groups)
print("Column names:", parquet_file.schema_arrow.names)
print(f"File size: {dataset_path.stat().st_size / 1024**2:.2f} MB")

# Step 15.11: Bulk Load Data into PostgreSQL

import time
from psycopg.types.json import Jsonb

batch_size = 10000
total_records = parquet_file.metadata.num_rows
records_loaded = 0

start_time = time.time()

print("\nStarting PostgreSQL Bulk Import")
print("--------------------------------")
print("Total records:", total_records)
print("Batch size:", batch_size)

with connection.cursor() as cursor:

    cursor.execute("""
        SELECT COUNT(*)
        FROM job_market_dw.staging_job_postings;
    """)

    existing_records = cursor.fetchone()[0]

    assert existing_records == 0, "Staging table is not empty!"

    with cursor.copy("""
        COPY job_market_dw.staging_job_postings (
            job_link,
            job_title,
            company,
            job_location,
            first_seen,
            search_country,
            job_level,
            job_type,
            job_skills,
            skills_list,
            skill_count
        ) FROM STDIN
    """) as copy:

        for batch in parquet_file.iter_batches(
            batch_size=batch_size
        ):
            for row in batch.to_pylist():

                copy.write_row((
                    row["job_link"],
                    row["job_title"],
                    row["company"],
                    row["job_location"],
                    row["first_seen"],
                    row["search_country"],
                    row["job_level"],
                    row["job_type"],
                    row["job_skills"],
                    Jsonb(row["skills_list"]),
                    row["skill_count"]
                ))

                records_loaded += 1

            print(
                f"Processed: {records_loaded:,}/{total_records:,} "
                f"({records_loaded / total_records * 100:.2f}%)",
                flush=True
            )

    assert records_loaded == total_records

connection.commit()

elapsed_time = time.time() - start_time

print("\nBulk Import Results")
print("-------------------")
print(f"Records loaded: {records_loaded:,}")
print(f"Runtime: {elapsed_time / 60:.2f} minutes")
print("Bulk import completed successfully!")

connection.close()