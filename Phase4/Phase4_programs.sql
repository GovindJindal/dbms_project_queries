-- =====================================================================
-- DBMS Project – Phase 4 – MySQL stored programs
-- Dealer-Approved Spare Parts Catalogue, Vehicle-Fitment and
-- Price-List Management System (S.R. Enterprises, Hisar)
-- Govind Jindal · 2510993091 · G-8
--
-- 2 functions, 2 stored procedures, 2 cursor programs and 2 triggers,
-- all on the Phase 3 database (srent_phase3).
-- Run:  mysql -u root < ../Phase3/Phase3_tables.sql     (fresh data)
--       mysql -u root < Phase4_programs.sql
--       mysql -u root < Phase4_demo.sql
-- =====================================================================
USE srent_phase3;

DROP FUNCTION  IF EXISTS fn_line_value_with_gst;
DROP FUNCTION  IF EXISTS fn_dealer_access;
DROP PROCEDURE IF EXISTS sp_review_dealer;
DROP PROCEDURE IF EXISTS sp_save_part_for_dealer;
DROP PROCEDURE IF EXISTS sp_dealer_quotation;
DROP PROCEDURE IF EXISTS sp_flag_incomplete_parts;
DROP TRIGGER   IF EXISTS trg_part_before_update;
DROP TRIGGER   IF EXISTS trg_part_after_update;

DELIMITER $$

-- @prog F1
-- Function 1: value of a quantity of a part at dealer price, GST included
CREATE FUNCTION fn_line_value_with_gst(p_part_id VARCHAR(200), p_qty INT)
RETURNS DECIMAL(12,2)
READS SQL DATA
BEGIN
  DECLARE v_price DECIMAL(10,2);
  DECLARE v_gst   DECIMAL(4,2);
  DECLARE v_found BOOLEAN DEFAULT TRUE;
  -- part id that does not exist: SELECT ... INTO finds no row
  DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_found = FALSE;

  IF p_qty IS NULL OR p_qty < 0 OR p_qty > 9999 THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'Quantity must be between 0 and 9999 (BR-36)';
  END IF;

  SELECT dealer_price, gst_rate INTO v_price, v_gst
  FROM part WHERE part_id = p_part_id;

  IF NOT v_found OR v_price IS NULL THEN
    RETURN NULL;                      -- unknown part or price not published
  END IF;
  RETURN ROUND(v_price * p_qty * (1 + IFNULL(v_gst, 0) / 100), 2);
END$$
-- @end

-- @prog F2
-- Function 2: may this dealer use the dealer features (saved list, enquiry)?
CREATE FUNCTION fn_dealer_access(p_dealer_id VARCHAR(128))
RETURNS VARCHAR(20)
READS SQL DATA
BEGIN
  DECLARE v_status VARCHAR(10);
  DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_status = NULL;

  IF p_dealer_id IS NULL OR TRIM(p_dealer_id) = '' THEN
    RETURN 'INVALID ID';
  END IF;

  SELECT dealer_status INTO v_status FROM dealer WHERE dealer_id = p_dealer_id;

  RETURN CASE v_status
           WHEN 'approved' THEN 'ALLOWED'
           WHEN 'pending'  THEN 'PENDING APPROVAL'
           WHEN 'rejected' THEN 'REJECTED'
           WHEN 'blocked'  THEN 'BLOCKED'
           ELSE 'NOT REGISTERED'
         END;
END$$
-- @end

-- @prog P1
-- Procedure 1: approve or reject a pending dealer – status, audit log and
-- notification are written together in one transaction
CREATE PROCEDURE sp_review_dealer(
  IN  p_dealer_id VARCHAR(128),
  IN  p_admin_id  VARCHAR(128),
  IN  p_decision  VARCHAR(10),        -- 'approved' or 'rejected'
  IN  p_channel   VARCHAR(3),         -- 'web' or 'app'
  IN  p_note      VARCHAR(500),
  OUT p_result    VARCHAR(300))
