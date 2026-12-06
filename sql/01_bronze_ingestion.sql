-- ============================================================================
-- Mg 11: Bronze Layer Ingestion (Data Mentah dari BigQuery Public Dataset)
-- Project ID : praktikum-dwh-rifky (Location: US)
-- Sumber     : bigquery-public-data.thelook_ecommerce
-- Tujuan     : Menyalin 5 tabel utama apa adanya ke lapisan bronze
-- ============================================================================

-- 1. Tabel users (mengandung kolom PII seperti email, nama, alamat)
CREATE OR REPLACE TABLE `praktikum-dwh-rifky.bronze.users_raw` AS
SELECT *
FROM `bigquery-public-data.thelook_ecommerce.users`;

-- 2. Tabel orders (untuk simulasi status & CDC MERGE di Mg 9)
CREATE OR REPLACE TABLE `praktikum-dwh-rifky.bronze.orders_raw` AS
SELECT *
FROM `bigquery-public-data.thelook_ecommerce.orders`;

-- 3. Tabel order_items
CREATE OR REPLACE TABLE `praktikum-dwh-rifky.bronze.order_items_raw` AS
SELECT *
FROM `bigquery-public-data.thelook_ecommerce.order_items`;

-- 4. Tabel products
CREATE OR REPLACE TABLE `praktikum-dwh-rifky.bronze.products_raw` AS
SELECT *
FROM `bigquery-public-data.thelook_ecommerce.products`;

-- 5. Tabel events (untuk uji optimasi PARTITION BY & CLUSTER BY di Mg 10)
CREATE OR REPLACE TABLE `praktikum-dwh-rifky.bronze.events_raw` AS
SELECT *
FROM `bigquery-public-data.thelook_ecommerce.events`;
