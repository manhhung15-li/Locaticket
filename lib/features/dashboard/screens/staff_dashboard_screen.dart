import 'dart:async';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../ticket/screens/qr_scanner_screen.dart';
import '../../ticket/screens/create_ticket_screen.dart';
import '../../ticket/screens/ticket_detail_screen.dart';

class StaffDashboardScreen extends StatefulWidget {
  final Function(int)? onSwitchTab;

  const StaffDashboardScreen({super.key, this.onSwitchTab});

  @override
  State<StaffDashboardScreen> createState() => _StaffDashboardScreenState();
}

class _StaffDashboardScreenState extends State<StaffDashboardScreen> {
  final supabase = Supabase.instance.client;

  bool _isLoading = true;
  String _userName = 'Nhân viên';
  int _todayTicketCount = 0;
  List<dynamic> _recentTickets = [];

  // Ống nghe dữ liệu Real-time
  StreamSubscription<List<Map<String, dynamic>>>? _ticketStream;

  @override
  void initState() {
    super.initState();
    _loadProfileAndStartRealtime();
  }

  @override
  void dispose() {
    // Rất quan trọng: Tắt ống nghe khi thoát màn hình để không tốn RAM
    _ticketStream?.cancel();
    super.dispose();
  }

  Future<void> _loadProfileAndStartRealtime() async {
    final userId = supabase.auth.currentUser!.id;

    // 1. Lấy tên nhân viên (Chỉ cần lấy 1 lần)
    try {
      final profileRes = await supabase
          .from('profiles')
          .select('full_name')
          .eq('id', userId)
          .maybeSingle();

      if (profileRes != null && profileRes['full_name'] != null && mounted) {
        setState(() => _userName = profileRes['full_name']);
      }
    } catch (e) {
      debugPrint('Lỗi lấy profile: $e');
    }

    // 2. BẬT TÍNH NĂNG REAL-TIME (Luôn luôn lắng nghe DB)
    _ticketStream = supabase
        .from('tickets')
        .stream(primaryKey: ['id'])
        .eq('created_by', userId)
        .listen((List<Map<String, dynamic>> ticketsData) {
          if (!mounted) return;

          // Sắp xếp phiếu mới nhất lên trên cùng
          ticketsData.sort((a, b) {
            final dateA = a['created_at'] ?? '';
            final dateB = b['created_at'] ?? '';
            return dateB.compareTo(dateA); // Sắp xếp giảm dần
          });

          // Tính mốc thời gian bắt đầu của ngày hôm nay (0h00)
          final now = DateTime.now();
          final startOfDay = DateTime(now.year, now.month, now.day);

          setState(() {
            // Lấy 4 phiếu gần nhất để hiển thị ra ngoài
            _recentTickets = ticketsData.take(4).toList();

            // Đếm số phiếu tạo hôm nay
            _todayTicketCount = ticketsData.where((t) {
              if (t['created_at'] == null) return false;
              final createdAt = DateTime.parse(t['created_at']);
              return createdAt.isAfter(startOfDay) ||
                  createdAt.isAtSameMomentAs(startOfDay);
            }).length;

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

  // Dù đã có Real-time nhưng ta vẫn giữ thao tác vuốt làm mới cho người dùng có cảm giác quen thuộc
  Future<void> _manualRefresh() async {
    await Future.delayed(const Duration(milliseconds: 800));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFBFCFF),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _manualRefresh,
          color: const Color(0xFF1D4ED8),
          child: _isLoading
              ? const Center(
                  child: CircularProgressIndicator(color: Color(0xFF1D4ED8)),
                )
              : SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(24.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildHeader(),
                      const SizedBox(height: 32),

                      _buildQRButton(),
                      const SizedBox(height: 24),

                      _buildActionCards(),
                      const SizedBox(height: 32),

                      _buildRecentTicketsList(),
                      const SizedBox(height: 20),
                    ],
                  ),
                ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Chào mừng trở lại,',
                style: TextStyle(
                  color: Color(0xFF6B7280),
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                _userName,
                style: const TextStyle(
                  color: Color(0xFF111827),
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.5,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
        Stack(
          children: [
            IconButton(
              icon: const Icon(
                Icons.notifications_rounded,
                color: Color(0xFF374151),
                size: 28,
              ),
              onPressed: () {},
            ),
            Positioned(
              right: 12,
              top: 12,
              child: Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: const Color(0xFFEF4444),
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 2),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildQRButton() {
    return InkWell(
      onTap: () {
        // [ĐÃ LIÊN KẾT] Chuyển sang màn hình Quét QR (Không cần .then nữa vì đã có Real-time lo liệu)
        Navigator.push(
          context,
          MaterialPageRoute(builder: (context) => const QRScannerScreen()),
        );
      },
      borderRadius: BorderRadius.circular(28),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 40),
        decoration: BoxDecoration(
          color: const Color(0xFF1546A0),
          borderRadius: BorderRadius.circular(28),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF1546A0).withAlpha((0.3*255).round()),
              blurRadius: 20,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white.withAlpha((0.1*255).round()),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.qr_code_scanner_rounded,
                size: 48,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              'Quét mã QR',
              style: TextStyle(
                color: Colors.white,
                fontSize: 22,
                fontWeight: FontWeight.bold,
                letterSpacing: 0.5,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Báo lỗi thiết bị tức thì',
              style: TextStyle(
                color: Colors.white.withAlpha((0.8*255).round()),
                fontSize: 14,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActionCards() {
    return Row(
      children: [
        Expanded(
          child: _buildSmallCard(
            icon: Icons.warning_rounded,
            iconBgColor: const Color(0xFFA5F3E4),
            iconColor: const Color(0xFF0F766E),
            title: 'BÁO LỖI',
            subtitle: 'Nhập thủ công',
            onTap: () {
              // [ĐÃ LIÊN KẾT] Chuyển sang màn hình Nhập tay/AI
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const CreateTicketScreen(assetId: ''),
                ),
              );
            },
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: _buildSmallCard(
            icon: Icons.history_rounded,
            iconBgColor: const Color(0xFFFFE4D6),
            iconColor: const Color(0xFF9A3412),
            title: 'TỔNG HÔM NAY',
            subtitle: '$_todayTicketCount Phiếu',
            onTap: () {
              if (widget.onSwitchTab != null) {
                widget.onSwitchTab!(1);
              }
            },
          ),
        ),
      ],
    );
  }

  Widget _buildSmallCard({
    required IconData icon,
    required Color iconBgColor,
    required Color iconColor,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: const Color(0xFFF3F4F6).withAlpha((0.5*255).round()),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: iconBgColor,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: iconColor, size: 20),
            ),
            const SizedBox(height: 16),
            Text(
              title,
              style: const TextStyle(
                color: Color(0xFF6B7280),
                fontSize: 11,
                fontWeight: FontWeight.bold,
                letterSpacing: 0.5,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              style: const TextStyle(
                color: Color(0xFF111827),
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRecentTicketsList() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'Phiếu gần đây của tôi',
              style: TextStyle(
                color: Color(0xFF111827),
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            TextButton(
              onPressed: () {
                if (widget.onSwitchTab != null) {
                  widget.onSwitchTab!(1);
                }
              },
              child: const Text(
                'Xem tất cả',
                style: TextStyle(
                  color: Color(0xFF1546A0),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (_recentTickets.isEmpty)
          const Center(
            child: Padding(
              padding: EdgeInsets.all(20.0),
              child: Text(
                'Chưa có phiếu nào gần đây.',
                style: TextStyle(color: Colors.grey),
              ),
            ),
          )
        else
          ..._recentTickets.map((ticket) => _buildTicketItem(ticket)),
      ],
    );
  }

  Widget _buildTicketItem(Map<String, dynamic> ticket) {
    final title = ticket['title'] ?? 'Sự cố thiết bị';
    final timeAgoText = _timeAgo(ticket['created_at']);
    final status = ticket['status'] ?? 'OPEN';

    String statusText = 'Đang chờ';
    Color badgeBgColor = const Color(0xFFA5F3E4);
    Color badgeTextColor = const Color(0xFF0F766E);

    if (status == 'IN_PROGRESS') {
      statusText = 'Đang xử lý';
      badgeBgColor = const Color(0xFFFFE4D6);
      badgeTextColor = const Color(0xFF9A3412);
    } else if (status == 'CLOSED') {
      statusText = 'Đã xong';
      badgeBgColor = const Color(0xFFD8D8FE);
      badgeTextColor = const Color(0xFF3730A3);
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha((0.02*255).round()),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: InkWell(
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => TicketDetailScreen(ticket: ticket),
            ),
          );
        },
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFF3F4F6),
                borderRadius: BorderRadius.circular(16),
              ),
              child: const Icon(Icons.print_rounded, color: Color(0xFF1546A0)),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      color: Color(0xFF111827),
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    timeAgoText,
                    style: const TextStyle(
                      color: Color(0xFF6B7280),
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: badgeBgColor,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                statusText,
                style: TextStyle(
                  color: badgeTextColor,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
