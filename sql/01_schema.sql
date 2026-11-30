CREATE EXTENSION IF NOT EXISTS btree_gist;
CREATE EXTENSION IF NOT EXISTS pgcrypto;

CREATE TABLE specialty (
    specialty_id           INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    specialty_name         VARCHAR(100) NOT NULL UNIQUE,
    specialty_description  VARCHAR(255),
    is_active              BOOLEAN      NOT NULL DEFAULT TRUE
);

CREATE TABLE service (
    service_id    INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    service_name  VARCHAR(100) NOT NULL UNIQUE,
    description   VARCHAR(255),
    is_active     BOOLEAN      NOT NULL DEFAULT TRUE
);

CREATE TABLE insurance_provider (
    insurance_id    INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    insurance_name  VARCHAR(100) NOT NULL,
    plan_type       VARCHAR(50)  NOT NULL
        CHECK (plan_type IN ('Medicaid', 'Medicare', 'Marketplace', 'Private')),
    UNIQUE (insurance_name, plan_type)
);

CREATE TABLE assistance_program (
    assistance_program_id     INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    program_name              VARCHAR(150) NOT NULL UNIQUE,
    program_type              VARCHAR(30)  NOT NULL
        CHECK (program_type IN ('Free care', 'Sliding scale', 'Discount', 'Other')),
    description               VARCHAR(500),
    eligibility_requirements  VARCHAR(500),
    website                   VARCHAR(255),
    is_active                 BOOLEAN      NOT NULL DEFAULT TRUE
);

CREATE TABLE role (
    role_id          INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    role_name        VARCHAR(30)  NOT NULL UNIQUE
        CHECK (role_name IN ('Patient', 'Provider', 'Clinic staff',
                             'Community org staff', 'System admin')),
    requires_clinic  BOOLEAN      NOT NULL,
    description      VARCHAR(255),
    UNIQUE (role_id, requires_clinic)
);

CREATE TABLE clinic (
    clinic_id          INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    clinic_name        VARCHAR(150) NOT NULL,
    street_address     VARCHAR(200) NOT NULL,
    city               VARCHAR(100) NOT NULL,
    state              CHAR(2)      NOT NULL,
    zip_code           CHAR(5)      NOT NULL CHECK (zip_code ~ '^[0-9]{5}$'),
    phone              VARCHAR(20)  NOT NULL,
    email              VARCHAR(150),
    website            VARCHAR(255),
    clinic_type        VARCHAR(30)  NOT NULL
        CHECK (clinic_type IN ('Free', 'Sliding scale', 'Community health center', 'Hospital')),
    accepts_uninsured  BOOLEAN      NOT NULL DEFAULT TRUE,
    UNIQUE (clinic_name, street_address)
);

CREATE INDEX ix_clinic_zip  ON clinic (zip_code);
CREATE INDEX ix_clinic_city ON clinic (state, city);

CREATE TABLE clinic_hours (
    clinic_id    INTEGER  NOT NULL REFERENCES clinic (clinic_id) ON DELETE CASCADE,
    day_of_week  SMALLINT NOT NULL CHECK (day_of_week BETWEEN 1 AND 7),
    open_time    TIME     NOT NULL,
    close_time   TIME     NOT NULL,
    CHECK (close_time > open_time),
    PRIMARY KEY (clinic_id, day_of_week)
);

CREATE TABLE provider (
    provider_id             INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    clinic_id               INTEGER NOT NULL REFERENCES clinic (clinic_id),
    specialty_id            INTEGER NOT NULL REFERENCES specialty (specialty_id),
    first_name              VARCHAR(50)  NOT NULL,
    last_name               VARCHAR(50)  NOT NULL,
    credential              VARCHAR(5)   NOT NULL CHECK (credential IN ('MD', 'DO', 'NP', 'PA')),
    phone                   VARCHAR(20),
    email                   VARCHAR(150) UNIQUE,
    accepting_new_patients  BOOLEAN      NOT NULL DEFAULT TRUE,
    is_active               BOOLEAN      NOT NULL DEFAULT TRUE,
    UNIQUE (provider_id, clinic_id)
);

