import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:locaticket/services/workspace_service.dart';
import 'register_screen.dart'; // THÊM IMPORT NÀY

class AcceptInvitationScreen extends StatefulWidget {
  final String token;

  const AcceptInvitationScreen({super.key, required this.token});

  @override
  State<AcceptInvitationScreen> createState() => _AcceptInvitationScreenState();
}

class _AcceptInvitationScreenState extends State<AcceptInvitationScreen> {
  final supabase = Supabase.instance.client;
  bool _isLoading = true;
  String? _error;
  Map<String, dynamic>? _invitationData;
  bool _isAccepting = false;

  @override
  void initState() {
    super.initState();
    _loadInvitation();
  }

  Future<void> _loadInvitation() async {
    try {
      print('🔗 Đang tải invitation với token: ${widget.token}');
      final invitationData = await WorkspaceService.getInvitationInfo(
        token: widget.token,
      );

      if (invitationData == null) {
        setState(() {
          _error =
              '❌ Lời mời không hợp lệ hoặc đã hết hạn.\n\nCó thể do:\n• Liên kết đã hết hạn (7 ngày)\n• Lời mời đã được chấp nhận trước đó\n• Đường dẫn không đúng\n\nVui lòng yêu cầu quản trị viên gửi lại lời mời.';
          _isLoading = false;
        });
        return;
      }

      setState(() {
        _invitationData = invitationData;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _error = '❌ Lỗi kết nối: $e';
        _isLoading = false;
      });
    }
  }

  Future<void> _acceptInvitation() async {
    if (!mounted) return;

    setState(() => _isAccepting = true);

    try {
      // 1. Kiểm tra người dùng đã đăng nhập chưa
      final currentUser = supabase.auth.currentUser;

      if (currentUser == null) {
        // NẾU CHƯA ĐĂNG NHẬP -> CHUYỂN SANG MÀN ĐĂNG KÝ (LIỀN MẠCH)
        final invitedEmail = _invitationData!['email'];

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Vui lòng tạo mật khẩu để hoàn tất tham gia!'),
              backgroundColor: Color(0xFF2563EB),
            ),
          );

          Navigator.pushReplacement(
            context,
            MaterialPageRoute(
              builder: (context) => RegisterScreen(
                prefilledEmail: invitedEmail, // Gửi email sang
                pendingToken: widget.token, // Gửi token sang
              ),
            ),
          );
        }
        return;
      }

      // 2. Chấp nhận lời mời (Nếu đã có tài khoản và đang đăng nhập)
      await WorkspaceService.acceptInvitation(token: widget.token);

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('✓ Chào mừng! Bạn đã tham gia workspace.'),
          backgroundColor: Colors.green,
          duration: Duration(seconds: 2),
        ),
      );

      // Chuyển hướng đến màn hình chính
      await Future.delayed(const Duration(seconds: 1));
      if (mounted) {
        Navigator.of(context).pushReplacementNamed('/home');
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('❌ Lỗi: $e'), backgroundColor: Colors.red),
        );
        setState(() => _isAccepting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        appBar: AppBar(title: const Text('Xác Nhận Lời Mời'), elevation: 0),
        body: const Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircularProgressIndicator(),
              SizedBox(height: 16),
              Text('Đang tải thông tin lời mời...'),
            ],
          ),
        ),
      );
    }

    if (_error != null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Xác Nhận Lời Mời'), elevation: 0),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.error_outline, size: 72, color: Colors.red),
                const SizedBox(height: 24),
                Text(
                  _error!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 16, color: Colors.red),
                ),
                const SizedBox(height: 32),
                ElevatedButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Quay lại'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Xác Nhận Lời Mời'), elevation: 0),
      body: Center(
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 100,
                  height: 100,
                  decoration: BoxDecoration(
                    color: Colors.blue[100],
                    borderRadius: BorderRadius.circular(50),
                  ),
                  child: Icon(
                    Icons.domain_add_rounded, // Đổi icon cho hợp lý hơn
                    size: 50,
                    color: Colors.blue[800],
                  ),
                ),
                const SizedBox(height: 32),
                Text(
                  'Bạn được mời tham gia workspace',
                  style: Theme.of(
                    context,
                  ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.blue[50],
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.blue[200]!),
                  ),
                  child: Column(
                    children: [
                      Text(
                        'Workspace',
                        style: Theme.of(context).textTheme.labelSmall,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _invitationData!['workspaces']['name'],
                        style: Theme.of(context).textTheme.headlineSmall
                            ?.copyWith(
                              color: Colors.blue[800],
                              fontWeight: FontWeight.bold,
                            ),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.amber[100],
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    'Vai trò: ${_invitationData!['role']}',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: Colors.amber[900],
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(height: 32),
                Text(
                  'Email mời: ${_invitationData!['email']}',
                  style: Theme.of(
                    context,
                  ).textTheme.bodySmall?.copyWith(color: Colors.grey[600]),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 32),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _isAccepting
                            ? null
                            : () => Navigator.of(context).pop(),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                        child: const Text('Từ chối'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton(
                        onPressed: _isAccepting ? null : _acceptInvitation,
                        style: FilledButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          backgroundColor: Colors.blue[800],
                        ),
                        child: _isAccepting
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  valueColor: AlwaysStoppedAnimation<Color>(
                                    Colors.white,
                                  ),
                                ),
                              )
                            : const Text('✓ Chấp Nhận'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.blue[50],
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '💡 Lời mời này sẽ hết hạn trong 7 ngày',
                    style: Theme.of(
                      context,
                    ).textTheme.labelSmall?.copyWith(color: Colors.blue[800]),
                    textAlign: TextAlign.center,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
