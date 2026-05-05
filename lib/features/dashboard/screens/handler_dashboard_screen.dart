import 'dart:async';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../ticket/screens/ticket_detail_screen.dart';

class HandlerDashboardScreen extends StatefulWidget {
  final Function(int)? onSwitchTab;
  const HandlerDashboardScreen({super.key, this.onSwitchTab});

  @override
  State<HandlerDashboardScreen> createState() => _HandlerDashboardScreenState();
}

class _HandlerDashboardScreenState extends State<HandlerDashboardScreen> {
  final supabase = Supabase.instance.client;
  String _userName = 'Đang tải...';
  String _roleDisplay = 'Đang tải...';
  bool _isLoading = true;
  String _currentDate = '';
  int _urgentCount = 0;
  List<Map<String, dynamic>> _assignedTickets = [];
  StreamSubscription<List<Map<String, dynamic>>>? _ticketStream;

  @override
  void initState() {
    super.initState();
    _formatCurrentDate();
    _loadUserProfile();
    _startRealtimeListener();
  }

  @override
  void dispose() {
    _ticketStream?.cancel();
    super.dispose();
  }

  // Hàm tải Tên và Chức vụ từ bảng profiles
  Future<void> _loadUserProfile() async {
    try {
      final userId = supabase.auth.currentUser!.id;
      final profileRes = await supabase
          .from('profiles')
          .select('full_name, role')
          .eq('id', userId)
          .maybeSingle();

      if (profileRes != null && mounted) {
        final roleDb =
            profileRes['role']?.toString().toUpperCase() ?? 'HANDLER';

        // Dịch Role sang tiếng Việt
        String roleVi = 'Kỹ thuật viên';
        if (roleDb == 'ADMIN') {
          roleVi = 'Quản trị viên';
        }
        if (roleDb == 'MANAGER') {
          roleVi = 'Quản lý';
        }
        if (roleDb == 'STAFF') {
          roleVi = 'Nhân viên';
        }

        setState(() {
          _userName = profileRes['full_name'] ?? 'Kỹ thuật viên';
          _roleDisplay = roleVi;
        });
      }
    } catch (e) {
      debugPrint('Lỗi lấy profile: $e');
    }
  }

  // Hàm tạo chuỗi ngày tháng tiếng Việt
  void _formatCurrentDate() {
    final now = DateTime.now();
    final weekdays = [
      'Thứ Hai',
      'Thứ Ba',
      'Thứ Tư',
      'Thứ Năm',
      'Thứ Sáu',
      'Thứ Bảy',
      'Chủ Nhật',
    ];
    final weekday = weekdays[now.weekday - 1];
    setState(() {
      _currentDate = '$weekday, ${now.day} tháng ${now.month}';
    });
  }

  // Lắng nghe dữ liệu Real-time cho Kỹ thuật viên
  void _startRealtimeListener() {
    final userId = supabase.auth.currentUser!.id;

    _ticketStream = supabase
        .from('tickets')
        .stream(primaryKey: ['id'])
        .eq('handler_id', userId)
        .listen((List<Map<String, dynamic>> data) {
          if (!mounted) return;

          // 1. LỌC DỮ LIỆU TRONG APP: Loại bỏ các phiếu đã hoàn thành
          final activeTickets = data
              .where((ticket) => ticket['status'] != 'CLOSED')
              .toList();

          // 2. Logic tính toán trọng số ưu tiên để sắp xếp
          int getPriorityWeight(String p) {
            if (p == 'URGENT') {
              return 4;
            }
            if (p == 'HIGH') {
              return 3;
            }
            if (p == 'MEDIUM') {
              return 2;
            }
            return 1; // LOW
          }

          // 3. Sắp xếp: Ưu tiên cao lên trước -> Sau đó mới đến thời gian tạo
          activeTickets.sort((a, b) {
            final pA = getPriorityWeight(a['priority'] ?? '');
            final pB = getPriorityWeight(b['priority'] ?? '');
            if (pA != pB) return pB.compareTo(pA); // Giảm dần theo mức ưu tiên

            final dateA = a['created_at'] ?? '';
            final dateB = b['created_at'] ?? '';
            return dateB.compareTo(
              dateA,
            ); // Cùng ưu tiên thì mới nhất lên trước
          });

          setState(() {
            _assignedTickets = activeTickets;
            _urgentCount = activeTickets
                .where(
                  (t) => t['priority'] == 'URGENT' || t['priority'] == 'HIGH',
                )
                .length;
            _isLoading = false;
          });
        });
  }

  // Hàm tính thời gian trôi qua
  String _timeAgo(String? dateString) {
    if (dateString == null) return 'Gần đây';
    final date = DateTime.parse(dateString);
    final diff = DateTime.now().difference(date);
    if (diff.inDays > 0) return '${diff.inDays} ngày trước';
    if (diff.inHours > 0) return '${diff.inHours}h trước';
    if (diff.inMinutes > 0) return '${diff.inMinutes}p trước';
    return 'Vừa xong';
  }

