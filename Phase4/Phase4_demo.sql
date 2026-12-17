-- =====================================================================
-- DBMS Project – Phase 4 – Execution of the eight programs
-- Run after Phase3_tables.sql and Phase4_programs.sql.
-- Each "-- @shot" block is one output screenshot in the report
-- (each block runs in its own MySQL session).
-- =====================================================================
USE srent_phase3;

-- @shot F1a | Function 1 – value incl. GST for single parts and for every saved line
SELECT fn_line_value_with_gst('ngk__BKR6E11', 20) AS spark_plugs_x20,
       fn_line_value_with_gst('lumax__LX7224', 5)  AS price_not_published,
       fn_line_value_with_gst('no__SUCHPART', 1)   AS unknown_part;
SELECT s.dealer_id, s.part_id, s.quantity, p.dealer_price, p.gst_rate,
       fn_line_value_with_gst(s.part_id, s.quantity) AS value_incl_gst
FROM saved_item s JOIN part p ON p.part_id = s.part_id;

-- @shot F1b | Function 1 – an invalid quantity is stopped with SIGNAL
SELECT fn_line_value_with_gst('ngk__BKR6E11', -5);
SELECT fn_line_value_with_gst('ngk__BKR6E11', 12000);

-- @shot F2 | Function 2 – access check for every dealer and for wrong ids
SELECT dealer_id, business_name, dealer_status, fn_dealer_access(dealer_id) AS access
FROM dealer;
SELECT fn_dealer_access('dlr_xyz_9999') AS unknown_dealer, fn_dealer_access('') AS empty_id;

-- @shot P1a | Procedure 1 – approving the pending dealer (status, audit and notification in one call)
CALL sp_review_dealer('dlr_fbd_0003', 'adm_approval_03', 'approved', 'web', NULL, @result);
SELECT @result;
SELECT dealer_id, dealer_status, reviewed_by, reviewed_on IS NOT NULL AS reviewed, review_channel
FROM dealer WHERE dealer_id = 'dlr_fbd_0003';
SELECT admin_id, action, target_ref, detail FROM audit_entry ORDER BY audit_id DESC LIMIT 1;
SELECT sent_by, target_dealer_id, title, target_audience FROM notification
WHERE target_dealer_id = 'dlr_fbd_0003';

-- @shot P1b | Procedure 1 – exception handling: every error is rolled back and reported in OUT
CALL sp_review_dealer('dlr_fbd_0003', 'adm_approval_03', 'approved', 'web', NULL, @r1);
CALL sp_review_dealer('dlr_fbd_0003', 'adm_catalog_02', 'approved', 'web', NULL, @r2);
CALL sp_review_dealer('dlr_fbd_0003', 'adm_owner_01', 'rejected', 'app', '  ', @r3);
CALL sp_review_dealer('dlr_abc_0000', 'adm_owner_01', 'approved', 'app', NULL, @r4);
SELECT @r1 AS already_reviewed, @r2 AS wrong_role;
SELECT @r3 AS no_reason, @r4 AS unknown_dealer;

-- @shot P2a | Procedure 2 – adding a new part and updating an existing saved part
CALL sp_save_part_for_dealer('dlr_hsr_0001', 'ngk__LKR7AI8', 8, 'Brezza service', @r1);
CALL sp_save_part_for_dealer('dlr_hsr_0001', 'ngk__BKR6E11', 25, 'For Swift service stock', @r2);
SELECT @r1;
SELECT @r2;
SELECT dealer_id, part_id, quantity, dealer_note, price_snapshot FROM saved_item
WHERE dealer_id = 'dlr_hsr_0001';

-- @shot P2b | Procedure 2 – rule violations (SQLSTATE 45000) and a MySQL error (1406)
CALL sp_save_part_for_dealer('dlr_sir_0004', 'ngk__BKR6E11', 2, NULL, @r1);
CALL sp_save_part_for_dealer('dlr_hsr_0001', 'ngk__U5055', 2, NULL, @r2);
CALL sp_save_part_for_dealer('dlr_hsr_0001', 'ngk__BKR6E11', 10000, NULL, @r3);
CALL sp_save_part_for_dealer('dlr_hsr_0001', 'ngk__BKR6E11', 3, REPEAT('x', 350), @r4);
SELECT @r1 AS rejected_dealer;
SELECT @r2 AS inactive_part;
SELECT @r3 AS bad_quantity;
SELECT @r4 AS note_too_long;

