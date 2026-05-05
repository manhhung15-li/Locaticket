import 'package:flutter/material.dart';
import 'package:locaticket/features/dashboard/screens/super_admin_dashboard_screen.dart';
import 'package:locaticket/features/dashboard/screens/super_admin_system_config_screen.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../dashboard/screens/account_screen.dart';
import '../../dashboard/screens/staff_dashboard_screen.dart';
import '../../dashboard/screens/handler_dashboard_screen.dart';
import '../../dashboard/screens/admin_dashboard_screen.dart';
import '../../dashboard/screens/manager_dashboard_screen.dart';
import '../../ticket/screens/ticket_list_screen.dart';
import '../../report/screens/report_screen.dart';
import '../../../services/locked_workspace_screen.dart';

class MainScreen extends StatefulWidget {
  const MainScreen({super.key});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  final supabase = Supabase.instance.client;

  int _currentIndex = 0;
  bool _isLoading = true;
  String _userRole = 'STAFF'; // Mặc định là STAFF

  List<BottomNavigationBarItem> _navItems = [];
  List<Widget> _screens = [];

  @override
  void initState() {
    super.initState();
    _fetchUserRoleAndSetupNav();
  }

  // Hàm gọi lên Supabase để xem User đang đăng nhập có Role là gì
  Future<void> _fetchUserRoleAndSetupNav() async {
    try {
      final userId = supabase.auth.currentUser!.id;

      // Kéo về Role và Workspace ID của người dùng
      final profileResponse = await supabase
          .from('profiles')
          .select('role, workspace_id')
          .eq('id', userId)
          .maybeSingle();

      if (profileResponse != null) {
        if (profileResponse['role'] != null) {
          _userRole = profileResponse['role'].toString().toUpperCase();
        }

        final workspaceId = profileResponse['workspace_id'];

        // --- TRẠM KIỂM SOÁT "KHÓA CÔNG TY" ---
        // Nếu không phải SUPER_ADMIN và có workspace_id, ta đi kiểm tra xem công ty đó còn sống không
        if (_userRole != 'SUPER_ADMIN' && workspaceId != null) {
          final workspaceResponse = await supabase
              .from('workspaces')
              .select('name, is_active')
              .eq('id', workspaceId)
              .maybeSingle();

          if (workspaceResponse != null) {
            final bool isActive = workspaceResponse['is_active'] ?? true;

            // NẾU CÔNG TY BỊ KHÓA -> BẺ LÁI SANG MÀN HÌNH LOCKED!
            if (!isActive) {
              final companyName =
                  workspaceResponse['name'] ?? 'Công ty của bạn';

              if (mounted) {
                Navigator.pushReplacement(
                  context,
                  MaterialPageRoute(
                    builder: (context) =>
                        LockedWorkspaceScreen(companyName: companyName),
                  ),
                );
                return; // Dừng luôn hàm, không chạy xuống phần _setupNavigation() nữa
              }
            }
          }
        }
        // --- KẾT THÚC TRẠM KIỂM SOÁT ---
      }
    } catch (e) {
      debugPrint('Lỗi lấy quyền hoặc kiểm tra khóa công ty: $e');
    } finally {
      // Chỉ setup Navigation nếu đoạn code trên chưa bị return (nghĩa là công ty còn hoạt động)
      _setupNavigation();
    }
  }

  // Hàm tự động xếp các nút bấm ở thanh điều hướng tùy theo Role
  void _setupNavigation() {
    switch (_userRole) {
      case 'SUPER_ADMIN':
        _navItems = const [
          BottomNavigationBarItem(
            icon: Icon(Icons.business_rounded),
            label: 'Nền tảng',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.settings_system_daydream),
            label: 'Hệ thống',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.person_rounded),
            label: 'Tài khoản',
          ),
        ];
        _screens = [
          const SuperAdminDashboardScreen(),
          const SuperAdminSystemConfigScreen(),
          const AccountScreen(),
        ];
        break;

      case 'MANAGER':
        _navItems = const [
          BottomNavigationBarItem(
            icon: Icon(Icons.dashboard_rounded),
            label: 'Tổng quan',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.assignment_rounded),
            label: 'Phiếu',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.bar_chart_rounded),
            label: 'Báo cáo',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.person_rounded),
            label: 'Tài khoản',
          ),
        ];
        _screens = [
          const ManagerDashboardScreen(),
          const TicketListScreen(),
          const ReportScreen(),
          const AccountScreen(),
        ];
        break;

      case 'ADMIN':
        _navItems = const [
          BottomNavigationBarItem(
            icon: Icon(Icons.dashboard_rounded),
            label: 'Tổng quan',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.assignment_rounded),
            label: 'Phiếu',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.bar_chart_rounded),
            label: 'Báo cáo',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.person_rounded),
            label: 'Tài khoản',
          ),
        ];
        _screens = [
          const AdminDashboardScreen(),
          const TicketListScreen(),
          const ReportScreen(),
          const AccountScreen(),
        ];
        break;

      case 'HANDLER':
        _navItems = const [
          BottomNavigationBarItem(
            icon: Icon(Icons.home_filled),
            label: 'Trang chủ',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.receipt_long_rounded),
            label: 'Việc của tôi',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.person_rounded),
            label: 'Tài khoản',
          ),
        ];
        _screens = [
          HandlerDashboardScreen(
            onSwitchTab: (index) {
              setState(() {
                _currentIndex = index;
              });
            },
          ),
          const TicketListScreen(),
          const AccountScreen(),
        ];
        break;

      case 'STAFF':
        _navItems = const [
          BottomNavigationBarItem(
            icon: Icon(Icons.home_filled),
            label: 'Trang chủ',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.receipt_long_rounded),
            label: 'Phiếu của tôi',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.help_outline),
            label: 'Hướng dẫn',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.person_rounded),
            label: 'Tài khoản',
          ),
        ];
        _screens = [
          StaffDashboardScreen(
            onSwitchTab: (index) {
              setState(() {
                _currentIndex = index;
              });
            },
          ),
          const TicketListScreen(),
          const Scaffold(
            body: Center(child: Text('Màn hình Hướng dẫn/Hỗ trợ')),
          ),
          const AccountScreen(),
        ];
        break;
    }

    if (mounted) {
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        backgroundColor: Colors.white,
        body: Center(
          child: CircularProgressIndicator(color: Color(0xFF2563EB)),
        ),
      );
    }

    return Scaffold(
      body: IndexedStack(index: _currentIndex, children: _screens),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        onTap: (index) => setState(() => _currentIndex = index),
        type: BottomNavigationBarType.fixed,
        selectedItemColor: const Color(0xFF2563EB),
        unselectedItemColor: Colors.grey.shade400,
        showUnselectedLabels: true,
        selectedLabelStyle: const TextStyle(
          fontWeight: FontWeight.bold,
          fontSize: 12,
        ),
        unselectedLabelStyle: const TextStyle(fontSize: 12),
        items: _navItems,
      ),
    );
  }
}