  // Hàm cập nhật trạng thái nhanh ngoài màn hình chính
  Future<void> _updateTicketStatus(String ticketId, String newStatus) async {
    try {
      await supabase
          .from('tickets')
          .update({'status': newStatus})
          .eq('id', ticketId);
      if (newStatus == 'CLOSED') {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Đã hoàn thành công việc!'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Lỗi: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFAFAFA),
      body: SafeArea(
        child: _isLoading
            ? const Center(
                child: CircularProgressIndicator(color: Color(0xFF2563EB)),
              )
            : SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(20.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // --- HEADER ---
                    Text(
                      _currentDate,
                      style: const TextStyle(
                        color: Color(0xFF6B7280),
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),

                    Text(
                      'Xin chào: $_userName',
                      style: const TextStyle(
                        color: Color(0xFF111827),
                        fontSize: 26,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -0.5,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      ' $_roleDisplay',
                      style: const TextStyle(
                        color: Color(0xFF6B7280),
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 24),

                    // --- BLUE CARD (VIỆC KHẨN CẤP) ---
                    _buildUrgentCard(),
                    const SizedBox(height: 32),

                    // --- TIÊU ĐỀ DANH SÁCH ---
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Việc được giao',
                          style: TextStyle(
                            color: Color(0xFF111827),
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          'Sắp xếp theo ưu tiên',
                          style: TextStyle(
                            color: Colors.grey.shade600,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // --- DANH SÁCH CÔNG VIỆC ---
                    if (_assignedTickets.isEmpty)
                      const Center(
                        child: Padding(
                          padding: EdgeInsets.symmetric(vertical: 40),
                          child: Text(
                            'Tuyệt vời! Bạn không có công việc nào đang tồn đọng.',
                            style: TextStyle(color: Colors.grey),
                          ),
                        ),
                      )
                    else
                      ..._assignedTickets.map((ticket) => _buildTaskCard(ticket)),

                    const SizedBox(height: 40),
                  ],
                ),
              ),
      ),
    );
  }

  // Xây dựng thẻ Xanh dương khổng lồ
  // Xây dựng thẻ Xanh dương khổng lồ (Thông minh)
  Widget _buildUrgentCard() {
    final hasUrgent = _urgentCount > 0;

    // Tìm phiếu khẩn cấp đầu tiên (nếu có) để mở nhanh
    Map<String, dynamic>? firstUrgentTicket;
    if (hasUrgent) {
      try {
        firstUrgentTicket = _assignedTickets.firstWhere(
          (t) => t['priority'] == 'URGENT' || t['priority'] == 'HIGH',
        );
      } catch (e) {
        firstUrgentTicket = null;
      }
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: const Color(0xFF1D4ED8), // Xanh dương đậm
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: hasUrgent
                ? const Color(0xFFEF4444).withAlpha((0.4*255).round()) // Tỏa hào quang đỏ nếu có việc gấp
                : const Color(0xFF1D4ED8).withAlpha((0.3*255).round()),
            blurRadius: hasUrgent ? 25 : 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: hasUrgent
                      ? const Color(0xFFEF4444)
                      : Colors.white.withAlpha((0.2*255).round()), // Icon đỏ báo động
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  hasUrgent
                      ? Icons.warning_rounded
                      : Icons.assignment_late_rounded,
                  color: Colors.white,
                  size: 24,
                ),
              ),
              const Icon(Icons.more_horiz, color: Colors.white54),
            ],
          ),
          const SizedBox(height: 24),
          Text(
            _urgentCount.toString().padLeft(2, '0'),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 48,
              fontWeight: FontWeight.bold,
              height: 1,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            hasUrgent
                ? 'Sự cố khẩn cấp đang chờ!'
                : 'Không có việc ưu tiên cao',
            style: TextStyle(
              color: Colors.white.withAlpha((0.8*255).round()),
              fontSize: 14,
            ),
          ),
          const SizedBox(height: 24),

          // Nút bấm thay đổi theo trạng thái
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: () {
                if (hasUrgent && firstUrgentTicket != null) {
                  // MỞ NGAY PHIẾU KHẨN CẤP
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) =>
                          TicketDetailScreen(ticket: firstUrgentTicket!),
                    ),
                  );
                  } else {
                    // KHÔNG CÓ VIỆC GẤP: Cập nhật lại danh sách hoặc hiển thị thông báo
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Hệ thống đang hoạt động ổn định!'),
                          backgroundColor: Colors.green,
                        ),
                      );
                    }
                  }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: hasUrgent
                    ? Colors.white
                    : Colors.white.withAlpha((0.15*255).round()),
                foregroundColor: hasUrgent
                    ? const Color(0xFFEF4444)
                    : Colors.white,
                elevation: hasUrgent ? 8 : 0,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (hasUrgent) const Icon(Icons.flash_on_rounded, size: 20),
                  if (hasUrgent) const SizedBox(width: 8),
                  Text(
                    hasUrgent ? 'XỬ LÝ NGAY' : 'Đang chờ việc mới',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      letterSpacing: hasUrgent ? 1.0 : 0,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Xây dựng Thẻ công việc chi tiết
  Widget _buildTaskCard(Map<String, dynamic> ticket) {
    final id = ticket['id'].toString();
    final shortId = id.substring(0, 8).toUpperCase();
    final title = ticket['title'] ?? 'Sự cố không xác định';
    final desc = ticket['description'] ?? 'Không có mô tả chi tiết.';
    final timeAgo = _timeAgo(ticket['created_at']);
    final status = ticket['status'] ?? 'OPEN';
    final priority = ticket['priority'] ?? 'MEDIUM';

    // Set màu sắc theo ưu tiên
    Color priorityColor = const Color(0xFF10B981);
    String priorityText = 'THẤP';
    if (priority == 'URGENT') {
      priorityColor = const Color(0xFFEF4444);
      priorityText = 'KHẨN CẤP';
    } else if (priority == 'HIGH') {
      priorityColor = const Color(0xFFF59E0B);
      priorityText = 'CAO';
    } else if (priority == 'MEDIUM') {
      priorityColor = const Color(0xFF3B82F6);
      priorityText = 'TRUNG BÌNH';
    }

    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => TicketDetailScreen(ticket: ticket)),
        );
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 20),
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withAlpha((0.03*255).round()),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Dòng 1: Badge ưu tiên và ID
            Row(
              children: [
                Text(
                  priorityText,
                  style: TextStyle(
                    color: priorityColor,
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.5,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '#QR-$shortId',
                  style: const TextStyle(
                    color: Color(0xFF9CA3AF),
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const Spacer(),
                const Icon(
                  Icons.chat_bubble_outline_rounded,
                  color: Color(0xFF111827),
                  size: 20,
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Dòng 2: Icon và Tiêu đề
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: priorityColor.withAlpha((0.1*255).round()),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.print_rounded,
                    color: priorityColor,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                      color: Color(0xFF111827),
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      height: 1.2,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Dòng 3: Thông tin phụ (Thời gian)
            Row(
              children: [
                const Icon(
                  Icons.access_time_rounded,
                  color: Color(0xFF6B7280),
                  size: 16,
                ),
                const SizedBox(width: 6),
                Text(
                  'Đã báo cáo $timeAgo',
                  style: const TextStyle(
                    color: Color(0xFF6B7280),
                    fontSize: 13,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Dòng 4: Khung mô tả xám
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFFF3F4F6),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                'Sự cố: $desc',
                style: const TextStyle(
                  color: Color(0xFF4B5563),
                  fontSize: 13,
                  height: 1.5,
                ),
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(height: 16),

            // Dòng 5: Các nút hành động nhanh
            Row(
              children: [
                // Nút Đang xử lý
                Expanded(
                  child: InkWell(
                    onTap: status == 'OPEN'
                        ? () => _updateTicketStatus(id, 'IN_PROGRESS')
                        : null,
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      decoration: BoxDecoration(
                        color: status == 'IN_PROGRESS'
                            ? const Color(0xFFA5F3E4)
                            : const Color(0xFFF3F4F6),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            status == 'IN_PROGRESS'
                                ? Icons.play_arrow_rounded
                                : Icons.play_circle_outline_rounded,
                            color: status == 'IN_PROGRESS'
                                ? const Color(0xFF0F766E)
                                : const Color(0xFF6B7280),
                            size: 18,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            status == 'IN_PROGRESS'
                                ? 'Đang xử lý'
                                : 'Bắt đầu xử lý',
                            style: TextStyle(
                              color: status == 'IN_PROGRESS'
                                  ? const Color(0xFF0F766E)
                                  : const Color(0xFF6B7280),
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),

                // Nút Hoàn thành
                Expanded(
                  child: InkWell(
                    onTap: status == 'IN_PROGRESS'
                        ? () => _updateTicketStatus(id, 'CLOSED')
                        : null,
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        border: Border.all(
                          color: status == 'IN_PROGRESS'
                              ? const Color(0xFF10B981)
                              : const Color(0xFFE5E7EB),
                        ),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.check_circle_rounded,
                            color: status == 'IN_PROGRESS'
                                ? const Color(0xFF10B981)
                                : const Color(0xFFD1D5DB),
                            size: 18,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'Hoàn thành',
                            style: TextStyle(
                              color: status == 'IN_PROGRESS'
                                  ? const Color(0xFF10B981)
                                  : const Color(0xFF9CA3AF),
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
