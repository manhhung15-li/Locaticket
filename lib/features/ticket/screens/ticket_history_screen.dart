import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'ticket_detail_screen.dart';

class TicketHistoryScreen extends StatefulWidget {
  const TicketHistoryScreen({super.key});

  @override
  State<TicketHistoryScreen> createState() => _TicketHistoryScreenState();
}

class _TicketHistoryScreenState extends State<TicketHistoryScreen> {
  final supabase = Supabase.instance.client;

  // Lấy danh sách phiếu ĐÃ HOÀN THÀNH dựa theo quyền
  Future<List<Map<String, dynamic>>> _fetchClosedTickets() async {
    final userId = supabase.auth.currentUser!.id;

    // 1. Kiểm tra chức vụ của người đang xem
    final profileData = await supabase
        .from('profiles')
        .select('role')
        .eq('id', userId)
        .maybeSingle();
    final role = profileData?['role']?.toString().toUpperCase() ?? 'STAFF';

    // 2. Lọc cơ bản: CHỈ LẤY PHIẾU ĐÃ ĐÓNG (CLOSED)
    var query = supabase.from('tickets').select().eq('status', 'CLOSED');

    // 3. Phân quyền hiển thị lịch sử
    if (role == 'STAFF') {
      // Nhân viên chỉ xem lịch sử những phiếu do CHÍNH MÌNH TẠO
      query = query.eq('created_by', userId);
    } else if (role == 'HANDLER') {
      // Kỹ thuật viên chỉ xem lịch sử những phiếu DO MÌNH SỬA
      query = query.eq('handler_id', userId);
    }
    // MANAGER và ADMIN thì được xem toàn bộ lịch sử công ty

    return await query.order('updated_at', ascending: false);
  }

  Future<void> _refreshData() async {
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF9FAFB),
      appBar: AppBar(
        title: const Text(
          'Lịch sử phiếu hoàn thành',
          style: TextStyle(
            color: Colors.black,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        backgroundColor: Colors.white,
        iconTheme: const IconThemeData(color: Colors.black),
        elevation: 0,
      ),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: _fetchClosedTickets(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(child: Text('Lỗi tải dữ liệu: ${snapshot.error}'));
          }

          final tickets = snapshot.data ?? [];

          if (tickets.isEmpty) {
            return const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.history_rounded,
                    size: 64,
                    color: Color(0xFFD1D5DB),
                  ),
                  SizedBox(height: 16),
                  Text(
                    'Chưa có phiếu nào hoàn thành.',
                    style: TextStyle(color: Color(0xFF9EA7B1), fontSize: 16),
                  ),
                ],
              ),
            );
          }

          return RefreshIndicator(
            onRefresh: _refreshData,
            child: ListView.builder(
              padding: const EdgeInsets.all(16),
              physics: const AlwaysScrollableScrollPhysics(),
              itemCount: tickets.length,
              itemBuilder: (context, index) {
                final ticket = tickets[index];
                return _buildHistoryCard(ticket);
              },
            ),
          );
        },
      ),
    );
  }

  Widget _buildHistoryCard(Map<String, dynamic> ticket) {
    final title = ticket['title'] ?? 'Không có tiêu đề';
    final shortId = ticket['id'].toString().substring(0, 8).toUpperCase();

    String doneTime = 'Không rõ';
    if (ticket['updated_at'] != null) {
      final dt = DateTime.parse(ticket['updated_at']).toLocal();
      doneTime =
          '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year} ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
    }

    return InkWell(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => TicketDetailScreen(ticket: ticket),
          ),
        ).then((_) => _refreshData());
      },
      borderRadius: BorderRadius.circular(12),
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
                color: const Color(0xFF10B981).withAlpha((0.1*255).round()),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.check_circle_rounded,
                color: Color(0xFF10B981),
                size: 24,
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
                  const SizedBox(height: 6),
                  Text(
                    '#INC-$shortId',
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFF6A7785),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Hoàn thành lúc: $doneTime',
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFF10B981),
                      fontWeight: FontWeight.bold,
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
