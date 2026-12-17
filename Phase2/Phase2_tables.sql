-- =====================================================================
-- DBMS Project – Phase 2 – Tables from the ER model (28 tables, 4 views)
-- Dealer-Approved Spare Parts Catalogue, Vehicle-Fitment and
-- Price-List Management System (S.R. Enterprises, Hisar)
-- Govind Jindal · 2510993091 · G-8
-- Run:  mysql -u root < Phase2_tables.sql
-- =====================================================================

DROP DATABASE IF EXISTS srent_phase2;
CREATE DATABASE srent_phase2 CHARACTER SET utf8mb4 COLLATE utf8mb4_0900_ai_ci;
USE srent_phase2;

CREATE TABLE admin (
  admin_id VARCHAR(128) NOT NULL,
  email VARCHAR(200) NOT NULL,
  admin_name VARCHAR(80) NOT NULL,
  role ENUM('super_admin','catalog_admin','approval_admin') NOT NULL,
  is_active BOOLEAN NOT NULL DEFAULT TRUE,
  created_on DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  invited_by VARCHAR(128) NULL,
  CONSTRAINT pk_admin PRIMARY KEY (admin_id),
  CONSTRAINT fk_admin_1 FOREIGN KEY (invited_by) REFERENCES admin (admin_id),
  CONSTRAINT chk_admin_not_self CHECK (invited_by IS NULL OR invited_by <> admin_id),
  CONSTRAINT chk_admin_email CHECK (email = LOWER(email) AND email LIKE '%_@_%._%')
);

CREATE TABLE dealer (
  dealer_id VARCHAR(128) NOT NULL,
  contact_person_name VARCHAR(80) NOT NULL,
  business_name VARCHAR(120) NOT NULL,
  mobile_number VARCHAR(13) NOT NULL,
  city VARCHAR(60) NOT NULL DEFAULT '',
  dealer_status ENUM('pending','approved','rejected','blocked') NOT NULL DEFAULT 'pending',
  status_note VARCHAR(500) NULL,
  registered_on DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  submitted_on DATETIME NOT NULL,
  reviewed_by VARCHAR(128) NULL,
  reviewed_on DATETIME NULL,
  review_channel ENUM('web','app') NULL,
  CONSTRAINT pk_dealer PRIMARY KEY (dealer_id),
  CONSTRAINT fk_dealer_1 FOREIGN KEY (reviewed_by) REFERENCES admin (admin_id) ON DELETE RESTRICT ON UPDATE CASCADE,
  CONSTRAINT chk_dealer_mobile CHECK (mobile_number REGEXP '^[0-9]{10,13}$'),
  CONSTRAINT chk_dealer_names CHECK (CHAR_LENGTH(contact_person_name) >= 2 AND CHAR_LENGTH(business_name) >= 2),
  CONSTRAINT chk_dealer_review CHECK ((dealer_status = 'pending') = (reviewed_on IS NULL)),
  CONSTRAINT chk_dealer_dates CHECK (submitted_on >= registered_on)
);

CREATE TABLE dealer_install_key (
  dealer_id VARCHAR(128) NOT NULL,
  install_key VARCHAR(64) NOT NULL,
  CONSTRAINT pk_dealer_install_key PRIMARY KEY (dealer_id, install_key),
  CONSTRAINT uq_install_key UNIQUE (install_key),
  CONSTRAINT fk_dealer_install_key_1 FOREIGN KEY (dealer_id) REFERENCES dealer (dealer_id) ON DELETE CASCADE ON UPDATE CASCADE
);

CREATE TABLE device (
  device_token VARCHAR(255) NOT NULL,
  audience ENUM('dealer','admin') NOT NULL,
  dealer_id VARCHAR(128) NULL,
  admin_id VARCHAR(128) NULL,
  platform VARCHAR(20) NOT NULL DEFAULT 'unknown',
  registered_on DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_on DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT pk_device PRIMARY KEY (device_token),
  CONSTRAINT fk_device_1 FOREIGN KEY (dealer_id) REFERENCES dealer (dealer_id),
  CONSTRAINT fk_device_2 FOREIGN KEY (admin_id) REFERENCES admin (admin_id),
  CONSTRAINT chk_device_owner CHECK ((audience = 'dealer' AND dealer_id IS NOT NULL AND admin_id IS NULL) OR (audience = 'admin' AND admin_id IS NOT NULL AND dealer_id IS NULL)),
  CONSTRAINT chk_device_token CHECK (CHAR_LENGTH(device_token) >= 20)
);

