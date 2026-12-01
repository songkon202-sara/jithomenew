-- ═══════════════════════════════════════════════════════════════════
-- JitHome — จำกัดให้ อสม. เพิ่ม/แก้ข้อมูลได้เฉพาะผู้ป่วยในขอบเขตของตัวเอง
-- รันใน Supabase SQL Editor · ทำใน transaction เดียว (ผิดพลาด = ไม่เปลี่ยนอะไร) · รันซ้ำได้
-- (ต้องรัน 17_aosomo_visible.sql มาก่อน)
--
-- ปิดช่องโหว่ (เดิม policy เพิ่ม/แก้ ตรวจแค่ว่าเป็น อสม. ไม่ตรวจว่าเป็นผู้ป่วยของใคร):
--  • อสม. เพิ่มบันทึกฉีดยา/นัดแพทย์ ให้ผู้ป่วยคนใดก็ได้ (เปลี่ยนสีและวันนัดของผู้ป่วยหมู่อื่นได้)
--  • อสม. ย้ายผู้ป่วยไปหมู่บ้านอื่น หรือย้ายบันทึกไปผูกกับผู้ป่วยคนอื่นได้
--  • อสม. ลบบันทึกเยี่ยมบ้านของใครก็ได้ (หน้าเว็บให้เฉพาะแอดมินลบอยู่แล้ว)
--
-- หลังรัน:
--  • แอดมิน / เจ้าหน้าที่: เหมือนเดิมทุกอย่าง
--  • อสม.: บันทึกเยี่ยมบ้าน เพิ่มผู้ป่วย และแก้ข้อมูล ได้เฉพาะหมู่บ้านตัวเอง
--          และเฉพาะผู้ป่วยที่เจ้าหน้าที่ส่งให้แล้ว (บันทึกเยี่ยมที่ไม่ผูกผู้ป่วย ใช้หมู่บ้านตัดสิน)
--  • อสม. ลบบันทึกเยี่ยมบ้านไม่ได้
--  • ย้อนกลับ: 22_rollback.sql
-- ═══════════════════════════════════════════════════════════════════

BEGIN;

-- ─── patients ───
DROP POLICY IF EXISTS jh_insert ON public.patients;
CREATE POLICY jh_insert ON public.patients FOR INSERT TO authenticated
  WITH CHECK (public.jh_role() IN ('admin', 'staff')
              OR (public.jh_role() = 'aosomo' AND public.jh_sees_village(village)));
DROP POLICY IF EXISTS jh_update ON public.patients;
CREATE POLICY jh_update ON public.patients FOR UPDATE TO authenticated
  USING (public.jh_role() IN ('admin', 'staff')
         OR (public.jh_role() = 'aosomo' AND aosomo_visible AND public.jh_sees_village(village)))
  WITH CHECK (public.jh_role() IN ('admin', 'staff')
              OR (public.jh_role() = 'aosomo' AND public.jh_sees_village(village)));

-- ─── ประวัติฉีดยา / นัดพบแพทย์ ───
DO $$
DECLARE t text;
BEGIN
  FOREACH t IN ARRAY ARRAY['injection_records', 'doctor_appointments'] LOOP
    IF to_regclass('public.' || t) IS NULL THEN CONTINUE; END IF;
    EXECUTE format('DROP POLICY IF EXISTS jh_insert ON public.%I', t);
    EXECUTE format('DROP POLICY IF EXISTS jh_update ON public.%I', t);
    EXECUTE format($p$CREATE POLICY jh_insert ON public.%I FOR INSERT TO authenticated
                    WITH CHECK (public.jh_role() IN ('admin','staff')
                                OR (public.jh_role() = 'aosomo' AND public.jh_aosomo_sees_patient(patient_id)))$p$, t);
    EXECUTE format($p$CREATE POLICY jh_update ON public.%I FOR UPDATE TO authenticated
                    USING (public.jh_role() IN ('admin','staff')
                           OR (public.jh_role() = 'aosomo' AND public.jh_aosomo_sees_patient(patient_id)))
                    WITH CHECK (public.jh_role() IN ('admin','staff')
                                OR (public.jh_role() = 'aosomo' AND public.jh_aosomo_sees_patient(patient_id)))$p$, t);
  END LOOP;
END $$;

-- ─── บันทึกเยี่ยมบ้าน ───
DROP POLICY IF EXISTS jh_insert ON public.home_visits;
CREATE POLICY jh_insert ON public.home_visits FOR INSERT TO authenticated
  WITH CHECK (public.jh_role() IN ('admin', 'staff')
              OR (public.jh_role() = 'aosomo' AND public.jh_sees_village(village)
                  AND (patient_id IS NULL OR public.jh_aosomo_sees_patient(patient_id))));
DROP POLICY IF EXISTS jh_update ON public.home_visits;
CREATE POLICY jh_update ON public.home_visits FOR UPDATE TO authenticated
  USING (public.jh_role() IN ('admin', 'staff', 'aosomo') AND public.jh_sees_village(village)
         AND (public.jh_role() <> 'aosomo' OR patient_id IS NULL OR public.jh_aosomo_sees_patient(patient_id)))
  WITH CHECK (public.jh_role() IN ('admin', 'staff')
              OR (public.jh_role() = 'aosomo' AND public.jh_sees_village(village)
                  AND (patient_id IS NULL OR public.jh_aosomo_sees_patient(patient_id))));
DROP POLICY IF EXISTS jh_delete ON public.home_visits;
CREATE POLICY jh_delete ON public.home_visits FOR DELETE TO authenticated
  USING (public.jh_role() IN ('admin', 'staff'));

COMMIT;

-- ─── ตรวจผล: ควรเห็น 12 แถว (ตารางละ 3: jh_delete · jh_insert · jh_update) ───
SELECT tablename, policyname, cmd
FROM pg_policies
WHERE schemaname = 'public'
  AND tablename IN ('patients', 'injection_records', 'doctor_appointments', 'home_visits')
  AND policyname IN ('jh_insert', 'jh_update', 'jh_delete')
ORDER BY 1, 2;
