DO $$ BEGIN
    IF EXISTS (SELECT 1 FROM clinic WHERE clinic_name = 'Hope Community Clinic') THEN
        RAISE EXCEPTION 'The schema sample rows are already loaded in this database. Do not run this file twice.';
    END IF;
END $$;

INSERT INTO specialty (specialty_name, specialty_description) VALUES
  ('Primary Care', 'General healthcare, preventive care, and routine checkups.'),
  ('Pediatrics', 'Medical care for infants, children, and adolescents.'),
  ('Dental Care', 'Preventive and general dental services.')
ON CONFLICT (specialty_name) DO NOTHING;

INSERT INTO service (service_name, description) VALUES
  ('Dental', 'Cleanings, exams, and fillings'),
  ('Vaccination', 'Routine and seasonal vaccines'),
  ('Lab work', 'Blood tests and screenings'),
  ('Primary care', 'Checkups, illness visits, and chronic condition management'),
  ('Mental health', 'Counseling and behavioral health visits'),
  ('Women''s health', 'Well-woman exams, family planning, and prenatal care'),
  ('Vision', 'Eye exams and glasses referrals'),
  ('Pharmacy', 'Prescription filling and medication counseling'),
  ('Physical therapy', 'Rehabilitation for injuries and mobility problems'),
  ('Urgent care', 'Treatment for minor injuries and sudden illness')
ON CONFLICT (service_name) DO NOTHING;

INSERT INTO insurance_provider (insurance_name, plan_type) VALUES
  ('Excellus', 'Marketplace'),
  ('MVP Health Care', 'Medicaid'),
  ('Fidelis Care', 'Medicaid')
ON CONFLICT (insurance_name, plan_type) DO NOTHING;

INSERT INTO assistance_program (program_name, program_type, description, eligibility_requirements) VALUES
  ('Free Care Program', 'Free care', 'Free visits for uninsured patients', 'Household income under 200% of the federal poverty level'),
  ('Sliding Fee Scale', 'Sliding scale', 'Fees based on household income and size', 'Proof of income')
ON CONFLICT (program_name) DO NOTHING;

INSERT INTO clinic (clinic_name, street_address, city, state, zip_code, phone, email, clinic_type, accepts_uninsured) VALUES
  ('Hope Community Clinic', '100 Sample Street', 'Albany', 'NY', '12207', '(555) 010-0001', 'info@hopeclinic.example.org', 'Free', TRUE),
  ('Capital Family Health', '200 Sample Avenue', 'Troy', 'NY', '12180', '(555) 010-0002', 'info@capitalfamily.example.org', 'Sliding scale', TRUE);

INSERT INTO clinic_hours (clinic_id, day_of_week, open_time, close_time)
SELECT c.clinic_id, h.d, h.o::time, h.cl::time
  FROM clinic c
  JOIN (VALUES ('Hope Community Clinic', 1, '08:00', '17:00'),
               ('Hope Community Clinic', 2, '08:00', '17:00'),
               ('Hope Community Clinic', 3, '08:00', '17:00'),
               ('Hope Community Clinic', 4, '08:00', '17:00'),
               ('Hope Community Clinic', 5, '08:00', '17:00'),
               ('Hope Community Clinic', 6, '09:00', '13:00'),
               ('Capital Family Health', 2, '10:00', '18:00')) h(cn, d, o, cl) ON h.cn = c.clinic_name;

INSERT INTO clinic_service (clinic_id, service_id, cost, notes)
SELECT c.clinic_id, s.service_id, v.cost, v.notes
  FROM (VALUES ('Hope Community Clinic', 'Dental', 45.00, 'Sliding scale available'),
               ('Hope Community Clinic', 'Vaccination', 0.00, NULL),
               ('Capital Family Health', 'Lab work', 25.00, NULL)) v(cn, sn, cost, notes)
  JOIN clinic c ON c.clinic_name = v.cn
  JOIN service s ON s.service_name = v.sn;

INSERT INTO clinic_insurance (clinic_id, insurance_id)
SELECT c.clinic_id, i.insurance_id
  FROM (VALUES ('Hope Community Clinic', 'Excellus'),
               ('Hope Community Clinic', 'MVP Health Care'),
               ('Capital Family Health', 'Fidelis Care')) v(cn, iname)
  JOIN clinic c ON c.clinic_name = v.cn
  JOIN insurance_provider i ON i.insurance_name = v.iname;

INSERT INTO clinic_program (clinic_id, assistance_program_id, notes)
SELECT c.clinic_id, p.assistance_program_id, v.notes
  FROM (VALUES ('Hope Community Clinic', 'Free Care Program', 'Apply at the front desk'),
               ('Hope Community Clinic', 'Sliding Fee Scale', NULL),
               ('Capital Family Health', 'Sliding Fee Scale', 'Bring proof of income')) v(cn, pn, notes)
  JOIN clinic c ON c.clinic_name = v.cn
  JOIN assistance_program p ON p.program_name = v.pn;