CREATE TABLE device_preference (
  device_token VARCHAR(255) NOT NULL,
  pref_type VARCHAR(32) NOT NULL,
  is_enabled BOOLEAN NOT NULL,
  CONSTRAINT pk_device_preference PRIMARY KEY (device_token, pref_type),
  CONSTRAINT fk_device_preference_1 FOREIGN KEY (device_token) REFERENCES device (device_token) ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT chk_pref_type CHECK (pref_type REGEXP '^[a-z_]{1,32}$')
);

CREATE TABLE brand (
  brand_id VARCHAR(120) NOT NULL,
  brand_name VARCHAR(60) NOT NULL,
  display_name VARCHAR(60) NOT NULL,
  logo_url VARCHAR(600) NULL,
  sort_order SMALLINT UNSIGNED NOT NULL DEFAULT 0,
  is_active BOOLEAN NOT NULL DEFAULT TRUE,
  last_import_on DATETIME NULL,
  CONSTRAINT pk_brand PRIMARY KEY (brand_id),
  CONSTRAINT uq_brand_name UNIQUE (brand_name),
  CONSTRAINT chk_brand_slug CHECK (brand_id REGEXP '^[a-z0-9-]+$'),
  CONSTRAINT chk_brand_sort CHECK (sort_order <= 9999)
);

CREATE TABLE part_category (
  category_id VARCHAR(60) NOT NULL,
  category_name VARCHAR(80) NOT NULL,
  icon_name VARCHAR(40) NOT NULL,
  display_order SMALLINT NOT NULL DEFAULT 0,
  CONSTRAINT pk_part_category PRIMARY KEY (category_id),
  CONSTRAINT uq_category_name UNIQUE (category_name),
  CONSTRAINT chk_category_slug CHECK (category_id REGEXP '^[a-z0-9-]+$')
);

CREATE TABLE sub_category (
  category_id VARCHAR(60) NOT NULL,
  sub_category_slug VARCHAR(60) NOT NULL,
  sub_category_name VARCHAR(80) NOT NULL,
  CONSTRAINT pk_sub_category PRIMARY KEY (category_id, sub_category_slug),
  CONSTRAINT uq_subcat_name UNIQUE (category_id, sub_category_name),
  CONSTRAINT fk_sub_category_1 FOREIGN KEY (category_id) REFERENCES part_category (category_id) ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT chk_subcat_slug CHECK (sub_category_slug REGEXP '^[a-z0-9-]+$')
);

CREATE TABLE sub_category_keyword (
  category_id VARCHAR(60) NOT NULL,
  sub_category_slug VARCHAR(60) NOT NULL,
  keyword VARCHAR(60) NOT NULL,
  CONSTRAINT pk_sub_category_keyword PRIMARY KEY (category_id, sub_category_slug, keyword),
  CONSTRAINT fk_sub_category_keyword_1 FOREIGN KEY (category_id, sub_category_slug) REFERENCES sub_category (category_id, sub_category_slug) ON DELETE CASCADE ON UPDATE CASCADE
);

CREATE TABLE vehicle_make (
  make_id VARCHAR(60) NOT NULL,
  make_name VARCHAR(60) NOT NULL,
  logo_url VARCHAR(200) NULL,
  display_order SMALLINT NOT NULL DEFAULT 0,
  segment ENUM('car','commercial','both') NOT NULL DEFAULT 'car',
  CONSTRAINT pk_vehicle_make PRIMARY KEY (make_id),
  CONSTRAINT uq_make_name UNIQUE (make_name),
  CONSTRAINT chk_make_slug CHECK (make_id REGEXP '^[a-z0-9-]+$')
);

CREATE TABLE make_alias (
  make_id VARCHAR(60) NOT NULL,
  alias VARCHAR(60) NOT NULL,
  CONSTRAINT pk_make_alias PRIMARY KEY (make_id, alias),
  CONSTRAINT fk_make_alias_1 FOREIGN KEY (make_id) REFERENCES vehicle_make (make_id) ON DELETE CASCADE ON UPDATE CASCADE
);

