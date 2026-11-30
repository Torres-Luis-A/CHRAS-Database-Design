# CHRAS: Community Healthcare Resource and Appointment System

INFT 6015 Database Design and Management, Team 1 Final Group Project (Fall 2026)

CHRAS helps community members find affordable healthcare and book appointments. Patients can find nearby, low-cost clinics, see which services, insurance plans and assistance programs each clinic supports, and book an open time slot with a provider. Clinic staff and administrators manage clinics, provider schedules, user accounts and patient consent choices.

The database has **19 tables**, two rule triggers, a slot generation function, four reporting views, and five built-in user roles (Patient, Provider, Clinic staff, Community org staff, System admin). It runs on **Neon** (serverless PostgreSQL 16).

This repository holds the final files for review.

| Start here | File |
|---|---|
| ERD write-up (overview and both diagrams) | [`docs/ERD Write-Up.pdf`](docs/ERD%20Write-Up.pdf) |
| Database schema | [`sql/01_schema.sql`](sql/01_schema.sql) |
| Validation tests | [`sql/04_tests.sql`](sql/04_tests.sql) |
| Requirements | [`docs/Requirements Document.docx`](docs/Requirements%20Document.docx) |
| Front end (Appsmith form) and Faker data loader | [`clinic_prototype/`](clinic_prototype/) |

---

## Entity Relationship Diagram

### Crow's foot notation

![CHRAS ERD, crow's foot notation](erd/erd_crows_foot.png)

### Chen notation

![CHRAS ERD, Chen notation](erd/erd_chen.png)

The DBML source for the diagram is [`erd/erd.dbml`](erd/erd.dbml) (paste it into [dbdiagram.io](https://dbdiagram.io) to explore it).

### Tables

| Group | Tables |
|---|---|
| Core | `clinic`, `provider`, `patient`, `appointment`, `appointment_slot`, `provider_availability`, `clinic_hours`, `patient_consent` |
| Lookup | `specialty`, `service`, `insurance_provider`, `assistance_program` |
| Junction | `clinic_insurance`, `clinic_service`, `clinic_program`, `provider_service` |
| Access | `app_user`, `role`, `user_role` |

Views: `v_available_slots`, `v_current_consent`, `v_visit_wait_times`, `v_user_clinic_access`.

### Design changes after ERD feedback

The first ERD had 12 tables. The final design answers the professor's feedback; the table schema docs in `docs/table-schemas/` explain each new and changed table.

| Feedback item | How the final design handles it |
|---|---|
| Appointment-slot integrity | New `appointment_slot` table, revised `appointment`, triggers `trg_slot_rules` and `trg_booking_rules`, and an `EXCLUDE` constraint so one provider can't have overlapping slots |
| Provider and service fit | New `provider_service` table with composite foreign keys, so a provider can only be booked for a service their clinic offers |
| ERD vs. requirements | New `clinic_hours`, `role`, `app_user`, `user_role` and `patient_consent` tables, wait-time columns on `appointment`, and reporting views |

---

## How to run it in Neon

You need a free Neon account at [console.neon.tech](https://console.neon.tech). Everything runs in Neon's browser **SQL Editor**, so nothing has to be installed. The scripts in [`sql/`](sql/) are numbered in run order.

### Main database

1. In Neon, create a project (or a new database) and open **SQL Editor**. Check the database dropdown shows the one you just made.
2. Paste all of [`01_schema.sql`](sql/01_schema.sql) and click **Run**. This creates the extensions, 19 tables, triggers, function, views and the five user roles. Run it once, on an empty database.
3. Paste all of [`02_seed_samples.sql`](sql/02_seed_samples.sql) and run it. This loads a small set of readable sample rows.
The seed file stops with a clear message if you run it twice.

### Validation tests

[`04_tests.sql`](sql/04_tests.sql) inserts its own small data set, so run it in a **separate, empty** database (in Neon, create a second database or a branch):

1. Run `01_schema.sql` in the empty test database.
2. Paste and run `04_tests.sql`.
3. The result lists each test with PASS or FAIL and Postgres's own error message. Every test should say **PASS**: "expect reject" tests pass when the database refuses bad data, and "expect accept" tests pass when good data goes in.

### Front end and fake data

[`clinic_prototype/`](clinic_prototype/) has the Python Faker loader (200 fake clinics), the Appsmith insert form with field validation, database validation tests and SQL reports for the `clinic` table. Its [README](clinic_prototype/README.md) walks through each step. Appsmith and Python need your Neon connection details. **Never commit a connection string or password to this repo**; put it in an environment variable such as `DATABASE_URL`.

---

## Folder map

```
.
├── README.md
├── erd/
│   ├── erd_crows_foot.png        ERD, crow's foot notation
│   ├── erd_chen.png              ERD, Chen notation
│   └── erd.dbml                  ERD source (dbdiagram.io format)
├── sql/                          run in this order in the Neon SQL Editor
│   ├── 01_schema.sql             19 tables, triggers, function, views, roles
│   ├── 02_seed_samples.sql       small readable sample data
│   └── 04_tests.sql              validation tests (separate empty database)
├── clinic_prototype/             front end and fake data for the clinic table
│   ├── 01_create_clinic_table.sql
│   ├── 02_load_fake_clinics.py   Faker loader
│   ├── clinic_seed_data.sql      the 200 fake clinics as SQL
│   ├── 03_validation_tests.sql
│   ├── 04_sql_reports.sql        reports saved as views
│   ├── 05_appsmith/              Appsmith form queries and JS object
│   └── README.md                 step-by-step guide
└── docs/
    ├── ERD Write-Up.pdf
    ├── Requirements Document.docx
    ├── Project Management Plan.docx
    ├── Tools List.docx
    ├── Table List (19 tables).docx
    ├── SQL Scripts (Code Document).docx
    └── table-schemas/            data types, keys and constraints for every table
```

In `docs/table-schemas/`, the files ending in `_schemas.docx` (lowercase names) are the final schemas for the new and revised tables. The other files are each team member's original schemas, which are still current for the tables the redesign did not change (`specialty`, `service`, `insurance_provider`, `assistance_program`, `patient`, `clinic_insurance`, `clinic_program`).

## Tools

PostgreSQL 16 on Neon, dbdiagram.io / DBML for the ERD, Python with Faker for fake data, and Appsmith for the data entry form.

All names, addresses and contact details in the data are fake.
