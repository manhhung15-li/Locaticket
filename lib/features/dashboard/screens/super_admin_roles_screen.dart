import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class SuperAdminRolesScreen extends StatefulWidget {
  final String workspaceId;
  final String workspaceName;

  const SuperAdminRolesScreen({
    super.key,
    required this.workspaceId,
    required this.workspaceName,
  });

  @override
  State<SuperAdminRolesScreen> createState() => _SuperAdminRolesScreenState();
}

class _SuperAdminRolesScreenState extends State<SuperAdminRolesScreen> {
  final supabase = Supabase.instance.client;
  bool _isLoading = true;
  List<Map<String, dynamic>> _profiles = [];

  @override
  void initState() {
    super.initState();
    _loadProfiles();
  }

  Future<void> _loadProfiles() async {
    setState(() => _isLoading = true);
    try {
      final res = await supabase
          .from('profiles')
          .select('id, full_name, avatar_url, role')
          .eq('workspace_id', widget.workspaceId)
          .neq('role', 'SUPER_ADMIN')
          .order('created_at', ascending: true);

      setState(() {
        _profiles = List<Map<String, dynamic>>.from(res as List<dynamic>);
      });
    } catch (e) {
      debugPrint('Lỗi tải danh sách người dùng workspace: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Lỗi tải người dùng: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _updateRole(String profileId, String newRole) async {
    // Bảo vệ 2 lớp: Chống request API hack quyền
    if (newRole == 'SUPER_ADMIN') {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Không thể cấp quyền Super Admin tại đây!'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    try {
      final bool setActive = newRole != 'USER';
      await supabase
          .from('profiles')
          .update({'role': newRole, 'is_active': setActive})
          .eq('id', profileId);

      await _loadProfiles();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Đã cập nhật quyền → $newRole thành công!'),
            backgroundColor: Colors.green,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      debugPrint('Lỗi cập nhật quyền: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Lỗi cập nhật quyền: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF9FAFB),
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Quản lý Phân quyền',
              style: TextStyle(
                color: Colors.black,
                fontWeight: FontWeight.bold,
                fontSize: 16,
              ),
            ),
            Text(
              widget.workspaceName,
              style: const TextStyle(color: Color(0xFF6B7280), fontSize: 12),
            ),
          ],
        ),
        backgroundColor: Colors.white,
        iconTheme: const IconThemeData(color: Colors.black),
        elevation: 0,
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(color: Color(0xFF2563EB)),
            )
          : RefreshIndicator(
              onRefresh: _loadProfiles,
              color: const Color(0xFF2563EB),
              child: _profiles.isEmpty
                  ? const Center(
                      child: Text(
                        'Chưa có nhân sự nào trong công ty này.',
                        style: TextStyle(color: Colors.grey),
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.all(16),
                      itemCount: _profiles.length,
                      itemBuilder: (context, index) {
                        final p = _profiles[index];
                        final id = p['id']?.toString() ?? '';
                        final name = p['full_name'] ?? 'Người dùng vô danh';
                        final avatarUrl = p['avatar_url'] ?? '';

                        const validRoles = [
                          'ADMIN',
                          'MANAGER',
                          'HANDLER',
                          'STAFF',
                          'USER',
                        ];
                        String rawRole = p['role']?.toString() ?? 'STAFF';
                        String role = validRoles.contains(rawRole)
                            ? rawRole
                            : 'STAFF';

                        String roleText;
                        Color roleColor;
                        switch (role) {
                          case 'ADMIN':
                            roleText = 'Quản trị viên (Admin)';
                            roleColor = const Color(0xFF059669);
                            break;
                          case 'MANAGER':
                            roleText = 'Quản lý (Manager)';
                            roleColor = const Color(0xFF2563EB);
                            break;
                          case 'HANDLER':
                            roleText = 'Kỹ thuật viên';
                            roleColor = const Color(0xFFF59E0B);
                            break;
                          case 'USER':
                            roleText = 'Chờ duyệt';
                            roleColor = Colors.red;
                            break;
                          default:
                            roleText = 'Nhân viên (Staff)';
                            roleColor = Colors.grey;
                        }

                        return Container(
                          margin: const EdgeInsets.only(bottom: 12),
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: Colors.grey.shade200),
                          ),
                          child: Row(
                            children: [
                              CircleAvatar(
                                radius: 24,
                                backgroundColor: const Color(0xFFEEF2FF),
                                backgroundImage: avatarUrl.isNotEmpty
                                    ? NetworkImage(avatarUrl)
                                    : null,
                                child: avatarUrl.isEmpty
                                    ? Text(
                                        name[0].toUpperCase(),
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          color: Color(0xFF2563EB),
                                        ),
                                      )
                                    : null,
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      name,
                                      style: const TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.bold,
                                        color: Color(0xFF191F26),
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      roleText,
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: roleColor,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF3F4F6),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: DropdownButtonHideUnderline(
                                  child: DropdownButton<String>(
                                    value: role,
                                    icon: const Icon(
                                      Icons.arrow_drop_down_rounded,
                                      color: Colors.grey,
                                    ),
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: Color(0xFF191F26),
                                    ),

                                    items: const [
                                      DropdownMenuItem(
                                        value: 'USER',
                                        child: Text('Chờ duyệt'),
                                      ),
                                      DropdownMenuItem(
                                        value: 'STAFF',
                                        child: Text('Staff'),
                                      ),
                                      DropdownMenuItem(
                                        value: 'HANDLER',
                                        child: Text('Handler'),
                                      ),
                                      DropdownMenuItem(
                                        value: 'MANAGER',
                                        child: Text('Manager'),
                                      ),
                                      DropdownMenuItem(
                                        value: 'ADMIN',
                                        child: Text('Admin'),
                                      ),
                                    ],
                                    onChanged: (val) {
                                      if (val != null && val != role) {
                                        setState(() {
                                          _profiles[index]['role'] = val;
                                        });
                                        _updateRole(id, val);
                                      }
                                    },
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
            ),
    );
  }
}
