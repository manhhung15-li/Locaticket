-- ============================================================
-- FIX: Hệ thống mời (Invitation System) cho LocaTicket
-- Chạy script này trong Supabase SQL Editor để sửa lỗi
-- ============================================================

-- Bật pgcrypto nếu có thể (không bắt buộc, dùng làm backup)
CREATE EXTENSION IF NOT EXISTS pgcrypto;

-- BƯỚC 1: Tạo bảng workspace_invitations nếu chưa có
CREATE TABLE IF NOT EXISTS public.workspace_invitations (
  id          UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  workspace_id UUID NOT NULL REFERENCES public.workspaces(id) ON DELETE CASCADE,
  email        TEXT NOT NULL,
  role         TEXT NOT NULL DEFAULT 'ADMIN',
  -- Dùng gen_random_uuid() thay vì gen_random_bytes() để tránh lỗi pgcrypto
  token        TEXT NOT NULL UNIQUE DEFAULT replace(gen_random_uuid()::text, '-', '') || replace(gen_random_uuid()::text, '-', ''),
  invited_by   UUID REFERENCES auth.users(id),
  -- QUAN TRỌNG: Lưu thời gian hết hạn theo UTC (7 ngày)
  expires_at   TIMESTAMPTZ NOT NULL DEFAULT (NOW() AT TIME ZONE 'UTC' + INTERVAL '7 days'),
  accepted_at  TIMESTAMPTZ,
  created_at   TIMESTAMPTZ DEFAULT NOW()
);

-- BƯỚC 2: Bật RLS
ALTER TABLE public.workspace_invitations ENABLE ROW LEVEL SECURITY;

-- BƯỚC 3: Tạo policies
-- Cho phép Super Admin đọc tất cả
DROP POLICY IF EXISTS "Super admin can manage invitations" ON public.workspace_invitations;
CREATE POLICY "Super admin can manage invitations"
  ON public.workspace_invitations
  FOR ALL
  TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.profiles
      WHERE id = auth.uid() AND role = 'SUPER_ADMIN'
    )
  );

-- Cho phép bất kỳ ai đọc invitation bằng token (cần để AcceptInvitationScreen hoạt động)
DROP POLICY IF EXISTS "Anyone can read invitation by token" ON public.workspace_invitations;
CREATE POLICY "Anyone can read invitation by token"
  ON public.workspace_invitations
  FOR SELECT
  TO authenticated
  USING (true);

-- Cho phép authenticated user cập nhật accepted_at (khi chấp nhận lời mời)
DROP POLICY IF EXISTS "Authenticated users can accept invitation" ON public.workspace_invitations;
CREATE POLICY "Authenticated users can accept invitation"
  ON public.workspace_invitations
  FOR UPDATE
  TO authenticated
  USING (true)
  WITH CHECK (true);

-- BƯỚC 4: Xoá function cũ (nếu có) rồi tạo lại để tránh lỗi return type conflict
-- Lỗi: "cannot change return type of existing function" cần DROP trước
DROP FUNCTION IF EXISTS public.invite_admin_to_workspace(TEXT, UUID);

CREATE OR REPLACE FUNCTION public.invite_admin_to_workspace(
  email_address TEXT,
  target_workspace_id UUID
)
RETURNS JSON
LANGUAGE plpgsql
SECURITY DEFINER  -- Chạy với quyền của owner, không bị RLS chặn
SET search_path = public
AS $$
DECLARE
  invitation_token TEXT;
  result JSON;
BEGIN
  -- Tạo token 64 ký tự bằng cách ghép 2 UUID (không cần pgcrypto)
  -- gen_random_uuid() luôn có sẵn trong Supabase/PostgreSQL 13+
  invitation_token := replace(gen_random_uuid()::text, '-', '') || replace(gen_random_uuid()::text, '-', '');

  -- Xoá invitation cũ (nếu có) cho cùng email + workspace chưa được chấp nhận
  DELETE FROM public.workspace_invitations
  WHERE email = email_address
    AND workspace_id = target_workspace_id
    AND accepted_at IS NULL;

  -- Tạo invitation mới
  -- QUAN TRỌNG: expires_at dùng NOW() AT TIME ZONE 'UTC' để đảm bảo lưu UTC
  INSERT INTO public.workspace_invitations (
    workspace_id,
    email,
    role,
    token,
    invited_by,
    expires_at
  ) VALUES (
    target_workspace_id,
    email_address,
    'ADMIN',
    invitation_token,
    auth.uid(),
    NOW() AT TIME ZONE 'UTC' + INTERVAL '7 days'
  );

  result := json_build_object('token', invitation_token);
  RETURN result;
END;
$$;

-- BƯỚC 5: Cấp quyền thực thi function cho authenticated users
GRANT EXECUTE ON FUNCTION public.invite_admin_to_workspace(TEXT, UUID) TO authenticated;

-- ============================================================
-- KIỂM TRA: Chạy query này để xem các invitation hiện có
-- SELECT id, email, role, token, expires_at, accepted_at, created_at
-- FROM public.workspace_invitations
-- ORDER BY created_at DESC
-- LIMIT 10;
-- ============================================================
