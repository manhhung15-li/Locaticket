-- ================================================================
-- LOCATICKET: FIX TOÀN BỘ RLS CHO 5 ACTOR (CHẠY 1 LẦN DUY NHẤT)
-- Roles: SUPER_ADMIN | ADMIN | MANAGER | HANDLER | STAFF | USER
-- ================================================================
-- NGUYÊN TẮC: Dùng SECURITY DEFINER functions để tránh đệ quy
-- KHÔNG BAO GIỜ SELECT FROM profiles bên trong policy của profiles
-- ================================================================

-- ================================================================
-- BƯỚC 1: TẠO HÀM HELPER (bypass RLS hoàn toàn)
-- ================================================================

CREATE OR REPLACE FUNCTION public.get_my_role()
RETURNS TEXT LANGUAGE sql SECURITY DEFINER STABLE SET search_path = public AS $$
  SELECT role::TEXT FROM public.profiles WHERE id = auth.uid() LIMIT 1;
$$;

CREATE OR REPLACE FUNCTION public.get_my_workspace_id()
RETURNS UUID LANGUAGE sql SECURITY DEFINER STABLE SET search_path = public AS $$
  SELECT workspace_id FROM public.profiles WHERE id = auth.uid() LIMIT 1;
$$;

-- Hàm kiểm tra membership (đã có, tạo lại để đảm bảo)
CREATE OR REPLACE FUNCTION public.check_workspace_member(ws_id UUID, uid UUID)
RETURNS BOOLEAN LANGUAGE sql SECURITY DEFINER STABLE SET search_path = public AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.workspace_members WHERE workspace_id = ws_id AND user_id = uid
  );
$$;


-- ================================================================
-- BƯỚC 2: BẢNG profiles
-- Ma trận quyền:
--   SUPER_ADMIN : SELECT tất cả | UPDATE tất cả
--   ADMIN       : SELECT cùng workspace | UPDATE cùng workspace
--   MANAGER     : SELECT cùng workspace | UPDATE chỉ bản thân
--   HANDLER     : SELECT cùng workspace | UPDATE chỉ bản thân
--   STAFF       : SELECT cùng workspace | UPDATE chỉ bản thân
--   USER(mới)   : SELECT chỉ bản thân  | UPDATE chỉ bản thân
-- ================================================================
ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;

-- Xoá toàn bộ policy cũ
DO $$ DECLARE pol RECORD; BEGIN
  FOR pol IN SELECT policyname FROM pg_policies WHERE tablename='profiles' AND schemaname='public'
  LOOP EXECUTE 'DROP POLICY IF EXISTS "' || pol.policyname || '" ON public.profiles'; END LOOP;
END $$;

-- SELECT: Mọi user đều xem được profile của chính mình
CREATE POLICY "profiles_select_own" ON public.profiles FOR SELECT TO authenticated
  USING (id = auth.uid());

-- SELECT: SUPER_ADMIN xem tất cả (dùng get_my_role() tránh đệ quy)
CREATE POLICY "profiles_select_superadmin" ON public.profiles FOR SELECT TO authenticated
  USING (public.get_my_role() = 'SUPER_ADMIN');

-- SELECT: Mọi người xem profiles trong cùng workspace (ADMIN/MANAGER/HANDLER/STAFF)
-- Đây là policy bị thiếu khiến MANAGER không thấy HANDLER
CREATE POLICY "profiles_select_same_workspace" ON public.profiles FOR SELECT TO authenticated
  USING (
    workspace_id IS NOT NULL
    AND workspace_id = public.get_my_workspace_id()
  );

-- INSERT: Tạo profile khi đăng ký
CREATE POLICY "profiles_insert_own" ON public.profiles FOR INSERT TO authenticated
  WITH CHECK (id = auth.uid());

-- UPDATE: Mọi user cập nhật profile của chính mình
CREATE POLICY "profiles_update_own" ON public.profiles FOR UPDATE TO authenticated
  USING (id = auth.uid()) WITH CHECK (id = auth.uid());

-- UPDATE: SUPER_ADMIN cập nhật bất kỳ profile nào
CREATE POLICY "profiles_update_superadmin" ON public.profiles FOR UPDATE TO authenticated
  USING (public.get_my_role() = 'SUPER_ADMIN') WITH CHECK (true);

