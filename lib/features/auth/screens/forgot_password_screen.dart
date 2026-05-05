import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'reset_password_otp_screen.dart';

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen>
    with SingleTickerProviderStateMixin {
  final _emailController = TextEditingController();
  bool _isLoading = false;
  bool _emailSent = false;

  late final AnimationController _animController;
  late final Animation<double> _fadeAnim;
  late final Animation<Offset> _slideAnim;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _fadeAnim = CurvedAnimation(parent: _animController, curve: Curves.easeOut);
    _slideAnim = Tween<Offset>(
      begin: const Offset(0, 0.08),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _animController, curve: Curves.easeOut));
    _animController.forward();
  }

  @override
  void dispose() {
    _emailController.dispose();
    _animController.dispose();
    super.dispose();
  }

  Future<void> _sendResetEmail() async {
    if (_isLoading) return;
    final email = _emailController.text.trim();

    if (email.isEmpty) {
      _showSnackBar('Vui lòng nhập địa chỉ email!', isError: true);
      return;
    }

    // Kiểm tra định dạng email cơ bản
    final emailRegex = RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$');
    if (!emailRegex.hasMatch(email)) {
      _showSnackBar('Địa chỉ email không hợp lệ!', isError: true);
      return;
    }

    setState(() => _isLoading = true);

    try {
      // Dùng cú pháp gọi trực tiếp Supabase giống file cũ của bạn
      await Supabase.instance.client.auth.resetPasswordForEmail(email);

      if (mounted) {
        setState(() {
          _isLoading = false;
        });

        // Đẩy thẳng sang trang OTP
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => ResetPasswordOtpScreen(email: email),
          ),
        );
      }
    } on AuthException catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        _showSnackBar(e.message, isError: true);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        _showSnackBar('Lỗi hệ thống: $e', isError: true);
      }
    }
  }

  void _showSnackBar(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError
            ? const Color(0xFFDC2626)
            : const Color(0xFF16A34A),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        margin: const EdgeInsets.all(16),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: const Color(0xFFF3F4F6),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(
              Icons.arrow_back_rounded,
              color: Color(0xFF191F26),
              size: 20,
            ),
          ),
          onPressed: () => Navigator.pop(context),
        ),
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
        child: FadeTransition(
          opacity: _fadeAnim,
          child: SlideTransition(
            position: _slideAnim,
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(
                horizontal: 24.0,
                vertical: 16,
              ),
              child: _emailSent ? _buildSuccessState() : _buildFormState(),
            ),
          ),
        ),
      ),
    );
  }

  // ==================== TRẠNG THÁI: FORM NHẬP EMAIL ====================
  Widget _buildFormState() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 20),

        // --- Icon minh hoạ ---
        Center(
          child: Container(
            width: 80,
            height: 80,
            decoration: BoxDecoration(
              color: const Color(0xFFEFF6FF),
              borderRadius: BorderRadius.circular(24),
            ),
            child: const Icon(
              Icons.lock_reset_rounded,
              size: 40,
              color: Color(0xFF2563EB),
            ),
          ),
        ),
        const SizedBox(height: 28),

        // --- Tiêu đề ---
        const Text(
          'Quên mật khẩu?',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 32,
            fontWeight: FontWeight.bold,
            color: Color(0xFF191F26),
          ),
        ),
        const SizedBox(height: 12),
        const Text(
          'Đừng lo! Nhập địa chỉ email đã đăng ký và chúng tôi sẽ gửi đường dẫn đặt lại mật khẩu cho bạn.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 15, color: Color(0xFF6A7785), height: 1.6),
        ),
        const SizedBox(height: 48),

        // --- Nhãn Email ---
        const Text(
          'Địa chỉ email',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: Color(0xFF191F26),
          ),
        ),
        const SizedBox(height: 8),

        // --- Ô nhập Email ---
        TextFormField(
          controller: _emailController,
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.done,
          onFieldSubmitted: (_) => _sendResetEmail(),
          style: const TextStyle(fontSize: 16, color: Color(0xFF191F26)),
          decoration: InputDecoration(
            hintText: 'name@company.com',
            hintStyle: const TextStyle(color: Color(0xFF9EA7B1), fontSize: 16),
            prefixIcon: const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: Icon(Icons.email_outlined, color: Color(0xFF9EA7B1)),
            ),
            prefixIconConstraints: const BoxConstraints(minWidth: 52),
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
          ),
        ),
        const SizedBox(height: 32),

        // --- Nút Gửi ---
        FilledButton(
          onPressed: _isLoading ? null : _sendResetEmail,
          style: FilledButton.styleFrom(
            backgroundColor: const Color(0xFF2563EB),
            disabledBackgroundColor: const Color(0xFF93C5FD),
            padding: const EdgeInsets.symmetric(vertical: 18),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          child: _isLoading
              ? const SizedBox(
                  height: 22,
                  width: 22,
                  child: CircularProgressIndicator(
                    color: Colors.white,
                    strokeWidth: 2.5,
                  ),
                )
              : const Text(
                  'Gửi đường dẫn đặt lại',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
                ),
        ),
        const SizedBox(height: 24),

        // --- Nút quay lại Đăng nhập ---
        _buildBackToLoginButton(),
      ],
    );
  }

  // ==================== TRẠNG THÁI: GỬI EMAIL THÀNH CÔNG ====================
  Widget _buildSuccessState() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 40),

        // --- Icon thành công ---
        Center(
          child: Container(
            width: 100,
            height: 100,
            decoration: BoxDecoration(
              color: const Color(0xFFF0FDF4),
              borderRadius: BorderRadius.circular(30),
            ),
            child: const Icon(
              Icons.mark_email_read_rounded,
              size: 52,
              color: Color(0xFF16A34A),
            ),
          ),
        ),
        const SizedBox(height: 32),

        // --- Tiêu đề thành công ---
        const Text(
          'Kiểm tra email của bạn!',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.bold,
            color: Color(0xFF191F26),
          ),
        ),
        const SizedBox(height: 12),
        RichText(
          textAlign: TextAlign.center,
          text: TextSpan(
            style: const TextStyle(
              fontSize: 15,
              color: Color(0xFF6A7785),
              height: 1.6,
            ),
            children: [
              const TextSpan(
                text: 'Chúng tôi đã gửi đường dẫn đặt lại mật khẩu đến\n',
              ),
              TextSpan(
                text: _emailController.text.trim(),
                style: const TextStyle(
                  color: Color(0xFF2563EB),
                  fontWeight: FontWeight.w600,
                ),
              ),
              const TextSpan(
                text:
                    '\n\nVui lòng kiểm tra hộp thư (kể cả thư mục Spam) và nhấp vào đường dẫn trong vòng 24 giờ.',
              ),
            ],
          ),
        ),
        const SizedBox(height: 40),

        // --- Thông tin bổ sung ---
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFFFFFBEB),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFFDE68A)),
          ),
          child: const Row(
            children: [
              Icon(
                Icons.info_outline_rounded,
                color: Color(0xFFD97706),
                size: 20,
              ),
              SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Nếu không thấy email, hãy kiểm tra thư mục Spam hoặc Thư rác.',
                  style: TextStyle(
                    color: Color(0xFF92400E),
                    fontSize: 13,
                    height: 1.5,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 32),

        // --- Nút gửi lại ---
        OutlinedButton(
          onPressed: () {
            setState(() {
              _emailSent = false;
              _emailController.clear();
            });
            _animController.reset();
            _animController.forward();
          },
          style: OutlinedButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 16),
            side: const BorderSide(color: Color(0xFF2563EB)),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          child: const Text(
            'Gửi lại email',
            style: TextStyle(
              color: Color(0xFF2563EB),
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        const SizedBox(height: 16),

        // --- Quay lại Đăng nhập ---
        _buildBackToLoginButton(),
      ],
    );
  }

  Widget _buildBackToLoginButton() {
    return TextButton.icon(
      onPressed: () => Navigator.pop(context),
      icon: const Icon(
        Icons.arrow_back_rounded,
        size: 18,
        color: Color(0xFF6A7785),
      ),
      label: const Text(
        'Quay lại đăng nhập',
        style: TextStyle(
          color: Color(0xFF6A7785),
          fontWeight: FontWeight.w500,
          fontSize: 15,
        ),
      ),
    );
  }
}