CREATE TABLE vehicle_model (
  make_id VARCHAR(60) NOT NULL,
  model_slug VARCHAR(60) NOT NULL,
  model_name VARCHAR(60) NOT NULL,
  CONSTRAINT pk_vehicle_model PRIMARY KEY (make_id, model_slug),
  CONSTRAINT uq_model_name UNIQUE (make_id, model_name),
  CONSTRAINT fk_vehicle_model_1 FOREIGN KEY (make_id) REFERENCES vehicle_make (make_id) ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT chk_model_slug CHECK (model_slug REGEXP '^[a-z0-9-]+$')
);

CREATE TABLE model_alias (
  make_id VARCHAR(60) NOT NULL,
  model_slug VARCHAR(60) NOT NULL,
  alias VARCHAR(60) NOT NULL,
  CONSTRAINT pk_model_alias PRIMARY KEY (make_id, model_slug, alias),
  CONSTRAINT fk_model_alias_1 FOREIGN KEY (make_id, model_slug) REFERENCES vehicle_model (make_id, model_slug) ON DELETE CASCADE ON UPDATE CASCADE
);

CREATE TABLE part (
  part_id VARCHAR(200) NOT NULL,
  brand_id VARCHAR(120) NOT NULL,
  part_number VARCHAR(80) NOT NULL,
  part_no_key VARCHAR(80) NOT NULL,
  part_name VARCHAR(200) NOT NULL,
  mrp DECIMAL(10,2) NULL,
  dealer_price DECIMAL(10,2) NULL,
  unit VARCHAR(40) NULL,
  pack_qty INT UNSIGNED NULL,
  hsn_code VARCHAR(8) NULL,
  gst_rate DECIMAL(4,2) NULL,
  fitment_text VARCHAR(1000) NOT NULL DEFAULT '',
  category_id VARCHAR(60) NULL,
  sub_category_slug VARCHAR(60) NULL,
  is_featured BOOLEAN NOT NULL DEFAULT FALSE,
  is_active BOOLEAN NOT NULL DEFAULT TRUE,
  needs_review BOOLEAN NOT NULL DEFAULT FALSE,
  category_locked BOOLEAN NOT NULL DEFAULT FALSE,
  created_on DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_on DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  CONSTRAINT pk_part PRIMARY KEY (part_id),
  CONSTRAINT uq_part_brand_no UNIQUE (brand_id, part_no_key),
  CONSTRAINT fk_part_1 FOREIGN KEY (brand_id) REFERENCES brand (brand_id) ON DELETE RESTRICT ON UPDATE RESTRICT,
  CONSTRAINT fk_part_2 FOREIGN KEY (category_id) REFERENCES part_category (category_id),
  CONSTRAINT fk_part_3 FOREIGN KEY (category_id, sub_category_slug) REFERENCES sub_category (category_id, sub_category_slug),
  CONSTRAINT chk_part_id CHECK (part_id = CONCAT(brand_id, '__', part_no_key)),
  CONSTRAINT chk_part_no_key CHECK (part_no_key REGEXP '^[A-Z0-9]+$'),
  CONSTRAINT chk_part_prices CHECK ((mrp IS NULL OR mrp >= 0) AND (dealer_price IS NULL OR dealer_price >= 0) AND (mrp IS NULL OR dealer_price IS NULL OR dealer_price <= mrp)),
  CONSTRAINT chk_part_hsn CHECK (hsn_code IS NULL OR hsn_code REGEXP '^[0-9]{4,8}$'),
  CONSTRAINT chk_part_gst CHECK (gst_rate IS NULL OR gst_rate BETWEEN 0 AND 40),
  CONSTRAINT chk_part_subcat CHECK (sub_category_slug IS NULL OR category_id IS NOT NULL),
  CONSTRAINT chk_part_review CHECK (category_id IS NOT NULL OR needs_review = TRUE)
);

CREATE TABLE part_image (
  part_id VARCHAR(200) NOT NULL,
  image_no TINYINT UNSIGNED NOT NULL,
  image_url VARCHAR(800) NOT NULL,
  CONSTRAINT pk_part_image PRIMARY KEY (part_id, image_no),
  CONSTRAINT fk_part_image_1 FOREIGN KEY (part_id) REFERENCES part (part_id) ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT chk_image_no CHECK (image_no BETWEEN 1 AND 10),
  CONSTRAINT chk_image_url CHECK (image_url LIKE 'https://%')
);

