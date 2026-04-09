import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../auth/screens/login_screen.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  // Hàm Đăng xuất
  Future<void> _signOut(BuildContext context) async {
    // Hiện thông báo xác nhận
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Đăng xuất'),
        content: const Text('Bạn có chắc chắn muốn đăng xuất khỏi ứng dụng?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text(
              'Hủy',
              style: TextStyle(color: Color(0xFF6A7785)),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text(
              'Đăng xuất',
              style: TextStyle(color: Colors.redAccent),
            ),
          ),
        ],
      ),
    );

    if (confirm == true) {
      await Supabase.instance.client.auth.signOut();
      if (context.mounted) {
        // Dùng pushAndRemoveUntil để xóa sạch lịch sử màn hình, tránh việc bấm Back quay lại app
        Navigator.of(context, rootNavigator: true).pushAndRemoveUntil(
          MaterialPageRoute(builder: (context) => const LoginScreen()),
          (route) => false,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF9FAFB),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        title: const Text(
          'Tài khoản',
          style: TextStyle(
            color: Color(0xFF191F26),
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: Column(
          children: [
            // 1. Phần thông tin cá nhân (Avatar & Tên)
            Container(
              color: Colors.white,
              padding: const EdgeInsets.all(24),
              child: Row(
                children: [
                  const CircleAvatar(
                    radius: 36,
                    backgroundColor: Color(0xFFEEF2FF),
                    child: Icon(
                      Icons.person,
                      size: 40,
                      color: Color(0xFF3B82F6),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Nhân viên Hỗ trợ',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF191F26),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Chức vụ: STAFF',
                          style: TextStyle(
                            fontSize: 14,
                            color: const Color(0xFF6A7785).withOpacity(0.8),
                          ),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'user@locaticket.com',
                          style: TextStyle(
                            fontSize: 14,
                            color: Color(0xFF3B82F6),
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(
                      Icons.edit_outlined,
                      color: Color(0xFF9EA7B1),
                    ),
                    onPressed: () {
                      print('Mở trang sửa thông tin');
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // 2. Danh sách Menu Cài đặt
            _buildMenuGroup(
              title: 'Tùy chọn ứng dụng',
              items: [
                _buildMenuItem(
                  Icons.notifications_outlined,
                  'Cài đặt thông báo',
                  true,
                ),
                _buildMenuItem(Icons.security_outlined, 'Đổi mật khẩu', true),
                _buildMenuItem(
                  Icons.language_rounded,
                  'Ngôn ngữ',
                  true,
                  trailingText: 'Tiếng Việt',
                ),
              ],
            ),
            const SizedBox(height: 24),

            _buildMenuGroup(
              title: 'Hỗ trợ & Thông tin',
              items: [
                _buildMenuItem(
                  Icons.help_outline_rounded,
                  'Trung tâm trợ giúp',
                  true,
                ),
                _buildMenuItem(
                  Icons.policy_outlined,
                  'Điều khoản & Bảo mật',
                  true,
                ),
                _buildMenuItem(
                  Icons.info_outline_rounded,
                  'Phiên bản ứng dụng',
                  false,
                  trailingText: 'v1.0.0',
                ),
              ],
            ),
            const SizedBox(height: 32),

            // 3. Nút Đăng xuất
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () => _signOut(context),
                  icon: const Icon(
                    Icons.logout_rounded,
                    color: Colors.redAccent,
                  ),
                  label: const Text(
                    'Đăng xuất',
                    style: TextStyle(
                      color: Colors.redAccent,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    side: const BorderSide(color: Colors.redAccent),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }

  // Khối nhóm Menu
  Widget _buildMenuGroup({required String title, required List<Widget> items}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
          child: Text(
            title,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: Color(0xFF6A7785),
            ),
          ),
        ),
        Container(
          color: Colors.white,
          child: Column(children: items),
        ),
      ],
    );
  }

  // Dòng Menu đơn lẻ
  Widget _buildMenuItem(
    IconData icon,
    String title,
    bool showArrow, {
    String? trailingText,
  }) {
    return InkWell(
      onTap: () {
        print('Bấm vào $title');
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
        child: Row(
          children: [
            Icon(icon, color: const Color(0xFF6A7785), size: 24),
            const SizedBox(width: 16),
            Expanded(
              child: Text(
                title,
                style: const TextStyle(
                  fontSize: 16,
                  color: Color(0xFF191F26),
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            if (trailingText != null)
              Text(
                trailingText,
                style: const TextStyle(fontSize: 14, color: Color(0xFF9EA7B1)),
              ),
            if (showArrow) ...[
              if (trailingText != null) const SizedBox(width: 8),
              const Icon(
                Icons.arrow_forward_ios_rounded,
                color: Color(0xFFD1D5DB),
                size: 16,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
