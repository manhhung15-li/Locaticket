import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class TeamListScreen extends StatefulWidget {
  const TeamListScreen({super.key});

  @override
  State<TeamListScreen> createState() => _TeamListScreenState();
}

class _TeamListScreenState extends State<TeamListScreen> {
  final supabase = Supabase.instance.client;
  bool _isLoading = true;
  List<Map<String, dynamic>> _teamMembers = [];

  @override
  void initState() {
    super.initState();
    _fetchTeamData();
  }

  Future<void> _fetchTeamData() async {
    setState(() => _isLoading = true);
    try {
      // 1. LẤY WORKSPACE_ID CỦA MANAGER HIỆN TẠI
      final userId = supabase.auth.currentUser!.id;
      final currentUserProfile = await supabase
          .from('profiles')
          .select('workspace_id')
          .eq('id', userId)
          .maybeSingle();

      final currentWorkspaceId = currentUserProfile?['workspace_id'];

      // Bảo vệ: Nếu Manager chưa thuộc công ty nào thì nghỉ chơi luôn
      if (currentWorkspaceId == null) {
        if (mounted) setState(() => _isLoading = false);
        return;
      }

      // 2. LẤY DANH SÁCH THỢ (BẮT BUỘC KÈM .eq('workspace_id'))
      final profilesResponse = await supabase
          .from('profiles')
          .select('id, full_name, avatar_url')
          .eq('role', 'HANDLER')
          .eq(
            'workspace_id',
            currentWorkspaceId,
          ) // Lọc thợ của đúng công ty này
          .eq('is_active', true); // Chỉ lấy thợ đã được duyệt (nếu cần)

      // 3. LẤY DANH SÁCH PHIẾU ĐỂ ĐẾM (BẮT BUỘC KÈM .eq('workspace_id'))
      final ticketsResponse = await supabase
          .from('tickets')
          .select('handler_id, status')
          .eq('workspace_id', currentWorkspaceId) // Lọc vé của đúng công ty này
          .inFilter('status', ['IN_PROGRESS', 'PENDING']);

      List<Map<String, dynamic>> enrichedTeam = [];

      for (var user in profilesResponse) {
        final activeCount = ticketsResponse
            .where((t) => t['handler_id'] == user['id'])
            .length;

        enrichedTeam.add({...user, 'active_count': activeCount});
      }

      enrichedTeam.sort(
        (a, b) =>
            (a['active_count'] as int).compareTo(b['active_count'] as int),
      );

      setState(() {
        _teamMembers = enrichedTeam;
      });
    } catch (e) {
      debugPrint('Lỗi tải danh sách đội ngũ: $e');
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF9FAFB),
      appBar: AppBar(
        title: const Text(
          'Đội ngũ Kỹ thuật viên',
          style: TextStyle(
            color: Colors.black,
            fontWeight: FontWeight.bold,
            fontSize: 18,
          ),
        ),
        backgroundColor: Colors.white,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.black),
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(color: Color(0xFF2563EB)),
            )
          : _teamMembers.isEmpty
          ? const Center(
              child: Text(
                'Không có kỹ thuật viên nào trong hệ thống.',
                style: TextStyle(color: Colors.grey),
              ),
            )
          : RefreshIndicator(
              onRefresh: _fetchTeamData,
              color: const Color(0xFF2563EB),
              child: ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: _teamMembers.length,
                itemBuilder: (context, index) {
                  final member = _teamMembers[index];
                  final name = member['full_name'] ?? 'Vô danh';
                  final avatar = member['avatar_url'] ?? '';
                  final int activeCount = member['active_count'];

                  return Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: Colors.grey.shade200),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withAlpha((0.02 * 255).round()),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        // --- AVATAR ---
                        Stack(
                          alignment: Alignment.bottomRight,
                          children: [
                            CircleAvatar(
                              radius: 24,
                              backgroundColor: const Color(0xFFEFF6FF),
                              backgroundImage: avatar.isNotEmpty
                                  ? NetworkImage(avatar)
                                  : null,
                              child: avatar.isEmpty
                                  ? Text(
                                      name[0].toUpperCase(),
                                      style: const TextStyle(
                                        fontSize: 18,
                                        fontWeight: FontWeight.bold,
                                        color: Color(0xFF2563EB),
                                      ),
                                    )
                                  : null,
                            ),
                            Container(
                              width: 12,
                              height: 12,
                              decoration: BoxDecoration(
                                color: const Color(0xFF10B981),
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: Colors.white,
                                  width: 2,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(width: 16),

                        // --- THÔNG TIN TÊN ---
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
                              const Text(
                                'Kỹ thuật viên',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: Color(0xFF6B7280),
                                ),
                              ),
                            ],
                          ),
                        ),

                        // --- BADGE SỐ VÉ ĐANG CẦM CỰC KỲ TRỰC QUAN ---
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: activeCount > 0
                                ? const Color(0xFFEEF2FF)
                                : const Color(0xFFF3F4F6),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Column(
                            children: [
                              Text(
                                activeCount.toString(),
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w900,
                                  color: activeCount > 0
                                      ? const Color(0xFF2563EB)
                                      : const Color(0xFF9CA3AF),
                                ),
                              ),
                              Text(
                                'phiếu',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                  color: activeCount > 0
                                      ? const Color(0xFF2563EB)
                                      : const Color(0xFF9CA3AF),
                                ),
                              ),
                            ],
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
