INSERT INTO specialty (specialty_name) VALUES ('Primary Care'), ('Dental Care');
INSERT INTO service (service_name) VALUES ('Primary care'), ('Dental'), ('Vaccination');
INSERT INTO clinic (clinic_name, street_address, city, state, zip_code, phone, clinic_type) VALUES
  ('Hope Community Clinic',  '12 Elm St',  'Albany', 'NY', '12207', '518-555-0101', 'Free'),
  ('Capital Family Health',  '400 River St', 'Troy', 'NY', '12180', '518-555-0199', 'Sliding scale');

INSERT INTO clinic_hours (clinic_id, day_of_week, open_time, close_time)
SELECT c, d, '08:00', '17:00' FROM generate_series(1,2) c, generate_series(1,7) d;

INSERT INTO clinic_service (clinic_id, service_id, cost) VALUES (1,1,0), (1,3,0), (2,2,45);
INSERT INTO provider (clinic_id, specialty_id, first_name, last_name, credential, email) VALUES
  (1, 1, 'Ana',    'Lee',  'MD', 'ana.lee@example.org'),
  (2, 2, 'Marcus', 'Reed', 'NP', 'marcus.reed@example.org');
INSERT INTO provider_service (provider_id, service_id, clinic_id, default_duration_min) VALUES
  (1, 1, 1, 30), (1, 3, 1, 15), (2, 2, 2, 60);
INSERT INTO provider_availability (provider_id, day_of_week, start_time, end_time)
SELECT 1, d, '09:00', '12:00' FROM generate_series(1,7) d;
INSERT INTO patient (patient_first_name, patient_last_name, patient_date_of_birth, patient_phone, patient_zip_code) VALUES
  ('Maria', 'Lopez', '1985-04-02', '518-555-0111', '12207'),
  ('Daniel', 'Kim',  '1990-09-15', '518-555-0122', '12180');

DROP TABLE IF EXISTS test_result;
CREATE TEMP TABLE test_result (n SERIAL, test TEXT, expected TEXT, outcome TEXT, detail TEXT);
CREATE OR REPLACE FUNCTION pg_temp.t(p_name TEXT, p_expect TEXT, p_sql TEXT) RETURNS VOID
LANGUAGE plpgsql AS $$
DECLARE n BIGINT;
BEGIN
    EXECUTE p_sql;
    GET DIAGNOSTICS n = ROW_COUNT;

    IF n = 0 AND p_sql !~* '^\s*DO' THEN
        RAISE EXCEPTION 'statement affected 0 rows';
    END IF;
    INSERT INTO test_result (test, expected, outcome, detail)
    VALUES (p_name, p_expect, CASE WHEN p_expect = 'accept' THEN 'PASS' ELSE 'FAIL' END, 'accepted');
EXCEPTION WHEN OTHERS THEN
    INSERT INTO test_result (test, expected, outcome, detail)
    VALUES (p_name, p_expect, CASE WHEN p_expect = 'reject' THEN 'PASS' ELSE 'FAIL' END, SQLERRM);
END $$;

SELECT pg_temp.t('Slot 09:00-09:30 tomorrow is created', 'accept',
  $q$INSERT INTO appointment_slot (provider_id, service_id, slot_date, start_time, end_time)
     VALUES (1, 1, CURRENT_DATE + 1, '09:00', '09:30')$q$);
SELECT pg_temp.t('Overlapping slot 09:15-09:45 (different start time) is rejected', 'reject',
  $q$INSERT INTO appointment_slot (provider_id, service_id, slot_date, start_time, end_time)
     VALUES (1, 3, CURRENT_DATE + 1, '09:15', '09:45')$q$);
SELECT pg_temp.t('Back-to-back slot 09:30-10:00 is allowed', 'accept',
  $q$INSERT INTO appointment_slot (provider_id, service_id, slot_date, start_time, end_time)
     VALUES (1, 1, CURRENT_DATE + 1, '09:30', '10:00')$q$);
SELECT pg_temp.t('Slot outside clinic hours (18:00) is rejected', 'reject',
  $q$INSERT INTO appointment_slot (provider_id, service_id, slot_date, start_time, end_time)
     VALUES (1, 1, CURRENT_DATE + 1, '18:00', '18:30')$q$);
SELECT pg_temp.t('Slot ending before it starts is rejected', 'reject',
  $q$INSERT INTO appointment_slot (provider_id, service_id, slot_date, start_time, end_time)
     VALUES (1, 1, CURRENT_DATE + 2, '10:00', '09:00')$q$);
SELECT pg_temp.t('Maria books the 09:00 slot', 'accept',
  $q$INSERT INTO appointment (slot_id, patient_id) SELECT slot_id, 1 FROM appointment_slot WHERE provider_id = 1 AND slot_date = CURRENT_DATE + 1 AND start_time = '09:00'$q$);
