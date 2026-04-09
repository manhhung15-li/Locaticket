import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'login_screen.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  bool _obscurePassword = true;

  final _fullNameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _inviteCodeController = TextEditingController();

  Future<void> _submitRegistration() async {
    final name = _fullNameController.text.trim();
    final email = _emailController.text.trim();
    final password = _passwordController.text.trim();
    final inviteCode = _inviteCodeController.text.trim();

    // 1. Kiểm tra xem user nhập thiếu
    if (name.isEmpty ||
        email.isEmpty ||
        password.isEmpty ||
        inviteCode.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Vui lòng điền đầy đủ thông tin!')),
      );
      return;
    }

    try {
      // Hiện vòng xoay tải dữ liệu (Loading)
      showDialog(
        context: context,
        barrierDismissible: false, // Không cho bấm ra ngoài để tắt
        builder: (context) => const Center(child: CircularProgressIndicator()),
      );

      final supabase = Supabase.instance.client;

      // 2. Kiểm tra Mã mời (Invite Code) có tồn tại trong DB không
      final workspaceResponse = await supabase
          .from('workspaces')
          .select('id')
          .eq('invite_code', inviteCode)
          .maybeSingle();

      if (workspaceResponse == null) {
        Navigator.pop(context); // Tắt vòng xoay Loading
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Mã mời không đúng hoặc công ty không tồn tại!'),
          ),
        );
        return; // Dừng lại, không cho đăng ký
      }

      final workspaceId = workspaceResponse['id'];

      // 3. Gọi Supabase Auth để tạo tài khoản
      final authResponse = await supabase.auth.signUp(
        email: email,
        password: password,
      );

      final user = authResponse.user;
      if (user != null) {
        // 4. Đăng ký Auth xong, lưu tiếp thông tin vào bảng Profiles
        await supabase.from('profiles').insert({
          'id': user.id,
          'workspace_id': workspaceId,
          'full_name': name,
          'role':
              'USER', // Mặc định người mới đăng ký sẽ có role là USER, chờ Admin duyệt
          'is_active': false, // Trạng thái chờ Admin duyệt
        });

        Navigator.pop(context); // Tắt vòng xoay Loading
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Đăng ký thành công! Đang chờ quản trị viên duyệt.'),
          ),
        );

        // Todo: Chuyển hướng sang màn hình Đăng nhập sau khi tạo tài khoản xong
      }
    } on AuthException catch (e) {
      Navigator.pop(context);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Lỗi đăng ký: ${e.message}')));
    } catch (e) {
      Navigator.pop(context);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Lỗi hệ thống: $e')));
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
              const Text(
                'Tham gia LocaTicket',
                style: TextStyle(
                  fontSize: 36,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF191F26),
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'Tạo tài khoản để quản lý sự cố hiệu quả.',
                style: TextStyle(fontSize: 16, color: Color(0xFF6A7785)),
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
                  onPressed: () {
                    setState(() {
                      _obscurePassword = !_obscurePassword;
                    });
                  },
                ),
              ),
              const SizedBox(height: 24),

              _buildInviteCodeField(),
              const SizedBox(height: 16),
              _buildNoteText(),
              const SizedBox(height: 48),

              _buildSubmitButton(),
              const SizedBox(height: 48),

              _buildLoginLink(),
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
  }) {
    return TextFormField(
      controller: controller,
      obscureText: obscureText,
      keyboardType: keyboardType,
      style: const TextStyle(fontSize: 18, color: Color(0xFF191F26)),
      decoration: InputDecoration(
        hintText: hintText,
        hintStyle: const TextStyle(color: Color(0xFF9EA7B1), fontSize: 18),
        filled: true,
        fillColor: const Color(0xFFF9FAFB),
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

  Widget _buildSubmitButton() {
    return FilledButton(
      onPressed: _submitRegistration,
      style: FilledButton.styleFrom(
        backgroundColor: const Color(0xFF2563EB),
        padding: const EdgeInsets.symmetric(vertical: 18),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: const [
          Text(
            'Đăng ký',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
          ),
          SizedBox(width: 10),
          Icon(Icons.arrow_forward_rounded, size: 22),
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
            // Hiệu ứng trượt mượt mà sang phải khi về trang Đăng nhập
            Navigator.pushReplacement(
              context,
              PageRouteBuilder(
                pageBuilder: (context, animation, secondaryAnimation) =>
                    const LoginScreen(),
                transitionsBuilder:
                    (context, animation, secondaryAnimation, child) {
                      const begin = Offset(
                        -1.0,
                        0.0,
                      ); // Trượt từ trái sang phải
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
