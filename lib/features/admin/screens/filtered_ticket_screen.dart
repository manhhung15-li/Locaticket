import 'package:flutter/material.dart';
import '../../ticket/screens/ticket_detail_screen.dart';

class FilteredTicketScreen extends StatelessWidget {
  final String title;
  final List<dynamic> tickets;

  const FilteredTicketScreen({
    super.key,
    required this.title,
    required this.tickets,
  });

  // Hàm tính thời gian trôi qua
  String _timeAgo(String? dateString) {
    if (dateString == null) return 'Gần đây';
    final date = DateTime.parse(dateString);
    final diff = DateTime.now().difference(date);
    if (diff.inDays > 0) return '${diff.inDays} ngày trước';
    if (diff.inHours > 0) return '${diff.inHours} giờ trước';
    if (diff.inMinutes > 0) return '${diff.inMinutes} phút trước';
    return 'Vừa xong';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF9FAFB),
      appBar: AppBar(
        backgroundColor: Colors.white,
        iconTheme: const IconThemeData(color: Colors.black),
        title: Text(
          title, // Tiêu đề sẽ thay đổi tùy vào nút Admin bấm (VD: "Sự cố khẩn cấp")
          style: const TextStyle(
            color: Colors.black,
            fontWeight: FontWeight.bold,
            fontSize: 18,
          ),
        ),
        elevation: 1,
        shadowColor: Colors.black.withAlpha((0.1*255).round()),
      ),
      body: tickets.isEmpty
          ? const Center(
              child: Text(
                'Không có dữ liệu',
                style: TextStyle(color: Colors.grey, fontSize: 16),
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: tickets.length,
              itemBuilder: (context, index) {
                final ticket = tickets[index];
                final ticketTitle = ticket['title'] ?? 'Sự cố không xác định';
                final shortId = ticket['id']
                    .toString()
                    .substring(0, 8)
                    .toUpperCase();
                final status = ticket['status'] ?? 'OPEN';
                final timeText = _timeAgo(ticket['created_at']);

                // Đổi màu Icon tùy theo trạng thái
                Color statusColor = const Color(
                  0xFF3B82F6,
                ); // OPEN - Xanh dương
                if (status == 'IN_PROGRESS') {
                  statusColor = const Color(0xFFF59E0B); // Đang xử lý - Cam
                }
                if (status == 'CLOSED') {
                  statusColor = const Color(0xFF10B981); // Đã xong - Xanh lá
                }

                return Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: BorderSide(color: Colors.grey.shade200),
                  ),
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    leading: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: statusColor.withAlpha((0.1*255).round()),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.receipt_long_rounded,
                        color: statusColor,
                        size: 20,
                      ),
                    ),
                    title: Text(
                      ticketTitle,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Padding(
                      padding: const EdgeInsets.only(top: 4.0),
                      child: Text(
                        '#INC-$shortId • $timeText',
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFF6A7785),
                        ),
                      ),
                    ),
                    trailing: const Icon(
                      Icons.arrow_forward_ios_rounded,
                      size: 14,
                      color: Color(0xFFD1D5DB),
                    ),
                    onTap: () {
                      // Bấm vào để xem chi tiết phiếu
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) =>
                              TicketDetailScreen(ticket: ticket),
                        ),
                      );
                    },
                  ),
                );
              },
            ),
    );
  }
}