SELECT pg_temp.t('Daniel cannot double-book the 09:00 slot', 'reject',
  $q$INSERT INTO appointment (slot_id, patient_id) SELECT slot_id, 2 FROM appointment_slot WHERE provider_id = 1 AND slot_date = CURRENT_DATE + 1 AND start_time = '09:00'$q$);
SELECT pg_temp.t('Cancelling without cancelled_at is rejected', 'reject',
  $q$UPDATE appointment SET status = 'Cancelled' WHERE appointment_id = (SELECT appointment_id FROM appointment WHERE patient_id = 1 AND status = 'Scheduled')$q$);
SELECT pg_temp.t('Maria cancels her appointment', 'accept',
  $q$UPDATE appointment SET status = 'Cancelled', cancelled_at = LOCALTIMESTAMP,
            cancellation_reason = 'Feeling better' WHERE appointment_id = (SELECT appointment_id FROM appointment WHERE patient_id = 1 AND status = 'Scheduled')$q$);
SELECT pg_temp.t('Cancelled time is free again: Daniel books the 09:00 slot', 'accept',
  $q$INSERT INTO appointment (slot_id, patient_id) SELECT slot_id, 2 FROM appointment_slot WHERE provider_id = 1 AND slot_date = CURRENT_DATE + 1 AND start_time = '09:00'$q$);
SELECT pg_temp.t('Cancelled appointment is kept for history', 'accept',
  $q$DO $d$ BEGIN IF (SELECT count(*) FROM appointment WHERE slot_id = (SELECT slot_id FROM appointment_slot WHERE provider_id = 1 AND slot_date = CURRENT_DATE + 1 AND start_time = '09:00')) <> 2
     THEN RAISE EXCEPTION 'history lost'; END IF; END $d$$q$);
SELECT pg_temp.t('Exception: staff block the 09:30 slot for a meeting', 'accept',
  $q$UPDATE appointment_slot SET slot_status = 'Blocked', block_reason = 'Staff meeting'
     WHERE slot_id = (SELECT slot_id FROM appointment_slot WHERE provider_id = 1 AND slot_date = CURRENT_DATE + 1 AND start_time = '09:30')$q$);
SELECT pg_temp.t('Blocking without a reason is rejected', 'reject',
  $q$INSERT INTO appointment_slot (provider_id, service_id, slot_date, start_time, end_time, slot_status)
     VALUES (1, 1, CURRENT_DATE + 3, '09:00', '09:30', 'Blocked')$q$);
SELECT pg_temp.t('Booking a blocked slot is rejected', 'reject',
  $q$INSERT INTO appointment (slot_id, patient_id) SELECT slot_id, 1 FROM appointment_slot WHERE provider_id = 1 AND slot_date = CURRENT_DATE + 1 AND start_time = '09:30'$q$);
SELECT pg_temp.t('Blocked time cannot be reused by an overlapping slot', 'reject',
  $q$INSERT INTO appointment_slot (provider_id, service_id, slot_date, start_time, end_time)
     VALUES (1, 3, CURRENT_DATE + 1, '09:30', '09:45')$q$);
SELECT pg_temp.t('Blocking a slot that has a scheduled patient is rejected', 'reject',
  $q$UPDATE appointment_slot SET slot_status = 'Blocked', block_reason = 'Out sick'
     WHERE slot_id = (SELECT slot_id FROM appointment_slot WHERE provider_id = 1 AND slot_date = CURRENT_DATE + 1 AND start_time = '09:00')$q$);
SELECT pg_temp.t('Booking a slot in the past is rejected', 'reject',
  $q$WITH s AS (INSERT INTO appointment_slot (provider_id, service_id, slot_date, start_time, end_time)
                VALUES (1, 1, CURRENT_DATE - 7, '09:00', '09:30') RETURNING slot_id)
     INSERT INTO appointment (slot_id, patient_id) SELECT slot_id, 1 FROM s$q$);
SELECT pg_temp.t('generate_slots fills the weekly template and skips existing/blocked time', 'accept',
  $q$DO $d$ DECLARE n INT; BEGIN
       n := generate_slots(1, 1, CURRENT_DATE + 1, CURRENT_DATE + 1);
       IF n <> 4 THEN RAISE EXCEPTION 'expected 4 new slots (10:00-12:00), got %', n; END IF;
     END $d$$q$);

SELECT pg_temp.t('Provider 1 cannot offer Dental (clinic 1 does not offer it)', 'reject',
  $q$INSERT INTO provider_service (provider_id, service_id, clinic_id) VALUES (1, 2, 1)$q$);
SELECT pg_temp.t('Provider 1 cannot be listed under clinic 2 to borrow its Dental service', 'reject',
  $q$INSERT INTO provider_service (provider_id, service_id, clinic_id) VALUES (1, 2, 2)$q$);
