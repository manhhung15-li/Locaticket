import 'dart:async';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'qr_scanner_screen.dart';
import 'ticket_detail_screen.dart';
import 'ticket_history_screen.dart';

class TicketListScreen extends StatefulWidget {
  const TicketListScreen({super.key});

  @override
  State<TicketListScreen> createState() => _TicketListScreenState();
}

class _TicketListScreenState extends State<TicketListScreen> {
  final supabase = Supabase.instance.client;

  // --- TRẠNG THÁI GIAO DIỆN ---
  String _searchQuery = '';
  String _selectedFilter = 'Tất cả';
  // ĐÃ XÓA MỤC 'Hoàn thành' ĐỂ DANH SÁCH GỌN GÀNG HƠN
  final List<String> _filters = ['Tất cả', 'Mở', 'Chờ', 'Đang sửa'];

  // --- TRẠNG THÁI DỮ LIỆU ---
  String _userRole = 'STAFF';
  bool _isLoadingRole = true;
  bool _isLoadingTickets = true;

  List<Map<String, dynamic>> _allTickets = [];
  Map<String, String> _userMap = {};
  StreamSubscription<List<Map<String, dynamic>>>? _ticketStream;

  @override
  void initState() {
    super.initState();
    _initializeData();
  }

  @override
  void dispose() {
    _ticketStream?.cancel();
    super.dispose();
  }

  Future<void> _initializeData() async {
    final userId = supabase.auth.currentUser!.id;

    try {
      // 1. LẤY ROLE VÀ WORKSPACE_ID CỦA USER TRƯỚC
      final profileData = await supabase
          .from('profiles')
          .select('role, workspace_id') // Phải gọi workspace_id ra
          .eq('id', userId)
          .maybeSingle();

      final currentWorkspaceId = profileData?['workspace_id'];

      if (mounted) {
        setState(() {
          _userRole = profileData?['role']?.toString().toUpperCase() ?? 'STAFF';
          _isLoadingRole = false;
        });
      }

      // Bảo vệ: Nếu user chưa có công ty, dừng tải dữ liệu luôn
      if (currentWorkspaceId == null) {
        if (mounted) setState(() => _isLoadingTickets = false);
        return;
      }

      // 2. TẢI DANH SÁCH TÊN NHÂN VIÊN (CHỈ CỦA CÔNG TY NÀY)
      final profilesData = await supabase
          .from('profiles')
          .select('id, full_name')
          .eq('workspace_id', currentWorkspaceId); // Thêm dòng lọc này

      for (var p in profilesData) {
        _userMap[p['id']] = p['full_name'] ?? 'Vô danh';
      }

      // 3. LẮNG NGHE STREAM TICKETS VỚI BỘ LỌC CÔNG TY
      _ticketStream = supabase
          .from('tickets')
          .stream(primaryKey: ['id'])
          .eq('workspace_id', currentWorkspaceId) // LỌC REAL-TIME NGAY ĐÂY!
          .listen((data) {
            if (!mounted) return;

            final filteredData = data.where((ticket) {
              // KHÔNG HIỂN THỊ CÁC PHIẾU ĐÃ HOÀN THÀNH (CLOSED) Ở ĐÂY
              if (ticket['status'] == 'CLOSED') return false;

              // Lọc theo Role
              if (_userRole == 'STAFF' && ticket['created_by'] != userId) {
                return false;
              }
              if (_userRole == 'HANDLER' && ticket['handler_id'] != userId) {
                return false;
              }

              return true;
            }).toList();

            // Sắp xếp mới nhất lên đầu
            filteredData.sort((a, b) {
              final dateA = a['created_at'] ?? '';
              final dateB = b['created_at'] ?? '';
              return dateB.compareTo(dateA);
            });

            setState(() {
              _allTickets = filteredData;
              _isLoadingTickets = false;
            });
          });
    } catch (e) {
      debugPrint('Lỗi tải dữ liệu ban đầu: $e');
      if (mounted) {
        setState(() {
          _isLoadingRole = false;
          _isLoadingTickets = false;
        });
      }
    }
  }

  // --- CÁC HÀM TIỆN ÍCH GIAO DIỆN ---
  String _timeAgo(String? dateString) {
    if (dateString == null) return 'Không rõ';
    final date = DateTime.parse(dateString);
    final diff = DateTime.now().difference(date);
    if (diff.inDays == 1) return 'Hôm qua';
    if (diff.inDays > 1) return '${diff.inDays} ngày trước';
    if (diff.inHours > 0) return '${diff.inHours} giờ trước';
    if (diff.inMinutes > 0) return '${diff.inMinutes} phút trước';
    return 'Vừa xong';
  }