-- UPDATE: ADMIN cập nhật profiles trong cùng workspace (duyệt role, is_active)
CREATE POLICY "profiles_update_admin" ON public.profiles FOR UPDATE TO authenticated
  USING (
    public.get_my_role() = 'ADMIN'
    AND workspace_id = public.get_my_workspace_id()
  ) WITH CHECK (true);


-- ================================================================
-- BƯỚC 3: BẢNG workspaces
-- Ma trận quyền:
--   SUPER_ADMIN : ALL (tạo, sửa, xoá, xem tất cả)
--   ADMIN/MANAGER/HANDLER/STAFF: SELECT workspace của mình
-- ================================================================
ALTER TABLE public.workspaces ENABLE ROW LEVEL SECURITY;

DO $$ DECLARE pol RECORD; BEGIN
  FOR pol IN SELECT policyname FROM pg_policies WHERE tablename='workspaces' AND schemaname='public'
  LOOP EXECUTE 'DROP POLICY IF EXISTS "' || pol.policyname || '" ON public.workspaces'; END LOOP;
END $$;

-- SUPER_ADMIN: toàn quyền (dùng get_my_role() an toàn)
CREATE POLICY "workspaces_superadmin_all" ON public.workspaces FOR ALL TO authenticated
  USING (public.get_my_role() = 'SUPER_ADMIN') WITH CHECK (public.get_my_role() = 'SUPER_ADMIN');

-- Thành viên xem workspace của mình
CREATE POLICY "workspaces_member_select" ON public.workspaces FOR SELECT TO authenticated
  USING (public.get_my_workspace_id() = id);


-- ================================================================
-- BƯỚC 4: BẢNG workspace_members
-- Ma trận quyền:
--   SUPER_ADMIN : ALL
--   ADMIN       : SELECT/INSERT/UPDATE/DELETE trong workspace của mình
--   Khác        : SELECT membership của chính mình
-- ================================================================
ALTER TABLE public.workspace_members ENABLE ROW LEVEL SECURITY;

DO $$ DECLARE pol RECORD; BEGIN
  FOR pol IN SELECT policyname FROM pg_policies WHERE tablename='workspace_members' AND schemaname='public'
  LOOP EXECUTE 'DROP POLICY IF EXISTS "' || pol.policyname || '" ON public.workspace_members'; END LOOP;
END $$;

CREATE POLICY "wm_superadmin_all" ON public.workspace_members FOR ALL TO authenticated
  USING (public.get_my_role() = 'SUPER_ADMIN') WITH CHECK (public.get_my_role() = 'SUPER_ADMIN');

-- Thành viên xem tất cả members trong cùng workspace
CREATE POLICY "wm_select_same_workspace" ON public.workspace_members FOR SELECT TO authenticated
  USING (public.check_workspace_member(workspace_id, auth.uid()) OR user_id = auth.uid());

-- ADMIN quản lý members trong workspace của mình
CREATE POLICY "wm_admin_manage" ON public.workspace_members FOR ALL TO authenticated
  USING (
    public.get_my_role() = 'ADMIN'
    AND workspace_id = public.get_my_workspace_id()
  ) WITH CHECK (
    public.get_my_role() = 'ADMIN'
    AND workspace_id = public.get_my_workspace_id()
  );


-- ================================================================
-- BƯỚC 5: BẢNG tickets
-- Ma trận quyền:
--   SUPER_ADMIN : ALL
--   ADMIN       : ALL trong workspace của mình
--   MANAGER     : SELECT + UPDATE trong workspace của mình
--   HANDLER     : SELECT (được giao + OPEN) + UPDATE (được giao)
--   STAFF       : SELECT (của mình) + INSERT
-- ================================================================
ALTER TABLE public.tickets ENABLE ROW LEVEL SECURITY;

DO $$ DECLARE pol RECORD; BEGIN
  FOR pol IN SELECT policyname FROM pg_policies WHERE tablename='tickets' AND schemaname='public'
  LOOP EXECUTE 'DROP POLICY IF EXISTS "' || pol.policyname || '" ON public.tickets'; END LOOP;
END $$;

-- SUPER_ADMIN: toàn quyền
CREATE POLICY "tickets_superadmin_all" ON public.tickets FOR ALL TO authenticated
  USING (public.get_my_role() = 'SUPER_ADMIN') WITH CHECK (public.get_my_role() = 'SUPER_ADMIN');

