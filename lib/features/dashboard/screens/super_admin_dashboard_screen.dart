import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:locaticket/services/workspace_service.dart';
import 'super_admin_roles_screen.dart';

class SuperAdminDashboardScreen extends StatefulWidget {
  const SuperAdminDashboardScreen({super.key});

  @override
  State<SuperAdminDashboardScreen> createState() =>
      _SuperAdminDashboardScreenState();
}

class _SuperAdminDashboardScreenState extends State<SuperAdminDashboardScreen> {
  final supabase = Supabase.instance.client;
  bool _isLoading = true;

  // --- Các biến lưu trữ dữ liệu KPI toàn nền tảng ---
  int _totalWorkspaces = 0;
  int _totalTickets = 0;
  int _totalProfiles = 0;
  List<Map<String, dynamic>> _workspaces = [];

  @override
  void initState() {
    super.initState();
    _fetchPlatformData();
  }

  // --- HÀM TẠO CÔNG TY MỚI CHUẨN B2B ONBOARDING ---
  void _showCreateWorkspaceDialog() {
    final nameController = TextEditingController();
    final inviteController = TextEditingController();
    final emailController = TextEditingController(); // Email của Giám đốc
    bool isSubmitting = false;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) {
          return AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            title: const Column(
              children: [
                Icon(
                  Icons.domain_add_rounded,
                  size: 48,
                  color: Color(0xFF2563EB),
                ),
                SizedBox(height: 16),
                Text(
                  'Cấp mới Công ty',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 20),
                ),
                Text(
                  'Hệ thống sẽ tự động gửi email mời cho Admin',
                  style: TextStyle(
                    fontSize: 13,
                    color: Colors.grey,
                    fontWeight: FontWeight.normal,
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // --- Tên Công ty ---
                  TextField(
                    controller: nameController,
                    decoration: InputDecoration(
                      labelText: 'Tên Doanh nghiệp',
                      hintText: 'VD: Công ty TNHH LocaTicket',
                      prefixIcon: const Icon(Icons.business_rounded),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // --- Mã Mời / Mã Công ty ---
                  TextField(
                    controller: inviteController,
                    decoration: InputDecoration(
                      labelText: 'Mã Công ty (Dùng để định danh)',
                      hintText: 'VD: LOCATICKET',
                      prefixIcon: const Icon(Icons.qr_code_rounded),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // --- Email của Admin Công ty đó ---
                  TextField(
                    controller: emailController,
                    keyboardType: TextInputType.emailAddress,
                    decoration: InputDecoration(
                      labelText: 'Email của Giám đốc/Admin',
                      hintText: 'VD: ceo@locaticket.vn',
                      prefixIcon: const Icon(Icons.alternate_email_rounded),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            actionsPadding: const EdgeInsets.all(20),
            actions: [
              TextButton(
                onPressed: isSubmitting
                    ? null
                    : () => Navigator.pop(dialogContext),
                child: const Text(
                  'Hủy',
                  style: TextStyle(
                    color: Colors.grey,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              FilledButton(
                onPressed: isSubmitting
                    ? null
                    : () async {
                        final name = nameController.text.trim();
                        final invite = inviteController.text.trim();
                        final email = emailController.text.trim();

                        if (name.isEmpty || invite.isEmpty || email.isEmpty) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Vui lòng điền đủ thông tin!'),
                            ),
                          );
                          return;
                        }

                        setDialogState(() => isSubmitting = true);

                        try {
                          // Bước A: Tạo Công ty mới và lấy ID về
                          final newWorkspace = await supabase
                              .from('workspaces')
                              .insert({
                                'name': name,
                                'invite_code': invite,
                                'is_active': true,
                              })
                              .select('id')
                              .single();

                          final String wsId = newWorkspace['id'];

                          // Bước B: Mời Admin vào công ty mới tạo (gửi email)
                          final emailSent =
                              await WorkspaceService.inviteAdminToWorkspace(
                                email: email,
                                workspaceName: name,
                                workspaceId: wsId,
                                invitedByName:
                                    supabase.auth.currentUser?.email ??
                                    'Super Admin',
                                deepLinkUrl: 'locaticket://accept-invitation',
                              );

                          if (!mounted) return;
                          Navigator.pop(dialogContext);

                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                emailSent
                                    ? '✓ Đã tạo $name và gửi email mời đến $email!'
                                    : '✗ Tạo thành công nhưng lỗi khi gửi email.',
                              ),
                              backgroundColor: emailSent
                                  ? Colors.green
                                  : Colors.orange,
                              behavior: SnackBarBehavior.floating,
                            ),
                          );

                          _fetchPlatformData(); // Tải lại danh sách trên Dashboard
                        } catch (e) {
                          debugPrint('Lỗi: $e');
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('Lỗi hệ thống: $e'),
                                backgroundColor: Colors.red,
                              ),
                            );
                          }
                        } finally {
                          if (mounted)
                            setDialogState(() => isSubmitting = false);
                        }
                      },
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF2563EB),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 12,
                  ),
                ),
                child: isSubmitting
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 2,
                        ),
                      )
                    : const Text(
                        'Tạo & Gửi Lời mời',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _fetchPlatformData() async {
    setState(() => _isLoading = true);
    try {
      // 1. Đếm tổng số công ty khách hàng (Workspaces)
      _totalWorkspaces = await supabase
          .from('workspaces')
          .count(CountOption.exact);

      // 2. Đếm tổng số lượng vé sự cố trên toàn nền tảng
      _totalTickets = await supabase.from('tickets').count(CountOption.exact);

      // 3. Đếm tổng số người dùng
      _totalProfiles = await supabase.from('profiles').count(CountOption.exact);

      // 4. Lấy chi tiết danh sách các công ty để vẽ Thẻ
      final workspaceList = await supabase
          .from('workspaces')
          .select('*')
          .order('created_at', ascending: false);

      // 5. Đếm số người và số vé của từng công ty
      List<Map<String, dynamic>> enrichedWorkspaces = [];
      for (var ws in workspaceList) {
        final wsId = ws['id'];

        final tCount = await supabase
            .from('tickets')
            .count(CountOption.exact)
            .eq('workspace_id', wsId);

        // Đếm nhân viên từ bảng profiles (nơi lưu workspace_id)
        // KHÔNG dùng workspace_members vì không phải ai cũng có entry đó
        final pCount = await supabase
            .from('profiles')
            .count(CountOption.exact)
            .eq('workspace_id', wsId)
            .neq('role', 'USER'); // Chỉ đếm người đã được duyệt

        enrichedWorkspaces.add({
          ...ws,
          'total_tickets': tCount,
          'total_users': pCount,
        });
      }

      setState(() {
        _workspaces = enrichedWorkspaces;
      });
    } catch (e) {
      debugPrint('Lỗi tải dữ liệu nền tảng Super Admin: $e');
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
          'Trung tâm Điều phối Nền tảng',
          style: TextStyle(
            color: Colors.black,
            fontWeight: FontWeight.bold,
            fontSize: 18,
          ),
        ),
        backgroundColor: Colors.white,
        elevation: 0,
        actions: [
          IconButton(
            onPressed: () {},
            icon: const Icon(
              Icons.notifications_rounded,
              color: Colors.black54,
            ),
          ),
          const SizedBox(width: 8),
        ],
        iconTheme: const IconThemeData(color: Colors.black),
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(color: Color(0xFF2563EB)),
            )
          : RefreshIndicator(
              onRefresh: _fetchPlatformData,
              color: const Color(0xFF2563EB),
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // --- SECTION 1: SYSTEM HEALTH (2x2 GRID) ---
                    _buildSystemHealthSection(),
                    const SizedBox(height: 24),

                    // --- SECTION 2: TÓM TẮT TỔ CHỨC ---
                    _buildOrganizationSummaryCard(),
                    const SizedBox(height: 24),

                    // --- SECTION 4: DANH SÁCH CÔNG TY ---
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Quản lý Khách hàng (Tenants)',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF191F26),
                          ),
                        ),
                        IconButton(
                          onPressed: () {},
                          icon: const Icon(
                            Icons.filter_list_rounded,
                            color: Colors.black54,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // Vẽ danh sách công ty thật từ Database
                    _workspaces.isEmpty
                        ? const Center(
                            child: Padding(
                              padding: EdgeInsets.all(20),
                              child: Text(
                                'Chưa có công ty nào.',
                                style: TextStyle(color: Colors.grey),
                              ),
                            ),
                          )
                        : Column(
                            children: _workspaces
                                .map((ws) => _buildCompanyCard(ws))
                                .toList(),
                          ),
                  ],
                ),
              ),
            ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showCreateWorkspaceDialog(),
        backgroundColor: const Color(0xFF191F26),
        icon: const Icon(Icons.domain_add_rounded, color: Colors.white),
        label: const Text(
          'Cấp mới Công ty',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
      ),
    );
  }

  // ====================================================================
  // SYSTEM HEALTH SECTION — 2x2 Grid kiểu SaaS
  // ====================================================================
  Widget _buildSystemHealthSection() {
    final List<Map<String, dynamic>> cards = [
      {
        'title': 'Uptime',
        'value': '99.99%',
        'icon': Icons.check_circle_outline,
        'gradientStart': const Color(0xFF10B981), // emerald-500
        'gradientEnd': const Color(0xFF059669), // emerald-600
        'iconBg': const Color(0xFFD1FAE5), // emerald-100
        'iconColor': const Color(0xFF059669),
      },
      {
        'title': 'Tổng Tài khoản',
        'value': _totalProfiles.toString(),
        'icon': Icons.people_alt_rounded,
        'gradientStart': const Color(0xFF3B82F6), // blue-500
        'gradientEnd': const Color(0xFF2563EB), // blue-600
        'iconBg': const Color(0xFFDBEAFE), // blue-100
        'iconColor': const Color(0xFF2563EB),
      },
      {
        'title': 'Tổng Phiếu',
        'value': _totalTickets.toString(),
        'icon': Icons.confirmation_number_rounded,
        'gradientStart': const Color(0xFFA855F7), // purple-500
        'gradientEnd': const Color(0xFF9333EA), // purple-600
        'iconBg': const Color(0xFFF3E8FF), // purple-100
        'iconColor': const Color(0xFF9333EA),
      },
      {
        'title': 'API Latency',
        'value': '124ms',
        'icon': Icons.speed_rounded,
        'gradientStart': const Color(0xFFF97316), // orange-500
        'gradientEnd': const Color(0xFFEA580C), // orange-600
        'iconBg': const Color(0xFFFFEDD5), // orange-100
        'iconColor': const Color(0xFFEA580C),
      },
    ];

    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisSpacing: 14,
      mainAxisSpacing: 14,
      childAspectRatio: 1.25,
      children: cards.map((card) => _buildHealthCard(card)).toList(),
    );
  }

  Widget _buildHealthCard(Map<String, dynamic> card) {
    final Color gradStart = card['gradientStart'] as Color;
    final Color gradEnd = card['gradientEnd'] as Color;
    final Color iconBg = card['iconBg'] as Color;
    final Color iconColor = card['iconColor'] as Color;
    final IconData icon = card['icon'] as IconData;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: gradEnd.withAlpha(30),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
          BoxShadow(
            color: Colors.black.withAlpha(10),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            // --- Icon trong hình tròn gradient nhẹ ---
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(color: iconBg, shape: BoxShape.circle),
              child: Icon(icon, color: iconColor, size: 22),
            ),

            // --- Số liệu và nhãn ---
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Gradient text cho số liệu
                ShaderMask(
                  shaderCallback: (bounds) => LinearGradient(
                    colors: [gradStart, gradEnd],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ).createShader(bounds),
                  child: Text(
                    card['value'] as String,
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w900,
                      color: Colors.white, // phải trắng để ShaderMask tô lên
                      height: 1.1,
                    ),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  card['title'] as String,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF9CA3AF), // gray-400
                    letterSpacing: 0.2,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildOrganizationSummaryCard() {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF2563EB), Color(0xFF1E3A8A)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF2563EB).withAlpha((0.3 * 255).round()),
            blurRadius: 12,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Tổng số Tổ chức (Tenant)',
                style: TextStyle(
                  fontSize: 14,
                  color: Colors.white70,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                _totalWorkspaces.toString(),
                style: const TextStyle(
                  fontSize: 36,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                ),
              ),
            ],
          ),
          const Icon(
            Icons.corporate_fare_rounded,
            size: 56,
            color: Colors.white30,
          ),
        ],
      ),
    );
  }

  Widget _buildCompanyCard(Map<String, dynamic> workspace) {
    final String name = workspace['name'] ?? 'Công ty không tên';
    final int userCount = workspace['total_users'] ?? 0;
    final int ticketCount = workspace['total_tickets'] ?? 0;

    String shortName = name.length > 2
        ? name.substring(0, 2).toUpperCase()
        : name.toUpperCase();

    final bool isActive = workspace['is_active'] ?? true;
    Color statusColor = isActive
        ? const Color(0xFF10B981)
        : const Color(0xFFEF4444);
    String statusText = isActive ? 'Hoạt động' : 'Tạm khóa';

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: const Color(0xFFEFF6FF),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Center(
              child: Text(
                shortName,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF2563EB),
                  fontSize: 16,
                ),
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '$userCount nhân viên',
                  style: const TextStyle(fontSize: 12, color: Colors.grey),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '$ticketCount vé',
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                statusText,
                style: TextStyle(
                  fontSize: 12,
                  color: statusColor,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(width: 8),
          PopupMenuButton<String>(
            icon: const Icon(
              Icons.more_vert_rounded,
              size: 20,
              color: Colors.grey,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            color: Colors.white,
            elevation: 4,
            offset: const Offset(
              0,
              40,
            ), // Đẩy menu lùi xuống dưới nút 3 chấm một chút
            onSelected: (value) async {
              // --- Xử lý khi chọn "Xem chi tiết" ---
              if (value == 'details') {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => SuperAdminRolesScreen(
                      workspaceId: workspace['id'].toString(),
                      workspaceName: name,
                    ),
                  ),
                );
              }
              // --- Xử lý khi chọn "Khóa / Mở khóa" ---
              else if (value == 'toggle_lock') {
                showDialog(
                  context: context,
                  barrierDismissible: false,
                  builder: (c) =>
                      const Center(child: CircularProgressIndicator()),
                );

                try {
                  await supabase
                      .from('workspaces')
                      .update({'is_active': !isActive})
                      .eq('id', workspace['id']);

                  if (mounted) {
                    Navigator.pop(context);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          !isActive
                              ? 'Đã mở khóa công ty thành công!'
                              : 'Đã tạm khóa công ty.',
                        ),
                        backgroundColor: !isActive ? Colors.green : Colors.red,
                        behavior: SnackBarBehavior.floating,
                      ),
                    );
                    _fetchPlatformData(); // Refresh lại danh sách
                  }
                } catch (e) {
                  if (mounted) {
                    Navigator.pop(context);
                    ScaffoldMessenger.of(
                      context,
                    ).showSnackBar(SnackBar(content: Text('Lỗi cập nhật: $e')));
                  }
                }
              }
              // --- Xử lý khi chọn "Chỉnh sửa" ---
              else if (value == 'edit') {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Tính năng chỉnh sửa đang phát triển'),
                  ),
                );
              }
            },
            itemBuilder: (BuildContext context) => [
              // Lựa chọn 1
              const PopupMenuItem(
                value: 'details',
                child: Row(
                  children: [
                    Icon(
                      Icons.people_alt_rounded,
                      size: 18,
                      color: Color(0xFF2563EB),
                    ),
                    SizedBox(width: 12),
                    Text(
                      'Phân quyền & Nhân sự',
                      style: TextStyle(fontWeight: FontWeight.w500),
                    ),
                  ],
                ),
              ),
              // Lựa chọn 2
              const PopupMenuItem(
                value: 'edit',
                child: Row(
                  children: [
                    Icon(
                      Icons.edit_note_rounded,
                      size: 18,
                      color: Color(0xFFF59E0B),
                    ),
                    SizedBox(width: 12),
                    Text(
                      'Chỉnh sửa',
                      style: TextStyle(fontWeight: FontWeight.w500),
                    ),
                  ],
                ),
              ),
              // Đường kẻ ngang phân cách
              const PopupMenuDivider(),

              // Lựa chọn 3: Khóa/Mở khóa (Chữ màu nổi bật)
              PopupMenuItem(
                value: 'toggle_lock',
                child: Row(
                  children: [
                    Icon(
                      isActive
                          ? Icons.lock_outline_rounded
                          : Icons.lock_open_rounded,
                      size: 18,
                      color: isActive ? Colors.red : Colors.green,
                    ),
                    const SizedBox(width: 12),
                    Text(
                      isActive ? 'Tạm khóa' : 'Mở khóa',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: isActive ? Colors.red : Colors.green,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
