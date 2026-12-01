-- ═══════════════════════════════════════════════════════════════════
-- ย้อนกลับ 22_aosomo_scope.sql → policy เพิ่ม/แก้/ลบ กลับเป็นแบบหลังรัน 17_aosomo_visible.sql
-- (ช่องโหว่ อสม. แก้ข้อมูลนอกขอบเขตจะกลับมา — ใช้เฉพาะเมื่อ อสม. ใช้งานปกติไม่ได้)
-- ═══════════════════════════════════════════════════════════════════

BEGIN;

DROP POLICY IF EXISTS jh_insert ON public.patients;
CREATE POLICY jh_insert ON public.patients FOR INSERT TO authenticated
  WITH CHECK (public.jh_role() IN ('admin', 'staff', 'aosomo'));
DROP POLICY IF EXISTS jh_update ON public.patients;
CREATE POLICY jh_update ON public.patients FOR UPDATE TO authenticated
  USING (public.jh_role() IN ('admin', 'staff')
         OR (public.jh_role() = 'aosomo' AND aosomo_visible AND public.jh_sees_village(village)))
  WITH CHECK (public.jh_role() IN ('admin', 'staff', 'aosomo'));

DO $$
DECLARE t text;
BEGIN
  FOREACH t IN ARRAY ARRAY['injection_records', 'doctor_appointments'] LOOP
    IF to_regclass('public.' || t) IS NULL THEN CONTINUE; END IF;
    EXECUTE format('DROP POLICY IF EXISTS jh_insert ON public.%I', t);
    EXECUTE format('DROP POLICY IF EXISTS jh_update ON public.%I', t);
    EXECUTE format($p$CREATE POLICY jh_insert ON public.%I FOR INSERT TO authenticated
                    WITH CHECK (public.jh_role() IN ('admin','staff','aosomo'))$p$, t);
    EXECUTE format($p$CREATE POLICY jh_update ON public.%I FOR UPDATE TO authenticated
                    USING (public.jh_role() IN ('admin','staff')
                           OR (public.jh_role() = 'aosomo' AND public.jh_aosomo_sees_patient(patient_id)))
                    WITH CHECK (public.jh_role() IN ('admin','staff','aosomo'))$p$, t);
  END LOOP;
END $$;

DROP POLICY IF EXISTS jh_insert ON public.home_visits;
CREATE POLICY jh_insert ON public.home_visits FOR INSERT TO authenticated
  WITH CHECK (public.jh_role() IN ('admin', 'staff', 'aosomo'));
DROP POLICY IF EXISTS jh_update ON public.home_visits;
CREATE POLICY jh_update ON public.home_visits FOR UPDATE TO authenticated
  USING (public.jh_role() IN ('admin', 'staff', 'aosomo') AND public.jh_sees_village(village)
         AND (public.jh_role() <> 'aosomo' OR patient_id IS NULL OR public.jh_aosomo_sees_patient(patient_id)))
  WITH CHECK (public.jh_role() IN ('admin', 'staff', 'aosomo'));
DROP POLICY IF EXISTS jh_delete ON public.home_visits;
CREATE POLICY jh_delete ON public.home_visits FOR DELETE TO authenticated
  USING (public.jh_role() IN ('admin', 'staff', 'aosomo'));

COMMIT;
