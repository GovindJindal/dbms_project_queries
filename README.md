<div align="center">

# S.R. Enterprises · DBMS Project SQL

**Dealer-Approved Spare Parts Catalogue, Vehicle-Fitment and Price-List Management System**

All SQL from Phase 1 to Phase 4 of the DBMS course project, modelled on the live S.R. Enterprises platform (Hisar, Haryana).

Govind Jindal · 2510993091 · G-8

![MySQL](https://img.shields.io/badge/MySQL-8%2B-4479A1?logo=mysql&logoColor=white)
![Tables](https://img.shields.io/badge/Tables-28-2dd4bf)
![Normal form](https://img.shields.io/badge/Normal%20form-BCNF%20%2F%203NF-a78bfa)
![Programs](https://img.shields.io/badge/Stored%20programs-8-f59e0b)
![Phases](https://img.shields.io/badge/Phases-1%E2%80%934-60a5fa)

</div>

> [!TIP]
> The two SVG diagrams are animated on GitHub, and the Mermaid diagrams can be zoomed and panned. Click any **▸ section** to expand the details. To run everything, go to **[4. Quick start](#4-quick-start)**.

---

## Contents

1. [What the project is](#1-what-the-project-is)
2. [Project pipeline](#2-project-pipeline)
3. [Folder layout](#3-folder-layout)
4. [Quick start](#4-quick-start)
5. [From the live app to MySQL](#5-from-the-live-app-to-mysql)
6. [Database design (Phase 2)](#6-database-design-phase-2)
7. [Normalization pipeline (Phase 3)](#7-normalization-pipeline-phase-3)
8. [Request workflow](#8-request-workflow)
9. [Dealer workflow](#9-dealer-workflow)
10. [Catalogue import pipeline](#10-catalogue-import-pipeline)
11. [Admin workflows](#11-admin-workflows)
12. [Stored programs (Phase 4)](#12-stored-programs-phase-4)
13. [Exception handling flow](#13-exception-handling-flow)
14. [Business rules enforced in SQL](#14-business-rules-enforced-in-sql)
15. [What each script demonstrates](#15-what-each-script-demonstrates)

---

## 1. What the project is

S.R. Enterprises is a wholesale auto-parts business. Its platform lets **approved dealers** (garages and retailers) browse brands and parts, see dealer prices, save parts and send enquiries, while **admins** import brand price lists, approve dealers and send offers. This project designs the platform's database in MySQL across four phases.

| Who | Can do | Main tables |
| --- | --- | --- |
| **Dealer** (garage, retailer) | Register, wait for approval, browse and search parts, see MRP and dealer price, save parts, send enquiries, receive offers | `dealer`, `device`, `saved_item`, `enquiry` |
| **Approval admin** | Approve, reject or block dealers; posters, notifications, enquiries | `dealer`, `poster`, `notification` |
| **Catalogue admin** | Import price lists, edit parts and images, curate categories, upload PDF catalogues, roll back imports | `part`, `import_batch`, `catalogue` |
| **Super admin** (owner) | Everything, plus inviting admins and reading the audit log | `admin`, `audit_entry` |

---

## 2. Project pipeline

<p align="center">
  <img src="./docs/phase-pipeline.svg" alt="Animated pipeline: Phase 1 case study, Phase 2 ER model and 28 tables, Phase 3 normalization, Phase 4 stored programs, all running on MySQL" width="100%"/>
</p>

```mermaid
flowchart LR
  P1["Phase 1<br/>Case study<br/>BR-01 to BR-47"] --> P2["Phase 2<br/>ER model<br/>16 entities, 24 relationships"]
  P2 --> T2[("srent_phase2<br/>28 tables, 4 views")]
  P2 --> P3["Phase 3<br/>33 FDs, closures, keys<br/>1NF to BCNF"]
  P3 --> T3[("srent_phase3<br/>28 tables + sample data")]
  P3 --> P4["Phase 4<br/>cursors, procedures,<br/>functions, triggers"]
  P4 --> T3
```

| Phase | Output | SQL file(s) | Database |
| --- | --- | --- | --- |
| **1** | Case study: business, users, workflows, rules BR-01 … BR-47 | – (no SQL) | – |
| **2** | ER model converted to 28 tables and 4 views | `Phase2/Phase2_tables.sql` | `srent_phase2` |
| **3** | Functional dependencies, normalization to BCNF / 3NF, sample data, verification | `Phase3/Phase3_tables.sql`, `Phase3/Phase3_queries.sql` | `srent_phase3` |
| **4** | 2 cursor programs, 2 procedures, 2 functions, 2 triggers | `Phase4/Phase4_programs.sql`, `Phase4/Phase4_demo.sql` | `srent_phase3` |

---

## 3. Folder layout

```text
SQL_Files/
├── README.md                     ← this file
├── docs/
│   ├── phase-pipeline.svg        animated project pipeline
│   └── programs-map.svg          animated map of the Phase 4 programs
├── Phase2/
│   └── Phase2_tables.sql         28 tables + 4 views from the ER model
├── Phase3/
│   ├── Phase3_tables.sql         normalized schema + sample data + 5 views
│   └── Phase3_queries.sql        constraint, join, lossless-join and FD checks
└── Phase4/
    ├── Phase4_programs.sql       the 8 stored programs
    └── Phase4_demo.sql           commands that run and demonstrate them
```

---

## 4. Quick start

Requires **MySQL 8.0.19 or later** (the scripts were run on MySQL 26.10). Run from this folder:

```bash
mysql -u root < Phase2/Phase2_tables.sql
```

```bash
mysql -u root < Phase3/Phase3_tables.sql
```

```bash
mysql -u root --force < Phase3/Phase3_queries.sql
```

```bash
mysql -u root < Phase4/Phase4_programs.sql
```

```bash
mysql -u root --force < Phase4/Phase4_demo.sql
```

```mermaid
flowchart TD
  A["Phase2_tables.sql"] -->|"creates"| DB2[("srent_phase2")]
  B["Phase3_tables.sql"] -->|"drops and recreates"| DB3[("srent_phase3")]
  B --> C["Phase3_queries.sql<br/>run with --force"]
  B --> D["Phase4_programs.sql<br/>creates 8 programs"]
  D --> E["Phase4_demo.sql<br/>run with --force"]
  C -.->|"reads"| DB3
  D -.->|"adds to"| DB3
  E -.->|"calls and updates"| DB3
```

> [!NOTE]
> `--force` is needed for the query and demo files because some statements are **meant to fail**: they prove that keys, CHECK constraints, handlers and triggers stop bad data. Without it, MySQL stops at the first error. Re-run `Phase3_tables.sql` whenever you want fresh sample data; Phase 4 must be run after it.

---

## 5. From the live app to MySQL

The live platform has **one backend** (a Fastify API on Node 22) used by three thin clients, and stores its data in MongoDB Atlas. This project models the same data relationally: every collection and embedded list of the app becomes one or more normalized MySQL tables.

```mermaid
flowchart LR
  subgraph Clients["Live clients"]
    D["Dealer App<br/>Flutter"]
    A["Admin App<br/>Flutter"]
    W["Admin Web<br/>Next.js"]
  end
  subgraph Backend["Live backend"]
    API["SR API<br/>Fastify 5, Node 22"]
    M[("MongoDB Atlas")]
  end
  subgraph Course["This project"]
    ER["ER model<br/>Phase 2"]
    SQL[("MySQL<br/>28 tables")]
    SP["8 stored programs<br/>Phase 4"]
  end
  D --> API
  A --> API
  W --> API
  API --> M
  M -.->|"same data, modelled relationally"| ER
  ER --> SQL
  SP --> SQL
```

<details>
<summary><b>▸ How app data maps to tables</b></summary>

| In the live app | In MySQL |
| --- | --- |
| `admin_users` | `admin` |
| `users` (dealers) + install ids | `dealer`, `dealer_install_key` |
| `devices` + notification preferences | `device`, `device_preference` |
| `brands` | `brand` |
| taxonomy document (categories, sub-categories, keywords) | `part_category`, `sub_category`, `sub_category_keyword` |
| taxonomy document (makes, models, aliases) | `vehicle_make`, `make_alias`, `vehicle_model`, `model_alias` |
| `parts` with embedded images, specs and fitment | `part`, `part_image`, `part_specification`, `part_make_fitment`, `part_model_fitment` |
| `catalogues` (PDF price lists) | `catalogue` |
| import templates and column maps | `import_template`, `template_column_mapping` |
| import batches and per-part snapshots | `import_batch`, `batch_part_change` |
| saved parts | `saved_item` |
| `enquiries`, `notifications`, `posters` | `enquiry`, `notification`, `poster` |
| audit log | `audit_entry` |
</details>

---

## 6. Database design (Phase 2)

28 tables in six areas. Primary keys (PK), foreign keys (FK) and alternate keys (UK) are shown; full column lists are in the SQL.

### 6.1 Users and access

```mermaid
erDiagram
  admin ||--o{ admin : "invites"
  admin ||--o{ dealer : "reviews"
  dealer ||--o{ dealer_install_key : "has"
  dealer ||--o{ device : "registers"
  admin ||--o{ device : "signs in on"
  device ||--o{ device_preference : "has"
  admin {
    VARCHAR admin_id PK
    VARCHAR email UK
    ENUM role
    BOOLEAN is_active
    VARCHAR invited_by FK
  }
  dealer {
    VARCHAR dealer_id PK
    VARCHAR business_name
    VARCHAR mobile_number
    ENUM dealer_status
    VARCHAR reviewed_by FK
    DATETIME reviewed_on
    ENUM review_channel
  }
  dealer_install_key {
    VARCHAR install_key PK
    VARCHAR dealer_id FK
  }
  device {
    VARCHAR device_token PK
    VARCHAR dealer_id FK
    VARCHAR admin_id FK
    ENUM platform
  }
  device_preference {
    VARCHAR device_token PK, FK
    VARCHAR pref_type PK
    BOOLEAN is_enabled
  }
```

### 6.2 Parts catalogue and vehicles

```mermaid
erDiagram
  brand ||--o{ part : "offers"
  part_category ||--o{ sub_category : "contains"
  sub_category ||--o{ sub_category_keyword : "has"
  part_category |o--o{ part : "classifies"
  sub_category |o--o{ part : "refines"
  part ||--o{ part_image : "has"
  part ||--o{ part_specification : "has"
  vehicle_make ||--o{ vehicle_model : "produces"
  vehicle_make ||--o{ make_alias : "has"
  vehicle_model ||--o{ model_alias : "has"
  part ||--o{ part_make_fitment : "suits"
  vehicle_make ||--o{ part_make_fitment : "suited by"
  part ||--o{ part_model_fitment : "fits"
  vehicle_model ||--o{ part_model_fitment : "fitted by"
  brand {
    VARCHAR brand_id PK
    VARCHAR brand_name UK
    DATETIME last_import_on
  }
  part {
    VARCHAR part_id PK
    VARCHAR brand_id FK
    VARCHAR part_number
    VARCHAR part_no_key UK "generated"
    DECIMAL mrp
    DECIMAL dealer_price
    DECIMAL gst_rate
    VARCHAR category_id FK
    VARCHAR sub_category_slug FK
    BOOLEAN needs_review
    BOOLEAN category_locked
  }
  part_category {
    VARCHAR category_id PK
    VARCHAR category_name UK
  }
  sub_category {
    VARCHAR category_id PK, FK
    VARCHAR sub_category_slug PK
    VARCHAR sub_category_name
  }
  vehicle_make {
    VARCHAR make_id PK
    VARCHAR make_name UK
  }
  vehicle_model {
    VARCHAR make_id PK, FK
    VARCHAR model_slug PK
    VARCHAR model_name
  }
```

### 6.3 Price lists, imports, dealer activity and communication

```mermaid
erDiagram
  brand ||--o{ catalogue : "publishes"
  admin ||--o{ catalogue : "uploads"
  brand ||--o| import_template : "configures"
  import_template ||--o{ template_column_mapping : "maps"
  brand ||--o{ import_batch : "refreshed by"
  admin ||--o{ import_batch : "runs"
  import_batch ||--o{ batch_part_change : "records"
  part ||--o{ batch_part_change : "changed in"
  dealer ||--o{ saved_item : "saves"
  part ||--o{ saved_item : "saved as"
  dealer ||--o{ enquiry : "raises"
  part |o--o{ enquiry : "about"
  admin ||--o{ notification : "sends"
  dealer |o--o{ notification : "receives"
  admin ||--o{ poster : "publishes"
  admin ||--o{ audit_entry : "generates"
  import_batch {
    VARCHAR batch_id PK
    VARCHAR brand_id FK
    VARCHAR run_by FK
    ENUM batch_status
    BOOLEAN rollback_available
  }
  batch_part_change {
    VARCHAR batch_id PK, FK
    VARCHAR part_id PK, FK
    ENUM change_type
    JSON previous_state
  }
  saved_item {
    VARCHAR dealer_id PK, FK
    VARCHAR part_id PK, FK
    SMALLINT quantity
    DECIMAL price_snapshot
  }
  enquiry {
    CHAR enquiry_id PK
    VARCHAR dealer_id FK
    VARCHAR part_id FK
    ENUM enquiry_status
  }
  notification {
    VARCHAR notification_id PK
    VARCHAR sent_by FK
    VARCHAR target_dealer_id FK
    ENUM target_audience
  }
  audit_entry {
    BIGINT audit_id PK
    VARCHAR admin_id FK
    VARCHAR action
    VARCHAR detail
  }
```

<details>
<summary><b>▸ ER-to-table mapping rules used</b></summary>

| ER construct | Rule | Applied to |
| --- | --- | --- |
| Strong entity | One table, key attribute becomes the PK | 14 tables such as `admin`, `dealer`, `part` |
| Weak entity | PK = owner key + partial key; owner key is an FK with CASCADE | `sub_category`, `vehicle_model` |
| 1:1 relationship | FK on the total side, declared UNIQUE | `import_template.brand_id` |
| 1:N relationship | FK on the N side; NOT NULL when participation is total | R1–R5, R7, R8, R12, R13, R15, R16, R19–R24 |
| M:N relationship | New table, PK = both keys | `part_make_fitment`, `part_model_fitment`, `batch_part_change`, `saved_item` |
| Multivalued attribute | New table, PK = owner key + value | `dealer_install_key`, `device_preference`, `part_image`, … |
| Derived attribute | Not stored; computed in a view | `v_device`, `v_part_pricing`, `v_brand_summary`, `v_saved_item_value`, `v_live_poster` |
</details>

---

## 7. Normalization pipeline (Phase 3)

All 152 attributes were first combined into one relation, `SR_CATALOGUE_U`, and then decomposed step by step.

```mermaid
flowchart LR
  U["SR_CATALOGUE_U<br/>152 attributes<br/>12 repeating groups"] -->|"move repeating groups out"| N1["1NF<br/>U1 with 128 attributes<br/>+ 12 relations"]
  N1 -->|"remove partial dependencies<br/>80 candidate keys of U1"| N2["2NF<br/>13 relations from U1<br/>brand split from R_PART"]
  N2 -->|"remove transitive dependencies"| N3["3NF<br/>part_category, sub_category split<br/>device.audience moved to a view"]
  N3 -->|"test every determinant"| BC["BCNF<br/>27 tables BCNF<br/>part kept in 3NF"]
```

<details>
<summary><b>▸ Why <code>part</code> stays in 3NF</b></summary>

```mermaid
flowchart TD
  PN["part_number"] -->|"FD20"| PK["part_no_key"]
  BK["brand_id + part_no_key"] -->|"FD19 candidate key"| PID["part_id"]
  PID -->|"FD18 key"| REST["every other attribute"]
  PK -.->|"is part of a key, so FD20 is allowed in 3NF"| BK
```

- `part_number → part_no_key` (FD20) has a determinant that is not a superkey, so `part` is not in BCNF.
- Splitting it out would lose FD19 (`{brand_id, part_no_key} → part_id`) and with it rule BR-13, *one part number per brand*.
- Instead `part_no_key` is a **STORED GENERATED column** computed from `part_number`, so it can never disagree with it.
</details>

<details>
<summary><b>▸ Other changes from the analysis</b></summary>

| Table | Change | Reason |
| --- | --- | --- |
| `dealer_install_key` | PK is now `install_key` alone | FD4 `install_key → dealer_id` makes it the only candidate key |
| `device` | `audience` removed, derived in `v_device` | FD6 was a transitive dependency |
| `part` | `part_no_key` generated | keeps FD19 and FD20 consistent |
</details>

---

## 8. Request workflow

Every call from an app goes through the same ordered checks. Each check fails fast with a clear error.

```mermaid
sequenceDiagram
  autonumber
  participant C as Client app
  participant G as Security gates
  participant FA as Firebase Auth
  participant AC as Access check
  participant S as Service
  participant DB as Database

  C->>G: HTTPS request with Bearer token
  G->>G: security headers, CORS, load check
  G->>FA: verify ID token
  FA-->>G: user id and claims
  G->>G: rate limit per user and route
  G->>AC: approved dealer or admin role?
  AC->>DB: dealer.dealer_status or admin.role
  DB-->>AC: status
  alt not allowed
    AC-->>C: 403 NOT_APPROVED or FORBIDDEN
  else allowed
    AC->>S: validated input
    S->>DB: query through cache
    DB-->>S: rows
    S-->>C: 200 JSON
    S->>DB: admin actions also write audit_entry
  end
```

| Gate | Rejects with | SQL counterpart |
| --- | --- | --- |
| Token check | `401` | – |
| Rate limit | `429` | – |
| Access check | `403 NOT_APPROVED`, `SUSPENDED`, `FORBIDDEN` | `fn_dealer_access(dealer_id)`, `admin.role` |
| Input validation | `400 VALIDATION` | CHECK constraints, procedure checks |
| Admin action log | – | `audit_entry`, `trg_part_after_update` |

---

## 9. Dealer workflow

### 9.1 Dealer status

```mermaid
stateDiagram-v2
  direction LR
  [*] --> pending : register business details
  pending --> approved : sp_review_dealer approved
  pending --> rejected : sp_review_dealer rejected with reason
  rejected --> pending : resubmit details
  approved --> blocked : approval admin
  blocked --> approved : approval admin
```

### 9.2 Dealer journey and the tables it touches

```mermaid
sequenceDiagram
  autonumber
  actor U as Dealer
  participant App as Dealer App
  participant API as SR API
  participant DB as MySQL tables
  actor AD as Approval admin

  U->>App: open app
  App->>API: sign in anonymously with device id
  API->>DB: device, dealer_install_key
  U->>App: fill business details
  App->>API: register
  API->>DB: INSERT dealer status pending
  AD->>API: review the dealer
  API->>DB: CALL sp_review_dealer
  Note over DB: dealer updated, audit_entry and notification written in one transaction
  API-->>App: push notification Account approved
  U->>App: browse brands, categories, vehicles
  App->>API: catalogue requests
  API->>DB: brand, part, part_image, fitment tables
  U->>App: save a part with quantity
  API->>DB: CALL sp_save_part_for_dealer
  U->>App: ask for a quotation
  API->>DB: CALL sp_dealer_quotation
  DB-->>App: lines with GST and grand total
  U->>App: send an enquiry
  API->>DB: INSERT enquiry
```

<details>
<summary><b>▸ Step-by-step table use</b></summary>

| Step | Tables | Phase 4 program |
| --- | --- | --- |
| First launch | `device`, `dealer_install_key` | – |
| Register | `dealer` (status `pending`, BR-01) | – |
| Approval | `dealer`, `audit_entry`, `notification` | `sp_review_dealer` |
| Browse and search | `brand`, `part_category`, `sub_category`, `part`, `part_image`, `part_specification`, fitment tables, `catalogue`, `poster` | – |
| Access to dealer prices | `dealer` | `fn_dealer_access` |
| Save parts | `saved_item` (with `price_snapshot`) | `sp_save_part_for_dealer` |
| Quotation | `saved_item`, `part` | `sp_dealer_quotation`, `fn_line_value_with_gst` |
| Enquiry | `enquiry` | – |
| Offers | `notification`, `device_preference` | – |
</details>

---

## 10. Catalogue import pipeline

Each brand sends its price list as an Excel sheet with its own column names and category spellings. The import turns it into clean parts, **with a dry run first and a one-click rollback**.

```mermaid
flowchart TD
  X["Brand Excel or CSV price list"] --> MAP["Column mapping<br/>import_template, template_column_mapping"]
  MAP --> PRE["Preview<br/>dry run, nothing written"]
  PRE --> RES["Resolve raw category, sub-category, make<br/>sub_category_keyword, make_alias, model_alias"]
  RES --> REV{"Anything<br/>unmatched?"}
  REV -- "yes" --> FIX["Admin fixes rows<br/>or adds aliases"]
  FIX --> PRE
  REV -- "no" --> PUB["Publish<br/>import_batch status published"]
  PUB --> SNAP["Snapshot old version of each part<br/>batch_part_change"]
  SNAP --> UPS["Upsert parts<br/>part_id = brand_id + __ + part_no_key"]
  UPS --> TRG["trg_part_before_update<br/>trg_part_after_update"]
  TRG --> STATS["brand.last_import_on<br/>audit_entry"]
  STATS --> CHK["CALL sp_flag_incomplete_parts<br/>needs_review + reason in audit_entry"]
  CHK -. "mistake?" .-> RB["Rollback<br/>restore every snapshot<br/>import_batch status rolled_back"]
```

<details>
<summary><b>▸ Rules during the import</b></summary>

- **Part identity:** `part_id = brand_id || '__' || part_no_key`, where `part_no_key` is the part number upper-cased with punctuation removed. Re-importing updates a part instead of duplicating it (`UNIQUE (brand_id, part_no_key)`, BR-13).
- **Change record:** `batch_part_change.change_type` is `created`, `updated` or `deactivated`; `previous_state` (JSON) is empty only for created parts.
- **Rollback:** allowed once; a rolled-back batch has `rollback_available = FALSE` (`chk_batch_rollback`, BR-33).
- **Category lock:** when an admin fixes a category by hand, `trg_part_before_update` sets `category_locked`, so later imports keep the fix.
- **Prices:** `trg_part_before_update` refuses a dealer price above MRP (BR-14) and any GST rate that is not a GST slab.
</details>

---

## 11. Admin workflows

```mermaid
flowchart LR
  subgraph Roles["Admin roles"]
    SA["Super admin"]
    CA["Catalogue admin"]
    AA["Approval admin"]
  end
  SA --> INV["Invite or deactivate admins<br/>admin.invited_by"]
  CA --> IMP["Import price lists<br/>import_batch, part"]
  CA --> CAT["Upload PDF catalogue, max 40 MB<br/>catalogue"]
  CA --> TAX["Edit categories and vehicles<br/>part_category, vehicle_make"]
  AA --> REVW["Review dealers<br/>sp_review_dealer"]
  AA --> POS["Posters and offers<br/>poster, v_live_poster"]
  AA --> NOT["Push notifications<br/>notification"]
  INV --> AUD[("audit_entry")]
  IMP --> AUD
  CAT --> AUD
  REVW --> AUD
  NOT --> AUD
```

### Push notifications

```mermaid
flowchart LR
  ADM["Admin writes a notification"] --> KIND{"Audience"}
  KIND -- "all dealers" --> TOPIC["One FCM topic message<br/>target_audience = dealers"]
  KIND -- "one dealer" --> ONE["target_audience = dealer<br/>target_dealer_id filled"]
  KIND -- "admins" --> ADMS["target_audience = admins"]
  TOPIC --> SAVE[("notification<br/>+ delivered_count")]
  ONE --> SAVE
  ADMS --> SAVE
```

`chk_notif_target` makes sure `target_dealer_id` is filled **only** when the audience is a single dealer.

---

## 12. Stored programs (Phase 4)

<p align="center">
  <img src="./docs/programs-map.svg" alt="Animated map: procedures and cursors on the left change tables on the right and call two functions; triggers on part validate updates and write audit entries" width="100%"/>
</p>

| # | Type | Name | Automates | Tables |
| --- | --- | --- | --- | --- |
| 1 | Cursor | `sp_dealer_quotation` | Quotation of a dealer's saved parts, line by line, with GST and total | `saved_item`, `part` |
| 2 | Cursor | `sp_flag_incomplete_parts` | Finding parts with missing data after an import, flagging and logging them | `part`, `audit_entry` |
| 3 | Procedure | `sp_review_dealer` | Approve / reject + audit + notification in one transaction | `dealer`, `audit_entry`, `notification` |
| 4 | Procedure | `sp_save_part_for_dealer` | Add or update a saved part with every rule checked | `saved_item`, `part`, `dealer` |
| 5 | Function | `fn_line_value_with_gst` | price × qty × (1 + GST %) | `part` |
| 6 | Function | `fn_dealer_access` | ALLOWED / PENDING APPROVAL / REJECTED / BLOCKED / NOT REGISTERED | `dealer` |
| 7 | Trigger | `trg_part_before_update` | Price and GST validation, review and lock flags | `part` |
| 8 | Trigger | `trg_part_after_update` | Price and availability audit trail | `part`, `audit_entry` |

<details>
<summary><b>▸ Cursor 1 · <code>sp_dealer_quotation</code></b></summary>

```mermaid
flowchart TD
  S["CALL sp_dealer_quotation dealer_id"] --> ACC{"fn_dealer_access<br/>= ALLOWED?"}
  ACC -- "no" --> ERR["SIGNAL 45000<br/>EXIT handler: Quotation not generated"]
  ACC -- "yes" --> TMP["Create temporary table tmp_quotation<br/>total = 0"]
  TMP --> OPEN["OPEN cur_saved<br/>saved_item JOIN part, quantity > 0"]
  OPEN --> FETCH["FETCH next row"]
  FETCH --> DONE{"NOT FOUND?"}
  DONE -- "yes" --> CLOSE["CLOSE cursor"]
  DONE -- "no" --> AVL{"part active and<br/>price published?"}
  AVL -- "no" --> NA["remark NOT AVAILABLE<br/>not added to total"]
  AVL -- "yes" --> CALC["fn_line_value_with_gst<br/>total = total + line"]
  CALC --> CHG{"price changed since saved?"}
  CHG -- "yes" --> RM1["remark price changed, saved at …"]
  CHG -- "no" --> RM2["remark ok"]
  NA --> INS["INSERT line into tmp_quotation"]
  RM1 --> INS
  RM2 --> INS
  INS --> FETCH
  CLOSE --> OUT["SELECT quotation lines<br/>OUT p_grand_total"]
```
</details>

<details>
<summary><b>▸ Cursor 2 · <code>sp_flag_incomplete_parts</code></b></summary>

```mermaid
flowchart TD
  S["CALL sp_flag_incomplete_parts brand, admin"] --> ADM{"active super or<br/>catalogue admin?"}
  ADM -- "no" --> E1["SIGNAL 45000"]
  ADM -- "yes" --> BR{"brand exists?"}
  BR -- "no" --> E1
  BR -- "yes" --> TX["START TRANSACTION<br/>OPEN cur_parts"]
  TX --> F["FETCH next active part<br/>not yet flagged"]
  F --> NF{"NOT FOUND?"}
  NF -- "yes" --> CM["CLOSE cursor, COMMIT<br/>OUT checked, flagged"]
  NF -- "no" --> MISS{"MRP, price, HSN,<br/>GST or category missing?"}
  MISS -- "no" --> F
  MISS -- "yes" --> UPD["UPDATE part needs_review = TRUE<br/>INSERT audit_entry with reason"]
  UPD --> F
  E1 --> H["EXIT handler<br/>ROLLBACK, counts = 0, message"]
```
</details>

<details>
<summary><b>▸ Procedure 1 · <code>sp_review_dealer</code></b></summary>

```mermaid
sequenceDiagram
  autonumber
  participant A as Admin panel
  participant P as sp_review_dealer
  participant DB as Tables

  A->>P: CALL with dealer, admin, decision, channel, note
  P->>DB: START TRANSACTION
  P->>DB: check admin role and is_active
  P->>P: check decision and reason for rejection
  P->>DB: SELECT dealer_status FOR UPDATE
  alt any check fails
    P->>DB: ROLLBACK in EXIT handler
    P-->>A: p_result FAILED with message
  else all checks pass
    P->>DB: UPDATE dealer status, reviewer, time, channel
    P->>DB: INSERT audit_entry dealer.approve or dealer.reject
    P->>DB: INSERT notification to the dealer
    P->>DB: COMMIT
    P-->>A: p_result OK
  end
```
</details>

<details>
<summary><b>▸ Procedure 2 · <code>sp_save_part_for_dealer</code></b></summary>

```mermaid
flowchart TD
  S["CALL sp_save_part_for_dealer"] --> A{"fn_dealer_access = ALLOWED?"}
  A -- "no" --> R["SIGNAL 45000"]
  A -- "yes" --> Q{"quantity 0 to 9999?"}
  Q -- "no" --> R
  Q -- "yes" --> P{"part exists and active?"}
  P -- "no" --> R
  P -- "yes" --> UP["INSERT … ON DUPLICATE KEY UPDATE<br/>quantity, note, price_snapshot"]
  UP --> RC{"ROW_COUNT"}
  RC -- "1" --> ADD["ADDED + line value via fn_line_value_with_gst"]
  RC -- "2" --> UPD2["UPDATED + line value"]
  R --> H1["Handler SQLSTATE 45000<br/>REJECTED: reason"]
  UP -. "MySQL error e.g. 1406" .-> H2["Handler SQLEXCEPTION<br/>ERROR number: message"]
```
</details>

<details>
<summary><b>▸ Functions · <code>fn_line_value_with_gst</code> and <code>fn_dealer_access</code></b></summary>

```mermaid
flowchart LR
  subgraph F1["fn_line_value_with_gst part, qty"]
    A1{"qty 0 to 9999?"} -- "no" --> S1["SIGNAL 45000"]
    A1 -- "yes" --> B1["SELECT price, GST"]
    B1 --> C1{"found and priced?"}
    C1 -- "no" --> N1["RETURN NULL"]
    C1 -- "yes" --> R1["RETURN price × qty × 1 + GST/100"]
  end
  subgraph F2["fn_dealer_access dealer"]
    A2{"id empty?"} -- "yes" --> I2["INVALID ID"]
    A2 -- "no" --> B2["SELECT dealer_status"]
    B2 --> C2{"status"}
    C2 -- "approved" --> OK2["ALLOWED"]
    C2 -- "pending" --> PE2["PENDING APPROVAL"]
    C2 -- "rejected or blocked" --> RJ2["REJECTED / BLOCKED"]
    C2 -- "no row" --> NR2["NOT REGISTERED"]
  end
```
</details>

<details>
<summary><b>▸ Triggers · <code>trg_part_before_update</code> and <code>trg_part_after_update</code></b></summary>

```mermaid
sequenceDiagram
  autonumber
  participant Src as Import, admin or procedure
  participant B as BEFORE UPDATE trigger
  participant T as part table
  participant A as AFTER UPDATE trigger
  participant L as audit_entry

  Src->>B: UPDATE part SET …
  B->>B: price negative or dealer price above MRP?
  B->>B: GST not a slab?
  alt invalid
    B-->>Src: SIGNAL 45000, UPDATE cancelled
  else valid
    B->>B: category NULL sets needs_review
    B->>B: category set by hand sets category_locked
    B->>T: row saved
    T->>A: OLD and NEW values
    alt MRP, dealer price or is_active changed
      alt @app_admin_id is NULL
        A-->>Src: SIGNAL 45000, whole UPDATE undone
      else admin signed in
        A->>L: INSERT old to new values
      end
    else other columns only
      A->>A: nothing logged
    end
  end
```
</details>

---

## 13. Exception handling flow

```mermaid
flowchart TD
  ST["Statement inside a stored program"] --> OK{"Error or<br/>no data?"}
  OK -- "no" --> NEXT["next statement"]
  OK -- "NOT FOUND" --> CH["CONTINUE handler<br/>set done flag or leave variable NULL"]
  CH --> NEXT
  OK -- "SIGNAL 45000<br/>business rule" --> SP{"specific handler<br/>for 45000?"}
  SP -- "yes" --> H45["EXIT handler 45000<br/>ROLLBACK, REJECTED: reason"]
  SP -- "no" --> HX
  OK -- "MySQL error<br/>1406, 1452, 3819 …" --> HX["EXIT handler SQLEXCEPTION<br/>GET DIAGNOSTICS errno, message<br/>ROLLBACK"]
  HX --> OUTP["OUT parameter or result row<br/>with the message"]
  H45 --> OUTP
  OK -- "SIGNAL in a trigger" --> TRG["statement cancelled<br/>all its changes undone"]
```

| Tool | Where it is used |
| --- | --- |
| `DECLARE CONTINUE HANDLER FOR NOT FOUND` | ends both cursor loops; missing rows in `SELECT … INTO` |
| `DECLARE EXIT HANDLER FOR SQLEXCEPTION` | both procedures and both cursor programs |
| `DECLARE EXIT HANDLER FOR SQLSTATE '45000'` | `sp_save_part_for_dealer` (rule violations kept apart from technical errors) |
| `SIGNAL SQLSTATE '45000'` | every program and both triggers |
| `GET DIAGNOSTICS CONDITION 1` | reads `MYSQL_ERRNO` and `MESSAGE_TEXT` inside handlers |
| `START TRANSACTION … COMMIT / ROLLBACK` | `sp_review_dealer`, `sp_save_part_for_dealer`, `sp_flag_incomplete_parts` |

---

## 14. Business rules enforced in SQL

| Rule | Meaning | Enforced by |
| --- | --- | --- |
| BR-01 | New dealers start as pending | `dealer.dealer_status DEFAULT 'pending'` |
| BR-05 / BR-06 | Review time and channel exist only for reviewed dealers | `chk_dealer_review`, `chk_dealer_channel` |
| BR-09 | An admin cannot invite their own account | `chk_admin_not_self` |
| BR-12 | Every part has one brand | `part.brand_id NOT NULL` + `fk_part_brand` |
| BR-13 | Part number unique within a brand | `UNIQUE (brand_id, part_no_key)` |
| BR-14 | 0 ≤ dealer price ≤ MRP | `chk_part_prices`, `trg_part_before_update` |
| BR-15 | Sub-category belongs to the part's category | composite FK to `sub_category` |
| BR-16 | Part without a category needs review | `chk_part_review`, `trg_part_before_update` |
| BR-27 | Catalogue PDF ≤ 40 MB over https | `chk_cat_size`, `chk_cat_url` |
| BR-28 | One import template per brand | `UNIQUE (import_template.brand_id)` |
| BR-33 | A batch can be rolled back once | `chk_batch_rollback` |
| BR-35 / BR-36 | A part saved once per dealer, quantity 0–9999 | PK `(dealer_id, part_id)`, `chk_saved_qty`, `sp_save_part_for_dealer` |
| BR-41 | Notification names a dealer only for single-dealer sends | `chk_notif_target` |
| BR-43 | A device has exactly one owner | `chk_device_one_owner` |

---

## 15. What each script demonstrates

<details>
<summary><b>▸ <code>Phase3_queries.sql</code> · 20 verification blocks</b></summary>

| Block | Checks |
| --- | --- |
| V1–V5 | all tables and views exist; row counts; primary, unique and foreign keys; generated `part_no_key` |
| C1–C5 | duplicates rejected; same part number written differently is the same part; orphan rows rejected; CHECK rules; ON DELETE CASCADE |
| J1–J7 | joins: parts with categories, parts that fit a Swift, dealer order lists, enquiries, import history, admin self-join, devices |
| L1–L2 | lossless join proved (8 rows, 0 lost, 0 spurious) and a counter-example with spurious rows |
| F1 | every functional dependency holds on the stored data |
</details>

<details>
<summary><b>▸ <code>Phase4_demo.sql</code> · 15 demonstration blocks</b></summary>

| Block | Shows |
| --- | --- |
| F1a, F1b | GST value for parts and saved lines; invalid quantity stopped |
| F2 | access result for every dealer, unknown and empty ids |
| P1a, P1b | dealer approved with audit and notification; four failures rolled back |
| P2a, P2b | part added and updated; rule violations and MySQL error 1406 handled |
| T1a, T1b | wrong price and GST blocked; review and lock flags set automatically |
| T2a, T2b | change without admin refused; price change and deactivation logged |
| C1a, C1b | quotation with total ₹11,984.00; empty list and refused dealers |
| C2a, C2b | 5 parts checked, 2 flagged and logged; inactive admin and unknown brand |

The blocks run in the order functions → procedures → triggers → cursors on the same data, so later outputs show the effect of earlier programs.
</details>

---

<div align="center">

**S.R. Enterprises · Hisar** · DBMS course project, Semester 3 · Govind Jindal (2510993091, G-8)

</div>