CREATE TABLE part_specification (
  part_id VARCHAR(200) NOT NULL,
  spec_name VARCHAR(80) NOT NULL,
  spec_value VARCHAR(200) NOT NULL,
  CONSTRAINT pk_part_specification PRIMARY KEY (part_id, spec_name),
  CONSTRAINT fk_part_specification_1 FOREIGN KEY (part_id) REFERENCES part (part_id) ON DELETE CASCADE ON UPDATE CASCADE
);

CREATE TABLE part_make_fitment (
  part_id VARCHAR(200) NOT NULL,
  make_id VARCHAR(60) NOT NULL,
  CONSTRAINT pk_part_make_fitment PRIMARY KEY (part_id, make_id),
  CONSTRAINT fk_part_make_fitment_1 FOREIGN KEY (part_id) REFERENCES part (part_id) ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT fk_part_make_fitment_2 FOREIGN KEY (make_id) REFERENCES vehicle_make (make_id) ON DELETE CASCADE ON UPDATE CASCADE
);

CREATE TABLE part_model_fitment (
  part_id VARCHAR(200) NOT NULL,
  make_id VARCHAR(60) NOT NULL,
  model_slug VARCHAR(60) NOT NULL,
  CONSTRAINT pk_part_model_fitment PRIMARY KEY (part_id, make_id, model_slug),
  CONSTRAINT fk_part_model_fitment_1 FOREIGN KEY (part_id) REFERENCES part (part_id) ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT fk_part_model_fitment_2 FOREIGN KEY (make_id, model_slug) REFERENCES vehicle_model (make_id, model_slug) ON DELETE CASCADE ON UPDATE CASCADE
);

CREATE TABLE catalogue (
  catalogue_id VARCHAR(40) NOT NULL,
  brand_id VARCHAR(120) NOT NULL,
  uploaded_by VARCHAR(128) NOT NULL,
  title VARCHAR(120) NOT NULL,
  catalogue_kind ENUM('price_list','image_catalogue','brochure','circular') NOT NULL,
  catalogue_status ENUM('current','archived') NOT NULL DEFAULT 'current',
  file_url VARCHAR(800) NOT NULL,
  file_name VARCHAR(200) NULL,
  file_size_bytes INT UNSIGNED NULL,
  storage_provider ENUM('github','firebase') NULL,
  effective_from DATE NOT NULL,
  notes VARCHAR(500) NOT NULL DEFAULT '',
  uploaded_on DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT pk_catalogue PRIMARY KEY (catalogue_id),
  CONSTRAINT fk_catalogue_1 FOREIGN KEY (brand_id) REFERENCES brand (brand_id) ON DELETE RESTRICT ON UPDATE CASCADE,
  CONSTRAINT fk_catalogue_2 FOREIGN KEY (uploaded_by) REFERENCES admin (admin_id) ON DELETE RESTRICT ON UPDATE CASCADE,
  CONSTRAINT chk_cat_title CHECK (CHAR_LENGTH(title) >= 2),
  CONSTRAINT chk_cat_url CHECK (file_url LIKE 'https://%'),
  CONSTRAINT chk_cat_size CHECK (file_size_bytes IS NULL OR file_size_bytes <= 41943040)
);

CREATE TABLE import_template (
  template_id INT UNSIGNED NOT NULL AUTO_INCREMENT,
  brand_id VARCHAR(120) NOT NULL,
  header_row TINYINT UNSIGNED NOT NULL,
  section_rows_as_fitment BOOLEAN NOT NULL DEFAULT FALSE,
  generate_part_no BOOLEAN NOT NULL DEFAULT FALSE,
  part_no_prefix VARCHAR(12) NOT NULL DEFAULT '',
  deactivate_missing BOOLEAN NOT NULL DEFAULT FALSE,
  updated_on DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT pk_import_template PRIMARY KEY (template_id),
  CONSTRAINT uq_template_brand UNIQUE (brand_id),
  CONSTRAINT fk_import_template_1 FOREIGN KEY (brand_id) REFERENCES brand (brand_id) ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT chk_tpl_header CHECK (header_row <= 100)
);