SELECT pg_temp.t('Slot for a service the provider does not perform is rejected', 'reject',
  $q$INSERT INTO appointment_slot (provider_id, service_id, slot_date, start_time, end_time)
     VALUES (2, 1, CURRENT_DATE + 1, '13:00', '13:30')$q$);
SELECT pg_temp.t('Clinic cannot drop a service its provider still has slots for', 'reject',
  $q$DELETE FROM clinic_service WHERE clinic_id = 1 AND service_id = 1$q$);

SELECT pg_temp.t('Clinic hours: close before open is rejected', 'reject',
  $q$INSERT INTO clinic_hours VALUES (1, 1, '17:00', '08:00')$q$);
SELECT pg_temp.t('User account for patient Maria', 'accept',
  $q$INSERT INTO app_user (email, password_hash, patient_id) VALUES ('maria@example.org', 'x', 1)$q$);
SELECT pg_temp.t('User account for staff member', 'accept',
  $q$INSERT INTO app_user (email, password_hash) VALUES ('staff1@example.org', 'x')$q$);
SELECT pg_temp.t('Clinic staff role WITH a clinic is accepted', 'accept',
  $q$INSERT INTO user_role (user_id, role_id, requires_clinic, clinic_id)
     SELECT 2, role_id, requires_clinic, 1 FROM role WHERE role_name = 'Clinic staff'$q$);
SELECT pg_temp.t('Clinic staff role WITHOUT a clinic is rejected', 'reject',
  $q$INSERT INTO user_role (user_id, role_id, requires_clinic, clinic_id)
     SELECT 2, role_id, requires_clinic, NULL FROM role WHERE role_name = 'Clinic staff'$q$);
SELECT pg_temp.t('Lying about requires_clinic is rejected by the composite FK', 'reject',
  $q$INSERT INTO user_role (user_id, role_id, requires_clinic, clinic_id)
     SELECT 2, role_id, FALSE, NULL FROM role WHERE role_name = 'Clinic staff'$q$);
SELECT pg_temp.t('One login cannot be both a patient and a provider', 'reject',
  $q$INSERT INTO app_user (email, password_hash, patient_id, provider_id)
     VALUES ('both@example.org', 'x', 2, 1)$q$);
SELECT pg_temp.t('Consent granted, then withdrawn (history kept)', 'accept',
  $q$INSERT INTO patient_consent (patient_id, consent_type, is_granted, purpose, decided_at) VALUES
     (1, 'Appointment reminders', TRUE,  'Text reminders', LOCALTIMESTAMP - INTERVAL '30 days'),
     (1, 'Appointment reminders', FALSE, 'Text reminders', LOCALTIMESTAMP)$q$);
SELECT pg_temp.t('Current consent view shows the withdrawal', 'accept',
  $q$DO $d$ BEGIN IF (SELECT is_granted FROM v_current_consent
       WHERE patient_id = 1 AND consent_type = 'Appointment reminders') THEN
       RAISE EXCEPTION 'view shows old value'; END IF; END $d$$q$);
SELECT pg_temp.t('Unknown consent type is rejected', 'reject',
  $q$INSERT INTO patient_consent (patient_id, consent_type, is_granted) VALUES (1, 'Sell my data', TRUE)$q$);
SELECT pg_temp.t('Seen before check-in is rejected (wait-time data)', 'reject',
  $q$UPDATE appointment SET status = 'Completed', checked_in_at = LOCALTIMESTAMP,
            seen_at = LOCALTIMESTAMP - INTERVAL '5 minutes' WHERE appointment_id = (SELECT appointment_id FROM appointment WHERE patient_id = 2 AND status = 'Scheduled')$q$);
SELECT pg_temp.t('Completed visit with 12-minute wait is recorded', 'accept',
  $q$UPDATE appointment SET status = 'Completed', checked_in_at = LOCALTIMESTAMP,
            seen_at = LOCALTIMESTAMP + INTERVAL '12 minutes' WHERE appointment_id = (SELECT appointment_id FROM appointment WHERE patient_id = 2 AND status = 'Scheduled')$q$);
SELECT pg_temp.t('Wait-time view reports 12 minutes', 'accept',
  $q$DO $d$ BEGIN IF (SELECT round(wait_minutes) FROM v_visit_wait_times WHERE appointment_id = (SELECT appointment_id FROM appointment WHERE patient_id = 2 AND status = 'Completed')) IS DISTINCT FROM 12
     THEN RAISE EXCEPTION 'wrong wait'; END IF; END $d$$q$);

SELECT n, outcome, expected, test, left(detail, 90) AS database_message FROM test_result ORDER BY n;
SELECT outcome, count(*) FROM test_result GROUP BY outcome;
SELECT count(*) AS bookable_slots_listed_on_form FROM v_available_slots;
