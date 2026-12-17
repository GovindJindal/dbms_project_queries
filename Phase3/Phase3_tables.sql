-- =====================================================================
-- DBMS Project – Phase 3 – Normalized schema (BCNF / 3NF)
-- Dealer-Approved Spare Parts Catalogue, Vehicle-Fitment and
-- Price-List Management System (S.R. Enterprises, Hisar)
-- Govind Jindal · 2510993091 · G-8
--
-- 28 tables produced by the Phase 3 decomposition. Changes from the
-- Phase 2 script, each one a result of the FD analysis:
--   1. dealer_install_key : primary key is now (install_key) alone –
--      FD4 install_key -> dealer_id makes {install_key} the only
--      candidate key; (dealer_id, install_key) was a superkey.
--   2. device             : 'audience' removed – FD6 (owner -> audience)
--      was a transitive dependency; audience is now derived in v_device.
--   3. part               : part_no_key is a STORED GENERATED column –
--      FD20 part_number -> part_no_key is kept (3NF, see report) and the
--      DBMS computes it, so it can never disagree with part_number.
-- =====================================================================

DROP DATABASE IF EXISTS srent_phase3;
CREATE DATABASE srent_phase3 CHARACTER SET utf8mb4 COLLATE utf8mb4_0900_ai_ci;
USE srent_phase3;

-- --------------------------------------------------------------- ADMIN
CREATE TABLE admin (
  admin_id    VARCHAR(128) NOT NULL,
  email       VARCHAR(200) NOT NULL,
  admin_name  VARCHAR(80)  NOT NULL,
  role        ENUM('super_admin','catalog_admin','approval_admin') NOT NULL,
  is_active   BOOLEAN      NOT NULL DEFAULT TRUE,
  created_on  DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
  invited_by  VARCHAR(128) NULL,
  CONSTRAINT pk_admin PRIMARY KEY (admin_id),
  CONSTRAINT uq_admin_email UNIQUE (email),
  CONSTRAINT fk_admin_inviter FOREIGN KEY (invited_by) REFERENCES admin (admin_id),
  CONSTRAINT chk_admin_not_self CHECK (invited_by IS NULL OR invited_by <> admin_id),
  CONSTRAINT chk_admin_email CHECK (email = LOWER(email) AND email LIKE '%_@_%._%')
);

-- -------------------------------------------------------------- DEALER
CREATE TABLE dealer (
  dealer_id           VARCHAR(128) NOT NULL,
  contact_person_name VARCHAR(80)  NOT NULL,
  business_name       VARCHAR(120) NOT NULL,
  mobile_number       VARCHAR(13)  NOT NULL,
  city                VARCHAR(60)  NOT NULL DEFAULT '',
  dealer_status       ENUM('pending','approved','rejected','blocked') NOT NULL DEFAULT 'pending',
  status_note         VARCHAR(500) NULL,
  registered_on       DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
  submitted_on        DATETIME     NOT NULL,
  reviewed_by         VARCHAR(128) NULL,
  reviewed_on         DATETIME     NULL,
  review_channel      ENUM('web','app') NULL,
  CONSTRAINT pk_dealer PRIMARY KEY (dealer_id),
  CONSTRAINT fk_dealer_reviewer FOREIGN KEY (reviewed_by) REFERENCES admin (admin_id)
    ON DELETE RESTRICT ON UPDATE CASCADE,
  CONSTRAINT chk_dealer_mobile CHECK (mobile_number REGEXP '^[0-9]{10,13}$'),
  CONSTRAINT chk_dealer_names CHECK (CHAR_LENGTH(contact_person_name) >= 2 AND CHAR_LENGTH(business_name) >= 2),
  CONSTRAINT chk_dealer_review CHECK ((dealer_status = 'pending') = (reviewed_on IS NULL)),
  CONSTRAINT chk_dealer_channel CHECK ((reviewed_on IS NULL) = (review_channel IS NULL)),
  CONSTRAINT chk_dealer_dates CHECK (submitted_on >= registered_on)
);

-- Phase 3 change 1: {install_key} is the candidate key (FD4).
CREATE TABLE dealer_install_key (
  install_key VARCHAR(64)  NOT NULL,
  dealer_id   VARCHAR(128) NOT NULL,
  CONSTRAINT pk_dealer_install_key PRIMARY KEY (install_key),
  CONSTRAINT fk_install_key_dealer FOREIGN KEY (dealer_id) REFERENCES dealer (dealer_id)
    ON DELETE CASCADE ON UPDATE CASCADE
);

-- Phase 3 change 2: 'audience' is derived (FD6), see v_device.
CREATE TABLE device (
  device_token  VARCHAR(255) NOT NULL,
  dealer_id     VARCHAR(128) NULL,
  admin_id      VARCHAR(128) NULL,
  platform      ENUM('android','ios','web','unknown') NOT NULL DEFAULT 'unknown',
  registered_on DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_on    DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT pk_device PRIMARY KEY (device_token),
  CONSTRAINT fk_device_dealer FOREIGN KEY (dealer_id) REFERENCES dealer (dealer_id),
  CONSTRAINT fk_device_admin FOREIGN KEY (admin_id) REFERENCES admin (admin_id),
  CONSTRAINT chk_device_one_owner CHECK ((dealer_id IS NULL) <> (admin_id IS NULL)),
  CONSTRAINT chk_device_token CHECK (CHAR_LENGTH(device_token) >= 20),
  CONSTRAINT chk_device_dates CHECK (updated_on >= registered_on)
);

CREATE TABLE device_preference (
  device_token VARCHAR(255) NOT NULL,
  pref_type    VARCHAR(32)  NOT NULL,
  is_enabled   BOOLEAN      NOT NULL DEFAULT TRUE,
  CONSTRAINT pk_device_preference PRIMARY KEY (device_token, pref_type),
  CONSTRAINT fk_pref_device FOREIGN KEY (device_token) REFERENCES device (device_token)
    ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT chk_pref_type CHECK (pref_type REGEXP '^[a-z_]{1,32}$')
);