CREATE TABLE template_column_mapping (
  template_id INT UNSIGNED NOT NULL,
  source_column VARCHAR(120) NOT NULL,
  target_field ENUM('partNo','name','mrp','listPrice','category','subCategory','vehicleMake','fitment','unit','packQty','hsn','gstRate','image','serialNo','spec','ignore') NOT NULL,
  CONSTRAINT pk_template_column_mapping PRIMARY KEY (template_id, source_column),
  CONSTRAINT fk_template_column_mapping_1 FOREIGN KEY (template_id) REFERENCES import_template (template_id) ON DELETE CASCADE ON UPDATE CASCADE
);

CREATE TABLE import_batch (
  batch_id VARCHAR(40) NOT NULL,
  brand_id VARCHAR(120) NOT NULL,
  run_by VARCHAR(128) NOT NULL,
  source_file_name VARCHAR(200) NOT NULL,
  batch_status ENUM('published','rolled_back','failed') NOT NULL,
  created_count INT UNSIGNED NOT NULL DEFAULT 0,
  updated_count INT UNSIGNED NOT NULL DEFAULT 0,
  unchanged_count INT UNSIGNED NOT NULL DEFAULT 0,
  deactivated_count INT UNSIGNED NOT NULL DEFAULT 0,
  review_count INT UNSIGNED NOT NULL DEFAULT 0,
  imported_on DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  rollback_available BOOLEAN NOT NULL DEFAULT TRUE,
  CONSTRAINT pk_import_batch PRIMARY KEY (batch_id),
  CONSTRAINT fk_import_batch_1 FOREIGN KEY (brand_id) REFERENCES brand (brand_id) ON DELETE RESTRICT ON UPDATE CASCADE,
  CONSTRAINT fk_import_batch_2 FOREIGN KEY (run_by) REFERENCES admin (admin_id) ON DELETE RESTRICT ON UPDATE CASCADE,
  CONSTRAINT chk_batch_rollback CHECK (batch_status <> 'rolled_back' OR rollback_available = FALSE)
);

CREATE TABLE batch_part_change (
  batch_id VARCHAR(40) NOT NULL,
  part_id VARCHAR(200) NOT NULL,
  change_type ENUM('created','updated','deactivated') NOT NULL,
  previous_state JSON NULL,
  CONSTRAINT pk_batch_part_change PRIMARY KEY (batch_id, part_id),
  CONSTRAINT fk_batch_part_change_1 FOREIGN KEY (batch_id) REFERENCES import_batch (batch_id) ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT fk_batch_part_change_2 FOREIGN KEY (part_id) REFERENCES part (part_id) ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT chk_change_state CHECK ((change_type = 'created') = (previous_state IS NULL))
);

CREATE TABLE saved_item (
  dealer_id VARCHAR(128) NOT NULL,
  part_id VARCHAR(200) NOT NULL,
  quantity SMALLINT UNSIGNED NOT NULL DEFAULT 0,
  dealer_note VARCHAR(300) NOT NULL DEFAULT '',
  price_snapshot DECIMAL(10,2) NULL,
  saved_on DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_on DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT pk_saved_item PRIMARY KEY (dealer_id, part_id),
  CONSTRAINT fk_saved_item_1 FOREIGN KEY (dealer_id) REFERENCES dealer (dealer_id) ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT fk_saved_item_2 FOREIGN KEY (part_id) REFERENCES part (part_id) ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT chk_saved_qty CHECK (quantity <= 9999),
  CONSTRAINT chk_saved_price CHECK (price_snapshot IS NULL OR price_snapshot >= 0),
  CONSTRAINT chk_saved_dates CHECK (updated_on >= saved_on)
);

CREATE TABLE enquiry (
  enquiry_id CHAR(24) NOT NULL,
  dealer_id VARCHAR(128) NOT NULL,
  part_id VARCHAR(200) NULL,
  contact_name VARCHAR(80) NOT NULL,
  mobile_number VARCHAR(13) NOT NULL,
  message VARCHAR(1000) NOT NULL,
  enquiry_status ENUM('new','contacted','closed') NOT NULL DEFAULT 'new',
  raised_on DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT pk_enquiry PRIMARY KEY (enquiry_id),
  CONSTRAINT fk_enquiry_1 FOREIGN KEY (dealer_id) REFERENCES dealer (dealer_id) ON DELETE RESTRICT ON UPDATE CASCADE,
  CONSTRAINT fk_enquiry_2 FOREIGN KEY (part_id) REFERENCES part (part_id) ON DELETE SET NULL ON UPDATE CASCADE,
  CONSTRAINT chk_enq_id CHECK (enquiry_id REGEXP '^[0-9a-f]{24}$'),
  CONSTRAINT chk_enq_mobile CHECK (mobile_number REGEXP '^[0-9]{10,13}$'),
  CONSTRAINT chk_enq_msg CHECK (CHAR_LENGTH(TRIM(message)) >= 1)
);