CREATE TABLE patient (
    patient_id                       INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    patient_first_name               VARCHAR(50)  NOT NULL,
    patient_last_name                VARCHAR(50)  NOT NULL,
    patient_date_of_birth            DATE         NOT NULL CHECK (patient_date_of_birth <= CURRENT_DATE),
    patient_phone                    VARCHAR(20),
    patient_email                    VARCHAR(150),
    patient_street_address           VARCHAR(200),
    patient_city                     VARCHAR(100),
    patient_state                    CHAR(2),
    patient_zip_code                 CHAR(5)      NOT NULL CHECK (patient_zip_code ~ '^[0-9]{5}$'),
    provider_id                      INTEGER REFERENCES provider (provider_id),
    insurance_id                     INTEGER REFERENCES insurance_provider (insurance_id),
    patient_member_id                VARCHAR(50),
    patient_relationship_to_insured  VARCHAR(10)
        CHECK (patient_relationship_to_insured IN ('Self', 'Spouse', 'Dependent', 'Other')),
    patient_policyholder_name        VARCHAR(100),
    patient_guardian_first_name      VARCHAR(50),
    patient_guardian_last_name       VARCHAR(50),
    patient_guardian_relationship    VARCHAR(30)
        CHECK (patient_guardian_relationship IN ('Parent', 'Legal guardian', 'Other')),
    patient_guardian_phone           VARCHAR(20),
    patient_hipaa_npp_form           CHAR(1)      NOT NULL DEFAULT 'N'
        CHECK (patient_hipaa_npp_form IN ('Y', 'N')),
    patient_created_at               TIMESTAMP    NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CHECK (patient_phone IS NOT NULL OR patient_email IS NOT NULL),
    CHECK (insurance_id IS NULL
           OR (patient_member_id IS NOT NULL AND patient_relationship_to_insured IS NOT NULL)),
    CHECK (patient_relationship_to_insured IS NULL
           OR patient_relationship_to_insured = 'Self'
           OR patient_policyholder_name IS NOT NULL)
);

CREATE TABLE provider_availability (
    availability_id  INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    provider_id      INTEGER  NOT NULL REFERENCES provider (provider_id) ON DELETE CASCADE,
    day_of_week      SMALLINT NOT NULL CHECK (day_of_week BETWEEN 1 AND 7),
    start_time       TIME     NOT NULL,
    end_time         TIME     NOT NULL,
    is_available     BOOLEAN  NOT NULL DEFAULT TRUE,
    CHECK (end_time > start_time),
    EXCLUDE USING gist (
        provider_id WITH =,
        day_of_week WITH =,
        tsrange(DATE '2000-01-01' + start_time, DATE '2000-01-01' + end_time) WITH &&
    )
);

CREATE TABLE app_user (
    user_id        INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    email          VARCHAR(150) NOT NULL UNIQUE,
    password_hash  VARCHAR(255) NOT NULL,
    patient_id     INTEGER UNIQUE REFERENCES patient (patient_id),
    provider_id    INTEGER UNIQUE REFERENCES provider (provider_id),
    is_active      BOOLEAN      NOT NULL DEFAULT TRUE,
    created_at     TIMESTAMP    NOT NULL DEFAULT CURRENT_TIMESTAMP,
    last_login_at  TIMESTAMP,
    CHECK (patient_id IS NULL OR provider_id IS NULL)
);

CREATE TABLE patient_consent (
    consent_id    INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    patient_id    INTEGER      NOT NULL REFERENCES patient (patient_id) ON DELETE CASCADE,
    consent_type  VARCHAR(40)  NOT NULL
        CHECK (consent_type IN ('Share personal info', 'Share medical info',
                                'Share insurance info', 'Share with assistance programs',
                                'Share between clinics', 'Appointment reminders',
                                'Marketing communications')),
    clinic_id     INTEGER REFERENCES clinic (clinic_id),
    is_granted    BOOLEAN      NOT NULL,
    purpose       VARCHAR(255),
    decided_at    TIMESTAMP    NOT NULL DEFAULT CURRENT_TIMESTAMP,
    recorded_by   INTEGER REFERENCES app_user (user_id),
    UNIQUE NULLS NOT DISTINCT (patient_id, consent_type, clinic_id, decided_at)
);

