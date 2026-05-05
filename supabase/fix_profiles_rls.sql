-- ============================================================
-- FIX: MANAGER không thấy HANDLER - Nguyên nhân: thiếu RLS policy trên bảng profiles
-- VERSION 2: Sửa lỗi "infinite recursion" bằng SECURITY DEFINER functions
-- Chạy trong Supabase SQL Editor
-- ============================================================

-- ============================================================
-- BƯỚC 1: Tạo 2 hàm SECURITY DEFINER helper
-- Hàm SECURITY DEFINER chạy với quyền OWNER → bypass RLS hoàn toàn
-- → Không bị đệ quy khi gọi từ bên trong policy của chính bảng profiles
-- ============================================================

-- Hàm lấy workspace_id của user hiện tại (bypass RLS)
CREATE OR REPLACE FUNCTION public.get_my_workspace_id()
RETURNS UUID
LANGUAGE sql
SECURITY DEFINER
STABLE
SET search_path = public
AS $$
  SELECT workspace_id FROM public.profiles WHERE id = auth.uid() LIMIT 1;
$$;

-- Hàm lấy role của user hiện tại (bypass RLS)
CREATE OR REPLACE FUNCTION public.get_my_role()
RETURNS TEXT
LANGUAGE sql
SECURITY DEFINER
STABLE
SET search_path = public
AS $$
  SELECT role::TEXT FROM public.profiles WHERE id = auth.uid() LIMIT 1;
$$;

-- ============================================================
-- BƯỚC 2: Xoá tất cả policies cũ trên bảng profiles
-- ============================================================
DO $$
DECLARE
  pol RECORD;
BEGIN
  FOR pol IN
    SELECT policyname FROM pg_policies
    WHERE tablename = 'profiles' AND schemaname = 'public'
  LOOP
    EXECUTE 'DROP POLICY IF EXISTS "' || pol.policyname || '" ON public.profiles';
  END LOOP;
END
$$;

-- ============================================================
-- BƯỚC 3: Tạo lại policies KHÔNG bị đệ quy
-- NGUYÊN TẮC: Không được dùng SELECT FROM profiles bên trong policy
--             Thay vào đó dùng get_my_role() và get_my_workspace_id()
-- ============================================================

-- 3a. User luôn xem được profile của chính mình
CREATE POLICY "profiles_select_own"
  ON public.profiles
  FOR SELECT
  TO authenticated
  USING (id = auth.uid());

-- 3b. SUPER_ADMIN xem được tất cả profiles
--     ĐÚNG: Dùng get_my_role() (SECURITY DEFINER) thay vì SELECT FROM profiles
CREATE POLICY "profiles_select_super_admin"
  ON public.profiles
  FOR SELECT
  TO authenticated
  USING (public.get_my_role() = 'SUPER_ADMIN');

-- 3c. Mọi user xem được profiles trong cùng workspace
--     ĐÂY LÀ POLICY BỊ THIẾU khiến MANAGER không thấy HANDLER!
--     ĐÚNG: Dùng get_my_workspace_id() (SECURITY DEFINER) thay vì SELECT FROM profiles
CREATE POLICY "profiles_select_same_workspace"
  ON public.profiles
  FOR SELECT
  TO authenticated
  USING (
    workspace_id IS NOT NULL
    AND workspace_id = public.get_my_workspace_id()
  );

-- 3d. User cập nhật profile của chính mình
CREATE POLICY "profiles_update_own"
  ON public.profiles
  FOR UPDATE
  TO authenticated
  USING (id = auth.uid())
  WITH CHECK (id = auth.uid());

-- 3e. SUPER_ADMIN cập nhật bất kỳ profile nào
--     ĐÚNG: Dùng get_my_role() thay vì SELECT FROM profiles
CREATE POLICY "profiles_update_super_admin"
  ON public.profiles
  FOR UPDATE
  TO authenticated
  USING (public.get_my_role() = 'SUPER_ADMIN')
  WITH CHECK (true);

-- 3f. ADMIN cập nhật profiles trong cùng workspace (duyệt HANDLER, STAFF...)
--     ĐÚNG: Dùng cả 2 hàm helper để tránh đệ quy
CREATE POLICY "profiles_update_admin_same_workspace"
  ON public.profiles
  FOR UPDATE
  TO authenticated
  USING (
    public.get_my_role() IN ('ADMIN', 'SUPER_ADMIN')
    AND workspace_id = public.get_my_workspace_id()
  )
  WITH CHECK (true);

-- 3g. Tạo profile mới khi đăng ký
CREATE POLICY "profiles_insert_own"
  ON public.profiles
  FOR INSERT
  TO authenticated
  WITH CHECK (id = auth.uid());

-- ============================================================
-- BƯỚC 4: Đảm bảo RLS đã được bật
-- ============================================================
ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;

-- ============================================================
-- KIỂM TRA: Chạy từng query dưới đây để verify sau khi chạy script
-- ============================================================

-- 1. Xem tất cả policies trên profiles:
-- SELECT policyname, cmd, qual
-- FROM pg_policies
-- WHERE tablename = 'profiles' AND schemaname = 'public'
-- ORDER BY cmd, policyname;

-- 2. Test 2 hàm helper (đăng nhập với bất kỳ user nào):
-- SELECT public.get_my_role(), public.get_my_workspace_id();

-- 3. Test xem HANDLER trong cùng workspace (đăng nhập với tài khoản MANAGER):
-- SELECT id, full_name, role, is_active, workspace_id
-- FROM profiles
-- WHERE role = 'HANDLER' AND is_active = true;
-- → Phải thấy danh sách handler trong cùng workspace
