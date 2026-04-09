import 'package:flutter/material.dart';
import 'package:locaticket/features/dashboard/screens/account_screen.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../dashboard/screens/staff_dashboard_screen.dart'; // Giao diện nút QR cho Nhân viên
import '../../dashboard/screens/handler_dashboard_screen.dart';
import '../../ticket/screens/ticket_list_screen.dart'; // Danh sách phiếu
import '../../report/screens/report_screen.dart'; // Báo cáo
import '../../dashboard/screens/admin_dashboard_screen.dart';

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

  // Hàm  gọi lên Supabase để xem User đang đăng nhập có Role là gì
  Future<void> _fetchUserRoleAndSetupNav() async {
    try {
      final userId = supabase.auth.currentUser!.id;
      final response = await supabase
          .from('profiles')
          .select('role')
          .eq('id', userId)
          .maybeSingle();

      if (response != null && response['role'] != null) {
        _userRole = response['role'].toString().toUpperCase();
      }
    } catch (e) {
      debugPrint('Lỗi lấy quyền: $e');
    } finally {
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
            label: 'Workspaces',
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
          const Scaffold(
            body: Center(child: Text('Màn hình Quản lý Workspaces')),
          ),
          const Scaffold(body: Center(child: Text('Màn hình Hệ thống'))),
          const AccountScreen(),
        ];
        break;

      case 'ADMIN':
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
          const AdminDashboardScreen(),
          const TicketListScreen(),
          const ReportScreen(),
          const AccountScreen(),
        ];
        break;

      case 'HANDLER':
        // Cập nhật giao diện thanh điều hướng cho Kỹ thuật viên
        _navItems = const [
          BottomNavigationBarItem(
            icon: Icon(Icons.home_filled),
            label: 'Trang chủ',
          ), // Thay đổi icon thành ngôi nhà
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
          // GỌI TRANG HANDLER DASHBOARD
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
        // Nhân viên bình thường sẽ thấy nút Báo sự cố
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
          const TicketListScreen(), // Trang danh sách phiếu của nhân viên
          const Scaffold(
            body: Center(child: Text('Màn hình Hướng dẫn/Hỗ trợ')),
          ),
          const AccountScreen(), // Trang tài khoản
        ];
        break;
    }

    if (mounted) {
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    // Hiển thị vòng xoay trong 1-2 giây đầu tiên để chờ lấy Role từ Supabase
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
        type: BottomNavigationBarType.fixed, // Giữ icon không bị co rút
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
