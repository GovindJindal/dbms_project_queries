DBMS Project – SQL files (Phases 1 to 4)
Govind Jindal · 2510993091 · G-8
Database: MySQL 8 or later, user root

Phase 1  – Case study only (no SQL).

Phase 2  – Phase2/Phase2_tables.sql
           The 28 tables and 4 views made from the ER model (database srent_phase2).

Phase 3  – Phase3/Phase3_tables.sql
           Normalized schema with sample data (database srent_phase3).
         – Phase3/Phase3_queries.sql
           Verification queries: constraints, joins, lossless join, FD checks.

Phase 4  – Phase4/Phase4_programs.sql
           2 cursor programs, 2 stored procedures, 2 functions, 2 triggers.
         – Phase4/Phase4_demo.sql
           Commands that run and demonstrate the 8 programs.

How to run (from this folder):
  mysql -u root < Phase2/Phase2_tables.sql
  mysql -u root < Phase3/Phase3_tables.sql
  mysql -u root --force < Phase3/Phase3_queries.sql
  mysql -u root < Phase4/Phase4_programs.sql
  mysql -u root --force < Phase4/Phase4_demo.sql

--force is needed for the two query/demo files because some statements are
meant to fail, to show that constraints, handlers and triggers stop bad data.
Phase 4 uses the Phase 3 database, so run Phase3_tables.sql first.


=====================================================================
WORKFLOW AND PIPELINE OF THE S.R. ENTERPRISES SYSTEM
(how the real app works, and which tables and Phase 4 programs model it)
=====================================================================

The live system (S.R. Enterprises repo) has one backend API (Fastify,
Node 22) used by three clients: the Dealer App (Flutter), the Admin App
(Flutter) and the Admin Web console (Next.js). The live data is stored in
MongoDB Atlas. This course project models the same data as a relational
MySQL database (28 tables), so every step below names the tables it
touches.

Users and roles
  Dealer (garage/retailer) – browses parts, sees dealer prices after
                             approval, saves parts, sends enquiries
  Approval admin           – approves / rejects / blocks dealers, posters,
                             notifications, enquiries
  Catalogue admin          – imports brand price lists, edits parts,
                             uploads catalogue PDFs, rolls back imports
  Super admin (owner)      – everything, plus inviting admins and the
                             audit log                       -> table admin


---------------------------------------------------------------------
1. Request workflow (every call to the API)
---------------------------------------------------------------------

  Client app
     |  HTTPS request with Firebase ID token
     v
  Security headers + CORS + load check
     v
  Verify identity (Firebase token)          -> 401 if invalid
     v
  Rate limit per user and route             -> 429 if too many
     v
  Access check: approved dealer / admin role -> 403 if not allowed
     |                                (dealer.dealer_status, admin.role)
     v
  Validate input (Zod schema)               -> 400 if invalid
     v
  Service -> cache -> database query
     v
  JSON response (+ audit entry for admin actions -> audit_entry)

  SQL equivalent of the access check: Phase 4 function fn_dealer_access.


---------------------------------------------------------------------
2. Dealer workflow (registration -> approval -> using the catalogue)
---------------------------------------------------------------------

  Open app -> anonymous sign-in, stable device id
     |                                  -> device, dealer_install_key
     v
  Register business details  ---------> dealer (status = 'pending')
     v
  Wait for review
     v
  Admin approves or rejects  ---------> dealer (approved / rejected,
     |                                    reviewed_by, reviewed_on,
     |                                    review_channel)
     |                                  audit_entry ('dealer.approve')
     |                                  notification (to that dealer)
     |   [Phase 4: procedure sp_review_dealer does all three in one
     |    transaction]
     v
  Approved: app loads brands, categories, catalogues, posters
     |                                  -> brand, part_category,
     |                                     sub_category, catalogue,
     |                                     poster, vehicle_make/model
     v
  Search parts, see MRP + dealer price -> part, part_image,
     |                                     part_specification,
     |                                     part_make_fitment,
     |                                     part_model_fitment
     v
  Save parts with quantity  ----------> saved_item (price_snapshot)
     |   [Phase 4: procedure sp_save_part_for_dealer]
     v
  Get a quotation of saved parts
     |   [Phase 4: cursor sp_dealer_quotation, function
     |    fn_line_value_with_gst]
     v
  Send an enquiry  -------------------> enquiry
     v
  Receive offer notifications  -------> notification, device_preference

  Dealer status flow:
     (first launch) -> pending -> approved -> blocked
                          |
                          +-> rejected -> pending (resubmit)


---------------------------------------------------------------------
3. Catalogue import pipeline (brand Excel price list -> parts)
---------------------------------------------------------------------

  Excel / CSV price list of a brand
     v
  Column mapping, saved per brand  ---> import_template,
     |                                  template_column_mapping
     v
  Preview (dry run, nothing written)
     v
  Resolve raw category / sub-category / vehicle make through aliases
     |                                -> sub_category_keyword,
     |                                   make_alias, model_alias
     v
  needs review?  -- yes --> admin fixes or adds aliases --> preview again
     | no
     v
  Publish  --------------------------> import_batch ('published',
     |                                   created / updated / unchanged /
     |                                   deactivated counts)
     v
  Snapshot each part's old version  -> batch_part_change
     |                                   (change_type, previous_state)
     v
  Upsert parts, id = brand_id + '__' + part_no_key
     |                                -> part (part_no_key is a generated
     |                                   column, unique per brand)
     v
  Update brand stats + audit log  ----> brand.last_import_on, audit_entry
     v
  Check for incomplete parts
     |   [Phase 4: cursor sp_flag_incomplete_parts sets needs_review and
     |    logs the reason for each part]
     v
  Mistake?  -> Rollback restores every snapshot
                                      -> import_batch ('rolled_back',
                                         rollback_available = FALSE)

  Rules kept automatically during and after import (Phase 4 triggers):
     trg_part_before_update – dealer price <= MRP, valid GST slab,
                              needs_review if the category is removed,
                              category_locked when an admin fixes a
                              category (later imports keep it)
     trg_part_after_update  – every price / active change is written to
                              audit_entry with old and new values


---------------------------------------------------------------------
4. Other admin workflows
---------------------------------------------------------------------

  Upload catalogue PDF (max 40 MB) -> catalogue
  Create poster / offer            -> poster (view v_live_poster shows
                                      the ones currently running)
  Send push notification           -> notification
       all dealers   : one FCM topic message
       one dealer    : target_dealer_id filled in
  Invite / deactivate admin        -> admin (invited_by), audit_entry
  Every admin action               -> audit_entry


---------------------------------------------------------------------
5. Project phases and where each part of this workflow was built
---------------------------------------------------------------------

  Phase 1  Case study: the business, users, workflows and rules
           (BR-01 ... BR-47) described above.
  Phase 2  ER model of the workflows -> 28 tables (Phase2_tables.sql).
  Phase 3  Normalization to BCNF/3NF, sample data and checks
           (Phase3_tables.sql, Phase3_queries.sql).
  Phase 4  Stored programs that automate the workflow steps marked
           [Phase 4] above (Phase4_programs.sql, Phase4_demo.sql).