BEGIN
  DECLARE v_role   VARCHAR(20);
  DECLARE v_active BOOLEAN;
  DECLARE v_status VARCHAR(10);
  DECLARE v_errno  INT;
  DECLARE v_msg    TEXT;

  -- any error (our SIGNALs or a MySQL error): undo everything and report it
  DECLARE EXIT HANDLER FOR SQLEXCEPTION
  BEGIN
    GET DIAGNOSTICS CONDITION 1 v_errno = MYSQL_ERRNO, v_msg = MESSAGE_TEXT;
    ROLLBACK;
    SET p_result = CONCAT('FAILED (', v_errno, '): ', v_msg);
  END;
  -- a missing admin / dealer only leaves the variable NULL; checked below
  DECLARE CONTINUE HANDLER FOR NOT FOUND BEGIN END;

  START TRANSACTION;

  SELECT role, is_active INTO v_role, v_active FROM admin WHERE admin_id = p_admin_id;
  IF v_role IS NULL OR NOT v_active THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Admin not found or deactivated';
  END IF;
  IF v_role NOT IN ('super_admin', 'approval_admin') THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Only a super admin or approval admin can review dealers';
  END IF;
  IF p_decision NOT IN ('approved', 'rejected') OR p_decision IS NULL THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Decision must be approved or rejected';
  END IF;
  IF p_decision = 'rejected' AND IFNULL(TRIM(p_note), '') = '' THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'A reason is required to reject a dealer';
  END IF;

  SELECT dealer_status INTO v_status FROM dealer WHERE dealer_id = p_dealer_id FOR UPDATE;
  IF v_status IS NULL THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Dealer not found';
  END IF;
  IF v_status <> 'pending' THEN
    SET v_msg = CONCAT('Dealer is already ', v_status);
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = v_msg;
  END IF;

  UPDATE dealer
     SET dealer_status = p_decision, status_note = NULLIF(TRIM(p_note), ''),
         reviewed_by = p_admin_id, reviewed_on = NOW(), review_channel = p_channel
   WHERE dealer_id = p_dealer_id;

  INSERT INTO audit_entry (admin_id, action, target_ref, detail)
  VALUES (p_admin_id,
          IF(p_decision = 'approved', 'dealer.approve', 'dealer.reject'),
          CONCAT('dealer/', p_dealer_id),
          CONCAT('channel=', p_channel, IFNULL(CONCAT('; ', TRIM(p_note)), '')));

  INSERT INTO notification (notification_id, sent_by, target_dealer_id, title, body,
                            target_audience, delivered_count)
  VALUES (CONCAT('ntf_', REPLACE(UUID(), '-', '')), p_admin_id, p_dealer_id,
          IF(p_decision = 'approved', 'Account approved', 'Registration not approved'),
          IF(p_decision = 'approved',
             'Your dealer account is approved. Dealer prices are now visible.',
             CONCAT('Reason: ', TRIM(p_note))),
          'dealer', 0);

  COMMIT;
  SET p_result = CONCAT('OK: dealer ', p_dealer_id, ' ', p_decision, ' by ', p_admin_id);
END$$
-- @end

-- @prog P2
-- Procedure 2: add a part to a dealer's saved list, or change its quantity
CREATE PROCEDURE sp_save_part_for_dealer(
  IN    p_dealer_id VARCHAR(128),
  IN    p_part_id   VARCHAR(200),
  IN    p_qty       INT,
  IN    p_note      VARCHAR(400),
  OUT   p_result    VARCHAR(300))