-- ADMIN: toàn quyền trong workspace của mình
CREATE POLICY "tickets_admin_all" ON public.tickets FOR ALL TO authenticated
  USING (
    public.get_my_role() = 'ADMIN'
    AND workspace_id = public.get_my_workspace_id()
  ) WITH CHECK (
    public.get_my_role() = 'ADMIN'
    AND workspace_id = public.get_my_workspace_id()
  );

-- MANAGER: SELECT + UPDATE trong workspace của mình
CREATE POLICY "tickets_manager_select" ON public.tickets FOR SELECT TO authenticated
  USING (
    public.get_my_role() = 'MANAGER'
    AND workspace_id = public.get_my_workspace_id()
  );

CREATE POLICY "tickets_manager_update" ON public.tickets FOR UPDATE TO authenticated
  USING (
    public.get_my_role() = 'MANAGER'
    AND workspace_id = public.get_my_workspace_id()
  ) WITH CHECK (true);

-- HANDLER: xem vé được giao + vé OPEN trong workspace | cập nhật vé được giao
CREATE POLICY "tickets_handler_select" ON public.tickets FOR SELECT TO authenticated
  USING (
    public.get_my_role() = 'HANDLER'
    AND workspace_id = public.get_my_workspace_id()
    AND (handler_id = auth.uid() OR status = 'OPEN')
  );

CREATE POLICY "tickets_handler_update" ON public.tickets FOR UPDATE TO authenticated
  USING (
    public.get_my_role() = 'HANDLER'
    AND handler_id = auth.uid()
  ) WITH CHECK (true);

-- STAFF: xem vé của mình + tạo vé mới
CREATE POLICY "tickets_staff_select" ON public.tickets FOR SELECT TO authenticated
  USING (
    public.get_my_role() = 'STAFF'
    AND workspace_id = public.get_my_workspace_id()
    AND created_by = auth.uid()
  );

CREATE POLICY "tickets_staff_insert" ON public.tickets FOR INSERT TO authenticated
  WITH CHECK (
    public.get_my_role() IN ('STAFF', 'ADMIN', 'MANAGER')
    AND workspace_id = public.get_my_workspace_id()
  );


-- ================================================================
-- BƯỚC 6: BẢNG assets
-- Ma trận quyền:
--   SUPER_ADMIN : ALL
--   ADMIN       : ALL trong workspace của mình
--   MANAGER/HANDLER/STAFF: SELECT trong workspace của mình
-- ================================================================
ALTER TABLE public.assets ENABLE ROW LEVEL SECURITY;

DO $$ DECLARE pol RECORD; BEGIN
  FOR pol IN SELECT policyname FROM pg_policies WHERE tablename='assets' AND schemaname='public'
  LOOP EXECUTE 'DROP POLICY IF EXISTS "' || pol.policyname || '" ON public.assets'; END LOOP;
END $$;

CREATE POLICY "assets_superadmin_all" ON public.assets FOR ALL TO authenticated
  USING (public.get_my_role() = 'SUPER_ADMIN') WITH CHECK (public.get_my_role() = 'SUPER_ADMIN');

CREATE POLICY "assets_admin_all" ON public.assets FOR ALL TO authenticated
  USING (
    public.get_my_role() = 'ADMIN'
    AND workspace_id = public.get_my_workspace_id()
  ) WITH CHECK (
    public.get_my_role() = 'ADMIN'
    AND workspace_id = public.get_my_workspace_id()
  );

CREATE POLICY "assets_member_select" ON public.assets FOR SELECT TO authenticated
  USING (workspace_id = public.get_my_workspace_id());


-- ================================================================
-- BƯỚC 7: BẢNG ticket_comments
-- Ma trận quyền:
--   SUPER_ADMIN/ADMIN: ALL trong workspace của mình
--   MANAGER/HANDLER/STAFF: SELECT trong workspace + INSERT bình luận
-- ================================================================
ALTER TABLE public.ticket_comments ENABLE ROW LEVEL SECURITY;