CREATE TABLE notification (
  notification_id VARCHAR(40) NOT NULL,
  sent_by VARCHAR(128) NOT NULL,
  target_dealer_id VARCHAR(128) NULL,
  title VARCHAR(80) NOT NULL,
  body VARCHAR(300) NOT NULL,
  image_url VARCHAR(600) NULL,
  link VARCHAR(500) NULL,
  target_audience ENUM('dealers','admins','dealer') NOT NULL,
  delivered_count INT UNSIGNED NOT NULL DEFAULT 0,
  sent_on DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT pk_notification PRIMARY KEY (notification_id),
  CONSTRAINT fk_notification_1 FOREIGN KEY (sent_by) REFERENCES admin (admin_id) ON DELETE RESTRICT ON UPDATE CASCADE,
  CONSTRAINT fk_notification_2 FOREIGN KEY (target_dealer_id) REFERENCES dealer (dealer_id),
  CONSTRAINT chk_notif_target CHECK ((target_audience = 'dealer') = (target_dealer_id IS NOT NULL)),
  CONSTRAINT chk_notif_text CHECK (CHAR_LENGTH(title) >= 2 AND CHAR_LENGTH(body) >= 2),
  CONSTRAINT chk_notif_img CHECK (image_url IS NULL OR image_url LIKE 'https://%')
);

CREATE TABLE poster (
  poster_id VARCHAR(40) NOT NULL,
  created_by VARCHAR(128) NOT NULL,
  title VARCHAR(80) NOT NULL,
  image_url VARCHAR(600) NOT NULL,
  link VARCHAR(500) NULL,
  is_active BOOLEAN NOT NULL DEFAULT TRUE,
  ends_at DATETIME NULL,
  created_on DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT pk_poster PRIMARY KEY (poster_id),
  CONSTRAINT fk_poster_1 FOREIGN KEY (created_by) REFERENCES admin (admin_id) ON DELETE RESTRICT ON UPDATE CASCADE,
  CONSTRAINT chk_poster_title CHECK (CHAR_LENGTH(title) >= 2),
  CONSTRAINT chk_poster_end CHECK (ends_at IS NULL OR ends_at > created_on)
);

CREATE TABLE audit_entry (
  audit_id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  admin_id VARCHAR(128) NOT NULL,
  action VARCHAR(60) NOT NULL,
  target_ref VARCHAR(200) NULL,
  detail VARCHAR(1000) NULL,
  logged_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  CONSTRAINT pk_audit_entry PRIMARY KEY (audit_id),
  CONSTRAINT fk_audit_entry_1 FOREIGN KEY (admin_id) REFERENCES admin (admin_id) ON DELETE RESTRICT ON UPDATE CASCADE
);

CREATE VIEW v_part_pricing AS
SELECT part_id, brand_id, part_name, mrp, dealer_price,
       ROUND((mrp - dealer_price) * 100 / mrp, 2) AS discount_percent
FROM part WHERE mrp > 0 AND dealer_price IS NOT NULL;

CREATE VIEW v_brand_summary AS
SELECT b.brand_id, b.display_name, COUNT(p.part_id) AS product_count
FROM brand b LEFT JOIN part p ON p.brand_id = b.brand_id AND p.is_active
GROUP BY b.brand_id, b.display_name;

CREATE VIEW v_saved_item_value AS
SELECT s.dealer_id, s.part_id, s.quantity, p.dealer_price,
       s.quantity * p.dealer_price AS line_value
FROM saved_item s JOIN part p ON p.part_id = s.part_id;

CREATE VIEW v_live_poster AS
SELECT * FROM poster
WHERE is_active AND (ends_at IS NULL OR ends_at > NOW());