BEGIN
  DECLARE v_access VARCHAR(20);
  DECLARE v_price  DECIMAL(10,2);
  DECLARE v_active BOOLEAN;
  DECLARE v_errno  INT;
  DECLARE v_msg    TEXT;

  -- business-rule violations raised by this procedure
  DECLARE EXIT HANDLER FOR SQLSTATE '45000'
  BEGIN
    GET DIAGNOSTICS CONDITION 1 v_msg = MESSAGE_TEXT;
    ROLLBACK;
    SET p_result = CONCAT('REJECTED: ', v_msg);
  END;
  -- any other MySQL error (data too long, foreign key, ...)
  DECLARE EXIT HANDLER FOR SQLEXCEPTION
  BEGIN
    GET DIAGNOSTICS CONDITION 1 v_errno = MYSQL_ERRNO, v_msg = MESSAGE_TEXT;
    ROLLBACK;
    SET p_result = CONCAT('ERROR ', v_errno, ': ', v_msg);
  END;
  DECLARE CONTINUE HANDLER FOR NOT FOUND BEGIN END;

  SET v_access = fn_dealer_access(p_dealer_id);              -- Function 2
  IF v_access <> 'ALLOWED' THEN
    SET v_msg = CONCAT('dealer ', IFNULL(p_dealer_id, 'NULL'), ' is ', v_access);
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = v_msg;
  END IF;
  IF p_qty IS NULL OR p_qty < 0 OR p_qty > 9999 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'quantity must be between 0 and 9999 (BR-36)';
  END IF;

  SELECT dealer_price, is_active INTO v_price, v_active FROM part WHERE part_id = p_part_id;
  IF v_active IS NULL THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'part not found';
  END IF;
  IF NOT v_active THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'part is no longer active';
  END IF;

  START TRANSACTION;
  INSERT INTO saved_item (dealer_id, part_id, quantity, dealer_note, price_snapshot, saved_on, updated_on)
  VALUES (p_dealer_id, p_part_id, p_qty, IFNULL(p_note, ''), v_price, NOW(), NOW()) AS n
  ON DUPLICATE KEY UPDATE quantity = n.quantity, dealer_note = n.dealer_note,
                          price_snapshot = n.price_snapshot, updated_on = NOW();
  -- ROW_COUNT(): 1 = new row inserted, 2 = existing row updated
  SET p_result = CONCAT(IF(ROW_COUNT() = 1, 'ADDED: ', 'UPDATED: '), p_part_id,
                        ' x ', p_qty, ', value incl. GST = Rs ',
                        IFNULL(fn_line_value_with_gst(p_part_id, p_qty), 'price on request'));  -- Function 1
  COMMIT;
END$$
-- @end

-- @prog C1
-- Cursor program 1: quotation for everything a dealer has saved
CREATE PROCEDURE sp_dealer_quotation(
  IN  p_dealer_id   VARCHAR(128),
  OUT p_grand_total DECIMAL(12,2))
BEGIN
  DECLARE v_done     BOOLEAN DEFAULT FALSE;
  DECLARE v_open     BOOLEAN DEFAULT FALSE;
  DECLARE v_lines    INT DEFAULT 0;
  DECLARE v_part_id  VARCHAR(200);
  DECLARE v_name     VARCHAR(200);
  DECLARE v_qty      INT;
  DECLARE v_price    DECIMAL(10,2);
  DECLARE v_snapshot DECIMAL(10,2);
  DECLARE v_active   BOOLEAN;
  DECLARE v_line     DECIMAL(12,2);
  DECLARE v_remark   VARCHAR(80);
  DECLARE v_msg      TEXT;

  DECLARE cur_saved CURSOR FOR
    SELECT s.part_id, p.part_name, s.quantity, p.dealer_price, s.price_snapshot, p.is_active
    FROM saved_item s JOIN part p ON p.part_id = s.part_id
    WHERE s.dealer_id = p_dealer_id AND s.quantity > 0
    ORDER BY s.saved_on;

  DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_done = TRUE;
  DECLARE EXIT HANDLER FOR SQLEXCEPTION
  BEGIN
    GET DIAGNOSTICS CONDITION 1 v_msg = MESSAGE_TEXT;
    IF v_open THEN CLOSE cur_saved; END IF;
    DROP TEMPORARY TABLE IF EXISTS tmp_quotation;
    SET p_grand_total = NULL;
    SELECT CONCAT('Quotation not generated: ', v_msg) AS result;
  END;

  IF fn_dealer_access(p_dealer_id) <> 'ALLOWED' THEN                 -- Function 2
    SET v_msg = CONCAT('dealer ', IFNULL(p_dealer_id, 'NULL'), ' is ', fn_dealer_access(p_dealer_id));
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = v_msg;
  END IF;

  DROP TEMPORARY TABLE IF EXISTS tmp_quotation;
  CREATE TEMPORARY TABLE tmp_quotation (
    line_no INT, part_id VARCHAR(200), part_name VARCHAR(200), qty INT,
    rate DECIMAL(10,2), value_incl_gst DECIMAL(12,2), remark VARCHAR(80));
  SET p_grand_total = 0;

  OPEN cur_saved;
  SET v_open = TRUE;
  read_loop: LOOP
    FETCH cur_saved INTO v_part_id, v_name, v_qty, v_price, v_snapshot, v_active;
    IF v_done THEN LEAVE read_loop; END IF;
    SET v_lines = v_lines + 1;

    IF NOT v_active OR v_price IS NULL THEN
      SET v_line = NULL, v_remark = 'NOT AVAILABLE (not in total)';
    ELSE
      SET v_line = fn_line_value_with_gst(v_part_id, v_qty);          -- Function 1
      SET p_grand_total = p_grand_total + v_line;
      SET v_remark = IF(v_snapshot IS NOT NULL AND v_snapshot <> v_price,
                        CONCAT('price changed, saved at ', v_snapshot), 'ok');
    END IF;
    INSERT INTO tmp_quotation VALUES (v_lines, v_part_id, v_name, v_qty, v_price, v_line, v_remark);
  END LOOP;
  CLOSE cur_saved;
  SET v_open = FALSE;

  IF v_lines = 0 THEN
    SELECT CONCAT('No saved parts with quantity for ', p_dealer_id) AS result;
  ELSE
    SELECT * FROM tmp_quotation ORDER BY line_no;
  END IF;
  DROP TEMPORARY TABLE tmp_quotation;
