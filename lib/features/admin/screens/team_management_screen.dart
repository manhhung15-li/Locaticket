import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class TeamManagementScreen extends StatefulWidget {
  const TeamManagementScreen({super.key});

  @override
  State<TeamManagementScreen> createState() => _TeamManagementScreenState();
}

class _TeamManagementScreenState extends State<TeamManagementScreen> {
  final supabase = Supabase.instance.client;

  // Hàm đổi quyền nhân sự
  Future<void> _changeUserRole(
    String userId,
    String newRole,
    String userName,
  ) async {
    try {
      await supabase
          .from('profiles')
          .update({
            'role': newRole,
            'is_active': true, // Bật active khi được cấp quyền
          })
          .eq('id', userId);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Đã cập nhật quyền cho $userName thành $newRole!'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Lỗi: $e')),
        );
      }
    }
  }

  // Mở BottomSheet để Admin chọn quyền
  void _showRolePicker(String userId, String currentRole, String userName) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Cấp quyền cho $userName',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            _buildRoleOption(
              userId,
              'STAFF',
              'Nhân viên',
              'Chỉ báo cáo sự cố',
              Icons.support_agent,
              userName,
              currentRole,
            ),
            _buildRoleOption(
              userId,
              'HANDLER',
              'Kỹ thuật viên',
              'Tiếp nhận và xử lý lỗi',
              Icons.build_rounded,
              userName,
              currentRole,
            ),
            _buildRoleOption(
              userId,
              'MANAGER',
              'Quản lý',
              'Xem thống kê và danh sách',
              Icons.pie_chart,
              userName,
              currentRole,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRoleOption(
    String userId,
    String roleCode,
    String title,
    String desc,
    IconData icon,
    String userName,
    String currentRole,
  ) {
    final isSelected = roleCode == currentRole;
    return ListTile(
      leading: Icon(
        icon,
        color: isSelected ? const Color(0xFF2563EB) : Colors.grey,
      ),
      title: Text(
        title,
        style: TextStyle(
          fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
          color: isSelected ? const Color(0xFF2563EB) : Colors.black,
        ),
      ),
      subtitle: Text(desc),
      trailing: isSelected
          ? const Icon(Icons.check_circle, color: Color(0xFF2563EB))
          : null,
      onTap: () {
        if (mounted) {
          Navigator.pop(context);
        }
        if (!isSelected) _changeUserRole(userId, roleCode, userName);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: const Color(0xFFF9FAFB),
        appBar: AppBar(
          backgroundColor: Colors.white,
          iconTheme: const IconThemeData(color: Colors.black),
          title: const Text(
            'Quản lý đội ngũ',
            style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold),
          ),
          bottom: const TabBar(
            labelColor: Color(0xFF2563EB),
            unselectedLabelColor: Colors.grey,
            indicatorColor: Color(0xFF2563EB),
            tabs: [
              Tab(text: 'Chờ duyệt'),
              Tab(text: 'Đang hoạt động'),
            ],
          ),
        ),
        body: StreamBuilder<List<Map<String, dynamic>>>(
          stream: supabase.from('profiles').stream(primaryKey: ['id']),
          builder: (context, snapshot) {
            if (!snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }

            final profiles = snapshot.data!;
            final pendingUsers = profiles
                .where((p) => p['role'] == 'USER')
                .toList();
            // Lọc ra những người đã được cấp quyền, trừ ADMIN (tránh Admin tự giáng chức mình)
            final activeUsers = profiles
                .where((p) => p['role'] != 'USER' && p['role'] != 'ADMIN')
                .toList();

            return TabBarView(
              children: [
                _buildUserList(pendingUsers, true),
                _buildUserList(activeUsers, false),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildUserList(List<Map<String, dynamic>> users, bool isPending) {
    if (users.isEmpty) {
      return Center(
        child: Text(
          isPending ? 'Không có ai đang chờ duyệt.' : 'Chưa có nhân sự nào.',
          style: const TextStyle(color: Colors.grey),
        ),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: users.length,
      itemBuilder: (context, index) {
        final user = users[index];
        final name = user['full_name'] ?? 'Vô danh';
        final role = user['role'] ?? 'USER';

        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          child: ListTile(
            leading: CircleAvatar(
              backgroundColor: isPending
                  ? const Color(0xFFFEF2F2)
                  : const Color(0xFFEEF2FF),
              child: Icon(
                Icons.person,
                color: isPending ? Colors.red : Colors.blue,
              ),
            ),
            title: Text(
              name,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            subtitle: Text(isPending ? 'Vừa đăng ký' : 'Vai trò: $role'),
            trailing: FilledButton.tonal(
              onPressed: () => _showRolePicker(user['id'], role, name),
              child: Text(isPending ? 'Cấp quyền' : 'Sửa'),
            ),
          ),
        );
      },
    );
  }
}