  IconData _getIconForTicket(String title) {
    final lowerTitle = title.toLowerCase();
    if (lowerTitle.contains('wifi') || lowerTitle.contains('mạng')) {
      return Icons.wifi_rounded;
    }
    if (lowerTitle.contains('in') || lowerTitle.contains('print')) {
      return Icons.print_rounded;
    }
    if (lowerTitle.contains('lạnh') || lowerTitle.contains('điều hòa')) {
      return Icons.ac_unit_rounded;
    }
    if (lowerTitle.contains('thang máy')) {
      return Icons.elevator_rounded;
    }
    if (lowerTitle.contains('nước') || lowerTitle.contains('rò rỉ')) {
      return Icons.plumbing_rounded;
    }
    return Icons.build_rounded;
  }

  Color _getIconColor(String title) {
    final lowerTitle = title.toLowerCase();
    if (lowerTitle.contains('wifi')) {
      return const Color(0xFFF97316);
    }
    if (lowerTitle.contains('in')) {
      return const Color(0xFF10B981);
    }
    if (lowerTitle.contains('lạnh')) {
      return const Color(0xFF3B82F6);
    }
    if (lowerTitle.contains('thang máy')) {
      return const Color(0xFF6B7280);
    }
    if (lowerTitle.contains('nước')) {
      return const Color(0xFFEF4444);
    }
    return const Color(0xFF8B5CF6);
  }

  Future<void> _refreshData() async {
    await Future.delayed(const Duration(milliseconds: 800));
  }