END$$
-- @end

-- @prog C2
-- Cursor program 2: after an import, find active parts with missing data,
-- flag them "needs review" and log each one in the audit trail
CREATE PROCEDURE sp_flag_incomplete_parts(
  IN  p_brand_id VARCHAR(120),        -- NULL = all brands
  IN  p_admin_id VARCHAR(128),
  OUT p_checked  INT,
  OUT p_flagged  INT)
BEGIN
  DECLARE v_done    BOOLEAN DEFAULT FALSE;
  DECLARE v_part_id VARCHAR(200);
  DECLARE v_mrp     DECIMAL(10,2);
  DECLARE v_price   DECIMAL(10,2);
  DECLARE v_hsn     VARCHAR(8);
  DECLARE v_gst     DECIMAL(4,2);
  DECLARE v_cat     VARCHAR(60);
  DECLARE v_reason  VARCHAR(200);
  DECLARE v_ok      INT;
  DECLARE v_msg     TEXT;

  DECLARE cur_parts CURSOR FOR
    SELECT part_id, mrp, dealer_price, hsn_code, gst_rate, category_id
    FROM part
    WHERE is_active AND NOT needs_review
      AND (p_brand_id IS NULL OR brand_id = p_brand_id)
    ORDER BY part_id;

  DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_done = TRUE;
  DECLARE EXIT HANDLER FOR SQLEXCEPTION
  BEGIN
    GET DIAGNOSTICS CONDITION 1 v_msg = MESSAGE_TEXT;
    ROLLBACK;                                   -- no part stays half-flagged
    SET p_checked = 0, p_flagged = 0;
    SELECT CONCAT('Check stopped, nothing changed: ', v_msg) AS result;
  END;

  SELECT COUNT(*) INTO v_ok FROM admin
  WHERE admin_id = p_admin_id AND is_active AND role IN ('super_admin', 'catalog_admin');
  IF v_ok = 0 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'An active super admin or catalog admin is required';
  END IF;
  IF p_brand_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM brand WHERE brand_id = p_brand_id) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Brand not found';
  END IF;

  SET p_checked = 0, p_flagged = 0;
  START TRANSACTION;
  OPEN cur_parts;
  check_loop: LOOP
    FETCH cur_parts INTO v_part_id, v_mrp, v_price, v_hsn, v_gst, v_cat;
    IF v_done THEN LEAVE check_loop; END IF;
    SET p_checked = p_checked + 1;

    SET v_reason = CONCAT_WS(', ',
          IF(v_mrp   IS NULL, 'MRP missing', NULL),
          IF(v_price IS NULL, 'dealer price missing', NULL),
          IF(v_hsn   IS NULL, 'HSN missing', NULL),
          IF(v_gst   IS NULL, 'GST rate missing', NULL),
          IF(v_cat   IS NULL, 'category missing', NULL));

    IF v_reason <> '' THEN
      UPDATE part SET needs_review = TRUE WHERE part_id = v_part_id;
      INSERT INTO audit_entry (admin_id, action, target_ref, detail)
      VALUES (p_admin_id, 'part.flag_review', CONCAT('part/', v_part_id), v_reason);
      SET p_flagged = p_flagged + 1;
    END IF;
  END LOOP;
  CLOSE cur_parts;
  COMMIT;
