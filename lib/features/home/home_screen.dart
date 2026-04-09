import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../ticket/screens/qr_scanner_screen.dart';
import '../ticket/screens/ticket_detail_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final supabase = Supabase.instance.client;

  Future<Map<String, dynamic>> _fetchDashboardData() async {
    final userId = supabase.auth.currentUser!.id;

    // 1. Lấy Role VÀ TÊN (full_name)
    final profileData = await supabase
        .from('profiles')
        .select('role, full_name')
        .eq('id', userId)
        .maybeSingle();

    final role = profileData?['role']?.toString().toUpperCase() ?? 'STAFF';
    final fullName =
        profileData?['full_name']?.toString() ?? 'Người dùng'; // Lấy tên thật

    // 2. Lấy dữ liệu Phiếu theo ĐÚNG ROLE
    var query = supabase.from('tickets').select();

    if (role == 'STAFF') {
      query = query.eq('created_by', userId).neq('status', 'CLOSED');
    } else if (role == 'HANDLER') {
      query = query.eq('handler_id', userId).neq('status', 'CLOSED');
    }

    final tickets = await query.order('created_at', ascending: false);

    return {
      'role': role,
      'fullName': fullName, // Trả tên thật về cho UI
      'tickets': tickets,
    };
  }

  Future<void> _refreshData() async {
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF9FAFB),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF9FAFB),
        elevation: 0,
        title: const Text(
          'Trang chủ',
          style: TextStyle(
            color: Colors.black,
            fontWeight: FontWeight.bold,
            fontSize: 24,
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(
              Icons.notifications_none_rounded,
              color: Colors.black,
            ),
            onPressed: () {},
          ),
          IconButton(
            icon: const Icon(
              Icons.exit_to_app_rounded,
              color: Colors.redAccent,
            ),
            onPressed: () {},
          ),
        ],
      ),
      body: FutureBuilder<Map<String, dynamic>>(
        future: _fetchDashboardData(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting)
            return const Center(child: CircularProgressIndicator());
          if (snapshot.hasError)
            return Center(child: Text('Lỗi tải dữ liệu: ${snapshot.error}'));

          final data = snapshot.data!;
          final role = data['role'] as String;
          final fullName = data['fullName'] as String; // Nhận tên từ hàm Future
          final tickets = data['tickets'] as List<dynamic>;

          final isElevatedUser =
              (role == 'ADMIN' || role == 'MANAGER' || role == 'HANDLER');

          String listTitle = 'Phiếu yêu cầu của bạn';
          if (role == 'HANDLER') listTitle = 'Phiếu được giao cho bạn';
          if (role == 'MANAGER' || role == 'ADMIN')
            listTitle = 'Phiếu yêu cầu mới nhất';

          final total = tickets.length;
          final closed = tickets.where((t) => t['status'] == 'CLOSED').length;
          final open = tickets.where((t) => t['status'] == 'OPEN').length;
          final inProgress = tickets
              .where((t) => t['status'] == 'IN_PROGRESS')
              .length;
          final urgent = tickets.where((t) => t['priority'] == 'URGENT').length;

          double completionRate = total > 0 ? (closed / total) : 0.0;
          int ratePercent = (completionRate * 100).round();

          final now = DateTime.now();
          final overdue = tickets.where((t) {
            if (t['status'] == 'CLOSED' || t['created_at'] == null)
              return false;
            return now.difference(DateTime.parse(t['created_at'])).inHours > 24;
          }).length;

          final recentTickets = tickets.take(5).toList();

          // Dịch Role sang Tiếng Việt cho đẹp
          String roleDisplay = 'Nhân viên';
          if (role == 'HANDLER') roleDisplay = 'Kỹ thuật viên';
          if (role == 'MANAGER') roleDisplay = 'Quản lý';
          if (role == 'ADMIN') roleDisplay = 'Quản trị viên';

          return RefreshIndicator(
            onRefresh: _refreshData,
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Xin chào,',
                    style: TextStyle(fontSize: 16, color: Color(0xFF6A7785)),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    fullName,
                    style: const TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF191F26),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF3B82F6).withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '$roleDisplay',
                      style: const TextStyle(
                        color: Color(0xFF3B82F6),
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(height: 32),

                  // ==========================================
                  if (isElevatedUser) ...[
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Hiệu suất tổng quan',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF191F26),
                          ),
                        ),
                        TextButton(
                          onPressed: () {},
                          child: const Text(
                            'Chi tiết',
                            style: TextStyle(color: Color(0xFF3B82F6)),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    _buildCompletionRateCard(ratePercent, completionRate),
                    const SizedBox(height: 32),

                    const Text(
                      'Cảnh báo quan trọng',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF191F26),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: _buildWarningCard(
                            icon: Icons.error_rounded,
                            count: urgent.toString(),
                            title: 'Sự cố khẩn cấp',
                            textColor: const Color(0xFFDC2626),
                            bgColor: const Color(0xFFFEF2F2),
                            badgeText: 'Gấp',
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: _buildWarningCard(
                            icon: Icons.access_time_filled_rounded,
                            count: overdue.toString(),
                            title: 'Đang xử lý quá hạn',
                            textColor: const Color(0xFFD97706),
                            bgColor: const Color(0xFFFFFBEB),
                            badgeText: '',
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 32),

                    const Text(
                      'Thống kê vé hỗ trợ',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF191F26),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: _buildStatCard(
                            'Đang mở',
                            open.toString(),
                            const Color(0xFF3B82F6),
                            Icons.assignment_late_rounded,
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: _buildStatCard(
                            'Đang xử lý',
                            inProgress.toString(),
                            const Color(0xFFF59E0B),
                            Icons.autorenew_rounded,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: _buildStatCard(
                            'Khẩn cấp',
                            urgent.toString(),
                            const Color(0xFFEF4444),
                            Icons.warning_rounded,
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: _buildStatCard(
                            'Hoàn thành',
                            closed.toString(),
                            const Color(0xFF10B981),
                            Icons.check_circle_rounded,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 32),
                  ],

                  Text(
                    listTitle,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF191F26),
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (recentTickets.isEmpty)
                    const Center(
                      child: Padding(
                        padding: EdgeInsets.all(20.0),
                        child: Text(
                          'Chưa có phiếu nào',
                          style: TextStyle(color: Colors.grey),
                        ),
                      ),
                    )
                  else
                    ...recentTickets
                        .map((ticket) => _buildRecentTicketCard(ticket))
                        .toList(),

                  const SizedBox(height: 80),
                ],
              ),
            ),
          );
        },
      ),

      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => const QRScannerScreen()),
          ).then((_) => _refreshData());
        },
        backgroundColor: const Color(0xFF2563EB),
        icon: const Icon(
          Icons.support_agent_rounded,
          color: Colors.white,
        ), // icon hỗ trợ
        label: const Text(
          'Báo sự cố',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
      ),
    );
  }

  Widget _buildCompletionRateCard(int ratePercent, double rateDecimal) {
    return InkWell(
      onTap: () {},
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFE5E7EB)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.02),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Tỷ lệ hoàn thành',
                  style: TextStyle(
                    fontSize: 14,
                    color: Color(0xFF6A7785),
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Icon(
                  Icons.pie_chart_outline_rounded,
                  color: Colors.blue.shade300,
                  size: 20,
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Text(
                  '$ratePercent%',
                  style: const TextStyle(
                    fontSize: 32,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF191F26),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            SizedBox(
              height: 140,
              width: 140,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  CircularProgressIndicator(
                    value: rateDecimal,
                    strokeWidth: 12,
                    backgroundColor: const Color(0xFFE5E7EB),
                    color: const Color(0xFF3B82F6),
                    strokeCap: StrokeCap.round,
                  ),
                  Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          '$ratePercent%',
                          style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF191F26),
                          ),
                        ),
                        const Text(
                          'TỔNG QUAN',
                          style: TextStyle(
                            fontSize: 10,
                            color: Color(0xFF6A7785),
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildWarningCard({
    required IconData icon,
    required String count,
    required String title,
    required Color textColor,
    required Color bgColor,
    required String badgeText,
  }) {
    return InkWell(
      onTap: () {},
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: textColor.withOpacity(0.2)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Icon(icon, color: textColor, size: 28),
                if (badgeText.isNotEmpty)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: textColor.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      badgeText,
                      style: TextStyle(
                        color: textColor,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              count,
              style: const TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.bold,
                color: Color(0xFF191F26),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              title,
              style: TextStyle(
                fontSize: 13,
                color: textColor.withOpacity(0.8),
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatCard(
    String title,
    String count,
    Color color,
    IconData icon,
  ) {
    return InkWell(
      onTap: () {},
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFE5E7EB)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.02),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: color, size: 28),
            const SizedBox(height: 12),
            Text(
              count,
              style: const TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.bold,
                color: Color(0xFF191F26),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              title,
              style: const TextStyle(fontSize: 14, color: Color(0xFF6A7785)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRecentTicketCard(Map<String, dynamic> ticket) {
    final title = ticket['title'] ?? 'Không có tiêu đề';
    final shortId = ticket['id'].toString().substring(0, 8).toUpperCase();
    final status = ticket['status'] ?? 'OPEN';

    Color statusColor = const Color(0xFF3B82F6);
    if (status == 'IN_PROGRESS') statusColor = const Color(0xFFF59E0B);
    if (status == 'CLOSED') statusColor = const Color(0xFF10B981);

    return InkWell(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => TicketDetailScreen(ticket: ticket),
          ),
        ).then((_) => _refreshData());
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFE5E7EB)),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: statusColor.withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.receipt_long_rounded,
                color: statusColor,
                size: 20,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '#INC-$shortId • Trạng thái: $status',
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFF6A7785),
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.arrow_forward_ios_rounded,
              size: 14,
              color: Color(0xFFD1D5DB),
            ),
          ],
        ),
      ),
    );
  }
}
