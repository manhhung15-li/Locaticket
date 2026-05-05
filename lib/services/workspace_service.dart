import 'package:supabase_flutter/supabase_flutter.dart';

class WorkspaceService {
  static final supabase = Supabase.instance.client;

  /// Mời Admin tham gia workspace
  /// Gọi Edge Function để gửi email (bảo mật - API key lưu ở server)
  /// Trả về true nếu gửi email thành công, false nếu thất bại
  static Future<bool> inviteAdminToWorkspace({
    required String email,
    required String workspaceName,
    required String workspaceId,
    required String invitedByName,
    String? deepLinkUrl,
  }) async {
    try {
      // 1. Gọi hàm SQL để tạo token mời
      final result = await supabase.rpc(
        'invite_admin_to_workspace',
        params: {'email_address': email, 'target_workspace_id': workspaceId},
      );

      if (result == null) {
        throw Exception('Không thể tạo token mời');
      }

      final token = result['token'] as String;

      // 2. Tạo invitation link
      final invitationLink = deepLinkUrl != null
          ? '$deepLinkUrl/$token'
          : 'https://locaticket.app/accept-invitation/$token';

      // 3. Gọi Edge Function để gửi email (bảo mật)
      // Password SMTP được lưu trong Supabase Secrets, không lộ ở client app
      final emailResponse = await supabase.functions.invoke(
        'send-invitation-email',
        body: {
          'email': email,
          'workspaceName': workspaceName,
          'invitationLink': invitationLink,
          'invitedByName': invitedByName,
        },
      );
      final responseData = emailResponse.data as Map<String, dynamic>?;
      // Kiểm tra response từ Edge Function
      if (emailResponse.status == 200 && responseData?['success'] == true) {
        print('✓ Email gửi thành công đến $email');
        return true;
      } else {
        // Lấy thông báo lỗi từ responseData
        final errorMsg =
            responseData?['error'] ??
            'Lỗi không xác định (Mã lỗi: ${emailResponse.status})';
        print('✗ Lỗi khi gửi email: $errorMsg');
        return false;
      }
    } catch (e) {
      print('❌ Lỗi khi mời admin: $e');
      rethrow;
    }
  }

  /// Chấp nhận lời mời từ token
  static Future<bool> acceptInvitation({required String token}) async {
    try {
      // 1. Tìm lời mời bằng token
      // Dùng toUtc() để tránh sai lệch múi giờ khi so sánh với timestamp UTC trong Supabase
      final invitation = await supabase
          .from('workspace_invitations')
          .select('*, workspaces(name)')
          .eq('token', token)
          .gt('expires_at', DateTime.now().toUtc().toIso8601String())
          .filter('accepted_at', 'is', null)
          .single();

      final workspaceId = invitation['workspace_id'] as String;
      final role = invitation['role'] as String;
      final currentUserId = supabase.auth.currentUser?.id;

      if (currentUserId == null) {
        throw Exception('Người dùng chưa đăng nhập');
      }

      // 2. Cập nhật trạng thái accepted
      await supabase
          .from('workspace_invitations')
          .update({'accepted_at': DateTime.now().toIso8601String()})
          .eq('token', token);

      // 3. Tạo workspace member
      await supabase.from('workspace_members').insert({
        'workspace_id': workspaceId,
        'user_id': currentUserId,
        'role': role,
      });

      // 4. Đồng bộ dữ liệu sang bảng profiles (BƯỚC ĐÃ ĐƯỢC BỔ SUNG)
      // Cập nhật workspace_id, role và kích hoạt tài khoản để qua được màn hình "Chờ duyệt"
      await supabase
          .from('profiles')
          .update({
            'workspace_id': workspaceId,
            'role': 'ADMIN',
            'is_active': true,
          })
          .eq('id', currentUserId);

      return true;
    } catch (e) {
      print('❌ Lỗi khi chấp nhận lời mời: $e');
      rethrow;
    }
  }

  /// Lấy thông tin lời mời từ token (để hiển thị trước khi chấp nhận)
  static Future<Map<String, dynamic>?> getInvitationInfo({
    required String token,
  }) async {
    try {
      // Dùng toUtc() để tránh sai lệch múi giờ khi so sánh với timestamp UTC trong Supabase
      final utcNow = DateTime.now().toUtc().toIso8601String();
      print('🔍 Tìm invitation - token: $token, utcNow: $utcNow');

      // Bước 1: Kiểm tra token có tồn tại không (không lọc hết hạn)
      final rawCheck = await supabase
          .from('workspace_invitations')
          .select('token, expires_at, accepted_at')
          .eq('token', token)
          .maybeSingle();

      if (rawCheck == null) {
        print('❌ Token không tồn tại trong database');
        return null;
      }

      print(
        '✅ Tìm thấy token. expires_at: ${rawCheck['expires_at']}, accepted_at: ${rawCheck['accepted_at']}',
      );

      if (rawCheck['accepted_at'] != null) {
        print('❌ Lời mời đã được chấp nhận rồi');
        return null;
      }

      // Bước 2: Kiểm tra thời hạn theo UTC
      final expiresAt = DateTime.parse(
        rawCheck['expires_at'] as String,
      ).toUtc();
      final now = DateTime.now().toUtc();
      if (now.isAfter(expiresAt)) {
        print('❌ Lời mời đã hết hạn: expires_at=$expiresAt, now=$now');
        return null;
      }

      // Bước 3: Lấy đầy đủ thông tin - KHÔNG join workspaces để tránh trigger RLS recursive
      final invitation = await supabase
          .from('workspace_invitations')
          .select('*')
          .eq('token', token)
          .single();

      // Bước 4: Lấy tên workspace riêng (tránh infinite recursion trong policy)
      String workspaceName = 'Không xác định';
      try {
        final ws = await supabase
            .from('workspaces')
            .select('name')
            .eq('id', invitation['workspace_id'])
            .single();
        workspaceName = ws['name'] as String? ?? workspaceName;
      } catch (_) {}

      // Ghép workspace name vào kết quả
      return {
        ...invitation,
        'workspaces': {'name': workspaceName},
      };
    } catch (e) {
      print('❌ Lỗi khi lấy thông tin lời mời: $e');
      return null;
    }
  }
}
