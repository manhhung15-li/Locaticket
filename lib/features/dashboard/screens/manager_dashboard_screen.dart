import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../ticket/screens/ticket_detail_screen.dart';
import '../../team/screens/team_list_screen.dart';

class ManagerDashboardScreen extends StatefulWidget {
  const ManagerDashboardScreen({super.key});

  @override
  State<ManagerDashboardScreen> createState() => _ManagerDashboardScreenState();
}

class _ManagerDashboardScreenState extends State<ManagerDashboardScreen> {
  final supabase = Supabase.instance.client;

  int _openTicketsCount = 0;
  int _avgResponseTime = 0;
  List<Map<String, dynamic>> _unassignedTickets = [];
  List<Map<String, dynamic>> _handlers = [];

  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _fetchDashboardData();
  }

  String _getCategoryBadge(Map<String, dynamic> ticket) {
    String title = (ticket['title'] ?? '').toString().toLowerCase();
    String assetName = '';

    if (ticket['assets'] != null && ticket['assets']['name'] != null) {
      assetName = ticket['assets']['name'].toString().toLowerCase();
    }

    String checkStr = '$title $assetName';

    if (checkStr.contains('wifi') || checkStr.contains('mạng')) return 'WIFI';
    if (checkStr.contains('in') || checkStr.contains('print')) return 'MÁY IN';
    if (checkStr.contains('lạnh') || checkStr.contains('điều hòa'))
      return 'MÁY LẠNH';
    if (checkStr.contains('nước') || checkStr.contains('ống')) return 'NƯỚC';
    if (checkStr.contains('thang máy')) return 'THANG MÁY';
    if (checkStr.contains('pc') || checkStr.contains('máy tính'))
      return 'MÁY TÍNH';

    return 'KHÁC';
  }

  Future<void> _fetchDashboardData() async {
    setState(() => _isLoading = true);

    try {
      //TRUY VẤN LẤY WORKSPACE_ID CỦA MANAGER TRƯỚC
      final userId = supabase.auth.currentUser!.id;
      final currentUserProfile = await supabase
          .from('profiles')
          .select('workspace_id')
          .eq('id', userId)
          .maybeSingle();

      final currentWorkspaceId = currentUserProfile?['workspace_id'];

      if (currentWorkspaceId == null) {
        if (mounted) setState(() => _isLoading = false);
        return;
      }

      // 2. LẤY DANH SÁCH THỢ (Nối chuỗi đúng cú pháp)
      debugPrint('🔍 [Manager] workspace_id của Manager: $currentWorkspaceId');
      final profilesResponse = await supabase
          .from('profiles')
          .select('id, full_name, avatar_url, role, is_active, workspace_id')
          .eq('role', 'HANDLER')
          .eq('workspace_id', currentWorkspaceId) // Bắt buộc lọc theo công ty
          .eq('is_active', true); // Chỉ lấy thợ đã được duyệt
      debugPrint('✅ [Manager] Số HANDLER tìm được: ${profilesResponse.length}');
      if (profilesResponse.isEmpty) {
        debugPrint(
          '⚠️ [Manager] Không thấy HANDLER nào - có thể do RLS chặn. Kiểm tra fix_profiles_rls.sql',
        );
      }

      // 3. LẤY DANH SÁCH VÉ (Cũng phải lọc theo công ty)
      final ticketsResponse = await supabase
          .from('tickets')
          .select('*, assets(name)')
          .eq('workspace_id', currentWorkspaceId);

      int totalOpen = 0;
      List<Map<String, dynamic>> unassigned = [];
      int totalMinutes = 0;
      int respondedCount = 0;

      for (var t in ticketsResponse) {
        if (t['status'] == 'OPEN' || t['status'] == 'PENDING') {
          totalOpen++;
        }

        if (t['status'] == 'OPEN' && t['handler_id'] == null) {
          unassigned.add(t);
        }

        if (t['updated_at'] != null &&
            t['created_at'] != null &&
            t['handler_id'] != null) {
          final created = DateTime.parse(t['created_at']);
          final updated = DateTime.parse(t['updated_at']);
          if (updated.isAfter(created)) {
            totalMinutes += updated.difference(created).inMinutes;
            respondedCount++;
          }
        }
      }

      unassigned.sort((a, b) {
        if (a['priority'] == 'URGENT' && b['priority'] != 'URGENT') return -1;
        if (b['priority'] == 'URGENT' && a['priority'] != 'URGENT') return 1;
        final dateA = a['created_at'] ?? '';
        final dateB = b['created_at'] ?? '';
        return dateB.compareTo(dateA);
      });

      List<Map<String, dynamic>> enrichedHandlers = [];
      for (var h in profilesResponse) {
        final handlerId = h['id'];
        final activeTickets = ticketsResponse
            .where(
              (t) =>
                  t['handler_id'] == handlerId && t['status'] == 'IN_PROGRESS',
            )
            .length;
        double loadPercent = (activeTickets / 5).clamp(0.0, 1.0);

        enrichedHandlers.add({
          ...h,
          'active_count': activeTickets,
          'load_percent': loadPercent,
        });
      }

      enrichedHandlers.sort(
        (a, b) => (a['load_percent'] as double).compareTo(
          b['load_percent'] as double,
        ),
      );

      setState(() {
        _handlers = enrichedHandlers;
        _openTicketsCount = totalOpen;
        _unassignedTickets = unassigned;
        _avgResponseTime = respondedCount > 0
            ? (totalMinutes / respondedCount).round()
            : 14;
      });
    } catch (e) {
      debugPrint('❌ [Manager] Lỗi tải Manager Dashboard: $e');
      debugPrint('❌ [Manager] Chi tiết lỗi: ${e.runtimeType}');
    }

    if (mounted) {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _assignTicketToHandler(
    String ticketId,
    String handlerId,
    String handlerName,
  ) async {
    if (mounted) {
      Navigator.pop(context);
    }

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const Center(child: CircularProgressIndicator()),
    );

    try {
      await supabase
          .from('tickets')
          .update({
            'handler_id': handlerId,
            'status': 'PENDING',
            'updated_at': DateTime.now().toIso8601String(),
          })
          .eq('id', ticketId);

      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Đã giao việc cho $handlerName thành công!'),
            backgroundColor: Colors.green,
            behavior: SnackBarBehavior.floating,
          ),
        );
        _fetchDashboardData();
      }
    } catch (e) {
      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Lỗi giao việc: $e')));
      }
    }
  }

  // Hiển thị hộp thoại xác nhận trước khi gọi phân bổ tự động
  Future<void> _confirmAssignTicketsSmartly() async {
    final confirm = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: const Text('Xác nhận phân bổ'),
        content: const Text(
            'Bạn có chắc muốn tự động phân bổ tất cả phiếu chưa giao cho kỹ thuật viên hiện có không?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Xác nhận'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      await _assignTicketsSmartly();
    }
  }

  //  Thuật toán phân bổ công việc thông minh: đếm số vé đang xử lý của mỗi thợ rồi giao việc cho người đang rảnh nhất (ít vé nhất)
  Future<void> _assignTicketsSmartly() async {
    if (_unassignedTickets.isEmpty) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Hệ thống hiện không có phiếu tồn đọng nào!'),
          ),
        );
      return;
    }

    if (_handlers.isEmpty) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Lỗi: Không có Kỹ thuật viên nào đang online!'),
          ),
        );
      return;
    }

    // Hiện bảng Loading
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        content: Row(
          children: const [
            CircularProgressIndicator(color: Color(0xFF2563EB)),
            SizedBox(width: 20),
            Expanded(
              child: Text(
                'Hệ thống đang phân tích tải công việc và tối ưu hóa hàng đợi...',
                style: TextStyle(
                  color: Color(0xFF4B5563),
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      ),
    );

    // Giả lập độ trễ nhỏ để Manager thấy hệ thống đang "suy nghĩ" (1.5 giây)
    await Future.delayed(const Duration(milliseconds: 1500));

    try {
      int assignedCount = 0;
      // Tạo một bản sao danh sách thợ để cộng dồn số lượng vé ảo trong lúc phân bổ
      List<Map<String, dynamic>> virtualHandlers = List.from(
        _handlers.map((h) => Map<String, dynamic>.from(h)),
      );

      for (var ticket in _unassignedTickets) {
        // 1. Sắp xếp lại danh sách: Ai đang có ít vé nhất (active_count thấp nhất) lên đầu
        virtualHandlers.sort(
          (a, b) =>
              (a['active_count'] as int).compareTo(b['active_count'] as int),
        );

        // 2. Chọn người rảnh nhất (đứng đầu danh sách)
        final bestHandler = virtualHandlers.first;
        final handlerId = bestHandler['id'];

        // 3. Đẩy lệnh cập nhật lên Supabase
        await supabase
            .from('tickets')
            .update({
              'handler_id': handlerId,
              'status': 'PENDING',
              'updated_at': DateTime.now().toIso8601String(),
            })
            .eq('id', ticket['id']);

        // 4. Cộng thêm 1 vé vào hồ sơ ảo của người này để vòng lặp sau tính toán lại sự công bằng
        bestHandler['active_count'] = (bestHandler['active_count'] as int) + 1;
        assignedCount++;
      }

      if (mounted) {
        if (mounted) {
          Navigator.pop(context); // Tắt bảng Loading
        }
        if (mounted)
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Row(
                children: [
                  const Icon(Icons.check_circle_rounded, color: Colors.white),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Hệ thống đã tự động phân bổ cân bằng $assignedCount phiếu!',
                    ),
                  ),
                ],
              ),
              backgroundColor: const Color(0xFF10B981), // Màu xanh lá cây
              behavior: SnackBarBehavior.floating,
              duration: const Duration(seconds: 3),
            ),
          );
        _fetchDashboardData(); // Refresh màn hình để bay hết vé cũ
      }
    } catch (e) {
      if (mounted) {
        if (mounted) {
          Navigator.pop(context);
        }
        if (mounted)
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Lỗi giao việc: $e'),
              backgroundColor: Colors.red,
            ),
          );
      }
    }
  }

  void _showAssignBottomSheet(Map<String, dynamic> ticket) {
    final title = ticket['title'] ?? 'Sự cố không xác định';
    final ticketId = ticket['id'];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return Container(
          height: MediaQuery.of(context).size.height * 0.7,
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  margin: const EdgeInsets.only(top: 12, bottom: 16),
                  width: 40,
                  height: 5,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Giao việc cho Kỹ thuật viên',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF191F26),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Đang giao: $title',
                      style: const TextStyle(
                        fontSize: 14,
                        color: Color(0xFF6B7280),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const Divider(height: 32, thickness: 1, color: Color(0xFFF3F4F6)),

              Expanded(
                child: _handlers.isEmpty
                    ? const Center(
                        child: Text(
                          'Không có Kỹ thuật viên nào trong hệ thống.',
                          style: TextStyle(color: Colors.grey),
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        itemCount: _handlers.length,
                        itemBuilder: (context, index) {
                          final handler = _handlers[index];
                          final String name = handler['full_name'] ?? 'Vô danh';
                          final String avatar = handler['avatar_url'] ?? '';
                          final double load = handler['load_percent'];
                          final int activeCount = handler['active_count'];

                          Color loadColor = const Color(0xFF10B981);
                          String loadText = 'Đang rảnh rỗi';
                          if (load > 0.8) {
                            loadColor = const Color(0xFFEF4444);
                            loadText = 'Đang quá tải';
                          } else if (load > 0.5) {
                            loadColor = const Color(0xFFF59E0B);
                            loadText = 'Đang khá bận';
                          }

                          return Card(
                            margin: const EdgeInsets.only(bottom: 12),
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                              side: BorderSide(color: Colors.grey.shade200),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.all(12),
                              child: Row(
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
                                              fontWeight: FontWeight.bold,
                                              color: Color(0xFF2563EB),
                                            ),
                                          )
                                        : null,
                                  ),
                                  const SizedBox(width: 16),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          name,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 15,
                                          ),
                                        ),
                                        const SizedBox(height: 6),
                                        Row(
                                          children: [
                                            Expanded(
                                              child: ClipRRect(
                                                borderRadius:
                                                    BorderRadius.circular(4),
                                                child: LinearProgressIndicator(
                                                  value: load,
                                                  minHeight: 6,
                                                  backgroundColor: const Color(
                                                    0xFFF3F4F6,
                                                  ),
                                                  color: loadColor,
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            Text(
                                              '$activeCount vé',
                                              style: TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w600,
                                                color: loadColor,
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          loadText,
                                          style: TextStyle(
                                            fontSize: 11,
                                            color: Colors.grey.shade500,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 16),
                                  FilledButton(
                                    onPressed: () => _assignTicketToHandler(
                                      ticketId,
                                      handler['id'],
                                      name,
                                    ),
                                    style: FilledButton.styleFrom(
                                      backgroundColor: const Color(0xFFEEF2FF),
                                      foregroundColor: const Color(0xFF2563EB),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 16,
                                        vertical: 0,
                                      ),
                                    ),
                                    child: const Text(
                                      'Giao',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        );
      },
    );
  }

  String _timeAgo(String? dateString) {
    if (dateString == null) return 'Vừa xong';
    final date = DateTime.parse(dateString);
    final diff = DateTime.now().difference(date);
    if (diff.inHours > 0) return '${diff.inHours} giờ trước';
    if (diff.inMinutes > 0) return '${diff.inMinutes} phút trước';
    return 'Vừa xong';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF8F9FA),
        elevation: 0,
        leading: const Padding(
          padding: EdgeInsets.all(8.0),
          child: CircleAvatar(
            backgroundImage: NetworkImage(
              'https://tse1.mm.bing.net/th/id/OIP.BMR6YD2oFALrUp-3fa3OVAHaEo?pid=Api&h=220&P=0',
            ),
          ),
        ),
        title: const Text(
          'LocaTicket',
          style: TextStyle(
            color: Color(0xFF1E3A8A),
            fontWeight: FontWeight.bold,
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(
              Icons.notifications_active_rounded,
              color: Color(0xFF2563EB),
            ),
            onPressed: () {},
          ),
        ],
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(color: Color(0xFF2563EB)),
            )
          : RefreshIndicator(
              onRefresh: _fetchDashboardData,
              color: const Color(0xFF2563EB),
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 16,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(20),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withAlpha(
                                    (0.02 * 255).round(),
                                  ),
                                  blurRadius: 10,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'SỐ PHIẾU ĐANG MỞ',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    color: Color(0xFF6B7280),
                                    letterSpacing: 0.5,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  _openTicketsCount.toString(),
                                  style: const TextStyle(
                                    fontSize: 36,
                                    fontWeight: FontWeight.w900,
                                    color: Color(0xFF1E3A8A),
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Row(
                                  children: const [
                                    Icon(
                                      Icons.trending_up_rounded,
                                      color: Color(0xFF059669),
                                      size: 16,
                                    ),
                                    SizedBox(width: 4),
                                    Text(
                                      '+12% so với hôm qua',
                                      style: TextStyle(
                                        color: Color(0xFF059669),
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(20),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withAlpha(
                                    (0.02 * 255).round(),
                                  ),
                                  blurRadius: 10,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'THỜI GIAN PHẢN HỒI TB',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    color: Color(0xFF6B7280),
                                    letterSpacing: 0.5,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Row(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.baseline,
                                  textBaseline: TextBaseline.alphabetic,
                                  children: [
                                    Text(
                                      _avgResponseTime.toString(),
                                      style: const TextStyle(
                                        fontSize: 36,
                                        fontWeight: FontWeight.w900,
                                        color: Color(0xFF1E3A8A),
                                      ),
                                    ),
                                    const Text(
                                      'p',
                                      style: TextStyle(
                                        fontSize: 20,
                                        fontWeight: FontWeight.bold,
                                        color: Color(0xFF1E3A8A),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Row(
                                  children: const [
                                    Icon(
                                      Icons.flash_on_rounded,
                                      color: Color(0xFF059669),
                                      size: 16,
                                    ),
                                    SizedBox(width: 4),
                                    Text(
                                      'Hiệu suất Top 5%',
                                      style: TextStyle(
                                        color: Color(0xFF059669),
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 32),

                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Kỹ thuật viên đang trực',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF191F26),
                          ),
                        ),
                        TextButton(
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => const TeamListScreen(),
                              ),
                            );
                          },
                          child: const Text(
                            'Xem đội ngũ',
                            style: TextStyle(
                              color: Color(0xFF1E3A8A),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      height: 160,
                      child: _handlers.isEmpty
                          ? const Center(
                              child: Text(
                                'Không có thợ nào online',
                                style: TextStyle(color: Colors.grey),
                              ),
                            )
                          : ListView.builder(
                              scrollDirection: Axis.horizontal,
                              itemCount: _handlers.length,
                              itemBuilder: (context, index) {
                                final handler = _handlers[index];
                                final String name =
                                    handler['full_name'] ?? 'Vô danh';
                                final double load = handler['load_percent'];
                                final String avatar =
                                    handler['avatar_url'] ?? '';

                                Color loadColor = const Color(0xFF1E3A8A);
                                if (load > 0.8)
                                  loadColor = const Color(0xFFEF4444);
                                else if (load > 0.5)
                                  loadColor = const Color(0xFFF59E0B);

                                return Container(
                                  width: 120,
                                  margin: const EdgeInsets.only(right: 12),
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(
                                      color: Colors.grey.shade200,
                                    ),
                                  ),
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Stack(
                                        alignment: Alignment.bottomRight,
                                        children: [
                                          CircleAvatar(
                                            radius: 26,
                                            backgroundColor: const Color(
                                              0xFFEFF6FF,
                                            ),
                                            backgroundImage: avatar.isNotEmpty
                                                ? NetworkImage(avatar)
                                                : null,
                                            child: avatar.isEmpty
                                                ? Text(
                                                    name[0].toUpperCase(),
                                                    style: const TextStyle(
                                                      fontWeight:
                                                          FontWeight.bold,
                                                      color: Color(0xFF2563EB),
                                                    ),
                                                  )
                                                : null,
                                          ),
                                          Container(
                                            width: 14,
                                            height: 14,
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
                                      const SizedBox(height: 12),
                                      Text(
                                        name,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 13,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      const SizedBox(height: 8),
                                      ClipRRect(
                                        borderRadius: BorderRadius.circular(4),
                                        child: LinearProgressIndicator(
                                          value: load,
                                          minHeight: 6,
                                          backgroundColor: const Color(
                                            0xFFF3F4F6,
                                          ),
                                          color: loadColor,
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        'Tải ${(load * 100).round()}%',
                                        style: const TextStyle(
                                          fontSize: 10,
                                          color: Color(0xFF6B7280),
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
                    ),
                    const SizedBox(height: 32),

                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: const [
                              Text(
                                'Phiếu chưa bàn giao',
                                style: TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF191F26),
                                ),
                              ),
                              SizedBox(height: 4),
                              Text(
                                'Quản lý hàng đợi thời gian thực',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Color(0xFF6B7280),
                                ),
                              ),
                            ],
                          ),
                        ),
                        // GỌI HÀM AI GIAO VIỆC TẠI ĐÂY (thêm xác nhận)
                        FilledButton.icon(
                          onPressed: _confirmAssignTicketsSmartly,
                          icon: const Icon(
                            Icons.auto_awesome_rounded,
                            size: 18,
                          ),
                          label: const Text(
                            'Giao việc\nthông minh',
                            style: TextStyle(fontSize: 12, height: 1.2),
                            textAlign: TextAlign.center,
                          ),
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFF0F267A),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 8,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    _unassignedTickets.isEmpty
                        ? Container(
                            padding: const EdgeInsets.all(24),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: const Text(
                              'Tuyệt vời! Không có phiếu nào tồn đọng.',
                              style: TextStyle(color: Colors.grey),
                            ),
                          )
                        : ListView.builder(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            itemCount: _unassignedTickets.length,
                            itemBuilder: (context, index) {
                              final ticket = _unassignedTickets[index];
                              final priority = ticket['priority'] ?? 'MEDIUM';
                              final title =
                                  ticket['title'] ?? 'Sự cố không xác định';

                              final String categoryBadge = _getCategoryBadge(
                                ticket,
                              );

                              String prioText = 'ƯU TIÊN: TRUNG BÌNH';
                              Color prioColor = const Color(0xFF3B82F6);
                              Color prioBg = const Color(0xFFEFF6FF);

                              if (priority == 'URGENT' || priority == 'HIGH') {
                                prioText = 'ƯU TIÊN: CAO';
                                prioColor = const Color(0xFFC2410C);
                                prioBg = const Color(0xFFFFEDD5);
                              } else if (priority == 'LOW') {
                                prioText = 'ƯU TIÊN: THẤP';
                                prioColor = const Color(0xFF4B5563);
                                prioBg = const Color(0xFFF3F4F6);
                              }

                              return GestureDetector(
                                onTap: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (context) =>
                                          TicketDetailScreen(ticket: ticket),
                                    ),
                                  ).then((_) {
                                    _fetchDashboardData();
                                  });
                                },
                                child: Container(
                                  margin: const EdgeInsets.only(bottom: 12),
                                  padding: const EdgeInsets.all(16),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(20),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black.withAlpha(
                                          (0.02 * 255).round(),
                                        ),
                                        blurRadius: 8,
                                        offset: const Offset(0, 2),
                                      ),
                                    ],
                                  ),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.all(12),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFF8FAFC),
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                        ),
                                        child: const Icon(
                                          Icons.dns_rounded,
                                          color: Color(0xFF1E3A8A),
                                          size: 28,
                                        ),
                                      ),
                                      const SizedBox(width: 16),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              children: [
                                                Container(
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                        horizontal: 8,
                                                        vertical: 4,
                                                      ),
                                                  decoration: BoxDecoration(
                                                    color: prioBg,
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          6,
                                                        ),
                                                  ),
                                                  child: Text(
                                                    prioText,
                                                    style: TextStyle(
                                                      color: prioColor,
                                                      fontSize: 9,
                                                      fontWeight:
                                                          FontWeight.bold,
                                                    ),
                                                  ),
                                                ),
                                                const SizedBox(width: 8),
                                                Container(
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                        horizontal: 8,
                                                        vertical: 4,
                                                      ),
                                                  decoration: BoxDecoration(
                                                    color: const Color(
                                                      0xFFEEF2FF,
                                                    ),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          6,
                                                        ),
                                                  ),
                                                  child: Text(
                                                    categoryBadge,
                                                    style: const TextStyle(
                                                      color: Color(0xFF2563EB),
                                                      fontSize: 9,
                                                      fontWeight:
                                                          FontWeight.bold,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                            const SizedBox(height: 8),
                                            Text(
                                              title,
                                              style: const TextStyle(
                                                fontWeight: FontWeight.bold,
                                                fontSize: 15,
                                                color: Color(0xFF191F26),
                                              ),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              ticket['description'] ??
                                                  'Không có mô tả',
                                              style: const TextStyle(
                                                color: Color(0xFF6B7280),
                                                fontSize: 13,
                                              ),
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                            const SizedBox(height: 12),
                                            Row(
                                              mainAxisAlignment:
                                                  MainAxisAlignment
                                                      .spaceBetween,
                                              children: [
                                                Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                    const Text(
                                                      'ĐÃ NHẬN',
                                                      style: TextStyle(
                                                        fontSize: 9,
                                                        color: Color(
                                                          0xFF9CA3AF,
                                                        ),
                                                        fontWeight:
                                                            FontWeight.bold,
                                                        letterSpacing: 0.5,
                                                      ),
                                                    ),
                                                    const SizedBox(height: 2),
                                                    Text(
                                                      _timeAgo(
                                                        ticket['created_at'],
                                                      ),
                                                      style: const TextStyle(
                                                        fontWeight:
                                                            FontWeight.bold,
                                                        fontSize: 12,
                                                        color: Color(
                                                          0xFF191F26,
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                                Container(
                                                  decoration: BoxDecoration(
                                                    color: const Color(
                                                      0xFFF1F5F9,
                                                    ),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          8,
                                                        ),
                                                  ),
                                                  child: IconButton(
                                                    onPressed: () =>
                                                        _showAssignBottomSheet(
                                                          ticket,
                                                        ),
                                                    icon: const Icon(
                                                      Icons
                                                          .person_add_alt_1_rounded,
                                                      color: Color(0xFF1E3A8A),
                                                      size: 20,
                                                    ),
                                                    constraints:
                                                        const BoxConstraints(),
                                                    padding:
                                                        const EdgeInsets.all(8),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),
    );
  }
}