  @override
  Widget build(BuildContext context) {
    // XỬ LÝ LỌC TÌM KIẾM VÀ TRẠNG THÁI
    final displayTickets = _allTickets.where((t) {
      if (_searchQuery.isNotEmpty) {
        final title = (t['title'] ?? '').toString().toLowerCase();
        final code = t['id'].toString().toLowerCase();
        if (!title.contains(_searchQuery) && !code.contains(_searchQuery)) {
          return false;
        }
      }
      if (_selectedFilter != 'Tất cả') {
        final status = t['status'] ?? 'OPEN';
        if (_selectedFilter == 'Mở' && status != 'OPEN') {
          return false;
        }
        if (_selectedFilter == 'Chờ' && status != 'PENDING') {
          return false;
        }
        if (_selectedFilter == 'Đang sửa' && status != 'IN_PROGRESS') {
          return false;
        }
      }
      return true;
    }).toList();

    return Scaffold(
      backgroundColor: const Color(0xFFF3F4F6),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        title: const Text(
          'Danh sách Phiếu',
          style: TextStyle(
            color: Color(0xFF191F26),
            fontWeight: FontWeight.bold,
          ),
        ),
        actions: [
          if (!_isLoadingRole)
            IconButton(
              icon: const Icon(Icons.history_rounded, color: Color(0xFF2563EB)),
              tooltip: 'Lịch sử phiếu',
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const TicketHistoryScreen(),
                ),
              ),
            ),
        ],
      ),
      body: _isLoadingRole || _isLoadingTickets
          ? const Center(
              child: CircularProgressIndicator(color: Color(0xFF2563EB)),
            )
          : Column(
              children: [
                // --- THANH TÌM KIẾM ---
                Container(
                  color: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  child: TextField(
                    onChanged: (val) =>
                        setState(() => _searchQuery = val.toLowerCase()),
                    decoration: InputDecoration(
                      hintText: 'Tìm theo mã, tiêu đề...',
                      hintStyle: const TextStyle(color: Colors.grey),
                      prefixIcon: const Icon(Icons.search, color: Colors.grey),
                      filled: true,
                      fillColor: const Color(0xFFF9FAFB),
                      contentPadding: const EdgeInsets.symmetric(vertical: 0),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ),

                // --- THANH CHỌN TRẠNG THÁI ---
                Container(
                  color: Colors.white,
                  height: 60,
                  padding: const EdgeInsets.only(bottom: 12),
                  child: ListView.builder(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: _filters.length,
                    itemBuilder: (context, index) {
                      final filter = _filters[index];
                      final isSelected = _selectedFilter == filter;
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(
                            filter,
                            style: TextStyle(
                              fontWeight: isSelected
                                  ? FontWeight.bold
                                  : FontWeight.normal,
                              color: isSelected ? Colors.white : Colors.black87,
                            ),
                          ),
                          selected: isSelected,
                          selectedColor: const Color(0xFF3B82F6),
                          backgroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(20),
                            side: BorderSide(
                              color: isSelected
                                  ? const Color(0xFF3B82F6)
                                  : Colors.grey.shade300,
                            ),
                          ),
                          showCheckmark: false,
                          onSelected: (bool selected) =>
                              setState(() => _selectedFilter = filter),
                        ),
                      );
                    },
                  ),
                ),

                // --- DANH SÁCH VÉ REAL-TIME ---
                Expanded(
                  child: displayTickets.isEmpty
                      ? RefreshIndicator(
                          onRefresh: _refreshData,
                          color: const Color(0xFF2563EB),
                          child: ListView(
                            physics: const AlwaysScrollableScrollPhysics(),
                            children: const [
                              SizedBox(height: 100),
                              Icon(
                                Icons.inbox_rounded,
                                size: 64,
                                color: Color(0xFFD1D5DB),
                              ),
                              SizedBox(height: 16),
                              Center(
                                child: Text(
                                  'Không tìm thấy phiếu nào.',
                                  style: TextStyle(
                                    color: Color(0xFF9EA7B1),
                                    fontSize: 16,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        )
                      : RefreshIndicator(
                          onRefresh: _refreshData,
                          color: const Color(0xFF2563EB),
                          child: ListView.builder(
                            padding: const EdgeInsets.all(16),
                            physics: const AlwaysScrollableScrollPhysics(),
                            itemCount: displayTickets.length,
                            itemBuilder: (context, index) {
                              return _buildRealTicketCard(
                                displayTickets[index],
                              );
                            },
                          ),
                        ),
                ),
              ],
            ),
      // --- NÚT QUÉT QR NỔI (FAB) ---
      floatingActionButton: FloatingActionButton(
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (context) => const QRScannerScreen()),
        ),
        backgroundColor: const Color(0xFF3B82F6),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
        child: const Icon(
          Icons.qr_code_scanner_rounded,
          color: Colors.white,
          size: 28,
        ),
      ),
    );
  }

  // --- GIAO DIỆN THẺ VÉ THEO DESIGN MỚI ---
  Widget _buildRealTicketCard(Map<String, dynamic> ticket) {
    final title = ticket['title'] ?? 'Sự cố không xác định';
    final isUrgent = ticket['priority'] == 'URGENT';
    final shortId = ticket['id'].toString().substring(0, 8).toUpperCase();

    // Ánh xạ Trạng thái
    String statusText = 'Mở';
    Color statusColor = const Color(0xFF3B82F6);
    Color statusBg = const Color(0xFFEFF6FF);

    switch (ticket['status']) {
      case 'IN_PROGRESS':
        statusText = 'Đang sửa';
        statusColor = const Color(0xFFEA580C);
        statusBg = const Color(0xFFFFF7ED);
        break;
      case 'PENDING':
        statusText = 'Chờ';
        statusColor = const Color(0xFF4B5563);
        statusBg = const Color(0xFFF3F4F6);
        break;
    }

    if (isUrgent && ticket['status'] != 'CLOSED') {
      statusText = 'Khẩn cấp';
      statusColor = const Color(0xFFDC2626);
      statusBg = const Color(0xFFFEF2F2);
    }

    // Lấy tên người xử lý từ _userMap
    final handlerId = ticket['handler_id'];
    final handlerName = handlerId != null ? _userMap[handlerId] : null;

    return GestureDetector(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => TicketDetailScreen(ticket: ticket),
        ),
      ),
      child: Container(
        margin: const EdgeInsets.only(bottom: 16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withAlpha((0.02 * 255).round()),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
          border: isUrgent && ticket['status'] != 'CLOSED'
              ? const Border(
                  left: BorderSide(color: Color(0xFFEF4444), width: 5),
                )
              : null,
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: _getIconColor(
                        title,
                      ).withAlpha((0.1 * 255).round()),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      _getIconForTicket(title),
                      color: _getIconColor(title),
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                            color: Color(0xFF191F26),
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '#INC-$shortId',
                          style: const TextStyle(
                            color: Color(0xFF6B7280),
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: statusBg,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      statusText,
                      style: TextStyle(
                        color: statusColor,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Divider(height: 1, color: Colors.grey.shade100),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      if (handlerName != null) ...[
                        const CircleAvatar(
                          radius: 10,
                          backgroundColor: Color(0xFFDBEAFE),
                          child: Icon(
                            Icons.person,
                            size: 14,
                            color: Color(0xFF2563EB),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'Đã xử lý bởi @$handlerName',
                          style: const TextStyle(
                            color: Color(0xFF3B82F6),
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ] else ...[
                        const Icon(
                          Icons.handyman_outlined,
                          size: 16,
                          color: Color(0xFF9CA3AF),
                        ),
                        const SizedBox(width: 6),
                        const Text(
                          'Chưa giao việc',
                          style: TextStyle(
                            color: Color(0xFF6B7280),
                            fontSize: 13,
                            fontStyle: FontStyle.italic,
                          ),
                        ),
                      ],
                    ],
                  ),
                  Text(
                    _timeAgo(ticket['created_at']),
                    style: const TextStyle(
                      color: Color(0xFF9CA3AF),
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
