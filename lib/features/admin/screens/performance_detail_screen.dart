import 'package:flutter/material.dart';

class PerformanceDetailScreen extends StatefulWidget {
  final List<dynamic> tickets;

  const PerformanceDetailScreen({super.key, required this.tickets});

  @override
  State<PerformanceDetailScreen> createState() =>
      _PerformanceDetailScreenState();
}

class _PerformanceDetailScreenState extends State<PerformanceDetailScreen> {
  // Biến lưu trữ thời gian đang chọn
  int _selectedMonth = DateTime.now().month;
  int _selectedYear = DateTime.now().year;

  // Lấy ra danh sách các năm có trong hệ thống (từ Data)
  List<int> _getAvailableYears() {
    Set<int> years = {DateTime.now().year}; // Mặc định luôn có năm hiện tại
    for (var t in widget.tickets) {
      if (t['created_at'] != null) {
        years.add(DateTime.parse(t['created_at']).year);
      }
    }
    var sortedYears = years.toList()
      ..sort((a, b) => b.compareTo(a)); // Mới nhất xếp trên
    return sortedYears;
  }

  // Hàm Lọc Ticket theo Tháng/Năm đang chọn
  List<dynamic> _getFilteredTickets() {
    if (_selectedMonth == 0) {
      // 0 có nghĩa là "Cả năm"
      return widget.tickets.where((t) {
        if (t['created_at'] == null) return false;
        return DateTime.parse(t['created_at']).year == _selectedYear;
      }).toList();
    }

    return widget.tickets.where((t) {
      if (t['created_at'] == null) return false;
      final date = DateTime.parse(t['created_at']);
      return date.year == _selectedYear && date.month == _selectedMonth;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    // 1. Lọc dữ liệu trước khi tính toán
    final filteredTickets = _getFilteredTickets();

    // 2. Tính toán dựa trên dữ liệu đã lọc
    final total = filteredTickets.length;
    final closed = filteredTickets.where((t) => t['status'] == 'CLOSED').length;
    final inProgress = filteredTickets
        .where((t) => t['status'] == 'IN_PROGRESS')
        .length;
    final open = filteredTickets.where((t) => t['status'] == 'OPEN').length;

    final urgent = filteredTickets
        .where((t) => t['priority'] == 'URGENT')
        .length;
    final high = filteredTickets.where((t) => t['priority'] == 'HIGH').length;
    final medium = filteredTickets
        .where((t) => t['priority'] == 'MEDIUM')
        .length;

    double completionRate = total > 0 ? (closed / total) : 0.0;
    int ratePercent = (completionRate * 100).round();

    final availableYears = _getAvailableYears();

    return Scaffold(
      backgroundColor: const Color(0xFFF9FAFB),
      appBar: AppBar(
        backgroundColor: Colors.white,
        iconTheme: const IconThemeData(color: Colors.black),
        title: const Text(
          'Chi tiết hiệu suất',
          style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold),
        ),
        elevation: 0,
        // --- THANH CÔNG CỤ LỌC THỜI GIAN TRÊN APPBAR ---
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(60),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border(bottom: BorderSide(color: Colors.grey.shade200)),
            ),
            child: Row(
              children: [
                // Chọn Tháng
                Expanded(
                  flex: 3,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF3F4F6),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<int>(
                        value: _selectedMonth,
                        isExpanded: true,
                        icon: const Icon(
                          Icons.arrow_drop_down,
                          color: Colors.grey,
                        ),
                        items: [
                          const DropdownMenuItem(
                            value: 0,
                            child: Text(
                              'Cả năm',
                              style: TextStyle(fontWeight: FontWeight.bold),
                            ),
                          ),
                          ...List.generate(
                            12,
                            (index) => DropdownMenuItem(
                              value: index + 1,
                              child: Text(
                                'Tháng ${index + 1}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ),
                        ],
                        onChanged: (val) =>
                            setState(() => _selectedMonth = val!),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                // Chọn Năm
                Expanded(
                  flex: 2,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF3F4F6),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<int>(
                        value: _selectedYear,
                        isExpanded: true,
                        icon: const Icon(
                          Icons.arrow_drop_down,
                          color: Colors.grey,
                        ),
                        items: availableYears
                            .map(
                              (y) => DropdownMenuItem(
                                value: y,
                                child: Text(
                                  y.toString(),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            )
                            .toList(),
                        onChanged: (val) =>
                            setState(() => _selectedYear = val!),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      body: total == 0
          ? _buildEmptyState()
          : SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // --- THÔNG BÁO TÓM TẮT ---
                  Container(
                    padding: const EdgeInsets.all(16),
                    margin: const EdgeInsets.only(bottom: 24),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEEF2FF),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.analytics_outlined,
                          color: Color(0xFF2563EB),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            _selectedMonth == 0
                                ? 'Trong năm $_selectedYear, hệ thống ghi nhận $total sự cố.'
                                : 'Trong Tháng $_selectedMonth/$_selectedYear, hệ thống ghi nhận $total sự cố.',
                            style: const TextStyle(
                              color: Color(0xFF1E3A8A),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  // --- THẺ 1: TỔNG QUAN TIẾN ĐỘ ---
                  const Text(
                    'Tiến độ tổng thể',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF191F26),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFFE5E7EB)),
                    ),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Đã hoàn thành',
                                  style: TextStyle(
                                    color: Colors.grey,
                                    fontSize: 14,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '$closed / $total phiếu',
                                  style: const TextStyle(
                                    fontSize: 24,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                            Text(
                              '$ratePercent%',
                              style: const TextStyle(
                                fontSize: 36,
                                fontWeight: FontWeight.w900,
                                color: Color(0xFF2563EB),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 20),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: LinearProgressIndicator(
                            value: completionRate,
                            minHeight: 12,
                            backgroundColor: const Color(0xFFEEF2FF),
                            color: const Color(0xFF2563EB),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 32),

                  // --- THẺ 2: PHÂN BỔ TRẠNG THÁI ---
                  const Text(
                    'Trạng thái xử lý',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF191F26),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _buildStatBox(
                          'Chờ xử lý',
                          open,
                          const Color(0xFF3B82F6),
                          Icons.inbox_rounded,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _buildStatBox(
                          'Đang sửa',
                          inProgress,
                          const Color(0xFFF59E0B),
                          Icons.build_circle_rounded,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _buildStatBox(
                          'Đã xong',
                          closed,
                          const Color(0xFF10B981),
                          Icons.check_circle_rounded,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 32),

                  // --- THẺ 3: MỨC ĐỘ NGHIÊM TRỌNG ---
                  const Text(
                    'Mức độ nghiêm trọng',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF191F26),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFFE5E7EB)),
                    ),
                    child: Column(
                      children: [
                        _buildPriorityRow(
                          'Khẩn cấp (Urgent)',
                          urgent,
                          total,
                          const Color(0xFFEF4444),
                        ),
                        const Divider(height: 24),
                        _buildPriorityRow(
                          'Cao (High)',
                          high,
                          total,
                          const Color(0xFFF97316),
                        ),
                        const Divider(height: 24),
                        _buildPriorityRow(
                          'Trung bình (Medium)',
                          medium,
                          total,
                          const Color(0xFF3B82F6),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 40),
                ],
              ),
            ),
    );
  }

  // Giao diện khi chọn một tháng không có dữ liệu
  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.event_busy_rounded, size: 80, color: Colors.grey.shade300),
          const SizedBox(height: 16),
          const Text(
            'Không có dữ liệu',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: Colors.black87,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Không có sự cố nào được ghi nhận\ntrong khoảng thời gian này.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.grey),
          ),
        ],
      ),
    );
  }

  Widget _buildStatBox(String title, int count, Color color, IconData icon) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
      decoration: BoxDecoration(
        color: color.withAlpha((0.1 * 255).round()),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withAlpha((0.3 * 255).round())),
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 28),
          const SizedBox(height: 12),
          Text(
            count.toString(),
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            title,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: color.withAlpha((0.8 * 255).round()),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPriorityRow(String title, int count, int total, Color color) {
    double ratio = total > 0 ? count / total : 0.0;
    return Row(
      children: [
        Expanded(
          flex: 2,
          child: Text(
            title,
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
          ),
        ),
        Expanded(
          flex: 3,
          child: Row(
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: ratio,
                    minHeight: 8,
                    backgroundColor: const Color(0xFFF3F4F6),
                    color: color,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              SizedBox(
                width: 30,
                child: Text(
                  count.toString(),
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                  textAlign: TextAlign.right,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
