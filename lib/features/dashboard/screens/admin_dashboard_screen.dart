import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../ticket/screens/qr_scanner_screen.dart';
import '../../ticket/screens/ticket_detail_screen.dart';
import '../../ticket/screens/add_device_screen.dart';
import '../../admin/screens/team_management_screen.dart';
import '../../admin/screens/asset_management_screen.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../../admin/screens/filtered_ticket_screen.dart';
import '../../admin/screens/performance_detail_screen.dart';

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  final supabase = Supabase.instance.client;

  Future<Map<String, dynamic>> _fetchDashboardData() async {
    final userId = supabase.auth.currentUser!.id;

    // 1. Lấy Role, TÊN (full_name) VÀ CẢ workspace_id
    final profileData = await supabase
        .from('profiles')
        .select('role, full_name, workspace_id') // Đã thêm workspace_id vào đây
        .eq('id', userId)
        .maybeSingle();

    final role = profileData?['role']?.toString().toUpperCase() ?? 'ADMIN';
    final fullName = profileData?['full_name']?.toString() ?? 'Quản trị viên';
    
    // Đã sửa 'profile' thành 'profileData'
    final currentWorkspaceId = profileData?['workspace_id']; 

    // Kiểm tra an toàn: Nếu user chưa có công ty, trả về danh sách rỗng để tránh lỗi Crash App
    if (currentWorkspaceId == null) {
      return {
        'role': role,
        'fullName': fullName,
        'tickets': [],
        'pendingUsers': [],
        'assets': [],
      };
    }

    // 2. Lấy dữ liệu Phiếu (Chỉ lấy vé của CÔNG TY HIỆN TẠI)
    final tickets = await supabase
        .from('tickets')
        .select()
        .eq('workspace_id', currentWorkspaceId) // Đưa eq lên trước cho đúng logic nối chuỗi
        .order('created_at', ascending: false); // Đã bỏ dấu chấm phẩy (;) dư thừa

    // 3. Lấy danh sách user chờ duyệt (Chỉ của CÔNG TY HIỆN TẠI)
    final pendingUsers = await supabase
        .from('profiles')
        .select()
        .eq('role', 'USER')
        .eq('workspace_id', currentWorkspaceId); // Bổ sung bộ lọc công ty

    // 4. Lấy danh sách thiết bị (Chỉ của CÔNG TY HIỆN TẠI)
    final assets = await supabase
        .from('assets')
        .select()
        .eq('workspace_id', currentWorkspaceId) // Bổ sung bộ lọc công ty
        .limit(3);

    return {
      'role': role,
      'fullName': fullName,
      'tickets': tickets,
      'pendingUsers': pendingUsers,
      'assets': assets,
    };
  }

  Future<void> _refreshData() async {
    setState(() {});
  }

  // Hàm Duyệt quyền nhân sự
  Future<void> _approveUser(String userId, String newRole) async {
    try {
      await supabase
          .from('profiles')
          .update({
            'role': newRole,
            'is_active': true, // Bật active khi được duyệt
          })
          .eq('id', userId);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Đã cấp quyền $newRole thành công!'),
          backgroundColor: Colors.green,
        ),
      );
      _refreshData();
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
      backgroundColor: const Color(0xFFF9FAFB),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF9FAFB),
        elevation: 0,
        title: const Text(
          'Admin Console',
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
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(color: Color(0xFF2563EB)),
            );
          }
          if (snapshot.hasError) {
            return Center(child: Text('Lỗi tải dữ liệu: ${snapshot.error}'));
          }

          final data = snapshot.data!;
          final role = data['role'] as String;
          final fullName = data['fullName'] as String;
          final tickets = data['tickets'] as List<dynamic>;
          final pendingUsers = data['pendingUsers'] as List<dynamic>;
          final assets = data['assets'] as List<dynamic>;

          final total = tickets.length;
          final closed = tickets.where((t) => t['status'] == 'CLOSED').length;
          final open = tickets.where((t) => t['status'] == 'OPEN').length;
          final inProgress = tickets
              .where((t) => t['status'] == 'IN_PROGRESS')
              .length;
          final urgent = tickets
              .where(
                (t) => t['priority'] == 'URGENT' && t['status'] != 'CLOSED',
              )
              .length;

          double completionRate = total > 0 ? (closed / total) : 0.0;
          int ratePercent = (completionRate * 100).round();

          final now = DateTime.now();
          final overdue = tickets.where((t) {
            if (t['status'] == 'CLOSED' || t['created_at'] == null) {
              return false;
            }
            return now.difference(DateTime.parse(t['created_at'])).inHours > 24;
          }).length;
          final listUrgentTickets = tickets
              .where(
                (t) => t['priority'] == 'URGENT' && t['status'] != 'CLOSED',
              )
              .toList();
          final listOverdueTickets = tickets.where((t) {
            if (t['status'] == 'CLOSED' || t['created_at'] == null) {
              return false;
            }
            return now.difference(DateTime.parse(t['created_at'])).inHours > 24;
          }).toList();
          final recentTickets = tickets.take(5).toList();

          // Dịch Role sang Tiếng Việt cho đẹp
          String roleDisplay = 'Quản lý';
          if (role == 'ADMIN') {
            roleDisplay = 'Quản trị viên';
          }

          return RefreshIndicator(
            onRefresh: _refreshData,
            color: const Color(0xFF2563EB),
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
                      color: const Color(0xFF3B82F6).withAlpha((0.1*255).round()),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      roleDisplay,
                      style: const TextStyle(
                        color: Color(0xFF3B82F6),
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(height: 32),

                  // --- NÚT TẠO MÃ QR ---
                  _buildAdminActionHeader(),
                  const SizedBox(height: 32),

                  // --- HIỆU SUẤT TỔNG QUAN ---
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
                        onPressed: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => PerformanceDetailScreen(
                                tickets:
                                    tickets, // Truyền toàn bộ data vé sang để phân tích
                              ),
                            ),
                          );
                        },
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

                  // --- CẢNH BÁO QUAN TRỌNG ---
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
                          onTap: () {
                            //
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => FilteredTicketScreen(
                                  title: 'Sự cố khẩn cấp',
                                  tickets: listUrgentTickets,
                                ),
                              ),
                            );
                          },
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
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => FilteredTicketScreen(
                                  title: 'Phiếu quá hạn',
                                  tickets: listOverdueTickets,
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 32),

                  // --- QUẢN LÝ ĐỘI NGŨ ---
                  _buildSectionTitle(
                    'Quản lý đội ngũ',
                    '${pendingUsers.length} chờ duyệt',
                    onTapBadge: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => const TeamManagementScreen(),
                        ),
                      );
                    },
                  ),
                  _buildPendingUsersList(pendingUsers),
                  const SizedBox(height: 32),

                  // --- ĐỘI THIẾT BỊ ---
                  _buildSectionTitle(
                    'Đội thiết bị',
                    'Xem tất cả',
                    onTapBadge: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => const AssetManagementScreen(),
                        ),
                      );
                    },
                  ),
                  _buildAssetList(assets),
                  const SizedBox(height: 32),

                  // --- THỐNG KÊ VÉ HỖ TRỢ ---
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

                  // --- PHIẾU YÊU CẦU MỚI NHẤT ---
                  const Text(
                    'Phiếu yêu cầu mới nhất',
                    style: TextStyle(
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
                  else ...recentTickets.map((ticket) => _buildRecentTicketCard(ticket)),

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
        icon: const Icon(Icons.support_agent_rounded, color: Colors.white),
        label: const Text(
          'Báo sự cố',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
      ),
    );
  }

  // =========================================================================
  // CÁC WIDGET THÀNH PHẦN
  // =========================================================================

  Widget _buildAdminActionHeader() {
    return InkWell(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (context) => const AddDeviceScreen()),
        ).then((_) => _refreshData());
      },
      borderRadius: BorderRadius.circular(16),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFF1E3A8A), Color(0xFF2563EB)],
          ),
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF2563EB).withAlpha((0.3*255).round()),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: const Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Điều khiển Không gian',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  'Thêm thiết bị mới vào hệ thống',
                  style: TextStyle(color: Colors.white70, fontSize: 12),
                ),
              ],
            ),
            Icon(Icons.qr_code_scanner_rounded, color: Colors.white, size: 36),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionTitle(
    String title,
    String subtitle, {
    VoidCallback? onTapBadge,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Color(0xFF191F26),
            ),
          ),
          InkWell(
            onTap: onTapBadge, // Kích hoạt sự kiện bấm vào nút
            borderRadius: BorderRadius.circular(12),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0xFFFFEDD5),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                subtitle,
                style: const TextStyle(
                  color: Color(0xFF9A3412),
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPendingUsersList(List<dynamic> pendingUsers) {
    if (pendingUsers.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFE5E7EB)),
        ),
        child: const Text(
          'Hiện không có yêu cầu phê duyệt nào.',
          style: TextStyle(color: Colors.grey),
          textAlign: TextAlign.center,
        ),
      );
    }

    // GIỚI HẠN CHỈ HIỂN THỊ TỐI ĐA 3 NGƯỜI TRÊN DASHBOARD
    final topPending = pendingUsers.take(3).toList();

    return Column(
      children: topPending
          .map(
            (user) => Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFE5E7EB)),
              ),
              child: Row(
                children: [
                  const CircleAvatar(
                    backgroundColor: Color(0xFFEEF2FF),
                    child: Icon(Icons.person, color: Color(0xFF2563EB)),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          user['full_name'] ?? 'Người dùng mới',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                          ),
                        ),
                        const Text(
                          'Đang chờ cấp quyền',
                          style: TextStyle(color: Colors.grey, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  // NÚT PHÂN QUYỀN MỞ POPUP
                  FilledButton.tonal(
                    onPressed: () {
                      _showRolePicker(
                        user['id'],
                        user['full_name'] ?? 'Nhân viên',
                      );
                    },
                    child: const Text('Phân quyền'),
                  ),
                ],
              ),
            ),
          )
          .toList(),
    );
  }

  // Hàm mở Popup chọn quyền ngay trên Dashboard
  void _showRolePicker(String userId, String userName) {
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
            ListTile(
              leading: const Icon(Icons.support_agent, color: Colors.blue),
              title: const Text('Nhân viên (STAFF)'),
              onTap: () {
                if (mounted) {
                  Navigator.pop(context);
                }
                _approveUser(userId, 'STAFF');
              },
            ),
            ListTile(
              leading: const Icon(Icons.build_rounded, color: Colors.orange),
              title: const Text('Kỹ thuật viên (HANDLER)'),
              onTap: () {
                if (mounted) {
                  Navigator.pop(context);
                }
                _approveUser(userId, 'HANDLER');
              },
            ),
            ListTile(
              leading: const Icon(Icons.pie_chart, color: Colors.green),
              title: const Text('Quản lý (MANAGER)'),
              onTap: () {
                if (mounted) {
                  Navigator.pop(context);
                }
                _approveUser(userId, 'MANAGER');
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAssetList(List<dynamic> assets) {
    if (assets.isEmpty)
      return const Text(
        'Chưa có thiết bị nào trong hệ thống.',
        style: TextStyle(color: Colors.grey),
      );

    // Đảm bảo chỉ hiện đúng 3 cái ngoài Dashboard
    final topAssets = assets.take(3).toList();

    return Column(
      children: topAssets.map((asset) {
        // Xử lý tách tên cho đẹp
        String rawName = asset['name'] ?? 'Thiết bị không tên';
        String cleanName = rawName;
        if (rawName.startsWith('[')) {
          int closeIdx = rawName.indexOf(']');
          if (closeIdx != -1)
            cleanName = rawName.substring(closeIdx + 1).trim();
        }

        return InkWell(
          // Dùng InkWell để bắt sự kiện Click
          onTap: () => _showAssetQRDialog(asset, cleanName),
          borderRadius: BorderRadius.circular(16),
          child: Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFE5E7EB)),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEEF2FF),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.qr_code_2_rounded,
                    color: Color(0xFF2563EB),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        cleanName,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Mã: ${asset['qr_code_data'] ?? 'N/A'}',
                        style: const TextStyle(
                          color: Colors.grey,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(
                  Icons.remove_red_eye_rounded,
                  color: Colors.grey,
                  size: 20,
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  // Thêm hàm hiển thị QR nhanh ngoài Dashboard
  void _showAssetQRDialog(dynamic asset, String cleanName) {
    final qrData = asset['qr_code_data'] ?? '';
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        contentPadding: const EdgeInsets.all(24),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              cleanName,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.grey.shade300),
              ),
              child: SizedBox(
                width: 200,
                height: 200,
                child: QrImageView(
                  data: qrData,
                  version: QrVersions.auto,
                  backgroundColor: Colors.white,
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Mã QL: $qrData',
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                color: Color(0xFF2563EB),
              ),
            ),
          ],
        ),
        actions: [
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: () => Navigator.pop(context),
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF2563EB),
              ),
              child: const Text('Đóng'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCompletionRateCard(int ratePercent, double rateDecimal) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE5E7EB)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha((0.02*255).round()),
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
    );
  }

  Widget _buildWarningCard({
    required IconData icon,
    required String count,
    required String title,
    required Color textColor,
    required Color bgColor,
    required String badgeText,
    VoidCallback? onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: textColor.withAlpha((0.2*255).round())),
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
                      color: textColor.withAlpha((0.1*255).round()),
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
                color: textColor.withAlpha((0.8*255).round()),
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
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE5E7EB)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha((0.02*255).round()),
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
                color: statusColor.withAlpha((0.1*255).round()),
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
