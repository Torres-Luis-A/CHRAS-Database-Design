# CHRAS: Community Healthcare Resource and Appointment System

INFT 6015 Database Design and Management, Team 1 Final Group Project (Fall 2026)

CHRAS helps community members find affordable healthcare and book appointments. Patients can find nearby, low-cost clinics, see which services, insurance plans and assistance programs each clinic supports, and book an open time slot with a provider. Clinic staff and administrators manage clinics, provider schedules, user accounts and patient consent choices.

The database has **19 tables**, two rule triggers, a slot generation function, four reporting views, and five built-in user roles (Patient, Provider, Clinic staff, Community org staff, System admin). It runs on **Neon** (serverless PostgreSQL 16), and the front end is built in **Appsmith**.

This repository holds the final files for review.

| Start here | Where |
|---|---|
| Live front end (Appsmith) | [Open the CHRAS app](https://inftteam1.appsmith.com/app/chars/clinic-setup-6b01199cf6b06c8f95f647dd?environment=production) |
| ERD write-up (overview and both diagrams) | [`docs/ERD Write-Up.pdf`](docs/ERD%20Write-Up.pdf) |
| Database schema | [`sql/01_schema.sql`](sql/01_schema.sql) |
| Validation tests | [`sql/04_tests.sql`](sql/04_tests.sql) |
| Table schemas (data types, keys, constraints) | [`docs/table-schemas/`](docs/table-schemas/) |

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

The first ERD had 12 tables. The final design answers the professor's feedback (see [`docs/Week 8 Feedback Checklist.docx`](docs/Week%208%20Feedback%20Checklist.docx) for the team's answers), and the table schema docs in `docs/table-schemas/` explain each new and changed table.

| Feedback item | How the final design handles it |
|---|---|
| Appointment-slot integrity | New `appointment_slot` table, revised `appointment`, triggers `trg_slot_rules` and `trg_booking_rules`, and an `EXCLUDE` constraint so one provider can't have overlapping slots |
| Provider and service fit | New `provider_service` table with composite foreign keys, so a provider can only be booked for a service their clinic offers |
| ERD vs. requirements | New `clinic_hours`, `role`, `app_user`, `user_role` and `patient_consent` tables, wait-time columns on `appointment`, and reporting views |

---

## Front end

The working front end is the team's Appsmith app, connected to the CHRAS database on Neon:

**[CHRAS app on Appsmith](https://inftteam1.appsmith.com/app/chars/clinic-setup-6b01199cf6b06c8f95f647dd?environment=production)**

Appsmith form validation catches mistakes before a row is sent, and the database constraints and triggers in `01_schema.sql` reject anything that gets past the form (see the validation tests below).

---

## How to run the database in Neon

You need a free Neon account at [console.neon.tech](https://console.neon.tech). Everything runs in Neon's browser **SQL Editor**, so nothing has to be installed. Run the scripts in [`sql/`](sql/) in number order (there is no `03` file).

### Main database

1. In Neon, create a project (or a new database) and open **SQL Editor**. Check the database dropdown shows the one you just made.
2. Paste all of [`01_schema.sql`](sql/01_schema.sql) and click **Run**. This creates the extensions, 19 tables, triggers, function, views and the five user roles. Run it once, on an empty database.
3. Paste all of [`02_seed_samples.sql`](sql/02_seed_samples.sql) and run it. This loads a small set of readable sample rows: 2 clinics, 2 providers, 3 patients, 3 logins, consent records, and 4 slots with 3 appointments on the next Tuesday after the day you run it. It ends with a row count summary.

The seed file stops with a clear message if you run it twice.

### Validation tests

[`04_tests.sql`](sql/04_tests.sql) inserts its own small data set, so run it in a **separate, empty** database. In Neon, create a second database; don't use a branch of the main one, because a branch copies its data.

1. Run `01_schema.sql` in the empty test database.
2. Paste and run `04_tests.sql`.
3. The result lists all 35 tests with PASS or FAIL and Postgres's own error message. Every test should say **PASS**: "expect reject" tests pass when the database refuses bad data, and "expect accept" tests pass when good data goes in. The tests cover overlapping and double-booked slots, clinic hours, cancellations, blocked slots, provider and service fit, user roles, consent history and wait times.

**Never commit a connection string or password to this repo.** Anything that connects to Neon from outside the SQL Editor should read it from an environment variable such as `DATABASE_URL`.

---

## Folder map

```
.
├── README.md
├── erd/
│   ├── erd_crows_foot.png        ERD, crow's foot notation
│   ├── erd_chen.png              ERD, Chen notation
│   └── erd.dbml                  ERD source (dbdiagram.io format)
├── sql/                          run in number order in the Neon SQL Editor
│   ├── 01_schema.sql             19 tables, triggers, function, views, roles
│   ├── 02_seed_samples.sql       small readable sample data
│   └── 04_tests.sql              35 validation tests (separate empty database)
└── docs/
    ├── ERD Write-Up.pdf          entity overview, relationships, both diagrams
    ├── Week 8 Feedback Checklist.docx   professor feedback and the team's answers
    └── table-schemas/            data types, keys and constraints for every table
```

In `docs/table-schemas/`, the files with all-lowercase names ending in `_schemas.docx` are the final schemas for the new and revised tables. The other files are each team member's original schemas, which are still current for the tables the redesign did not change (`specialty`, `service`, `insurance_provider`, `assistance_program`, `patient`, `clinic_insurance`, `clinic_program`).

## Team

This project was completed through the collaboration of Team 1:

| Team member | Requirements section | Tables |
|---|---|---|
| BrieAnn Durando | Project purpose and scope | `assistance_program`, `clinic_program` |
| Sherryl Mathew | Users and access roles | `specialty`, `provider_availability` |
| Jinky Sarmiento | System functions | `service`, `clinic_service` |
| Halima Said | Data requirements | `insurance_provider`, `clinic_insurance` |
| Luis Torres | Forms and data validation | `clinic`, `provider` |
| Renier Gasco | Reporting and dashboards | `patient`, `appointment` |

## Tools

PostgreSQL 16 on Neon, dbdiagram.io / DBML for the ERD, Appsmith for the front end, and Python with Faker for generating fake test data.

All names, addresses and contact details in the data are fake.