INSERT INTO provider (clinic_id, specialty_id, first_name, last_name, credential, phone, email, accepting_new_patients)
SELECT c.clinic_id, sp.specialty_id, v.fn, v.ln, v.cred, v.ph, v.em, v.acc
  FROM (VALUES ('Hope Community Clinic', 'Ana', 'Lee', 'MD', '(555) 010-0011', 'ana.lee@example.org', TRUE),
               ('Capital Family Health', 'Marcus', 'Reed', 'NP', '(555) 010-0012', 'marcus.reed@example.org', FALSE)) v(cn, fn, ln, cred, ph, em, acc)
  JOIN clinic c ON c.clinic_name = v.cn
  JOIN specialty sp ON sp.specialty_name = 'Primary Care';

INSERT INTO provider_service (provider_id, service_id, clinic_id, default_duration_min)
SELECT pr.provider_id, s.service_id, pr.clinic_id, v.mins
  FROM (VALUES ('ana.lee@example.org', 'Vaccination', 15),
               ('marcus.reed@example.org', 'Lab work', 60)) v(em, sn, mins)
  JOIN provider pr ON pr.email = v.em
  JOIN service s ON s.service_name = v.sn;

INSERT INTO provider_availability (provider_id, day_of_week, start_time, end_time, is_available)
SELECT pr.provider_id, v.d, v.st::time, v.et::time, TRUE
  FROM (VALUES ('ana.lee@example.org', 1, '09:00', '12:00'),
               ('ana.lee@example.org', 3, '09:00', '13:00'),
               ('marcus.reed@example.org', 2, '10:00', '18:00')) v(em, d, st, et)
  JOIN provider pr ON pr.email = v.em;

INSERT INTO appointment_slot (provider_id, service_id, slot_date, start_time, end_time, slot_status, block_reason)
SELECT pr.provider_id, s.service_id, (CURRENT_DATE + ((8 - EXTRACT(ISODOW FROM CURRENT_DATE)::int) % 7 + 1)), v.st::time, v.et::time, v.status, v.reason
  FROM (VALUES ('ana.lee@example.org', 'Vaccination', '09:00', '09:15', 'Open', NULL),
               ('ana.lee@example.org', 'Vaccination', '09:15', '09:30', 'Open', NULL),
               ('ana.lee@example.org', 'Vaccination', '09:30', '09:45', 'Blocked', 'Staff meeting'),
               ('marcus.reed@example.org', 'Lab work', '14:00', '15:00', 'Open', NULL)) v(em, sn, st, et, status, reason)
  JOIN provider pr ON pr.email = v.em
  JOIN service s ON s.service_name = v.sn
 ORDER BY pr.provider_id, v.st;

INSERT INTO patient (patient_first_name, patient_last_name, patient_date_of_birth, patient_phone, patient_email,
                     patient_street_address, patient_city, patient_state, patient_zip_code, provider_id,
                     insurance_id, patient_member_id, patient_relationship_to_insured, patient_policyholder_name,
                     patient_guardian_first_name, patient_guardian_last_name, patient_guardian_relationship,
                     patient_guardian_phone, patient_hipaa_npp_form)
VALUES
  ('Maria', 'Lopez', DATE '1988-04-12', '(555) 020-0001', 'maria.lopez@example.org', '12 Sample Lane', 'Albany', 'NY', '12207',
   (SELECT provider_id FROM provider WHERE email = 'ana.lee@example.org'),
   (SELECT insurance_id FROM insurance_provider WHERE insurance_name = 'Excellus'), 'EX100200300', 'Self', NULL,
   NULL, NULL, NULL, NULL, 'Y'),
  ('Ethan', 'Lopez', DATE '2016-09-03', '(555) 020-0001', NULL, '12 Sample Lane', 'Albany', 'NY', '12207',
   (SELECT provider_id FROM provider WHERE email = 'ana.lee@example.org'),
   (SELECT insurance_id FROM insurance_provider WHERE insurance_name = 'Excellus'), 'EX100200301', 'Dependent', 'Maria Lopez',
   'Maria', 'Lopez', 'Parent', '(555) 020-0001', 'Y'),
  ('Daniel', 'Brooks', DATE '1975-01-27', '(555) 020-0003', 'daniel.brooks@example.org', '45 Sample Road', 'Troy', 'NY', '12180',
   NULL, NULL, NULL, NULL, NULL,
   NULL, NULL, NULL, NULL, 'Y');

INSERT INTO app_user (email, password_hash, patient_id, provider_id) VALUES
  ('maria.lopez@example.org', 'demo-hash-not-a-real-password', (SELECT patient_id FROM patient WHERE patient_email = 'maria.lopez@example.org'), NULL),
  ('ana.lee@example.org', 'demo-hash-not-a-real-password', NULL, (SELECT provider_id FROM provider WHERE email = 'ana.lee@example.org')),
  ('frontdesk@hopeclinic.example.org', 'demo-hash-not-a-real-password', NULL, NULL);