END$$
-- @end

-- @prog T1
-- Trigger 1: validate every change to a part before it is saved
CREATE TRIGGER trg_part_before_update
BEFORE UPDATE ON part
FOR EACH ROW
BEGIN
  DECLARE v_msg VARCHAR(200);

  IF NEW.mrp < 0 OR NEW.dealer_price < 0 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Price cannot be negative';
  END IF;
  IF NEW.dealer_price > NEW.mrp THEN                    -- BR-14
    SET v_msg = CONCAT('Dealer price ', NEW.dealer_price, ' cannot exceed MRP ',
                       NEW.mrp, ' for part ', OLD.part_id);
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = v_msg;
  END IF;
  IF NEW.gst_rate IS NOT NULL AND NEW.gst_rate NOT IN (0, 5, 12, 18, 28, 40) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'GST rate must be a GST slab: 0, 5, 12, 18, 28 or 40';
  END IF;

  -- a part that loses its category must be reviewed (BR-16)
  IF NEW.category_id IS NULL THEN
    SET NEW.needs_review = TRUE;
  END IF;
  -- an admin set the category by hand: lock it so the next import keeps it
  IF NEW.category_id IS NOT NULL AND NOT (NEW.category_id <=> OLD.category_id) THEN
    SET NEW.category_locked = TRUE;
    SET NEW.needs_review = FALSE;
  END IF;
END$$
-- @end

-- @prog T2
-- Trigger 2: write every price or availability change into the audit trail
CREATE TRIGGER trg_part_after_update
AFTER UPDATE ON part
FOR EACH ROW
BEGIN
  DECLARE v_detail VARCHAR(1000) DEFAULT '';

  IF NOT (NEW.mrp <=> OLD.mrp) THEN
    SET v_detail = CONCAT('mrp ', IFNULL(OLD.mrp, 'NULL'), ' -> ', IFNULL(NEW.mrp, 'NULL'));
  END IF;
  IF NOT (NEW.dealer_price <=> OLD.dealer_price) THEN
    SET v_detail = CONCAT_WS('; ', NULLIF(v_detail, ''),
          CONCAT('dealer_price ', IFNULL(OLD.dealer_price, 'NULL'), ' -> ', IFNULL(NEW.dealer_price, 'NULL')));
  END IF;
  IF NEW.is_active <> OLD.is_active THEN
    SET v_detail = CONCAT_WS('; ', NULLIF(v_detail, ''),
          IF(NEW.is_active, 'part re-activated', 'part deactivated'));
  END IF;

  IF v_detail <> '' THEN
    -- the application sets @app_admin_id to the signed-in admin
    IF @app_admin_id IS NULL THEN
      SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Price/availability change refused: no admin signed in (@app_admin_id)';
    END IF;
    INSERT INTO audit_entry (admin_id, action, target_ref, detail)
    VALUES (@app_admin_id,
            IF(NEW.is_active <> OLD.is_active AND NOT NEW.is_active, 'part.deactivate', 'part.price_change'),
            CONCAT('part/', NEW.part_id), v_detail);
  END IF;
END$$
-- @end

DELIMITER ;