-- --------------------------------------------------------------- BRAND
CREATE TABLE brand (
  brand_id       VARCHAR(120) NOT NULL,
  brand_name     VARCHAR(60)  NOT NULL,
  display_name   VARCHAR(60)  NOT NULL,
  logo_url       VARCHAR(600) NULL,
  sort_order     SMALLINT UNSIGNED NOT NULL DEFAULT 0,
  is_active      BOOLEAN      NOT NULL DEFAULT TRUE,
  last_import_on DATETIME     NULL,
  CONSTRAINT pk_brand PRIMARY KEY (brand_id),
  CONSTRAINT uq_brand_name UNIQUE (brand_name),
  CONSTRAINT chk_brand_slug CHECK (brand_id REGEXP '^[a-z0-9-]+$'),
  CONSTRAINT chk_brand_sort CHECK (sort_order <= 9999),
  CONSTRAINT chk_brand_logo CHECK (logo_url IS NULL OR logo_url LIKE 'https://%')
);

-- ---------------------------------------------- CATEGORY / SUB-CATEGORY
CREATE TABLE part_category (
  category_id   VARCHAR(60) NOT NULL,
  category_name VARCHAR(80) NOT NULL,
  icon_name     VARCHAR(40) NOT NULL,
  display_order SMALLINT    NOT NULL DEFAULT 0,
  CONSTRAINT pk_part_category PRIMARY KEY (category_id),
  CONSTRAINT uq_category_name UNIQUE (category_name),
  CONSTRAINT chk_category_slug CHECK (category_id REGEXP '^[a-z0-9-]+$')
);

CREATE TABLE sub_category (
  category_id       VARCHAR(60) NOT NULL,
  sub_category_slug VARCHAR(60) NOT NULL,
  sub_category_name VARCHAR(80) NOT NULL,
  CONSTRAINT pk_sub_category PRIMARY KEY (category_id, sub_category_slug),
  CONSTRAINT uq_subcat_name UNIQUE (category_id, sub_category_name),
  CONSTRAINT fk_subcat_category FOREIGN KEY (category_id) REFERENCES part_category (category_id)
    ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT chk_subcat_slug CHECK (sub_category_slug REGEXP '^[a-z0-9-]+$')
);

CREATE TABLE sub_category_keyword (
  category_id       VARCHAR(60) NOT NULL,
  sub_category_slug VARCHAR(60) NOT NULL,
  keyword           VARCHAR(60) NOT NULL,
  CONSTRAINT pk_sub_category_keyword PRIMARY KEY (category_id, sub_category_slug, keyword),
  CONSTRAINT fk_keyword_subcat FOREIGN KEY (category_id, sub_category_slug)
    REFERENCES sub_category (category_id, sub_category_slug) ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT chk_keyword CHECK (CHAR_LENGTH(TRIM(keyword)) >= 2)
);

-- --------------------------------------------------- VEHICLE MAKE/MODEL
CREATE TABLE vehicle_make (
  make_id       VARCHAR(60)  NOT NULL,
  make_name     VARCHAR(60)  NOT NULL,
  logo_url      VARCHAR(200) NULL,
  display_order SMALLINT     NOT NULL DEFAULT 0,
  segment       ENUM('car','commercial','both') NOT NULL DEFAULT 'car',
  CONSTRAINT pk_vehicle_make PRIMARY KEY (make_id),
  CONSTRAINT uq_make_name UNIQUE (make_name),
  CONSTRAINT chk_make_slug CHECK (make_id REGEXP '^[a-z0-9-]+$')
);

CREATE TABLE make_alias (
  make_id VARCHAR(60) NOT NULL,
  alias   VARCHAR(60) NOT NULL,
  CONSTRAINT pk_make_alias PRIMARY KEY (make_id, alias),
  CONSTRAINT fk_make_alias_make FOREIGN KEY (make_id) REFERENCES vehicle_make (make_id)
    ON DELETE CASCADE ON UPDATE CASCADE
);

CREATE TABLE vehicle_model (
  make_id    VARCHAR(60) NOT NULL,
  model_slug VARCHAR(60) NOT NULL,
  model_name VARCHAR(60) NOT NULL,
  CONSTRAINT pk_vehicle_model PRIMARY KEY (make_id, model_slug),
  CONSTRAINT uq_model_name UNIQUE (make_id, model_name),
  CONSTRAINT fk_model_make FOREIGN KEY (make_id) REFERENCES vehicle_make (make_id)
    ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT chk_model_slug CHECK (model_slug REGEXP '^[a-z0-9-]+$')
);

CREATE TABLE model_alias (
  make_id    VARCHAR(60) NOT NULL,
  model_slug VARCHAR(60) NOT NULL,
  alias      VARCHAR(60) NOT NULL,
  CONSTRAINT pk_model_alias PRIMARY KEY (make_id, model_slug, alias),
  CONSTRAINT fk_model_alias_model FOREIGN KEY (make_id, model_slug)
    REFERENCES vehicle_model (make_id, model_slug) ON DELETE CASCADE ON UPDATE CASCADE
);