CREATE TABLE clinic_service (
    clinic_id   INTEGER      NOT NULL REFERENCES clinic (clinic_id) ON DELETE CASCADE,
    service_id  INTEGER      NOT NULL REFERENCES service (service_id),
    cost        DECIMAL(8,2) NOT NULL DEFAULT 0 CHECK (cost >= 0),
    notes       VARCHAR(255),
    PRIMARY KEY (clinic_id, service_id)
);

CREATE TABLE clinic_insurance (
    clinic_id     INTEGER NOT NULL REFERENCES clinic (clinic_id) ON DELETE CASCADE,
    insurance_id  INTEGER NOT NULL REFERENCES insurance_provider (insurance_id),
    PRIMARY KEY (clinic_id, insurance_id)
);

CREATE TABLE clinic_program (
    clinic_id              INTEGER NOT NULL REFERENCES clinic (clinic_id) ON DELETE CASCADE,
    assistance_program_id  INTEGER NOT NULL REFERENCES assistance_program (assistance_program_id),
    notes                  VARCHAR(255),
    PRIMARY KEY (clinic_id, assistance_program_id)
);

CREATE TABLE provider_service (
    provider_id  INTEGER NOT NULL,
    service_id   INTEGER NOT NULL,
    clinic_id    INTEGER NOT NULL,
    default_duration_min SMALLINT NOT NULL DEFAULT 30
        CHECK (default_duration_min BETWEEN 5 AND 240),
    PRIMARY KEY (provider_id, service_id),
    FOREIGN KEY (provider_id, clinic_id)
        REFERENCES provider (provider_id, clinic_id) ON UPDATE CASCADE ON DELETE CASCADE,
    FOREIGN KEY (clinic_id, service_id)
        REFERENCES clinic_service (clinic_id, service_id) ON DELETE CASCADE
);

CREATE TABLE user_role (
    user_role_id     INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    user_id          INTEGER NOT NULL REFERENCES app_user (user_id) ON DELETE CASCADE,
    role_id          INTEGER NOT NULL,
    requires_clinic  BOOLEAN NOT NULL,
    clinic_id        INTEGER REFERENCES clinic (clinic_id) ON DELETE CASCADE,
    granted_at       TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (role_id, requires_clinic) REFERENCES role (role_id, requires_clinic),
    CHECK (requires_clinic = (clinic_id IS NOT NULL)),
    UNIQUE NULLS NOT DISTINCT (user_id, role_id, clinic_id)
);

CREATE TABLE appointment_slot (
    slot_id       INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    provider_id   INTEGER     NOT NULL,
    service_id    INTEGER     NOT NULL,
    slot_date     DATE        NOT NULL,
    start_time    TIME        NOT NULL,
    end_time      TIME        NOT NULL,
    slot_status   VARCHAR(10) NOT NULL DEFAULT 'Open'
        CHECK (slot_status IN ('Open', 'Blocked')),
    block_reason  VARCHAR(255),
    created_at    TIMESTAMP   NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CHECK (end_time > start_time),
    CHECK ((slot_status = 'Blocked') = (block_reason IS NOT NULL)),
    FOREIGN KEY (provider_id, service_id)
        REFERENCES provider_service (provider_id, service_id),
    EXCLUDE USING gist (
        provider_id WITH =,
        tsrange(slot_date + start_time, slot_date + end_time) WITH &&
    )
);
CREATE INDEX ix_slot_date ON appointment_slot (slot_date, provider_id);

