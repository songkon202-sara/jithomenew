-- ═══════════════════════════════════════════════════════════════════
-- JitHome — ตรวจความปลอดภัยของฐานข้อมูล (อ่านอย่างเดียว ไม่แก้อะไร)
-- รันหลังแก้ฐานข้อมูลทุกครั้ง · ทุกหัวข้อที่ขึ้นต้นด้วย ⛔ ต้องได้ 0 แถว
-- ═══════════════════════════════════════════════════════════════════

-- ⛔ 1) policy ที่ไม่ใช่ชุด jh_* (เช่น auth_only, profiles_select) — ข้ามสิทธิ์ตามบทบาทได้
SELECT '⛔ policy แปลกปลอม' AS ตรวจ, tablename, policyname, roles::text, qual
FROM pg_policies
WHERE schemaname = 'public' AND policyname NOT LIKE 'jh\_%'
ORDER BY tablename, policyname;

-- ⛔ 2) ตารางที่ปิด RLS อยู่
SELECT '⛔ RLS ปิด' AS ตรวจ, c.relname AS tablename
FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
WHERE n.nspname = 'public' AND c.relkind = 'r' AND NOT c.relrowsecurity
ORDER BY 2;

-- ⛔ 3) view ที่ไม่เคารพ RLS (ไม่มี security_invoker) — อสม. จะเห็นผู้ป่วยทุกคน
SELECT '⛔ view ข้าม RLS' AS ตรวจ, c.relname AS viewname, c.reloptions::text
FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
WHERE n.nspname = 'public' AND c.relkind = 'v'
  AND NOT COALESCE('security_invoker=true' = ANY (c.reloptions), false)
ORDER BY 2;

-- ⛔ 4) policy ที่เปิดให้คนไม่ได้ล็อกอิน (anon) หรือทุกคน (public)
--      ยกเว้น jh_insert_anon (บันทึก login ล้มเหลว — ตั้งใจ)
SELECT '⛔ เปิดให้คนไม่ล็อกอิน' AS ตรวจ, tablename, policyname, cmd, roles::text
FROM pg_policies
WHERE schemaname = 'public' AND roles && ARRAY['anon', 'public']::name[]
  AND policyname <> 'jh_insert_anon'
ORDER BY tablename, policyname;

-- ℹ️ 5) policy เพิ่ม/แก้/ลบ ของข้อมูลผู้ป่วย (ใช้เทียบกับไฟล์ 22)
SELECT tablename, policyname, cmd, qual AS เงื่อนไขแถวเดิม, with_check AS เงื่อนไขค่าใหม่
FROM pg_policies
WHERE schemaname = 'public'
  AND tablename IN ('patients', 'injection_records', 'doctor_appointments', 'home_visits')
ORDER BY tablename, policyname;
