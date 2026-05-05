import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:locaticket/services/workspace_service.dart'; // THÊM IMPORT NÀY
import 'login_screen.dart';

class RegisterScreen extends StatefulWidget {
  // THÊM 2 BIẾN NÀY ĐỂ NHẬN DỮ LIỆU TỪ LỜI MỜI EMAIL
  final String? prefilledEmail;
  final String? pendingToken;

  const RegisterScreen({super.key, this.prefilledEmail, this.pendingToken});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  bool _obscurePassword = true;

  final _fullNameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _inviteCodeController = TextEditingController();

  @override
  void initState() {
    super.initState();
    // Tự động điền email nếu được chuyển sang từ lời mời
    if (widget.prefilledEmail != null) {
      _emailController.text = widget.prefilledEmail!;
    }
  }

  Future<void> _submitRegistration() async {
    final name = _fullNameController.text.trim();
    final email = _emailController.text.trim();
    final password = _passwordController.text.trim();
    final inviteCode = _inviteCodeController.text.trim();

    // 1. Kiểm tra xem user nhập thiếu (Bỏ qua Invite Code nếu có Token)
    if (name.isEmpty ||
        email.isEmpty ||
        password.isEmpty ||
        (widget.pendingToken == null && inviteCode.isEmpty)) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Vui lòng điền đầy đủ thông tin!')),
        );
      }
      return;
    }

    try {
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => const Center(child: CircularProgressIndicator()),
      );

      final supabase = Supabase.instance.client;
      String? targetWorkspaceId;

      // 2. Nếu đăng ký chay (Không có token), phải kiểm tra mã mời
      if (widget.pendingToken == null) {
        final workspaceResponse = await supabase
            .from('workspaces')
            .select('id')
            .eq('invite_code', inviteCode)
            .maybeSingle();

        if (workspaceResponse == null) {
          if (mounted) {
            Navigator.pop(context); // Tắt Loading
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Mã mời không đúng hoặc công ty không tồn tại!'),
              ),
            );
          }
          return;
        }
        targetWorkspaceId = workspaceResponse['id'];
      }

      // 3. Gọi Supabase Auth để tạo tài khoản
      final authResponse = await supabase.auth.signUp(
        email: email,
        password: password,
      );

      final user = authResponse.user;

      if (user != null) {
        // 4. Tạo profile tạm thời
        // (Nếu có pendingToken, cứ để workspace_id là null, lát hàm Accept sẽ lo việc điền)
        await supabase.from('profiles').insert({
          'id': user.id,
          'workspace_id': targetWorkspaceId,
          'full_name': name,
          'role': 'USER',
          'is_active': false,
        });

        // 5. XỬ LÝ ĐẶC BIỆT KHI CÓ TOKEN TỪ EMAIL
        if (widget.pendingToken != null) {
          // Tự động gọi hàm chấp nhận lời mời để thăng cấp thành Admin luôn
          await WorkspaceService.acceptInvitation(token: widget.pendingToken!);

          if (mounted) {
            Navigator.pop(context); // Tắt loading
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('✓ Thiết lập thành công! Đang vào hệ thống...'),
                backgroundColor: Colors.green,
              ),
            );
            // Vào thẳng Dashboard!
            Navigator.pushReplacementNamed(context, '/home');
          }
        }
        // ĐĂNG KÝ BÌNH THƯỜNG (CHỜ DUYỆT)
        else {
          if (mounted) {
            Navigator.pop(context); // Tắt loading
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                  'Đăng ký thành công! Đang chờ quản trị viên duyệt.',
                ),
              ),
            );
            // Đăng ký chay thì chuyển sang Login
            Navigator.pushReplacement(
              context,
              MaterialPageRoute(builder: (context) => const LoginScreen()),
            );
          }
        }
      }
    } on AuthException catch (e) {
      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Lỗi đăng ký: ${e.message}')));
      }
    } catch (e) {
      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Lỗi hệ thống: $e')));
      }
    }
  }

  @override
  void dispose() {
    _fullNameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _inviteCodeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Nếu có token -> Nghĩa là đi từ Email sang
    final bool isFromEmailInvite = widget.pendingToken != null;

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        leading: const BackButton(color: Colors.black87),
        backgroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
        title: const Text(
          'LocaTicket',
          style: TextStyle(
            color: Colors.black87,
            fontWeight: FontWeight.bold,
            fontSize: 18,
          ),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                isFromEmailInvite ? 'Hoàn tất hồ sơ' : 'Tham gia LocaTicket',
                style: const TextStyle(
                  fontSize: 36,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF191F26),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                isFromEmailInvite
                    ? 'Tạo mật khẩu để bảo vệ tài khoản quản trị của bạn.'
                    : 'Tạo tài khoản để quản lý sự cố hiệu quả.',
                style: const TextStyle(fontSize: 16, color: Color(0xFF6A7785)),
              ),
              const SizedBox(height: 40),

              const Text('Họ tên', style: _labelStyle),
              const SizedBox(height: 8),
              _buildCustomTextField(
                controller: _fullNameController,
                hintText: 'Nguyễn Văn A',
              ),
              const SizedBox(height: 24),

              const Text('Email công việc', style: _labelStyle),
              const SizedBox(height: 8),
              _buildCustomTextField(
                controller: _emailController,
                hintText: 'name@company.com',
                keyboardType: TextInputType.emailAddress,
                readOnly:
                    isFromEmailInvite, // KHÓA KHÔNG CHO ĐỔI EMAIL NẾU ĐƯỢC MỜI
                fillColor: isFromEmailInvite
                    ? Colors.grey[200]
                    : const Color(0xFFF9FAFB),
              ),
              const SizedBox(height: 24),

              const Text('Mật khẩu', style: _labelStyle),
              const SizedBox(height: 8),
              _buildCustomTextField(
                controller: _passwordController,
                hintText: '••••••••',
                obscureText: _obscurePassword,
                suffixIcon: IconButton(
                  icon: Icon(
                    _obscurePassword ? Icons.visibility_off : Icons.visibility,
                    color: const Color(0xFF6A7785),
                  ),
                  onPressed: () =>
                      setState(() => _obscurePassword = !_obscurePassword),
                ),
              ),
              const SizedBox(height: 24),

              // CHỈ HIỆN MÃ MỜI NẾU KHÔNG CÓ TOKEN TỪ EMAIL
              if (!isFromEmailInvite) ...[
                _buildInviteCodeField(),
                const SizedBox(height: 16),
                _buildNoteText(),
                const SizedBox(height: 48),
              ] else
                const SizedBox(height: 24), // Đẩy nút đăng ký lên trên một chút

              _buildSubmitButton(isFromEmailInvite),
              const SizedBox(height: 48),

              // Nếu từ email sang thì không cần nút "Đã có tài khoản"
              if (!isFromEmailInvite) _buildLoginLink(),
            ],
          ),
        ),
      ),
    );
  }

  static const _labelStyle = TextStyle(
    fontSize: 18,
    fontWeight: FontWeight.w600,
    color: Color(0xFF191F26),
  );

  Widget _buildCustomTextField({
    required TextEditingController controller,
    required String hintText,
    bool obscureText = false,
    TextInputType keyboardType = TextInputType.text,
    Widget? suffixIcon,
    bool readOnly = false,
    Color? fillColor,
  }) {
    return TextFormField(
      controller: controller,
      obscureText: obscureText,
      keyboardType: keyboardType,
      readOnly: readOnly,
      style: TextStyle(
        fontSize: 18,
        color: readOnly ? Colors.grey[600] : const Color(0xFF191F26),
      ),
      decoration: InputDecoration(
        hintText: hintText,
        hintStyle: const TextStyle(color: Color(0xFF9EA7B1), fontSize: 18),
        filled: true,
        fillColor: fillColor ?? const Color(0xFFF9FAFB),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 20,
          vertical: 18,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFF3B82F6), width: 2),
        ),
        suffixIcon: suffixIcon,
      ),
    );
  }

  Widget _buildInviteCodeField() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFFEEF2FF),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: const Color(0xFF3B82F6),
          style: BorderStyle.solid,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: const [
              Icon(Icons.key, color: Color(0xFF3B82F6), size: 20),
              SizedBox(width: 8),
              Text(
                'Mã mời (Invite Code)',
                style: TextStyle(
                  color: Color(0xFF3B82F6),
                  fontWeight: FontWeight.w600,
                  fontSize: 16,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          TextFormField(
            controller: _inviteCodeController,
            style: const TextStyle(fontSize: 16, color: Color(0xFF191F26)),
            decoration: const InputDecoration(
              hintText: 'Nhập mã Workspace',
              hintStyle: TextStyle(color: Color(0xFF9EA7B1)),
              border: InputBorder.none,
              contentPadding: EdgeInsets.zero,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNoteText() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: const [
        Icon(Icons.info_outline, color: Color(0xFF9EA7B1), size: 18),
        SizedBox(width: 8),
        Expanded(
          child: Text(
            'Nhập mã do quản trị viên cung cấp để tham gia đúng không gian làm việc.',
            style: TextStyle(color: Color(0xFF6A7785), fontSize: 13),
          ),
        ),
      ],
    );
  }

  Widget _buildSubmitButton(bool isFromEmail) {
    return FilledButton(
      onPressed: _submitRegistration,
      style: FilledButton.styleFrom(
        backgroundColor: const Color(0xFF2563EB),
        padding: const EdgeInsets.symmetric(vertical: 18),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            isFromEmail ? 'Lưu & Truy cập' : 'Đăng ký',
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
          ),
          const SizedBox(width: 10),
          const Icon(Icons.arrow_forward_rounded, size: 22),
        ],
      ),
    );
  }

  Widget _buildLoginLink() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const Text(
          'Đã có tài khoản? ',
          style: TextStyle(color: Color(0xFF6A7785), fontSize: 16),
        ),
        GestureDetector(
          onTap: () {
            Navigator.pushReplacement(
              context,
              PageRouteBuilder(
                pageBuilder: (context, animation, secondaryAnimation) =>
                    const LoginScreen(),
                transitionsBuilder:
                    (context, animation, secondaryAnimation, child) {
                      const begin = Offset(-1.0, 0.0);
                      const end = Offset.zero;
                      const curve = Curves.easeInOut;
                      var tween = Tween(
                        begin: begin,
                        end: end,
                      ).chain(CurveTween(curve: curve));
                      return SlideTransition(
                        position: animation.drive(tween),
                        child: child,
                      );
                    },
              ),
            );
          },
          child: const Text(
            'Đăng nhập',
            style: TextStyle(
              color: Color(0xFF2563EB),
              fontWeight: FontWeight.w600,
              fontSize: 16,
            ),
          ),
        ),
      ],
    );
  }
}