-- ---------------------------------------------------------------- PART
-- Phase 3 change 3: part_no_key is generated from part_number (FD20).
CREATE TABLE part (
  part_id           VARCHAR(200) NOT NULL,
  brand_id          VARCHAR(120) NOT NULL,
  part_number       VARCHAR(80)  NOT NULL,
  part_no_key       VARCHAR(80)  GENERATED ALWAYS AS
                      (REGEXP_REPLACE(UPPER(part_number), '[^A-Z0-9]', '')) STORED NOT NULL,
  part_name         VARCHAR(200) NOT NULL,
  mrp               DECIMAL(10,2) NULL,
  dealer_price      DECIMAL(10,2) NULL,
  unit              VARCHAR(40)  NULL,
  pack_qty          INT UNSIGNED NULL,
  hsn_code          VARCHAR(8)   NULL,
  gst_rate          DECIMAL(4,2) NULL,
  fitment_text      VARCHAR(1000) NOT NULL DEFAULT '',
  category_id       VARCHAR(60)  NULL,
  sub_category_slug VARCHAR(60)  NULL,
  is_featured       BOOLEAN      NOT NULL DEFAULT FALSE,
  is_active         BOOLEAN      NOT NULL DEFAULT TRUE,
  needs_review      BOOLEAN      NOT NULL DEFAULT FALSE,
  category_locked   BOOLEAN      NOT NULL DEFAULT FALSE,
  created_on        DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_on        DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  CONSTRAINT pk_part PRIMARY KEY (part_id),
  CONSTRAINT uq_part_brand_no UNIQUE (brand_id, part_no_key),          -- FD19
  CONSTRAINT fk_part_brand FOREIGN KEY (brand_id) REFERENCES brand (brand_id)
    ON DELETE RESTRICT ON UPDATE RESTRICT,
  CONSTRAINT fk_part_category FOREIGN KEY (category_id) REFERENCES part_category (category_id),
  CONSTRAINT fk_part_subcat FOREIGN KEY (category_id, sub_category_slug)
    REFERENCES sub_category (category_id, sub_category_slug),
  CONSTRAINT chk_part_id CHECK (part_id = CONCAT(brand_id, '__', part_no_key)),
  CONSTRAINT chk_part_no_key CHECK (part_no_key REGEXP '^[A-Z0-9]+$'),
  CONSTRAINT chk_part_prices CHECK ((mrp IS NULL OR mrp >= 0) AND (dealer_price IS NULL OR dealer_price >= 0)
                                    AND (mrp IS NULL OR dealer_price IS NULL OR dealer_price <= mrp)),
  CONSTRAINT chk_part_hsn CHECK (hsn_code IS NULL OR hsn_code REGEXP '^[0-9]{4,8}$'),
  CONSTRAINT chk_part_gst CHECK (gst_rate IS NULL OR gst_rate BETWEEN 0 AND 40),
  CONSTRAINT chk_part_subcat CHECK (sub_category_slug IS NULL OR category_id IS NOT NULL),
  CONSTRAINT chk_part_review CHECK (category_id IS NOT NULL OR needs_review = TRUE)
);

CREATE TABLE part_image (
  part_id   VARCHAR(200)     NOT NULL,
  image_no  TINYINT UNSIGNED NOT NULL,
  image_url VARCHAR(800)     NOT NULL,
  CONSTRAINT pk_part_image PRIMARY KEY (part_id, image_no),
  CONSTRAINT fk_image_part FOREIGN KEY (part_id) REFERENCES part (part_id)
    ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT chk_image_no CHECK (image_no BETWEEN 1 AND 10),
  CONSTRAINT chk_image_url CHECK (image_url LIKE 'https://%')
);

CREATE TABLE part_specification (
  part_id    VARCHAR(200) NOT NULL,
  spec_name  VARCHAR(80)  NOT NULL,
  spec_value VARCHAR(200) NOT NULL,
  CONSTRAINT pk_part_specification PRIMARY KEY (part_id, spec_name),
  CONSTRAINT fk_spec_part FOREIGN KEY (part_id) REFERENCES part (part_id)
    ON DELETE CASCADE ON UPDATE CASCADE
);

CREATE TABLE part_make_fitment (
  part_id VARCHAR(200) NOT NULL,
  make_id VARCHAR(60)  NOT NULL,
  CONSTRAINT pk_part_make_fitment PRIMARY KEY (part_id, make_id),
  CONSTRAINT fk_pmf_part FOREIGN KEY (part_id) REFERENCES part (part_id)
    ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT fk_pmf_make FOREIGN KEY (make_id) REFERENCES vehicle_make (make_id)
    ON DELETE CASCADE ON UPDATE CASCADE
);

CREATE TABLE part_model_fitment (
  part_id    VARCHAR(200) NOT NULL,
  make_id    VARCHAR(60)  NOT NULL,
  model_slug VARCHAR(60)  NOT NULL,
  CONSTRAINT pk_part_model_fitment PRIMARY KEY (part_id, make_id, model_slug),
  CONSTRAINT fk_pmof_part FOREIGN KEY (part_id) REFERENCES part (part_id)
    ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT fk_pmof_model FOREIGN KEY (make_id, model_slug)
    REFERENCES vehicle_model (make_id, model_slug) ON DELETE CASCADE ON UPDATE CASCADE
);

-- ----------------------------------------------------------- CATALOGUE
CREATE TABLE catalogue (
  catalogue_id     VARCHAR(40)  NOT NULL,
  brand_id         VARCHAR(120) NOT NULL,
  uploaded_by      VARCHAR(128) NOT NULL,
  title            VARCHAR(120) NOT NULL,
  catalogue_kind   ENUM('price_list','image_catalogue','brochure','circular') NOT NULL,
  catalogue_status ENUM('current','archived') NOT NULL DEFAULT 'current',
  file_url         VARCHAR(800) NOT NULL,
  file_name        VARCHAR(200) NULL,
  file_size_bytes  INT UNSIGNED NULL,
  storage_provider ENUM('github','firebase') NULL,
  effective_from   DATE         NOT NULL,
  notes            VARCHAR(500) NOT NULL DEFAULT '',
  uploaded_on      DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT pk_catalogue PRIMARY KEY (catalogue_id),
  CONSTRAINT fk_catalogue_brand FOREIGN KEY (brand_id) REFERENCES brand (brand_id)
    ON DELETE RESTRICT ON UPDATE CASCADE,
  CONSTRAINT fk_catalogue_admin FOREIGN KEY (uploaded_by) REFERENCES admin (admin_id)
    ON DELETE RESTRICT ON UPDATE CASCADE,
  CONSTRAINT chk_cat_title CHECK (CHAR_LENGTH(title) >= 2),
  CONSTRAINT chk_cat_url CHECK (file_url LIKE 'https://%'),
  CONSTRAINT chk_cat_size CHECK (file_size_bytes IS NULL OR file_size_bytes <= 41943040)
);

-- ------------------------------------------------------------- IMPORTS
CREATE TABLE import_template (
  template_id             INT UNSIGNED NOT NULL AUTO_INCREMENT,
  brand_id                VARCHAR(120) NOT NULL,
  header_row              TINYINT UNSIGNED NOT NULL,
  section_rows_as_fitment BOOLEAN      NOT NULL DEFAULT FALSE,
  generate_part_no        BOOLEAN      NOT NULL DEFAULT FALSE,
  part_no_prefix          VARCHAR(12)  NOT NULL DEFAULT '',
  deactivate_missing      BOOLEAN      NOT NULL DEFAULT FALSE,
  updated_on              DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT pk_import_template PRIMARY KEY (template_id),
  CONSTRAINT uq_template_brand UNIQUE (brand_id),                      -- FD25
  CONSTRAINT fk_template_brand FOREIGN KEY (brand_id) REFERENCES brand (brand_id)
    ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT chk_tpl_header CHECK (header_row BETWEEN 1 AND 100)
);

