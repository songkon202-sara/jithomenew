-- ═══════════════════════════════════════════════════════════════════
-- JitHome — ตรวจความปลอดภัยของฐานข้อมูล (อ่านอย่างเดียว ไม่แก้อะไร)
-- รันหลังแก้ฐานข้อมูลทุกครั้ง · ผลที่ถูกต้อง = 1 แถว "✅ ผ่าน"
-- ถ้ามีแถว ⛔ = มีจุดที่ข้ามสิทธิ์ตามบทบาทได้ ห้ามปล่อยไว้
-- (คำสั่งเดียว เพราะ SQL Editor แสดงผลเฉพาะคำสั่งสุดท้าย)
-- ═══════════════════════════════════════════════════════════════════

WITH problems AS (
  -- 1) policy ที่ไม่ใช่ชุด jh_* (เช่น auth_only, profiles_select)
  SELECT '⛔ policy แปลกปลอม' AS ตรวจ, tablename::text AS ตาราง,
         policyname || ' (' || cmd || ', ' || roles::text || ')' AS รายละเอียด
  FROM pg_policies
  WHERE schemaname = 'public' AND policyname NOT LIKE 'jh\_%'
  UNION ALL
  -- 2) ตารางที่ปิด RLS
  SELECT '⛔ RLS ปิด', c.relname::text, 'ALTER TABLE ... ENABLE ROW LEVEL SECURITY'
  FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
  WHERE n.nspname = 'public' AND c.relkind = 'r' AND NOT c.relrowsecurity
  UNION ALL
  -- 3) view ที่ไม่เคารพ RLS — อสม. จะเห็นผู้ป่วยทุกคน
  SELECT '⛔ view ข้าม RLS', c.relname::text, 'ไม่มี security_invoker = true'
  FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
  WHERE n.nspname = 'public' AND c.relkind = 'v'
    AND NOT COALESCE('security_invoker=true' = ANY (c.reloptions), false)
  UNION ALL
  -- 4) policy ที่เปิดให้คนไม่ได้ล็อกอิน (ยกเว้น jh_insert_anon ที่บันทึก login ล้มเหลว)
  SELECT '⛔ เปิดให้คนไม่ล็อกอิน', tablename::text, policyname || ' (' || cmd || ')'
  FROM pg_policies
  WHERE schemaname = 'public' AND roles && ARRAY['anon', 'public']::name[]
    AND policyname <> 'jh_insert_anon'
)
SELECT ตรวจ, ตาราง, รายละเอียด FROM problems
UNION ALL
SELECT '✅ ผ่าน', '-', 'ไม่พบจุดที่ข้ามสิทธิ์ได้' WHERE NOT EXISTS (SELECT 1 FROM problems)
ORDER BY 1, 2;
