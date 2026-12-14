# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Overview

Capstone project for a Data Warehouse course (Universitas Jenderal Soedirman): a BigQuery medallion pipeline (`bronze` → `silver` → `gold`) built on the public dataset `bigquery-public-data.thelook_ecommerce`. Documentation and SQL comments are written in Indonesian; keep that convention.

There is no build system, linter, or test suite. The repo is pure BigQuery SQL plus docs/diagrams.

## Environment

- GCP project: `praktikum-dwh-rifky`; datasets `bronze`, `silver`, `gold` must all be in the `US` multi-region (the source public dataset is in US, so cross-region queries would fail).
- Always use fully-qualified names like `` `praktikum-dwh-rifky.bronze.users_raw` ``.
- Scripts are run manually in the BigQuery console (or `bq query --use_legacy_sql=false < sql/NN_file.sql`), not via any orchestrator in this repo.
- The PostgreSQL step uses a local database `capstone_dwh` (PostgreSQL 18, `psql`); CSV data files (`orders_silver.csv`, `orders_merged.csv`) live outside the repo and must not be committed. The BigQuery console caps CSV downloads at ~64k rows, so export `silver.orders` in chunks.

## Architecture

The SQL files in `sql/` are numbered and **must run in order** (01 → 06); each layer reads from the previous one:

1. `01_bronze_ingestion.sql` — copies 5 source tables as-is into `bronze.*_raw` (users contains PII).
2. `02_silver_cdc_merge.sql` — cleaning of bronze into `silver`. The CDC `MERGE` is NOT run in BigQuery (Sandbox rejects DML): it runs in PostgreSQL via `sql/pg/02_cdc_merge_postgresql.sql`, and the result is uploaded back as `silver.orders` (instructions in the file; a Sandbox-compatible set-based upsert is kept there as a commented alternative). Re-running `02` recreates `silver.orders` from bronze and overwrites the uploaded result.
3. `03_optimasi_benchmark.sql` — compares bytes processed before vs after partitioning/clustering.
4. `04_governance_masking.sql` — views that mask PII (email, name, address); downstream consumers should use these rather than raw tables.
5. `05_gold_olap.sql` — gold layer plus OLAP queries (`ROLLUP`, window functions).
6. `06_bqml_predict.sql` — BigQuery ML `LOGISTIC_REG` train/evaluate/predict, with predictions stored as a table.

Looker Studio must connect **only to `gold`** (minimum 2 pages, public access). `diagrams/` holds ETL orchestration and data lineage diagrams; `deliverables/` holds the final report and slides.

## Gold objects & dashboard

- `gold.mart_sales_detail` — sales mart (columns used by dashboard: `order_date`, `order_id`, `order_status`, `country`, `category`, `brand`, `sale_price`, `profit`). Feeds Looker page 1 (Executive Sales Overview).
- `gold.hasil_prediksi` — BQML `LOGISTIC_REG` (`gold.model_batal_retur`) order-level risk scores for Cancelled/Returned vs Complete (columns: `order_id`, `order_date`, `status`, `country`, `traffic_source`, `kategori_utama`, `total_harga`, `probabilitas_batal_retur`, `predicted_label_batal_retur`, `segmen_aksi_bisnis`). Feeds Looker page 2. The model is ~chance level (ROC AUC 0.5009) because thelook order statuses are synthetic; session-purchase targets gave metric 1.0 (see `deliverables/hasil_eksperimen.md`), so do not switch back to them.
- Looker Studio rules from the course: read only from `gold`, max 4–6 visuals per page, no pie chart when categories > 5, data credentials set to *Owner's credentials*, sharing set to "Anyone with the link can view" and verified in an Incognito window.
- Model metrics (`ML.EVALUATE`: accuracy, precision, recall, f1_score, roc_auc) should be recorded for the PDF report and slides.
- `sql/02`–`06` were written from scratch (not copied from the scripts the team originally ran in BigQuery) and have not been executed; verify them in BigQuery. Cross-file dependencies: `05` needs the `silver.*` tables from `02`; `06` needs `silver.orders`, `order_items`, `products`, `users` (so run in order; `silver.events` from `03` is only used for the partition benchmark now). Silver tables: `users`, `products`, `order_items`, `orders` (has `updated_at` for CDC), `events` (partitioned/clustered), plus `orders_stg` and the masked view `v_users_masked`.

## Conventions

- Never commit GCP keys/credentials (`.gitignore` already blocks `.env`, `*.key`, `*credentials*.json`, `*service-account*.json`).
- Each SQL file starts with a header comment noting the course week (Mg), project/location, source, and purpose; follow that format for new scripts.