CREATE TABLE appointment (
    appointment_id       INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    slot_id              INTEGER     NOT NULL REFERENCES appointment_slot (slot_id),
    patient_id           INTEGER     NOT NULL REFERENCES patient (patient_id),
    status               VARCHAR(15) NOT NULL DEFAULT 'Scheduled'
        CHECK (status IN ('Scheduled', 'Completed', 'Cancelled', 'No-show')),
    reason_for_visit     VARCHAR(255),
    created_at           TIMESTAMP   NOT NULL DEFAULT CURRENT_TIMESTAMP,
    booked_by            INTEGER REFERENCES app_user (user_id),
    cancelled_at         TIMESTAMP,
    cancellation_reason  VARCHAR(255),
    checked_in_at        TIMESTAMP,
    seen_at              TIMESTAMP,
    CHECK ((status = 'Cancelled') = (cancelled_at IS NOT NULL)),
    CHECK (seen_at IS NULL OR checked_in_at IS NOT NULL),
    CHECK (seen_at IS NULL OR seen_at >= checked_in_at),
    CHECK (status = 'Completed' OR seen_at IS NULL)
);
CREATE UNIQUE INDEX ux_one_active_booking_per_slot
    ON appointment (slot_id) WHERE status <> 'Cancelled';
CREATE INDEX ix_appointment_patient ON appointment (patient_id);

CREATE FUNCTION check_slot_rules() RETURNS trigger
LANGUAGE plpgsql AS $$
DECLARE
    v_clinic INTEGER;
    v_active BOOLEAN;
BEGIN
    SELECT clinic_id, is_active INTO v_clinic, v_active
      FROM provider WHERE provider_id = NEW.provider_id;

    IF NOT v_active THEN
        RAISE EXCEPTION 'Provider % is inactive; slots cannot be added', NEW.provider_id;
    END IF;

    IF NOT EXISTS (
        SELECT 1 FROM clinic_hours h
         WHERE h.clinic_id   = v_clinic
           AND h.day_of_week = EXTRACT(ISODOW FROM NEW.slot_date)
           AND NEW.start_time >= h.open_time
           AND NEW.end_time   <= h.close_time) THEN
        RAISE EXCEPTION 'Slot % % to % is outside the operating hours of clinic %',
            NEW.slot_date, NEW.start_time, NEW.end_time, v_clinic;
    END IF;

    IF TG_OP = 'UPDATE' AND NEW.slot_status = 'Blocked' AND EXISTS (
        SELECT 1 FROM appointment a
         WHERE a.slot_id = NEW.slot_id AND a.status = 'Scheduled') THEN
        RAISE EXCEPTION 'Slot % has a scheduled appointment; cancel or move it before blocking',
            NEW.slot_id;
    END IF;
    RETURN NEW;
END $$;

CREATE TRIGGER trg_slot_rules
    BEFORE INSERT OR UPDATE ON appointment_slot
    FOR EACH ROW EXECUTE FUNCTION check_slot_rules();

CREATE FUNCTION check_booking_rules() RETURNS trigger
LANGUAGE plpgsql AS $$
DECLARE
    v_slot appointment_slot%ROWTYPE;
BEGIN
    IF NEW.status <> 'Scheduled' THEN
        RETURN NEW;
    END IF;
    IF TG_OP = 'UPDATE' AND OLD.status = 'Scheduled' AND OLD.slot_id = NEW.slot_id THEN
        RETURN NEW;
    END IF;

    SELECT * INTO v_slot FROM appointment_slot WHERE slot_id = NEW.slot_id;

    IF v_slot.slot_status <> 'Open' THEN
        RAISE EXCEPTION 'Slot % is blocked (%) and cannot be booked',
            NEW.slot_id, v_slot.block_reason;
    END IF;
    IF v_slot.slot_date + v_slot.start_time <= LOCALTIMESTAMP THEN
        RAISE EXCEPTION 'Slot % is in the past and cannot be booked', NEW.slot_id;
    END IF;
    RETURN NEW;
END $$;

CREATE TRIGGER trg_booking_rules
    BEFORE INSERT OR UPDATE ON appointment
    FOR EACH ROW EXECUTE FUNCTION check_booking_rules();

CREATE FUNCTION generate_slots(p_provider INTEGER, p_service INTEGER,
                               p_from DATE, p_to DATE)
RETURNS INTEGER LANGUAGE plpgsql AS $$
DECLARE
    v_len   INTERVAL;
    v_day   DATE;
    v_block RECORD;
    v_t     TIME;
    v_made  INTEGER := 0;