INSERT INTO user_role (user_id, role_id, requires_clinic, clinic_id)
SELECT u.user_id, r.role_id, r.requires_clinic, CASE WHEN r.requires_clinic THEN c.clinic_id END
  FROM (VALUES ('maria.lopez@example.org', 'Patient'),
               ('ana.lee@example.org', 'Provider'),
               ('frontdesk@hopeclinic.example.org', 'Clinic staff')) v(em, rn)
  JOIN app_user u ON u.email = v.em
  JOIN role r ON r.role_name = v.rn
  CROSS JOIN (SELECT clinic_id FROM clinic WHERE clinic_name = 'Hope Community Clinic') c;

INSERT INTO patient_consent (patient_id, consent_type, clinic_id, is_granted, purpose, decided_at, recorded_by)
VALUES
  ((SELECT patient_id FROM patient WHERE patient_email = 'maria.lopez@example.org'), 'Appointment reminders', NULL, TRUE, 'Text reminders', TIMESTAMP '2026-10-15 09:12', NULL),
  ((SELECT patient_id FROM patient WHERE patient_email = 'maria.lopez@example.org'), 'Appointment reminders', NULL, FALSE, 'Text reminders', TIMESTAMP '2026-11-20 18:40', NULL),
  ((SELECT patient_id FROM patient WHERE patient_member_id = 'EX100200301'), 'Share insurance info',
   (SELECT clinic_id FROM clinic WHERE clinic_name = 'Hope Community Clinic'), TRUE, 'Billing at clinic 1', TIMESTAMP '2026-11-02 14:05',
   (SELECT user_id FROM app_user WHERE email = 'frontdesk@hopeclinic.example.org'));

INSERT INTO appointment (slot_id, patient_id, status, reason_for_visit, cancelled_at, cancellation_reason)
SELECT s.slot_id, p.patient_id, 'Cancelled', 'Flu shot', TIMESTAMP '2026-11-28 10:02', 'Feeling better'
  FROM appointment_slot s JOIN provider pr ON pr.provider_id = s.provider_id, patient p
 WHERE pr.email = 'ana.lee@example.org' AND s.slot_date = (CURRENT_DATE + ((8 - EXTRACT(ISODOW FROM CURRENT_DATE)::int) % 7 + 1)) AND s.start_time = TIME '09:00'
   AND p.patient_email = 'maria.lopez@example.org';

INSERT INTO appointment (slot_id, patient_id, reason_for_visit)
SELECT s.slot_id, p.patient_id, 'Flu shot'
  FROM appointment_slot s JOIN provider pr ON pr.provider_id = s.provider_id, patient p
 WHERE pr.email = 'ana.lee@example.org' AND s.slot_date = (CURRENT_DATE + ((8 - EXTRACT(ISODOW FROM CURRENT_DATE)::int) % 7 + 1)) AND s.start_time = TIME '09:00'
   AND p.patient_email = 'daniel.brooks@example.org';

INSERT INTO appointment (slot_id, patient_id, reason_for_visit)
SELECT s.slot_id, p.patient_id, 'Blood test'
  FROM appointment_slot s JOIN provider pr ON pr.provider_id = s.provider_id, patient p
 WHERE pr.email = 'marcus.reed@example.org' AND s.slot_date = (CURRENT_DATE + ((8 - EXTRACT(ISODOW FROM CURRENT_DATE)::int) % 7 + 1)) AND s.start_time = TIME '14:00'
   AND p.patient_member_id = 'EX100200301';

SELECT 'clinics' AS what, count(*) FROM clinic WHERE clinic_name IN ('Hope Community Clinic', 'Capital Family Health')
UNION ALL SELECT 'providers', count(*) FROM provider WHERE email IN ('ana.lee@example.org', 'marcus.reed@example.org')
UNION ALL SELECT 'patients', count(*) FROM patient WHERE patient_last_name IN ('Lopez', 'Brooks') AND patient_street_address LIKE '%Sample%'
UNION ALL SELECT 'slots next Tuesday', count(*) FROM appointment_slot s JOIN provider pr ON pr.provider_id = s.provider_id WHERE pr.email IN ('ana.lee@example.org', 'marcus.reed@example.org')
UNION ALL SELECT 'appointments', count(*) FROM appointment a JOIN appointment_slot s ON s.slot_id = a.slot_id JOIN provider pr ON pr.provider_id = s.provider_id WHERE pr.email IN ('ana.lee@example.org', 'marcus.reed@example.org')
UNION ALL SELECT 'logins', count(*) FROM app_user WHERE email IN ('maria.lopez@example.org', 'ana.lee@example.org', 'frontdesk@hopeclinic.example.org')
UNION ALL SELECT 'consent rows', count(*) FROM patient_consent WHERE purpose IN ('Text reminders', 'Billing at clinic 1');
