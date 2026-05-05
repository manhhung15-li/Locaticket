import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../auth/screens/login_screen.dart';
import '../../auth/screens/change_password_screen.dart';
import '../../profile/screens/edit_profile_screen.dart';

class AccountScreen extends StatefulWidget {
  const AccountScreen({super.key});

  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  final supabase = Supabase.instance.client;

  String _fullName = 'Đang tải...';
  String _role = '...';
  String _email = '...';
  bool _isLoading = true;
  String? _avatarUrl;

  @override
  void initState() {
    super.initState();
    _loadUserProfile();
  }

  // Hàm tải thông tin User từ Supabase
  Future<void> _loadUserProfile() async {
    try {
      final user = supabase.auth.currentUser;
      if (user != null) {
        _email = user.email ?? 'Chưa cập nhật email';

        // Lấy Tên và Role từ bảng profiles
        final profileData = await supabase
            .from('profiles')
            .select('full_name, role, avatar_url')
            .eq('id', user.id)
            .maybeSingle();

        if (profileData != null) {
          _fullName = profileData['full_name'] ?? 'Người dùng';
          _role = profileData['role'] ?? 'USER';
          _avatarUrl = profileData['avatar_url'];
        }
      }
    } catch (e) {
      debugPrint('Lỗi tải thông tin tài khoản: $e');
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  // Hàm xử lý Đăng xuất
  Future<void> _handleLogout() async {
    // Hiện hộp thoại xác nhận
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text(
          'Đăng xuất',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        content: const Text(
          'Bạn có chắc chắn muốn đăng xuất khỏi ứng dụng không?',
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Hủy', style: TextStyle(color: Colors.grey)),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFEF4444),
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Đăng xuất'),
          ),
        ],
      ),
    );

    if (!mounted) return;
    if (confirm != true) return;

    // Thực hiện đăng xuất
    try {
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => const Center(child: CircularProgressIndicator()),
      );

      await supabase.auth.signOut();
      if (mounted) {
        Navigator.pop(context); // close loading dialog
        // Xóa hết ngăn xếp màn hình và đẩy về trang Login
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (context) => const LoginScreen()),
          (route) => false,
        );
      } else {
        return;
      }
    } catch (e) {
      if (mounted) {
        Navigator.pop(context); // Tắt loading
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Lỗi đăng xuất: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        title: const Text(
          'Tài khoản',
          style: TextStyle(
            color: Color(0xFF191F26),
            fontWeight: FontWeight.bold,
            fontSize: 24,
          ),
        ),
        centerTitle: false,
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(color: Color(0xFF2563EB)),
            )
          : SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // --- 1. THẺ THÔNG TIN NGƯỜI DÙNG ---
                  Row(
                    children: [
                      // Avatar
                      CircleAvatar(
                        radius: 36,
                        backgroundColor: const Color(0xFFEFF6FF),
                        backgroundImage:
                            (_avatarUrl != null && _avatarUrl!.isNotEmpty)
                            ? NetworkImage(_avatarUrl!)
                            : null,
                        child: (_avatarUrl == null || _avatarUrl!.isEmpty)
                            ? Text(
                                _fullName.isNotEmpty
                                    ? _fullName[0].toUpperCase()
                                    : 'U',
                                style: const TextStyle(
                                  fontSize: 28,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF2563EB),
                                ),
                              )
                            : null,
                      ),
                      const SizedBox(width: 16),
                      // Thông tin
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _fullName,
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF191F26),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Chức vụ: $_role',
                              style: const TextStyle(
                                fontSize: 13,
                                color: Color(0xFF6B7280),
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              _email,
                              style: const TextStyle(
                                fontSize: 13,
                                color: Color(0xFF3B82F6),
                              ),
                            ),
                          ],
                        ),
                      ),
                      // Nút sửa (Pencil)
                      IconButton(
                        onPressed: () async {
                          final result = await Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => EditProfileScreen(
                                currentName: _fullName,
                                currentRole: _role,
                                currentEmail: _email,
                                currentAvatarUrl: _avatarUrl,
                              ),
                            ),
                          );

                          if (result == true) {
                            setState(() => _isLoading = true);
                            _loadUserProfile(); // Tải lại tên và ảnh mới
                          }
                        },
                        icon: const Icon(
                          Icons.edit_outlined,
                          color: Color(0xFF9CA3AF),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 32),

                  // --- 2. TÙY CHỌN ỨNG DỤNG ---
                  const Text(
                    'Tùy chọn ứng dụng',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF6B7280),
                    ),
                  ),
                  const SizedBox(height: 8),
                  _buildMenuTile(
                    icon: Icons.notifications_none_rounded,
                    title: 'Cài đặt thông báo',
                    onTap: () {},
                  ),
                  _buildMenuTile(
                    icon: Icons.shield_outlined,
                    title: 'Đổi mật khẩu',
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => const ChangePasswordScreen(),
                        ),
                      );
                    },
                  ),
                  _buildMenuTile(
                    icon: Icons.language_rounded,
                    title: 'Ngôn ngữ',
                    trailingText: 'Tiếng Việt',
                    onTap: () {},
                  ),
                  const SizedBox(height: 24),

                  // --- 3. HỖ TRỢ & THÔNG TIN ---
                  const Text(
                    'Hỗ trợ & Thông tin',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF6B7280),
                    ),
                  ),
                  const SizedBox(height: 8),
                  _buildMenuTile(
                    icon: Icons.help_outline_rounded,
                    title: 'Trung tâm trợ giúp',
                    onTap: () {},
                  ),
                  _buildMenuTile(
                    icon: Icons.security_rounded,
                    title: 'Điều khoản & Bảo mật',
                    onTap: () {},
                  ),
                  _buildMenuTile(
                    icon: Icons.info_outline_rounded,
                    title: 'Phiên bản ứng dụng',
                    trailingText: 'v1.0.0',
                    showArrow: false, // Dòng phiên bản thì không cần mũi tên
                    onTap: () {},
                  ),
                  const SizedBox(height: 40),

                  // --- 4. NÚT ĐĂNG XUẤT ---
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: _handleLogout,
                      icon: const Icon(
                        Icons.logout_rounded,
                        color: Color(0xFFEF4444),
                      ),
                      label: const Text(
                        'Đăng xuất',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFFEF4444),
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        side: const BorderSide(
                          color: Color(0xFFEF4444),
                          width: 1.5,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                ],
              ),
            ),
    );
  }

  // Widget vẽ từng dòng Menu (ListTile custom)
  Widget _buildMenuTile({
    required IconData icon,
    required String title,
    String? trailingText,
    bool showArrow = true,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Row(
          children: [
            Icon(icon, color: const Color(0xFF4B5563), size: 24),
            const SizedBox(width: 16),
            Expanded(
              child: Text(
                title,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF191F26),
                ),
              ),
            ),
            if (trailingText != null)
              Text(
                trailingText,
                style: const TextStyle(fontSize: 14, color: Color(0xFF9CA3AF)),
              ),
            if (showArrow) ...[
              const SizedBox(width: 8),
              const Icon(
                Icons.arrow_forward_ios_rounded,
                size: 14,
                color: Color(0xFFD1D5DB),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