BEGIN
    SELECT make_interval(mins => default_duration_min) INTO v_len
      FROM provider_service WHERE provider_id = p_provider AND service_id = p_service;
    IF v_len IS NULL THEN
        RAISE EXCEPTION 'Provider % does not offer service %', p_provider, p_service;
    END IF;

    FOR v_day IN SELECT d::date FROM generate_series(p_from, p_to, INTERVAL '1 day') d LOOP
        FOR v_block IN
            SELECT start_time, end_time FROM provider_availability
             WHERE provider_id = p_provider AND is_available
               AND day_of_week = EXTRACT(ISODOW FROM v_day)
        LOOP
            v_t := v_block.start_time;
            WHILE v_t + v_len <= v_block.end_time AND v_t + v_len > v_t LOOP
                BEGIN
                    INSERT INTO appointment_slot (provider_id, service_id, slot_date, start_time, end_time)
                    VALUES (p_provider, p_service, v_day, v_t, v_t + v_len);
                    v_made := v_made + 1;
                EXCEPTION
                    WHEN exclusion_violation OR raise_exception THEN NULL;
                END;
                v_t := v_t + v_len;
            END LOOP;
        END LOOP;
    END LOOP;
    RETURN v_made;
END $$;

CREATE VIEW v_available_slots AS
SELECT s.slot_id, s.slot_date, s.start_time, s.end_time,
       c.clinic_id, c.clinic_name, c.city, c.zip_code,
       p.provider_id, p.first_name || ' ' || p.last_name AS provider_name,
       p.accepting_new_patients,
       sv.service_id, sv.service_name, cs.cost
  FROM appointment_slot s
  JOIN provider       p  ON p.provider_id = s.provider_id
  JOIN clinic         c  ON c.clinic_id   = p.clinic_id
  JOIN service        sv ON sv.service_id = s.service_id
  JOIN clinic_service cs ON cs.clinic_id  = c.clinic_id AND cs.service_id = s.service_id
 WHERE s.slot_status = 'Open'
   AND s.slot_date + s.start_time > LOCALTIMESTAMP
   AND p.is_active AND sv.is_active
   AND NOT EXISTS (SELECT 1 FROM appointment a
                    WHERE a.slot_id = s.slot_id AND a.status <> 'Cancelled');

CREATE VIEW v_current_consent AS
SELECT DISTINCT ON (patient_id, consent_type, clinic_id)
       patient_id, consent_type, clinic_id, is_granted, purpose, decided_at
  FROM patient_consent
 ORDER BY patient_id, consent_type, clinic_id, decided_at DESC;

CREATE VIEW v_visit_wait_times AS
SELECT a.appointment_id, c.clinic_id, c.clinic_name, c.zip_code,
       p.provider_id, sv.service_name, s.slot_date,
       EXTRACT(ISODOW FROM s.slot_date) AS day_of_week,
       s.start_time,
       (s.slot_date - a.created_at::date)                         AS lead_time_days,
       EXTRACT(EPOCH FROM (a.seen_at - a.checked_in_at)) / 60.0   AS wait_minutes
  FROM appointment a
  JOIN appointment_slot s ON s.slot_id = a.slot_id
  JOIN provider p ON p.provider_id = s.provider_id
  JOIN clinic   c ON c.clinic_id   = p.clinic_id
  JOIN service sv ON sv.service_id = s.service_id
 WHERE a.status = 'Completed';

CREATE VIEW v_user_clinic_access AS
SELECT u.user_id, u.email, r.role_name, ur.clinic_id
  FROM app_user u
  JOIN user_role ur ON ur.user_id = u.user_id
  JOIN role r       ON r.role_id  = ur.role_id
 WHERE u.is_active;

INSERT INTO role (role_name, requires_clinic, description) VALUES
  ('Patient',             FALSE, 'Books, views and cancels own appointments; manages own consent'),
  ('Provider',            TRUE,  'Views own schedule and updates appointment status at one clinic'),
  ('Clinic staff',        TRUE,  'Manages one clinic: hours, services, providers, slots, appointments'),
  ('Community org staff', FALSE, 'Updates assistance program information'),
  ('System admin',        FALSE, 'Manages accounts and roles across all clinics');