-- @shot T1a | Trigger 1 – BEFORE UPDATE blocks a wrong price and a wrong GST rate
UPDATE part SET dealer_price = 300.00 WHERE part_id = 'ngk__BKR6E11';
UPDATE part SET gst_rate = 15 WHERE part_id = 'ngk__BKR6E11';
SELECT part_id, mrp, dealer_price, gst_rate FROM part WHERE part_id = 'ngk__BKR6E11';

-- @shot T1b | Trigger 1 – category removed (needs_review set automatically) and set by an admin (locked automatically)
UPDATE part SET category_id = NULL, sub_category_slug = NULL WHERE part_id = 'uno-minda__HL1201SW';
SELECT part_id, category_id, needs_review, category_locked FROM part WHERE part_id = 'uno-minda__HL1201SW';
SELECT part_id, category_id, needs_review, category_locked FROM part WHERE part_id = 'lumax__LX7224';
UPDATE part SET category_id = 'lighting' WHERE part_id = 'lumax__LX7224';
SELECT part_id, category_id, needs_review, category_locked FROM part WHERE part_id = 'lumax__LX7224';

-- @shot T2a | Trigger 2 – a price change without a signed-in admin is refused
UPDATE part SET mrp = 1600.00, dealer_price = 1200.00 WHERE part_id = 'bosch__0986AB2618';
SELECT part_id, mrp, dealer_price FROM part WHERE part_id = 'bosch__0986AB2618';

-- @shot T2b | Trigger 2 – price change and deactivation written to the audit trail automatically
SET @app_admin_id = 'adm_catalog_02';
UPDATE part SET mrp = 1600.00, dealer_price = 1200.00 WHERE part_id = 'bosch__0986AB2618';
UPDATE part SET is_active = FALSE WHERE part_id = 'ngk__LKR7AI8';
UPDATE part SET part_name = 'Spark Plug BKR6E-11 (Nickel)' WHERE part_id = 'ngk__BKR6E11';
SELECT audit_id, admin_id, action, target_ref, detail FROM audit_entry
ORDER BY audit_id DESC LIMIT 3;

-- @shot C1a | Cursor 1 – quotation of dealer dlr_hsr_0001, processed line by line
CALL sp_dealer_quotation('dlr_hsr_0001', @total);
SELECT @total AS grand_total_incl_gst;

-- @shot C1b | Cursor 1 – dealer with no saved parts, and dealers who may not get a quotation
CALL sp_dealer_quotation('dlr_fbd_0003', @t1);
CALL sp_dealer_quotation('dlr_sir_0004', @t2);
CALL sp_dealer_quotation('dlr_xyz_9999', @t3);
SELECT @t1, @t2, @t3;

-- @shot C2a | Cursor 2 – new incomplete parts from an import are checked and flagged
INSERT INTO part (part_id, brand_id, part_number, part_name, mrp, dealer_price, category_id)
VALUES ('bosch__F002H23456', 'bosch', 'F 002 H23 456', 'Fuel Filter', 650.00, 480.00, 'engine'),
       ('bosch__3397007620', 'bosch', '3 397 007 620', 'Wiper Blade Set', NULL, NULL, 'engine');
CALL sp_flag_incomplete_parts('bosch', 'adm_catalog_02', @checked, @flagged);
SELECT @checked AS parts_checked, @flagged AS parts_flagged;
SELECT part_id, mrp, dealer_price, hsn_code, gst_rate, needs_review FROM part WHERE brand_id = 'bosch';
SELECT admin_id, action, target_ref, detail FROM audit_entry
WHERE action = 'part.flag_review';

-- @shot C2b | Cursor 2 – exception handling: inactive admin and unknown brand
CALL sp_flag_incomplete_parts('bosch', 'adm_catalog_04', @c, @f);
CALL sp_flag_incomplete_parts('xyz-brand', 'adm_owner_01', @c, @f);
SELECT @c AS parts_checked, @f AS parts_flagged;
