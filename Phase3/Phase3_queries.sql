-- =====================================================================
-- DBMS Project – Phase 3 – Verification queries
-- Run after Phase3_tables.sql:   mysql -u root < Phase3_queries.sql
-- Each "-- @shot" block is one screenshot in the report.
-- =====================================================================
USE srent_phase3;

-- @shot V1 | All 28 base tables and 5 views exist
SHOW FULL TABLES;

-- @shot V2 | Exact number of sample rows in every table
SELECT 'admin' AS table_name, COUNT(*) AS row_count FROM admin
UNION ALL SELECT 'dealer', COUNT(*) FROM dealer
UNION ALL SELECT 'dealer_install_key', COUNT(*) FROM dealer_install_key
UNION ALL SELECT 'device', COUNT(*) FROM device
UNION ALL SELECT 'device_preference', COUNT(*) FROM device_preference
UNION ALL SELECT 'brand', COUNT(*) FROM brand
UNION ALL SELECT 'part_category', COUNT(*) FROM part_category
UNION ALL SELECT 'sub_category', COUNT(*) FROM sub_category
UNION ALL SELECT 'sub_category_keyword', COUNT(*) FROM sub_category_keyword
UNION ALL SELECT 'vehicle_make', COUNT(*) FROM vehicle_make
UNION ALL SELECT 'make_alias', COUNT(*) FROM make_alias
UNION ALL SELECT 'vehicle_model', COUNT(*) FROM vehicle_model
UNION ALL SELECT 'model_alias', COUNT(*) FROM model_alias
UNION ALL SELECT 'part', COUNT(*) FROM part
UNION ALL SELECT 'part_image', COUNT(*) FROM part_image
UNION ALL SELECT 'part_specification', COUNT(*) FROM part_specification
UNION ALL SELECT 'part_make_fitment', COUNT(*) FROM part_make_fitment
UNION ALL SELECT 'part_model_fitment', COUNT(*) FROM part_model_fitment
UNION ALL SELECT 'catalogue', COUNT(*) FROM catalogue
UNION ALL SELECT 'import_template', COUNT(*) FROM import_template
UNION ALL SELECT 'template_column_mapping', COUNT(*) FROM template_column_mapping
UNION ALL SELECT 'import_batch', COUNT(*) FROM import_batch
UNION ALL SELECT 'batch_part_change', COUNT(*) FROM batch_part_change
UNION ALL SELECT 'saved_item', COUNT(*) FROM saved_item
UNION ALL SELECT 'enquiry', COUNT(*) FROM enquiry
UNION ALL SELECT 'notification', COUNT(*) FROM notification
UNION ALL SELECT 'poster', COUNT(*) FROM poster
UNION ALL SELECT 'audit_entry', COUNT(*) FROM audit_entry;

-- @shot V3 | Primary key and alternate (UNIQUE) keys of every table
SELECT tc.table_name,
       tc.constraint_type,
       GROUP_CONCAT(k.column_name ORDER BY k.ordinal_position) AS key_columns
FROM information_schema.table_constraints tc
JOIN information_schema.key_column_usage k
  ON k.constraint_schema = tc.constraint_schema
 AND k.table_name = tc.table_name AND k.constraint_name = tc.constraint_name
WHERE tc.table_schema = 'srent_phase3'
  AND tc.constraint_type IN ('PRIMARY KEY','UNIQUE')
GROUP BY tc.table_name, tc.constraint_name, tc.constraint_type
ORDER BY tc.table_name, tc.constraint_type;

-- @shot V4 | Every foreign key and the table it references
SELECT k.table_name,
       GROUP_CONCAT(k.column_name ORDER BY k.ordinal_position) AS fk_columns,
       k.referenced_table_name AS references_table,
       r.delete_rule AS on_delete
FROM information_schema.key_column_usage k
JOIN information_schema.referential_constraints r
  ON r.constraint_schema = k.constraint_schema AND r.constraint_name = k.constraint_name