CREATE TABLE template_column_mapping (
  template_id   INT UNSIGNED NOT NULL,
  source_column VARCHAR(120) NOT NULL,
  target_field  ENUM('partNo','name','mrp','listPrice','category','subCategory','vehicleMake','fitment',
                     'unit','packQty','hsn','gstRate','image','serialNo','spec','ignore') NOT NULL,
  CONSTRAINT pk_template_column_mapping PRIMARY KEY (template_id, source_column),
  CONSTRAINT fk_mapping_template FOREIGN KEY (template_id) REFERENCES import_template (template_id)
    ON DELETE CASCADE ON UPDATE CASCADE
);

CREATE TABLE import_batch (
  batch_id           VARCHAR(40)  NOT NULL,
  brand_id           VARCHAR(120) NOT NULL,
  run_by             VARCHAR(128) NOT NULL,
  source_file_name   VARCHAR(200) NOT NULL,
  batch_status       ENUM('published','rolled_back','failed') NOT NULL,
  created_count      INT UNSIGNED NOT NULL DEFAULT 0,
  updated_count      INT UNSIGNED NOT NULL DEFAULT 0,
  unchanged_count    INT UNSIGNED NOT NULL DEFAULT 0,
  deactivated_count  INT UNSIGNED NOT NULL DEFAULT 0,
  review_count       INT UNSIGNED NOT NULL DEFAULT 0,
  imported_on        DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
  rollback_available BOOLEAN      NOT NULL DEFAULT TRUE,
  CONSTRAINT pk_import_batch PRIMARY KEY (batch_id),
  CONSTRAINT fk_batch_brand FOREIGN KEY (brand_id) REFERENCES brand (brand_id)
    ON DELETE RESTRICT ON UPDATE CASCADE,
  CONSTRAINT fk_batch_admin FOREIGN KEY (run_by) REFERENCES admin (admin_id)
    ON DELETE RESTRICT ON UPDATE CASCADE,
  CONSTRAINT chk_batch_rollback CHECK (batch_status <> 'rolled_back' OR rollback_available = FALSE)
);

CREATE TABLE batch_part_change (
  batch_id       VARCHAR(40)  NOT NULL,
  part_id        VARCHAR(200) NOT NULL,
  change_type    ENUM('created','updated','deactivated') NOT NULL,
  previous_state JSON NULL,
  CONSTRAINT pk_batch_part_change PRIMARY KEY (batch_id, part_id),
  CONSTRAINT fk_change_batch FOREIGN KEY (batch_id) REFERENCES import_batch (batch_id)
    ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT fk_change_part FOREIGN KEY (part_id) REFERENCES part (part_id)
    ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT chk_change_state CHECK ((change_type = 'created') = (previous_state IS NULL))
);

-- ------------------------------------------------------ DEALER ACTIVITY
CREATE TABLE saved_item (
  dealer_id      VARCHAR(128) NOT NULL,
  part_id        VARCHAR(200) NOT NULL,
  quantity       SMALLINT UNSIGNED NOT NULL DEFAULT 0,
  dealer_note    VARCHAR(300) NOT NULL DEFAULT '',
  price_snapshot DECIMAL(10,2) NULL,
  saved_on       DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_on     DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT pk_saved_item PRIMARY KEY (dealer_id, part_id),
  CONSTRAINT fk_saved_dealer FOREIGN KEY (dealer_id) REFERENCES dealer (dealer_id)
    ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT fk_saved_part FOREIGN KEY (part_id) REFERENCES part (part_id)
    ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT chk_saved_qty CHECK (quantity <= 9999),
  CONSTRAINT chk_saved_price CHECK (price_snapshot IS NULL OR price_snapshot >= 0),
  CONSTRAINT chk_saved_dates CHECK (updated_on >= saved_on)
);

CREATE TABLE enquiry (
  enquiry_id     CHAR(24)      NOT NULL,
  dealer_id      VARCHAR(128)  NOT NULL,
  part_id        VARCHAR(200)  NULL,
  contact_name   VARCHAR(80)   NOT NULL,
  mobile_number  VARCHAR(13)   NOT NULL,
  message        VARCHAR(1000) NOT NULL,
  enquiry_status ENUM('new','contacted','closed') NOT NULL DEFAULT 'new',
  raised_on      DATETIME      NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT pk_enquiry PRIMARY KEY (enquiry_id),
  CONSTRAINT fk_enquiry_dealer FOREIGN KEY (dealer_id) REFERENCES dealer (dealer_id)
    ON DELETE RESTRICT ON UPDATE CASCADE,
  CONSTRAINT fk_enquiry_part FOREIGN KEY (part_id) REFERENCES part (part_id)
    ON DELETE SET NULL ON UPDATE CASCADE,
  CONSTRAINT chk_enq_id CHECK (enquiry_id REGEXP '^[0-9a-f]{24}$'),
  CONSTRAINT chk_enq_mobile CHECK (mobile_number REGEXP '^[0-9]{10,13}$'),
  CONSTRAINT chk_enq_msg CHECK (CHAR_LENGTH(TRIM(message)) >= 1)
);

