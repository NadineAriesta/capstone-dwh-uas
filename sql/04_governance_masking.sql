-- ============================================================================
-- Mg 12: Tata Kelola & Keamanan Data (Data Masking PII via View)
-- Project ID : praktikum-dwh-rifky (Location: US)
-- Target PII : email, first_name, last_name, street_address, postal_code
-- ============================================================================

-- View bermasking: staf non-admin/magang hanya diberi akses ke view ini,
-- bukan ke tabel silver.users / bronze.users_raw.
CREATE OR REPLACE VIEW `praktikum-dwh-rifky.silver.v_users_masked` AS
SELECT
  user_id,
  -- Nama: hanya huruf pertama
  CONCAT(SUBSTR(first_name, 1, 1), REPEAT('*', 4)) AS first_name,
  CONCAT(SUBSTR(last_name, 1, 1),  REPEAT('*', 4)) AS last_name,
  -- Email: 2 huruf pertama + domain, mis. jo***@example.com
  CONCAT(
    SUBSTR(email, 1, 2), '***@',
    COALESCE(SPLIT(email, '@')[SAFE_OFFSET(1)], 'masked')
  ) AS email,
  '[DISEMBUNYIKAN]' AS street_address,
  CONCAT(SUBSTR(postal_code, 1, 2), '***') AS postal_code,
  -- Atribut analitik non-sensitif tetap tersedia
  age,
  gender,
  city,
  state,
  country,
  traffic_source,
  created_at
FROM `praktikum-dwh-rifky.silver.users`;

-- Bukti: bandingkan data asli vs data bermasking
SELECT 'asli' AS sumber, user_id, email, first_name, street_address
FROM `praktikum-dwh-rifky.silver.users` LIMIT 5;

SELECT 'bermasking' AS sumber, user_id, email, first_name, street_address
FROM `praktikum-dwh-rifky.silver.v_users_masked` LIMIT 5;

-- Catatan: untuk menegakkan pembatasan, beri peran staf magang akses
-- BigQuery Data Viewer HANYA pada view (atau gunakan Authorized View),
-- dan jangan beri akses ke tabel silver.users.