WHERE k.table_schema = 'srent_phase3' AND k.referenced_table_name IS NOT NULL
GROUP BY k.table_name, k.constraint_name, k.referenced_table_name, r.delete_rule
ORDER BY k.table_name;

-- @shot V5 | Structure of PART – part_no_key is a stored generated column (FD20)
DESCRIBE part;

-- @shot C1 | Primary key and UNIQUE constraints reject duplicates
INSERT INTO brand (brand_id, brand_name, display_name) VALUES ('ngk', 'NGK India', 'NGK');
INSERT INTO brand (brand_id, brand_name, display_name) VALUES ('ngk-india', 'NGK', 'NGK');
INSERT INTO dealer_install_key (install_key, dealer_id) VALUES ('ik-7f3a9c21d4e0', 'dlr_hsr_0002');
INSERT INTO import_template (brand_id, header_row) VALUES ('ngk', 2);

-- @shot C2 | FD19 + FD20: the same part number written differently is the same part
SELECT part_id, part_number, part_no_key FROM part WHERE brand_id = 'ngk';
INSERT INTO part (part_id, brand_id, part_number, part_name, category_id, sub_category_slug)
VALUES ('ngk__BKR6E11', 'ngk', 'bkr 6e 11', 'Spark plug (typed again)', 'ignition', 'spark-plugs');
INSERT INTO part (part_id, brand_id, part_number, part_name, category_id, sub_category_slug)
VALUES ('ngk__BKR6E', 'ngk', 'bkr 6e 11', 'Spark plug with wrong id', 'ignition', 'spark-plugs');

-- @shot C3 | Foreign keys reject orphan rows and protect parents
INSERT INTO part (part_id, brand_id, part_number, part_name, category_id, needs_review)
VALUES ('valeo__WB1234', 'valeo', 'WB-1234', 'Wiper blade', NULL, TRUE);
UPDATE part SET sub_category_slug = 'brake-pads' WHERE part_id = 'ngk__BKR6E11';
DELETE FROM brand WHERE brand_id = 'ngk';
DELETE FROM admin WHERE admin_id = 'adm_approval_03';

-- @shot C4 | CHECK constraints enforce the business rules
UPDATE part SET dealer_price = 300.00 WHERE part_id = 'ngk__BKR6E11';
INSERT INTO device (device_token, dealer_id, admin_id, platform)
VALUES ('fcm_test_token_with_two_owners', 'dlr_hsr_0001', 'adm_owner_01', 'android');
UPDATE dealer SET dealer_status = 'approved' WHERE dealer_id = 'dlr_fbd_0003';
INSERT INTO saved_item (dealer_id, part_id, quantity) VALUES ('dlr_hsr_0002', 'bosch__F026400412', 10000);

-- @shot C5 | ON DELETE CASCADE removes dependent rows (undone with ROLLBACK)
START TRANSACTION;
SELECT COUNT(*) AS changes_before FROM batch_part_change WHERE batch_id = 'bat_bosch_20261026';
DELETE FROM import_batch WHERE batch_id = 'bat_bosch_20261026';
SELECT COUNT(*) AS changes_after FROM batch_part_change WHERE batch_id = 'bat_bosch_20261026';
ROLLBACK;

-- @shot J1 | Parts with brand, category and sub-category (4-table join)
SELECT p.part_number, b.brand_name, c.category_name, s.sub_category_name, p.mrp, p.dealer_price
FROM part p
JOIN brand b              ON b.brand_id = p.brand_id
LEFT JOIN part_category c ON c.category_id = p.category_id
LEFT JOIN sub_category s  ON s.category_id = p.category_id
                         AND s.sub_category_slug = p.sub_category_slug
ORDER BY b.sort_order, p.part_number;

