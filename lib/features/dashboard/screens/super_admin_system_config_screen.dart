import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class SuperAdminSystemConfigScreen extends StatefulWidget {
  const SuperAdminSystemConfigScreen({super.key});

  @override
  State<SuperAdminSystemConfigScreen> createState() =>
      _SuperAdminSystemConfigScreenState();
}

class _SuperAdminSystemConfigScreenState
    extends State<SuperAdminSystemConfigScreen>
    with TickerProviderStateMixin {
  final supabase = Supabase.instance.client;
  late TabController _tabController;

  // System Config Data
  String _platformName = 'LocaTicket';
  String _platformUrl = 'https://locaticket.app';
  String _supportEmail = 'support@locaticket.app';
  String _supportPhone = '+84 123 456 789';
  String _selectedTimezone = 'Asia/Ho_Chi_Minh';
  String _selectedLanguage = 'vi';
  String _selectedMode = 'production';

  // Features
  Map<String, bool> _features = {
    'registration_enabled': true,
    'email_notifications': true,
    'two_factor_auth': true,
    'maintenance_mode': false,
    'api_rate_limiting': true,
    'mobile_app_access': true,
  };

  int _apiRateLimit = 1000;

  // Security
  int _passwordMinLength = 8;
  bool _requireUppercase = true;
  bool _requireNumbers = true;
  bool _requireSpecialChars = true;
  int _passwordExpirationDays = 90;
  int _sessionTimeoutMinutes = 30;
  bool _autoLogout = true;
  bool _multipleSessionsAllowed = false;

  // Users and Roles
  List<Map<String, dynamic>> _allUsers = [];
  bool _isLoading = true;
  String _userSearchQuery = '';
  String _userFilterStatus = 'all';

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 6, vsync: this);
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    try {
      // Load all users
      final usersRes = await supabase.from('profiles').select('*');

      setState(() {
        _allUsers = List<Map<String, dynamic>>.from(usersRes as List);
      });
    } catch (e) {
      debugPrint('Error loading system config data: $e');
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  // ============ HELPER METHODS ============

  List<Map<String, dynamic>> get _filteredUsers {
    return _allUsers.where((user) {
      final name = (user['full_name'] ?? '').toString().toLowerCase();
      final email = (user['email'] ?? '').toString().toLowerCase();
      final matchesSearch =
          name.contains(_userSearchQuery.toLowerCase()) ||
          email.contains(_userSearchQuery.toLowerCase());

      if (_userFilterStatus == 'all') return matchesSearch;
      final status = user['status'] ?? 'active';
      return matchesSearch && status == _userFilterStatus;
    }).toList();
  }

  void _saveGeneralConfig() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text(' Cập nhật cấu hình chung thành công')),
    );
  }

  void _saveFeatures() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Cập nhật tính năng thành công')),
    );
  }

  void _saveSecurity() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Cập nhật bảo mật thành công')),
    );
  }

  Future<void> _updateUserStatus(String userId, String newStatus) async {
    try {
      await supabase
          .from('profiles')
          .update({'status': newStatus})
          .eq('id', userId);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(' Cập nhật trạng thái người dùng thành công')),
        );
      }
      await _loadData();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('❌ Lỗi: $e')));
      }
    }
  }

  // ============ BUILD METHODS ============

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF9FAFB),
      appBar: AppBar(
        title: const Text(
          'Cấu hình Hệ thống',
          style: TextStyle(
            color: Colors.black,
            fontWeight: FontWeight.bold,
            fontSize: 18,
          ),
        ),
        backgroundColor: Colors.white,
        elevation: 0,
        bottom: TabBar(
          controller: _tabController,
          isScrollable: true,
          labelColor: const Color(0xFF2563EB),
          unselectedLabelColor: Colors.grey,
          indicatorColor: const Color(0xFF2563EB),
          tabs: const [
            Tab(text: '📊 Sức khỏe'),
            Tab(text: '⚙️ Cấu hình'),
            Tab(text: '✨ Tính năng'),
            Tab(text: '🔒 Bảo mật'),
            Tab(text: '👥 Người dùng'),
            Tab(text: '🔑 Quyền hạn'),
          ],
        ),
        iconTheme: const IconThemeData(color: Colors.black),
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(color: Color(0xFF2563EB)),
            )
          : TabBarView(
              controller: _tabController,
              children: [
                _buildSystemHealthTab(),
                _buildGeneralConfigTab(),
                _buildFeaturesTab(),
                _buildSecurityTab(),
                _buildUsersTab(),
                _buildRolesTab(),
              ],
            ),
    );
  }

  // TAB 1: SYSTEM HEALTH
  Widget _buildSystemHealthTab() {
    return RefreshIndicator(
      onRefresh: _loadData,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              '📊 Tóm tắt Sức khỏe Hệ thống',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _buildHealthMetricCard(
                    'Uptime',
                    '99.98%',
                    const Color(0xFFEEF2FF),
                    const Color(0xFF2563EB),
                    '✅',
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildHealthMetricCard(
                    'Active Users',
                    '${_allUsers.where((u) => (u['status'] ?? 'active') == 'active').length}',
                    const Color(0xFFECFDF5),
                    const Color(0xFF10B981),
                    '👥',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _buildHealthMetricCard(
                    'DB Size',
                    '2.5GB',
                    const Color(0xFFFDF2F8),
                    const Color(0xFFDB2777),
                    '💾',
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildHealthMetricCard(
                    'API Response',
                    '245ms',
                    const Color(0xFFFEF3C7),
                    const Color(0xFFF59E0B),
                    '⚡',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.grey.shade200),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Hiệu suất API (24h gần nhất)',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: List.generate(12, (index) {
                      final height =
                          20.0 + (index % 4 * 15) + (index == 10 ? 10 : 0);
                      return Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 16,
                            height: height,
                            decoration: BoxDecoration(
                              color: index == 10
                                  ? const Color(0xFF2563EB)
                                  : const Color(0xFFE5E7EB),
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${index + 1}h',
                            style: const TextStyle(
                              fontSize: 10,
                              color: Colors.grey,
                            ),
                          ),
                        ],
                      );
                    }),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: const [
                          Text(
                            'Tỉ lệ thành công',
                            style: TextStyle(color: Colors.grey, fontSize: 12),
                          ),
                          SizedBox(height: 4),
                          Text(
                            '99.8%',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                        ],
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: const [
                          Text(
                            'Tổng request',
                            style: TextStyle(color: Colors.grey, fontSize: 12),
                          ),
                          SizedBox(height: 4),
                          Text(
                            '45,230',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                        ],
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: const [
                          Text(
                            'Lỗi ghi nhận',
                            style: TextStyle(color: Colors.grey, fontSize: 12),
                          ),
                          SizedBox(height: 4),
                          Text(
                            '98',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                              color: Color(0xFFDC2626),
                            ),
                          ),
                        ],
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
  }

  Widget _buildHealthMetricCard(
    String title,
    String value,
    Color bgColor,
    Color textColor,
    String emoji,
  ) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: textColor.withAlpha(50)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(emoji, style: const TextStyle(fontSize: 24)),
          const SizedBox(height: 8),
          Text(
            title,
            style: TextStyle(
              fontSize: 12,
              color: textColor.withAlpha((0.7 * 255).toInt()),
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: textColor,
            ),
          ),
        ],
      ),
    );
  }

  // TAB 2: GENERAL CONFIG
  Widget _buildGeneralConfigTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Cấu hình Chung',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 20),
          _buildTextField('Tên Nền tảng', _platformName, (value) {
            _platformName = value;
          }),
          const SizedBox(height: 16),
          _buildTextField('URL Nền tảng', _platformUrl, (value) {
            _platformUrl = value;
          }),
          const SizedBox(height: 16),
          _buildTextField('Email Hỗ trợ', _supportEmail, (value) {
            _supportEmail = value;
          }),
          const SizedBox(height: 16),
          _buildTextField('Số điện thoại', _supportPhone, (value) {
            _supportPhone = value;
          }),
          const SizedBox(height: 20),
          _buildDropdown(
            'Múi giờ (Timezone)',
            _selectedTimezone,
            ['Asia/Ho_Chi_Minh', 'Asia/Bangkok', 'UTC', 'America/New_York'],
            (value) {
              setState(() => _selectedTimezone = value ?? _selectedTimezone);
            },
          ),
          const SizedBox(height: 16),
          _buildDropdown(
            'Ngôn ngữ mặc định',
            _selectedLanguage,
            ['vi', 'en', 'zh', 'ja'],
            (value) {
              setState(() => _selectedLanguage = value ?? _selectedLanguage);
            },
          ),
          const SizedBox(height: 20),
          const Text(
            'Mode hoạt động',
            style: TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 12,
              color: Colors.grey,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: RadioListTile<String>(
                  value: 'production',
                  groupValue: _selectedMode,
                  onChanged: (value) {
                    setState(() => _selectedMode = value ?? _selectedMode);
                  },
                  title: const Text('Production'),
                ),
              ),
              Expanded(
                child: RadioListTile<String>(
                  value: 'development',
                  groupValue: _selectedMode,
                  onChanged: (value) {
                    setState(() => _selectedMode = value ?? _selectedMode);
                  },
                  title: const Text('Development'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          Row(
            children: [
              Expanded(
                child: FilledButton(
                  onPressed: _saveGeneralConfig,
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF2563EB),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                  child: const Text('💾 Lưu'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: OutlinedButton(
                  onPressed: () => _loadData(),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                  child: const Text('🔄 Reset'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // TAB 3: FEATURES
  Widget _buildFeaturesTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Quản lý Tính năng',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 20),
          ..._features.entries.map((entry) {
            final featureName = entry.key;
            final isEnabled = entry.value;

            String displayName = '';
            String description = '';

            switch (featureName) {
              case 'registration_enabled':
                displayName = 'Cho phép đăng ký tài khoản mới';
                description = 'Người ngoài có thể tạo tài khoản mới';
                break;
              case 'email_notifications':
                displayName = 'Gửi email thông báo';
                description = 'Hệ thống sẽ gửi email alerts cho người dùng';
                break;
              case 'two_factor_auth':
                displayName = 'Two-Factor Authentication (2FA)';
                description = 'Yêu cầu xác minh OTP';
                break;
              case 'maintenance_mode':
                displayName = 'Maintenance Mode';
                description = 'Tắt hệ thống để bảo trì';
                break;
              case 'api_rate_limiting':
                displayName = 'API Rate Limiting';
                description = 'Giới hạn số lượng request/phút';
                break;
              case 'mobile_app_access':
                displayName = 'Mobile App Access';
                description = 'Cho phép truy cập từ mobile app';
                break;
            }

            return Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.grey.shade200),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              displayName,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 13,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              description,
                              style: const TextStyle(
                                fontSize: 12,
                                color: Colors.grey,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Switch(
                        value: isEnabled,
                        onChanged: (value) {
                          setState(() => _features[featureName] = value);
                        },
                        activeColor: const Color(0xFF2563EB),
                      ),
                    ],
                  ),
                  if (featureName == 'api_rate_limiting' && isEnabled)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: _buildTextField(
                        'Giá trị limit (requests/minute)',
                        _apiRateLimit.toString(),
                        (value) {
                          _apiRateLimit = int.tryParse(value) ?? 1000;
                        },
                      ),
                    ),
                ],
              ),
            );
          }).toList(),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: _saveFeatures,
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF2563EB),
              minimumSize: const Size(double.infinity, 48),
            ),
            child: const Text('💾 Lưu Tính năng'),
          ),
        ],
      ),
    );
  }

  // TAB 4: SECURITY
  Widget _buildSecurityTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Password Policy
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  '🔐 Quy tắc Mật khẩu',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                ),
                const SizedBox(height: 16),
                _buildNumberField(
                  'Chiều dài tối thiểu (ký tự)',
                  _passwordMinLength,
                  (value) {
                    _passwordMinLength = value;
                  },
                ),
                const SizedBox(height: 12),
                _buildCheckboxTile('Yêu cầu chữ hoa (A-Z)', _requireUppercase, (
                  value,
                ) {
                  setState(() => _requireUppercase = value);
                }),
                _buildCheckboxTile('Yêu cầu chữ số (0-9)', _requireNumbers, (
                  value,
                ) {
                  setState(() => _requireNumbers = value);
                }),
                _buildCheckboxTile(
                  'Yêu cầu ký tự đặc biệt (@#\$%)',
                  _requireSpecialChars,
                  (value) {
                    setState(() => _requireSpecialChars = value);
                  },
                ),
                const SizedBox(height: 12),
                _buildNumberField(
                  'Hết hạn mật khẩu (ngày)',
                  _passwordExpirationDays,
                  (value) {
                    _passwordExpirationDays = value;
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          // Session Management
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  '🔑 Quản lý Phiên làm việc',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                ),
                const SizedBox(height: 16),
                _buildNumberField(
                  'Session Timeout (phút)',
                  _sessionTimeoutMinutes,
                  (value) {
                    _sessionTimeoutMinutes = value;
                  },
                ),
                const SizedBox(height: 12),
                _buildCheckboxTile(
                  'Tự động đăng xuất khi hết thời gian',
                  _autoLogout,
                  (value) {
                    setState(() => _autoLogout = value);
                  },
                ),
                _buildCheckboxTile(
                  'Cho phép đăng nhập từ nhiều thiết bị cùng lúc',
                  _multipleSessionsAllowed,
                  (value) {
                    setState(() => _multipleSessionsAllowed = value);
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: _saveSecurity,
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF2563EB),
              minimumSize: const Size(double.infinity, 48),
            ),
            child: const Text('💾 Lưu Cài đặt Bảo mật'),
          ),
        ],
      ),
    );
  }

  // TAB 5: USERS
  Widget _buildUsersTab() {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              TextField(
                onChanged: (value) {
                  setState(() => _userSearchQuery = value);
                },
                decoration: InputDecoration(
                  hintText: 'Tìm kiếm người dùng...',
                  prefixIcon: const Icon(Icons.search),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              DropdownButton<String>(
                value: _userFilterStatus,
                isExpanded: true,
                items: const [
                  DropdownMenuItem(
                    value: 'all',
                    child: Text('Tất cả trạng thái'),
                  ),
                  DropdownMenuItem(value: 'active', child: Text('✅ Active')),
                  DropdownMenuItem(
                    value: 'inactive',
                    child: Text('⏸️ Inactive'),
                  ),
                  DropdownMenuItem(value: 'blocked', child: Text('❌ Blocked')),
                ],
                onChanged: (value) {
                  if (value != null) {
                    setState(() => _userFilterStatus = value);
                  }
                },
              ),
            ],
          ),
        ),
        Expanded(
          child: _filteredUsers.isEmpty
              ? const Center(child: Text('Không tìm thấy người dùng nào'))
              : ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: _filteredUsers.length,
                  itemBuilder: (context, index) {
                    final user = _filteredUsers[index];
                    final name = user['full_name'] ?? 'Người dùng';
                    final email = user['email'] ?? '';

                    return Card(
                      margin: const EdgeInsets.only(bottom: 12),
                      child: ListTile(
                        leading: CircleAvatar(
                          child: Text(
                            name.isNotEmpty ? name[0].toUpperCase() : 'U',
                          ),
                        ),
                        title: Text(name),
                        subtitle: Text(email),
                        trailing: PopupMenuButton(
                          itemBuilder: (context) => [
                            PopupMenuItem(
                              onTap: () =>
                                  _updateUserStatus(user['id'], 'active'),
                              child: const Text('✅ Kích hoạt'),
                            ),
                            PopupMenuItem(
                              onTap: () =>
                                  _updateUserStatus(user['id'], 'inactive'),
                              child: const Text('⏸️ Vô hiệu hóa'),
                            ),
                            PopupMenuItem(
                              onTap: () =>
                                  _updateUserStatus(user['id'], 'blocked'),
                              child: const Text('❌ Chặn'),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  // TAB 6: ROLES
  Widget _buildRolesTab() {
    const defaultRoles = [
      {
        'name': 'SUPER_ADMIN',
        'permissions': [
          'Manage Platform Settings',
          'View All Workspaces',
          'Manage Users',
          'View Audit Logs',
          'System Configuration',
        ],
      },
      {
        'name': 'ADMIN',
        'permissions': [
          'Manage Workspace',
          'Create/Edit Tickets',
          'Manage Team Members',
          'View Reports',
        ],
      },
      {
        'name': 'MANAGER',
        'permissions': [
          'Assign Tickets',
          'View Team Performance',
          'Create Reports',
        ],
      },
      {
        'name': 'HANDLER',
        'permissions': [
          'View Assigned Tickets',
          'Update Ticket Status',
          'Add Comments',
        ],
      },
      {
        'name': 'STAFF',
        'permissions': ['Create Tickets', 'View Own Tickets', 'Add Comments'],
      },
    ];

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '🔑 Quản lý Quyền hạn',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 20),
          ...defaultRoles.map((role) {
            return Container(
              margin: const EdgeInsets.only(bottom: 16),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.grey.shade200),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '📍 ${role['name']}',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                      ),
                      Row(
                        children: [
                          IconButton(
                            icon: const Icon(Icons.edit, size: 18),
                            onPressed: () {},
                            tooltip: 'Chỉnh sửa',
                          ),
                          IconButton(
                            icon: const Icon(
                              Icons.delete,
                              size: 18,
                              color: Colors.red,
                            ),
                            onPressed: () {},
                            tooltip: 'Xóa',
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: (role['permissions'] as List).map<Widget>((
                      permission,
                    ) {
                      return Chip(
                        label: Text(permission as String),
                        backgroundColor: const Color(0xFFEEF2FF),
                        labelStyle: const TextStyle(
                          color: Color(0xFF2563EB),
                          fontSize: 11,
                        ),
                      );
                    }).toList(),
                  ),
                ],
              ),
            );
          }).toList(),
        ],
      ),
    );
  }

  // ============ HELPER WIDGETS ============

  Widget _buildTextField(
    String label,
    String initialValue,
    Function(String) onChanged,
  ) {
    final controller = TextEditingController(text: initialValue);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: 12,
            color: Colors.grey,
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: controller,
          onChanged: onChanged,
          decoration: InputDecoration(
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 10,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildNumberField(
    String label,
    int initialValue,
    Function(int) onChanged,
  ) {
    final controller = TextEditingController(text: initialValue.toString());
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: 12,
            color: Colors.grey,
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          onChanged: (value) {
            onChanged(int.tryParse(value) ?? initialValue);
          },
          decoration: InputDecoration(
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 10,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildDropdown(
    String label,
    String value,
    List<String> items,
    Function(String?) onChanged,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: 12,
            color: Colors.grey,
          ),
        ),
        const SizedBox(height: 8),
        DropdownButtonFormField<String>(
          value: value,
          items: items
              .map((item) => DropdownMenuItem(value: item, child: Text(item)))
              .toList(),
          onChanged: onChanged,
          decoration: InputDecoration(
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 10,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCheckboxTile(
    String title,
    bool value,
    Function(bool) onChanged,
  ) {
    return CheckboxListTile(
      value: value,
      onChanged: (newValue) {
        onChanged(newValue ?? value);
      },
      title: Text(title, style: const TextStyle(fontSize: 13)),
      contentPadding: EdgeInsets.zero,
      controlAffinity: ListTileControlAffinity.leading,
    );
  }
}