-- --------------------------------------------- COMMUNICATION AND AUDIT
CREATE TABLE notification (
  notification_id  VARCHAR(40)  NOT NULL,
  sent_by          VARCHAR(128) NOT NULL,
  target_dealer_id VARCHAR(128) NULL,
  title            VARCHAR(80)  NOT NULL,
  body             VARCHAR(300) NOT NULL,
  image_url        VARCHAR(600) NULL,
  link             VARCHAR(500) NULL,
  target_audience  ENUM('dealers','admins','dealer') NOT NULL,
  delivered_count  INT UNSIGNED NOT NULL DEFAULT 0,
  sent_on          DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT pk_notification PRIMARY KEY (notification_id),
  CONSTRAINT fk_notif_admin FOREIGN KEY (sent_by) REFERENCES admin (admin_id)
    ON DELETE RESTRICT ON UPDATE CASCADE,
  CONSTRAINT fk_notif_dealer FOREIGN KEY (target_dealer_id) REFERENCES dealer (dealer_id),
  CONSTRAINT chk_notif_target CHECK ((target_audience = 'dealer') = (target_dealer_id IS NOT NULL)),
  CONSTRAINT chk_notif_text CHECK (CHAR_LENGTH(title) >= 2 AND CHAR_LENGTH(body) >= 2),
  CONSTRAINT chk_notif_img CHECK (image_url IS NULL OR image_url LIKE 'https://%')
);

CREATE TABLE poster (
  poster_id  VARCHAR(40)  NOT NULL,
  created_by VARCHAR(128) NOT NULL,
  title      VARCHAR(80)  NOT NULL,
  image_url  VARCHAR(600) NOT NULL,
  link       VARCHAR(500) NULL,
  is_active  BOOLEAN      NOT NULL DEFAULT TRUE,
  ends_at    DATETIME     NULL,
  created_on DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT pk_poster PRIMARY KEY (poster_id),
  CONSTRAINT fk_poster_admin FOREIGN KEY (created_by) REFERENCES admin (admin_id)
    ON DELETE RESTRICT ON UPDATE CASCADE,
  CONSTRAINT chk_poster_title CHECK (CHAR_LENGTH(title) >= 2),
  CONSTRAINT chk_poster_img CHECK (image_url LIKE 'https://%'),
  CONSTRAINT chk_poster_end CHECK (ends_at IS NULL OR ends_at > created_on)
);

CREATE TABLE audit_entry (
  audit_id   BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  admin_id   VARCHAR(128)  NOT NULL,
  action     VARCHAR(60)   NOT NULL,
  target_ref VARCHAR(200)  NULL,
  detail     VARCHAR(1000) NULL,
  logged_at  DATETIME(3)   NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  CONSTRAINT pk_audit_entry PRIMARY KEY (audit_id),
  CONSTRAINT fk_audit_admin FOREIGN KEY (admin_id) REFERENCES admin (admin_id)
    ON DELETE RESTRICT ON UPDATE CASCADE
);

-- ----------------------------------------------- DERIVED ATTRIBUTES (views)
CREATE VIEW v_device AS                       -- Phase 3: audience derived (FD6)
SELECT d.*, CASE WHEN d.dealer_id IS NOT NULL THEN 'dealer' ELSE 'admin' END AS audience
FROM device d;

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

-- =====================================================================
-- SAMPLE RECORDS (parents first, then children)
-- =====================================================================

INSERT INTO admin (admin_id, email, admin_name, role, is_active, created_on, invited_by) VALUES
 ('adm_owner_01',    'owner@srenterprises.example',       'Rajesh Gupta', 'super_admin',    TRUE,  '2026-08-01 10:00:00', NULL),
 ('adm_catalog_02',  'catalog@srenterprises.example',     'Amit Sharma',  'catalog_admin',  TRUE,  '2026-08-03 11:00:00', 'adm_owner_01'),
 ('adm_approval_03', 'approvals@srenterprises.example',   'Neha Verma',   'approval_admin', TRUE,  '2026-08-03 11:05:00', 'adm_owner_01'),
 ('adm_catalog_04',  'old.catalog@srenterprises.example', 'Vikas Saini',  'catalog_admin',  FALSE, '2026-08-10 09:30:00', 'adm_owner_01');

INSERT INTO dealer (dealer_id, contact_person_name, business_name, mobile_number, city, dealer_status,
                    status_note, registered_on, submitted_on, reviewed_by, reviewed_on, review_channel) VALUES
 ('dlr_hsr_0001', 'Sandeep Kumar', 'Kumar Auto Garage',    '9812345670', 'Hisar',     'approved', NULL,
  '2026-09-01 09:10:00', '2026-09-01 09:10:00', 'adm_approval_03', '2026-09-01 12:00:00', 'app'),
 ('dlr_hsr_0002', 'Manoj Bansal',  'Bansal Motors',        '9896012345', 'Hisar',     'approved', NULL,
  '2026-09-04 17:45:00', '2026-09-04 17:45:00', 'adm_owner_01',    '2026-09-05 10:00:00', 'web'),
 ('dlr_fbd_0003', 'Pooja Mehta',   'Mehta Spares',         '9729988776', 'Fatehabad', 'pending',  NULL,
  '2026-11-10 08:20:00', '2026-11-10 08:20:00', NULL, NULL, NULL),
 ('dlr_sir_0004', 'Ravi Yadav',    'Yadav Tyres & Spares', '9416011122', 'Sirsa',     'rejected', 'GST number missing',
  '2026-10-02 13:00:00', '2026-10-02 13:00:00', 'adm_approval_03', '2026-10-03 11:15:00', 'web');

INSERT INTO dealer_install_key (install_key, dealer_id) VALUES
 ('ik-7f3a9c21d4e0', 'dlr_hsr_0001'),
 ('ik-2b8e4f10aa6c', 'dlr_hsr_0001'),
 ('ik-91c0d5e7b3f2', 'dlr_hsr_0002'),
 ('ik-55d1a8c3f0b9', 'dlr_fbd_0003'),
 ('ik-0e6b7a2c94d1', 'dlr_sir_0004');

INSERT INTO device (device_token, dealer_id, admin_id, platform, registered_on, updated_on) VALUES
 ('fcm_dA1b2C3d4E5f6G7h8i9_kumar',  'dlr_hsr_0001', NULL, 'android', '2026-09-01 12:05:00', '2026-11-01 08:00:00'),
 ('fcm_pQ9r8S7t6U5v4W3x2y1_bansal', 'dlr_hsr_0002', NULL, 'ios',     '2026-09-05 10:10:00', '2026-09-05 10:10:00'),
 ('fcm_kL1m2N3o4P5q6R7s8t9_owner',  NULL, 'adm_owner_01',    'web',     '2026-08-01 10:30:00', '2026-10-15 19:00:00'),
 ('fcm_zZ9y8X7w6V5u4T3s2r1_neha',   NULL, 'adm_approval_03', 'android', '2026-08-03 12:00:00', '2026-08-03 12:00:00');

