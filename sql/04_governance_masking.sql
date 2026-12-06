-- ============================================================================
-- Mg 12: Tata Kelola & Keamanan Data (Data Masking PII via View)
-- Project ID : capstone-dwh (Location: US)
-- Target PII : email, first_name, last_name, street_address, postal_code
-- ============================================================================

-- TODO (Mg 12):
-- Buat View di dataset silver/gold yang menyamarkan kolom PII (terutama email pelanggan
-- untuk akses staf non-admin/magang) sambil tetap mempertahankan atribut analitik
-- non-sensitif (misal: age, gender, country, traffic_source).
