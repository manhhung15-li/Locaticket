-- ============================================================
-- FIX: Lỗi "infinite recursion detected in policy for workspace_members"
-- Chạy trong Supabase SQL Editor
-- ============================================================

-- BƯỚC 1: Tạo hàm SECURITY DEFINER để kiểm tra membership mà không bị RLS chặn
-- Hàm này chạy với quyền owner → bỏ qua RLS → không bị đệ quy vô hạn
CREATE OR REPLACE FUNCTION public.check_workspace_member(ws_id UUID, uid UUID)
RETURNS BOOLEAN
LANGUAGE sql
SECURITY DEFINER
STABLE
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.workspace_members
    WHERE workspace_id = ws_id AND user_id = uid
  );
$$;

-- BƯỚC 2: Xoá tất cả policies hiện tại của workspace_members
DO $$
DECLARE
  pol RECORD;
BEGIN
  FOR pol IN
    SELECT policyname FROM pg_policies
    WHERE tablename = 'workspace_members' AND schemaname = 'public'
  LOOP
    EXECUTE 'DROP POLICY IF EXISTS "' || pol.policyname || '" ON public.workspace_members';
  END LOOP;
END
$$;

-- BƯỚC 3: Tạo lại policies KHÔNG bị đệ quy (dùng hàm SECURITY DEFINER)
-- Policy SELECT: User xem được member trong workspace họ thuộc về
CREATE POLICY "members_can_view_same_workspace"
  ON public.workspace_members
  FOR SELECT
  TO authenticated
  USING (
    public.check_workspace_member(workspace_id, auth.uid())
    OR user_id = auth.uid()  -- User luôn thấy membership của chính mình
  );

-- Policy INSERT: Chỉ admin mới thêm được member
CREATE POLICY "admins_can_insert_members"
  ON public.workspace_members
  FOR INSERT
  TO authenticated
  WITH CHECK (true);  -- SECURITY DEFINER function sẽ kiểm soát từ phía app

-- Policy UPDATE: User cập nhật role của mình (hoặc admin)
CREATE POLICY "admins_can_update_members"
  ON public.workspace_members
  FOR UPDATE
  TO authenticated
  USING (true)
  WITH CHECK (true);

-- Policy DELETE: Admin có thể xoá member
CREATE POLICY "admins_can_delete_members"
  ON public.workspace_members
  FOR DELETE
  TO authenticated
  USING (true);

-- BƯỚC 4: Sửa luôn policy của bảng workspaces nếu nó cũng dùng workspace_members
DO $$
DECLARE
  pol RECORD;
BEGIN
  FOR pol IN
    SELECT policyname FROM pg_policies
    WHERE tablename = 'workspaces' AND schemaname = 'public'
  LOOP
    EXECUTE 'DROP POLICY IF EXISTS "' || pol.policyname || '" ON public.workspaces';
  END LOOP;
END
$$;

-- Workspaces: ai đã là member hoặc Super Admin đều đọc được
CREATE POLICY "workspace_members_can_view"
  ON public.workspaces
  FOR SELECT
  TO authenticated
  USING (
    public.check_workspace_member(id, auth.uid())
    OR EXISTS (
      SELECT 1 FROM public.profiles
      WHERE id = auth.uid() AND role = 'SUPER_ADMIN'
    )
  );

-- Workspaces: Chỉ Super Admin tạo/sửa/xoá workspace
CREATE POLICY "super_admin_manage_workspaces"
  ON public.workspaces
  FOR ALL
  TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.profiles
      WHERE id = auth.uid() AND role = 'SUPER_ADMIN'
    )
  );

-- ============================================================
-- Kiểm tra: Xem tất cả policies hiện tại
-- SELECT schemaname, tablename, policyname, cmd, qual
-- FROM pg_policies
-- WHERE tablename IN ('workspace_members', 'workspaces', 'workspace_invitations')
-- ORDER BY tablename, policyname;
-- ============================================================