INSERT INTO device_preference (device_token, pref_type, is_enabled) VALUES
 ('fcm_dA1b2C3d4E5f6G7h8i9_kumar',  'new_parts',       TRUE),
 ('fcm_dA1b2C3d4E5f6G7h8i9_kumar',  'offers',          FALSE),
 ('fcm_pQ9r8S7t6U5v4W3x2y1_bansal', 'offers',          TRUE),
 ('fcm_kL1m2N3o4P5q6R7s8t9_owner',  'dealer_requests', TRUE),
 ('fcm_zZ9y8X7w6V5u4T3s2r1_neha',   'dealer_requests', TRUE);

INSERT INTO brand (brand_id, brand_name, display_name, logo_url, sort_order, is_active, last_import_on) VALUES
 ('ngk',       'NGK',       'NGK Spark Plugs', 'https://assets.srenterprises.example/brands/ngk.png',   1, TRUE, '2026-10-20 15:30:00'),
 ('bosch',     'Bosch',     'Bosch',           'https://assets.srenterprises.example/brands/bosch.png', 2, TRUE, '2026-10-26 11:00:00'),
 ('uno-minda', 'Uno Minda', 'Uno Minda',       NULL,                                                   3, TRUE, NULL),
 ('lumax',     'Lumax',     'Lumax Lighting',  NULL,                                                   4, TRUE, NULL);

INSERT INTO part_category (category_id, category_name, icon_name, display_order) VALUES
 ('ignition',   'Ignition',     'flash',     1),
 ('brakes',     'Brakes',       'disc',      2),
 ('engine',     'Engine',       'engine',    3),
 ('ac-cooling', 'AC & Cooling', 'snowflake', 4),
 ('lighting',   'Lighting',     'bulb',      5);

INSERT INTO sub_category (category_id, sub_category_slug, sub_category_name) VALUES
 ('ignition',   'spark-plugs',    'Spark Plugs'),
 ('ignition',   'ignition-coils', 'Ignition Coils'),
 ('brakes',     'brake-pads',     'Brake Pads'),
 ('engine',     'filters',        'Engine Filters'),
 ('ac-cooling', 'filters',        'Cabin & AC Filters'),
 ('lighting',   'headlamps',      'Headlamps');

INSERT INTO sub_category_keyword (category_id, sub_category_slug, keyword) VALUES
 ('ignition',   'spark-plugs', 'spark plug'),
 ('ignition',   'spark-plugs', 'iridium'),
 ('brakes',     'brake-pads',  'disc pad'),
 ('engine',     'filters',     'oil filter'),
 ('ac-cooling', 'filters',     'cabin filter');

INSERT INTO vehicle_make (make_id, make_name, logo_url, display_order, segment) VALUES
 ('maruti-suzuki', 'Maruti Suzuki', NULL, 1, 'car'),
 ('tata',          'Tata',          NULL, 2, 'both'),
 ('hyundai',       'Hyundai',       NULL, 3, 'car'),
 ('mahindra',      'Mahindra',      NULL, 4, 'both');

INSERT INTO make_alias (make_id, alias) VALUES
 ('maruti-suzuki', 'Maruti'),
 ('maruti-suzuki', 'MSIL'),
 ('tata',          'Tata Motors'),
 ('mahindra',      'M&M');

INSERT INTO vehicle_model (make_id, model_slug, model_name) VALUES
 ('maruti-suzuki', 'swift',   'Swift'),
 ('maruti-suzuki', 'dzire',   'Dzire'),
 ('maruti-suzuki', 'wagon-r', 'Wagon R'),
 ('tata',          'ace',     'Ace'),
 ('tata',          '407',     '407'),
 ('hyundai',       'i20',     'i20'),
 ('mahindra',      'bolero',  'Bolero');

INSERT INTO model_alias (make_id, model_slug, alias) VALUES
 ('maruti-suzuki', 'wagon-r', 'WagonR'),
 ('tata',          'ace',     'Ace Gold'),
 ('hyundai',       'i20',     'Elite i20');

-- part_no_key is not inserted: the DBMS generates it from part_number.
INSERT INTO part (part_id, brand_id, part_number, part_name, mrp, dealer_price, unit, pack_qty, hsn_code, gst_rate,
                  fitment_text, category_id, sub_category_slug, is_featured, is_active, needs_review, category_locked,
                  created_on, updated_on) VALUES
 ('ngk__BKR6E11',        'ngk',       'BKR6E-11',      'Spark Plug BKR6E-11',              245.00,  182.50, 'pc',  4,    '85111000', 28.00,
  'Swift, Dzire, Wagon R (petrol)', 'ignition', 'spark-plugs', TRUE,  TRUE, FALSE, FALSE, '2026-10-20 15:30:00', '2026-10-20 15:30:00'),
 ('ngk__LKR7AI8',        'ngk',       'LKR7AI-8',      'Iridium Spark Plug LKR7AI-8',      980.00,  735.00, 'pc',  1,    '85111000', 28.00,
  'Hyundai i20 1.2 Kappa', 'ignition', 'spark-plugs', FALSE, TRUE, FALSE, FALSE, '2026-10-20 15:30:00', '2026-10-20 15:30:00'),
 ('ngk__U5055',          'ngk',       'U5055',         'Ignition Coil U5055',             2650.00, 1990.00, 'pc',  1,    '85113010', 28.00,
  'Swift petrol', 'ignition', 'ignition-coils', FALSE, FALSE, FALSE, FALSE, '2026-09-12 10:00:00', '2026-10-20 15:30:00'),
 ('bosch__0986AB2618',   'bosch',     '0 986 AB2 618', 'Disc Brake Pad Set – Front',      1520.00, 1140.00, 'set', 1,    '87083000', 28.00,
  'Swift, Dzire (front)', 'brakes', 'brake-pads', TRUE,  TRUE, FALSE, FALSE, '2026-09-15 12:00:00', '2026-10-26 11:00:00'),
 ('bosch__F026407123',   'bosch',     'F 026 407 123', 'Oil Filter F 026 407 123',          420.00,  315.00, 'pc',  1,    '84212300', 18.00,
  'Tata Ace, Mahindra Bolero diesel', 'engine', 'filters', FALSE, TRUE, FALSE, TRUE,  '2026-09-15 12:00:00', '2026-10-26 11:00:00'),
 ('bosch__F026400412',   'bosch',     'F 026 400 412', 'Cabin Air Filter',                  560.00,  420.00, 'pc',  1,    '84213990', 18.00,
  'Swift, Dzire', 'ac-cooling', 'filters', FALSE, TRUE, FALSE, FALSE, '2026-09-15 12:00:00', '2026-10-25 10:00:00'),
 ('uno-minda__HL1201SW', 'uno-minda', 'HL-1201-SW',    'Headlamp Assembly LH – Swift',     3850.00, 2990.00, 'pc',  1,    '85122010', 28.00,
  'Swift 2018 onwards', 'lighting', 'headlamps', TRUE,  TRUE, FALSE, FALSE, '2026-10-01 09:00:00', '2026-10-01 09:00:00'),
 ('lumax__LX7224',       'lumax',     'LX-7224',       'Tail Lamp Assembly (Ace)',          NULL,    NULL,  'pc',  NULL, NULL,       NULL,
  'Tata Ace', NULL, NULL, FALSE, TRUE, TRUE,  FALSE, '2026-10-05 16:20:00', '2026-10-05 16:20:00');