DO $$ DECLARE pol RECORD; BEGIN
  FOR pol IN SELECT policyname FROM pg_policies WHERE tablename='ticket_comments' AND schemaname='public'
  LOOP EXECUTE 'DROP POLICY IF EXISTS "' || pol.policyname || '" ON public.ticket_comments'; END LOOP;
END $$;

CREATE POLICY "comments_superadmin_all" ON public.ticket_comments FOR ALL TO authenticated
  USING (public.get_my_role() = 'SUPER_ADMIN') WITH CHECK (public.get_my_role() = 'SUPER_ADMIN');

-- Xem comment của vé trong workspace của mình
CREATE POLICY "comments_workspace_select" ON public.ticket_comments FOR SELECT TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.tickets t
      WHERE t.id = ticket_id
      AND t.workspace_id = public.get_my_workspace_id()
    )
  );

-- Tạo comment (mọi role đã được duyệt)
CREATE POLICY "comments_insert" ON public.ticket_comments FOR INSERT TO authenticated
  WITH CHECK (
    user_id = auth.uid()
    AND public.get_my_role() IN ('ADMIN','MANAGER','HANDLER','STAFF')
    AND EXISTS (
      SELECT 1 FROM public.tickets t
      WHERE t.id = ticket_id
      AND t.workspace_id = public.get_my_workspace_id()
    )
  );

-- Xoá/sửa comment của chính mình (hoặc ADMIN)
CREATE POLICY "comments_update_own" ON public.ticket_comments FOR UPDATE TO authenticated
  USING (user_id = auth.uid() OR public.get_my_role() IN ('ADMIN','SUPER_ADMIN'))
  WITH CHECK (true);

CREATE POLICY "comments_delete_own" ON public.ticket_comments FOR DELETE TO authenticated
  USING (user_id = auth.uid() OR public.get_my_role() IN ('ADMIN','SUPER_ADMIN'));


-- ================================================================
-- BƯỚC 8: BẢNG workspace_invitations (giữ nguyên logic cũ, rebuild)
-- ================================================================
ALTER TABLE public.workspace_invitations ENABLE ROW LEVEL SECURITY;

DO $$ DECLARE pol RECORD; BEGIN
  FOR pol IN SELECT policyname FROM pg_policies WHERE tablename='workspace_invitations' AND schemaname='public'
  LOOP EXECUTE 'DROP POLICY IF EXISTS "' || pol.policyname || '" ON public.workspace_invitations'; END LOOP;
END $$;

CREATE POLICY "invitations_superadmin_all" ON public.workspace_invitations FOR ALL TO authenticated
  USING (public.get_my_role() = 'SUPER_ADMIN') WITH CHECK (public.get_my_role() = 'SUPER_ADMIN');

-- Bất kỳ user nào cũng đọc được invitation qua token (để chấp nhận lời mời)
CREATE POLICY "invitations_read_by_token" ON public.workspace_invitations FOR SELECT TO authenticated
  USING (true);

-- Authenticated user cập nhật accepted_at khi chấp nhận lời mời
CREATE POLICY "invitations_accept" ON public.workspace_invitations FOR UPDATE TO authenticated
  USING (true) WITH CHECK (true);

-- ADMIN tạo invitation trong workspace của mình
CREATE POLICY "invitations_admin_insert" ON public.workspace_invitations FOR INSERT TO authenticated
  WITH CHECK (
    public.get_my_role() IN ('ADMIN', 'SUPER_ADMIN')
    AND workspace_id = public.get_my_workspace_id()
  );


-- ================================================================
-- KIỂM TRA SAU KHI CHẠY SCRIPT
-- ================================================================

-- 1. Xem tất cả policies đã tạo:
-- SELECT tablename, policyname, cmd
-- FROM pg_policies WHERE schemaname = 'public'
-- ORDER BY tablename, cmd;

-- 2. Test helper functions (đăng nhập với bất kỳ account nào):
-- SELECT public.get_my_role(), public.get_my_workspace_id();

-- 3. Test MANAGER xem HANDLER (đăng nhập với tài khoản manag@loca.com):
-- SELECT id, full_name, role, is_active, workspace_id
-- FROM profiles WHERE role = 'HANDLER' AND is_active = true;

-- 4. Test SUPER_ADMIN xem tất cả profiles:
-- SELECT COUNT(*) FROM profiles; -- Phải thấy tổng số, không phải chỉ 1 row