-- @shot J2 | Active parts that fit a Maruti Suzuki Swift (5-table join)
SELECT mk.make_name, md.model_name, b.brand_name, p.part_number, p.part_name, p.dealer_price
FROM vehicle_make mk
JOIN vehicle_model md       ON md.make_id = mk.make_id
JOIN part_model_fitment f   ON f.make_id = md.make_id AND f.model_slug = md.model_slug
JOIN part p                 ON p.part_id = f.part_id
JOIN brand b                ON b.brand_id = p.brand_id
WHERE mk.make_name = 'Maruti Suzuki' AND md.model_name = 'Swift' AND p.is_active
ORDER BY b.brand_name, p.part_number;

-- @shot J3 | Dealer order lists: saved quantity x current dealer price
SELECT d.business_name, p.part_number, b.brand_name, s.quantity,
       s.price_snapshot, p.dealer_price, s.quantity * p.dealer_price AS line_value
FROM saved_item s
JOIN dealer d ON d.dealer_id = s.dealer_id
JOIN part p   ON p.part_id = s.part_id
JOIN brand b  ON b.brand_id = p.brand_id
WHERE s.quantity > 0
ORDER BY d.business_name, line_value DESC;

-- @shot J4 | Enquiries with dealer and (optional) part
SELECT e.enquiry_status, e.raised_on, d.business_name, d.city,
       COALESCE(CONCAT(b.brand_name, ' ', p.part_number), '(general)') AS about_part
FROM enquiry e
JOIN dealer d     ON d.dealer_id = e.dealer_id
LEFT JOIN part p  ON p.part_id = e.part_id
LEFT JOIN brand b ON b.brand_id = p.brand_id
ORDER BY e.raised_on;

-- @shot J5 | Import history: batch, brand, admin who ran it and parts touched
SELECT ib.batch_id, b.brand_name, a.admin_name AS run_by, ib.batch_status,
       COUNT(c.part_id) AS parts_touched,
       SUM(c.change_type = 'created') AS created,
       SUM(c.change_type = 'updated') AS updated,
       SUM(c.change_type = 'deactivated') AS deactivated
FROM import_batch ib
JOIN brand b ON b.brand_id = ib.brand_id
JOIN admin a ON a.admin_id = ib.run_by
LEFT JOIN batch_part_change c ON c.batch_id = ib.batch_id
GROUP BY ib.batch_id, b.brand_name, a.admin_name, ib.batch_status
ORDER BY ib.imported_on;

-- @shot J6 | Admins with their inviter (self-join, R1) and activity count (R24)
SELECT a.admin_name, a.role, a.is_active,
       COALESCE(i.admin_name, '(owner)') AS invited_by,
       COUNT(au.audit_id) AS audit_entries
FROM admin a
LEFT JOIN admin i        ON i.admin_id = a.invited_by
LEFT JOIN audit_entry au ON au.admin_id = a.admin_id
GROUP BY a.admin_id, a.admin_name, a.role, a.is_active, i.admin_name
ORDER BY a.created_on;

-- @shot J7 | Devices with the derived audience (v_device) and the owner's name
SELECT v.device_token, v.platform, v.audience,
       COALESCE(d.business_name, a.admin_name) AS owner,
       GROUP_CONCAT(CONCAT(dp.pref_type, '=', IF(dp.is_enabled, 'on', 'off'))) AS preferences
FROM v_device v
LEFT JOIN dealer d ON d.dealer_id = v.dealer_id
LEFT JOIN admin a  ON a.admin_id = v.admin_id
LEFT JOIN device_preference dp ON dp.device_token = v.device_token
GROUP BY v.device_token, v.platform, v.audience, owner
ORDER BY v.audience, owner;

-- @shot L1 | Lossless join: decompose a combined relation, join it back, compare
DROP TABLE IF EXISTS chk_combined, chk_brand, chk_category, chk_sub, chk_part;
CREATE TABLE chk_combined (
  part_id VARCHAR(200), brand_id VARCHAR(120), brand_name VARCHAR(60), part_number VARCHAR(80),
  dealer_price DECIMAL(10,2), category_id VARCHAR(60), category_name VARCHAR(80),
  sub_category_slug VARCHAR(60), sub_category_name VARCHAR(80));