INSERT INTO part_image (part_id, image_no, image_url) VALUES
 ('ngk__BKR6E11',        1, 'https://assets.srenterprises.example/parts/ngk/BKR6E11-1.webp'),
 ('ngk__BKR6E11',        2, 'https://assets.srenterprises.example/parts/ngk/BKR6E11-2.webp'),
 ('bosch__0986AB2618',   1, 'https://assets.srenterprises.example/parts/bosch/0986AB2618-1.webp'),
 ('uno-minda__HL1201SW', 1, 'https://assets.srenterprises.example/parts/uno-minda/HL1201SW-1.webp');

INSERT INTO part_specification (part_id, spec_name, spec_value) VALUES
 ('ngk__BKR6E11',      'Thread size', '14 mm'),
 ('ngk__BKR6E11',      'Heat range',  '6'),
 ('ngk__LKR7AI8',      'Electrode',   'Iridium'),
 ('bosch__0986AB2618', 'Axle',        'Front');

INSERT INTO part_make_fitment (part_id, make_id) VALUES
 ('bosch__F026407123', 'tata'),
 ('bosch__F026407123', 'mahindra'),
 ('lumax__LX7224',     'tata');

INSERT INTO part_model_fitment (part_id, make_id, model_slug) VALUES
 ('ngk__BKR6E11',        'maruti-suzuki', 'swift'),
 ('ngk__BKR6E11',        'maruti-suzuki', 'dzire'),
 ('ngk__BKR6E11',        'maruti-suzuki', 'wagon-r'),
 ('ngk__LKR7AI8',        'hyundai',       'i20'),
 ('ngk__U5055',          'maruti-suzuki', 'swift'),
 ('bosch__0986AB2618',   'maruti-suzuki', 'swift'),
 ('bosch__0986AB2618',   'maruti-suzuki', 'dzire'),
 ('bosch__F026407123',   'tata',          'ace'),
 ('bosch__F026400412',   'maruti-suzuki', 'swift'),
 ('uno-minda__HL1201SW', 'maruti-suzuki', 'swift');

INSERT INTO catalogue (catalogue_id, brand_id, uploaded_by, title, catalogue_kind, catalogue_status, file_url, file_name,
                       file_size_bytes, storage_provider, effective_from, notes, uploaded_on) VALUES
 ('cat_ngk_2025_04',  'ngk',   'adm_catalog_02', 'NGK Price List April 2025',  'price_list', 'current',
  'https://raw.githubusercontent.com/sr-ent/catalogues/main/ngk/NGK_PriceList_Apr2025.pdf', 'NGK_PriceList_Apr2025.pdf',
  2843120, 'github', '2025-04-01', '', '2026-10-20 15:45:00'),
 ('cat_ngk_2024_10',  'ngk',   'adm_catalog_04', 'NGK Price List October 2024', 'price_list', 'archived',
  'https://raw.githubusercontent.com/sr-ent/catalogues/main/ngk/NGK_PriceList_Oct2024.pdf', 'NGK_PriceList_Oct2024.pdf',
  2610044, 'github', '2024-10-01', 'Replaced by April 2025 list', '2026-08-12 10:00:00'),
 ('cat_bosch_2026_09', 'bosch', 'adm_owner_01',  'Bosch Brake Range Brochure',   'brochure',   'current',
  'https://firebasestorage.googleapis.com/v0/b/sr-ent/o/bosch-brakes-2026.pdf', 'bosch-brakes-2026.pdf',
  7340032, 'firebase', '2026-09-01', '', '2026-09-20 18:00:00');

INSERT INTO import_template (template_id, brand_id, header_row, section_rows_as_fitment, generate_part_no,
                             part_no_prefix, deactivate_missing, updated_on) VALUES
 (1, 'ngk',   3, FALSE, FALSE, '',   TRUE,  '2026-10-20 15:00:00'),
 (2, 'bosch', 1, TRUE,  FALSE, '',   FALSE, '2026-09-15 11:30:00'),
 (3, 'lumax', 2, FALSE, TRUE,  'LX', FALSE, '2026-10-05 16:00:00');

INSERT INTO template_column_mapping (template_id, source_column, target_field) VALUES
 (1, 'Part No',            'partNo'),
 (1, 'Description',        'name'),
 (1, 'MRP',                'mrp'),
 (1, 'Application',        'fitment'),
 (2, 'Bosch Part Number',  'partNo'),
 (2, 'Product',            'name'),
 (2, 'MRP (Rs)',           'mrp'),
 (3, 'Item',               'name');