INSERT INTO chk_combined
SELECT p.part_id, p.brand_id, b.brand_name, p.part_number, p.dealer_price,
       p.category_id, c.category_name, p.sub_category_slug, s.sub_category_name
FROM part p JOIN brand b ON b.brand_id = p.brand_id
LEFT JOIN part_category c ON c.category_id = p.category_id
LEFT JOIN sub_category s ON s.category_id = p.category_id AND s.sub_category_slug = p.sub_category_slug;
CREATE TABLE chk_brand    AS SELECT DISTINCT brand_id, brand_name FROM chk_combined;
CREATE TABLE chk_category AS SELECT DISTINCT category_id, category_name FROM chk_combined WHERE category_id IS NOT NULL;
CREATE TABLE chk_sub      AS SELECT DISTINCT category_id, sub_category_slug, sub_category_name FROM chk_combined WHERE sub_category_slug IS NOT NULL;
CREATE TABLE chk_part     AS SELECT part_id, brand_id, part_number, dealer_price, category_id, sub_category_slug FROM chk_combined;
SELECT (SELECT COUNT(*) FROM chk_combined) AS original_rows,
       (SELECT COUNT(*) FROM chk_part p JOIN chk_brand b USING (brand_id)
          LEFT JOIN chk_category c USING (category_id)
          LEFT JOIN chk_sub s ON s.category_id = p.category_id AND s.sub_category_slug = p.sub_category_slug) AS rejoined_rows,
       (SELECT COUNT(*) FROM (
          SELECT part_id, brand_id, brand_name, part_number, dealer_price, category_id, category_name, sub_category_slug, sub_category_name FROM chk_combined
          EXCEPT
          SELECT p.part_id, p.brand_id, b.brand_name, p.part_number, p.dealer_price, p.category_id, c.category_name, p.sub_category_slug, s.sub_category_name
          FROM chk_part p JOIN chk_brand b USING (brand_id) LEFT JOIN chk_category c ON c.category_id = p.category_id
          LEFT JOIN chk_sub s ON s.category_id = p.category_id AND s.sub_category_slug = p.sub_category_slug) x) AS rows_lost,
       (SELECT COUNT(*) FROM (
          SELECT p.part_id, p.brand_id, b.brand_name, p.part_number, p.dealer_price, p.category_id, c.category_name, p.sub_category_slug, s.sub_category_name
          FROM chk_part p JOIN chk_brand b USING (brand_id) LEFT JOIN chk_category c ON c.category_id = p.category_id
          LEFT JOIN chk_sub s ON s.category_id = p.category_id AND s.sub_category_slug = p.sub_category_slug
          EXCEPT
          SELECT part_id, brand_id, brand_name, part_number, dealer_price, category_id, category_name, sub_category_slug, sub_category_name FROM chk_combined) y) AS spurious_rows;

-- @shot L2 | Counter-example: joining on sub_category_slug alone creates spurious rows
SELECT p.part_id, p.category_id AS part_category, s.category_id AS joined_category, s.sub_category_name
FROM chk_part p JOIN chk_sub s ON s.sub_category_slug = p.sub_category_slug
WHERE p.sub_category_slug = 'filters';
DROP TABLE chk_combined, chk_brand, chk_category, chk_sub, chk_part;

-- @shot F1 | Every functional dependency holds on the stored data (each query returns no rows)
SELECT part_number, COUNT(DISTINCT part_no_key) AS keys_found          -- FD20
FROM part GROUP BY part_number HAVING COUNT(DISTINCT part_no_key) > 1;
SELECT brand_id, part_no_key, COUNT(*) AS parts                         -- FD19
FROM part GROUP BY brand_id, part_no_key HAVING COUNT(*) > 1;
SELECT install_key, COUNT(DISTINCT dealer_id) AS dealers                -- FD4
FROM dealer_install_key GROUP BY install_key HAVING COUNT(DISTINCT dealer_id) > 1;
SELECT part_id FROM part                                                -- part_id = brand + key
WHERE part_id <> CONCAT(brand_id, '__', part_no_key);