INSERT INTO import_batch (batch_id, brand_id, run_by, source_file_name, batch_status, created_count, updated_count,
                          unchanged_count, deactivated_count, review_count, imported_on, rollback_available) VALUES
 ('bat_ngk_20261020',   'ngk',   'adm_catalog_02', 'NGK_PriceList_Apr2025.xlsx',  'published',   2, 0, 0, 1, 0, '2026-10-20 15:30:00', TRUE),
 ('bat_bosch_20261025', 'bosch', 'adm_owner_01',   'Bosch_Sep2026_v1.xlsx',       'rolled_back', 0, 1, 0, 0, 0, '2026-10-25 10:00:00', FALSE),
 ('bat_bosch_20261026', 'bosch', 'adm_catalog_02', 'Bosch_Sep2026_v2.xlsx',       'published',   0, 2, 1, 0, 0, '2026-10-26 11:00:00', TRUE);

INSERT INTO batch_part_change (batch_id, part_id, change_type, previous_state) VALUES
 ('bat_ngk_20261020',   'ngk__BKR6E11',      'created',     NULL),
 ('bat_ngk_20261020',   'ngk__LKR7AI8',      'created',     NULL),
 ('bat_ngk_20261020',   'ngk__U5055',        'deactivated', '{"is_active": true}'),
 ('bat_bosch_20261025', 'bosch__F026400412', 'updated',     '{"mrp": 540.00, "dealer_price": 405.00}'),
 ('bat_bosch_20261026', 'bosch__0986AB2618', 'updated',     '{"mrp": 1450.00, "dealer_price": 1080.00}'),
 ('bat_bosch_20261026', 'bosch__F026407123', 'updated',     '{"mrp": 399.00, "dealer_price": 299.00}');

INSERT INTO saved_item (dealer_id, part_id, quantity, dealer_note, price_snapshot, saved_on, updated_on) VALUES
 ('dlr_hsr_0001', 'ngk__BKR6E11',        20, 'For Swift service stock', 182.50, '2026-10-21 09:00:00', '2026-10-22 18:30:00'),
 ('dlr_hsr_0001', 'bosch__0986AB2618',    4, '',                        1080.00, '2026-10-01 11:00:00', '2026-10-01 11:00:00'),
 ('dlr_hsr_0002', 'uno-minda__HL1201SW',  2, 'Customer: white Swift',   2990.00, '2026-10-02 16:40:00', '2026-10-02 16:40:00'),
 ('dlr_hsr_0002', 'ngk__BKR6E11',         0, '',                         182.50, '2026-10-23 12:00:00', '2026-10-23 12:00:00');

INSERT INTO enquiry (enquiry_id, dealer_id, part_id, contact_name, mobile_number, message, enquiry_status, raised_on) VALUES
 ('6721a3f0c9e47b0012ab34cd', 'dlr_hsr_0001', 'ngk__BKR6E11',        'Sandeep Kumar', '9812345670',
  'Need 40 pcs BKR6E-11, any scheme on box quantity?', 'new',       '2026-11-02 10:15:00'),
 ('6721a3f0c9e47b0012ab34ce', 'dlr_hsr_0002', NULL,                  'Manoj (shop)',  '9896099999',
  'When will the new Bosch price list be uploaded?',   'contacted', '2026-09-20 17:00:00'),
 ('6721a3f0c9e47b0012ab34cf', 'dlr_hsr_0001', 'uno-minda__HL1201SW', 'Sandeep Kumar', '9812345670',
  'Is RH side also available?',                        'closed',    '2026-10-03 09:45:00');

INSERT INTO notification (notification_id, sent_by, target_dealer_id, title, body, image_url, link, target_audience,
                          delivered_count, sent_on) VALUES
 ('ntf_20261020_01', 'adm_approval_03', NULL,           'NGK price list updated',   'The April 2025 NGK list is now live in the app.', NULL, '/brands/ngk', 'dealers', 2, '2026-10-20 16:00:00'),
 ('ntf_20260901_02', 'adm_approval_03', 'dlr_hsr_0001', 'Account approved',         'Welcome to S.R. Enterprises, you can now see prices.', NULL, NULL,  'dealer',  1, '2026-09-01 12:01:00'),
 ('ntf_20261026_03', 'adm_catalog_02',  NULL,           'Bosch import published',  'Bosch v2 import: 2 parts updated.', NULL, '/admin/imports', 'admins', 2, '2026-10-26 11:05:00');

INSERT INTO poster (poster_id, created_by, title, image_url, link, is_active, ends_at, created_on) VALUES
 ('pst_diwali_2026', 'adm_approval_03', 'Diwali offer on NGK plugs', 'https://assets.srenterprises.example/posters/diwali-2026.webp', '/brands/ngk', TRUE, '2026-11-15 23:59:00', '2026-10-15 10:00:00'),
 ('pst_bosch_brakes', 'adm_owner_01',   'Bosch brake pads in stock',  'https://assets.srenterprises.example/posters/bosch-brakes.webp', '/brands/bosch', TRUE, '2026-10-31 23:59:00', '2026-10-01 09:00:00'),
 ('pst_welcome',      'adm_owner_01',   'Welcome to S.R. Enterprises', 'https://assets.srenterprises.example/posters/welcome.webp', NULL, TRUE, NULL, '2026-08-01 10:30:00');

INSERT INTO audit_entry (admin_id, action, target_ref, detail, logged_at) VALUES
 ('adm_owner_01',    'admin.invite',      'admin/adm_catalog_02',   'role=catalog_admin',             '2026-08-03 11:00:00.120'),
 ('adm_approval_03', 'dealer.approve',    'dealer/dlr_hsr_0001',    'channel=app',                    '2026-09-01 12:00:00.450'),
 ('adm_approval_03', 'dealer.reject',     'dealer/dlr_sir_0004',    'GST number missing',             '2026-10-03 11:15:00.010'),
 ('adm_catalog_02',  'import.publish',    'batch/bat_ngk_20261020', 'created=2 deactivated=1',        '2026-10-20 15:30:00.900'),
 ('adm_owner_01',    'import.rollback',   'batch/bat_bosch_20261025','restored 1 part',               '2026-10-25 10:20:00.300'),
 ('adm_catalog_02',  'catalogue.upload',  'catalogue/cat_ngk_2025_04','NGK_PriceList_Apr2025.pdf',    '2026-10-20 15:45:00.250');
