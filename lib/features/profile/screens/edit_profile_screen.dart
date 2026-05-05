import 'dart:io';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart';

class EditProfileScreen extends StatefulWidget {
  final String currentName;
  final String currentRole;
  final String currentEmail;
  final String? currentAvatarUrl;

  const EditProfileScreen({
    super.key,
    required this.currentName,
    required this.currentRole,
    required this.currentEmail,
    this.currentAvatarUrl,
  });

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final supabase = Supabase.instance.client;
  late TextEditingController _nameController;

  File? _imageFile;
  bool _isSaving = false;
  String? _avatarUrl;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.currentName);
    _avatarUrl = widget.currentAvatarUrl;
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  // 🌟 HÀM 1: Hiển thị Bảng chọn (Chụp ảnh / Thư viện)
  void _showImagePickerOptions() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (context) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    'Cập nhật ảnh đại diện',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                ),
                ListTile(
                  leading: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEFF6FF),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(
                      Icons.camera_alt_rounded,
                      color: Color(0xFF2563EB),
                    ),
                  ),
                  title: const Text(
                    'Chụp ảnh mới',
                    style: TextStyle(fontWeight: FontWeight.w500),
                  ),
                  onTap: () {
                    if (mounted) {
                      Navigator.pop(context); // Đóng bảng
                    }
                    _pickImage(ImageSource.camera); // Gọi hàm mở Camera
                  },
                ),
                ListTile(
                  leading: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF3F4F6),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(
                      Icons.photo_library_rounded,
                      color: Color(0xFF4B5563),
                    ),
                  ),
                  title: const Text(
                    'Chọn từ thư viện',
                    style: TextStyle(fontWeight: FontWeight.w500),
                  ),
                  onTap: () {
                    if (mounted) {
                      Navigator.pop(context); // Đóng bảng
                    }
                    _pickImage(ImageSource.gallery); // Gọi hàm mở Thư viện
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // HÀM 2: Mở Camera hoặc Thư viện (Tự động hỏi quyền hệ thống)
  Future<void> _pickImage(ImageSource source) async {
    try {
      // 1. Nếu là chụp ảnh, kiểm tra quyền Camera trước
      if (source == ImageSource.camera) {
        var status = await Permission.camera.status;
        if (status.isDenied) {
          // Hiện hộp thoại xin quyền của hệ thống
          status = await Permission.camera.request();
        }

        if (status.isPermanentlyDenied) {
          // Nếu người dùng đã từng bấm "Đừng hỏi lại", dẫn họ vào Cài đặt
          openAppSettings();
          return;
        }

        if (!status.isGranted) return; // Nếu vẫn không cho thì dừng
      }

      // 2. Thực hiện chọn ảnh như bình thường
      final ImagePicker picker = ImagePicker();
      final XFile? image = await picker.pickImage(
        source: source,
        maxWidth: 800,
        imageQuality: 80,
      );

      if (image != null) {
        setState(() {
          _imageFile = File(image.path);
        });
      }
    } catch (e) {
      debugPrint('Lỗi chọn ảnh: $e');
    }
  }

  Future<void> _saveProfile() async {
    final newName = _nameController.text.trim();
    if (newName.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Tên không được để trống!')));
      return;
    }

    setState(() => _isSaving = true);

    try {
      final userId = supabase.auth.currentUser!.id;
      String? newAvatarUrl = _avatarUrl;

      if (_imageFile != null) {
        final fileExt = _imageFile!.path.split('.').last;
        final fileName =
            '${userId}_${DateTime.now().millisecondsSinceEpoch}.$fileExt';

        await supabase.storage
            .from('avatars')
            .upload(
              fileName,
              _imageFile!,
              fileOptions: const FileOptions(
                cacheControl: '3600',
                upsert: true,
              ),
            );

        newAvatarUrl = supabase.storage.from('avatars').getPublicUrl(fileName);
      }

      await supabase
          .from('profiles')
          .update({'full_name': newName, 'avatar_url': newAvatarUrl})
          .eq('id', userId);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Cập nhật hồ sơ thành công!'),
            backgroundColor: Colors.green,
          ),
        );
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Lỗi khi lưu: $e')));
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF9FAFB),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: const BackButton(color: Colors.black),
        title: const Text(
          'Chỉnh sửa hồ sơ',
          style: TextStyle(
            color: Color(0xFF191F26),
            fontWeight: FontWeight.bold,
          ),
        ),
        actions: [
          _isSaving
              ? const Padding(
                  padding: EdgeInsets.only(right: 20),
                  child: Center(
                    child: SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  ),
                )
              : TextButton(
                  onPressed: _saveProfile,
                  child: const Text(
                    'Lưu',
                    style: TextStyle(
                      color: Color(0xFF2563EB),
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // --- ẢNH ĐẠI DIỆN ---
            GestureDetector(
              onTap:
                  _showImagePickerOptions, // 🌟 GỌI HÀM HIỆN MENU CHỌN THAY VÌ MỞ THẲNG THƯ VIỆN
              child: Stack(
                alignment: Alignment.bottomRight,
                children: [
                  CircleAvatar(
                    radius: 50,
                    backgroundColor: const Color(0xFFEFF6FF),
                    backgroundImage: _imageFile != null
                        ? FileImage(_imageFile!) as ImageProvider
                        : (_avatarUrl != null && _avatarUrl!.isNotEmpty
                              ? NetworkImage(_avatarUrl!)
                              : null),
                    child:
                        (_imageFile == null &&
                            (_avatarUrl == null || _avatarUrl!.isEmpty))
                        ? Text(
                            widget.currentName.isNotEmpty
                                ? widget.currentName[0].toUpperCase()
                                : 'U',
                            style: const TextStyle(
                              fontSize: 40,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF2563EB),
                            ),
                          )
                        : null,
                  ),
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: const BoxDecoration(
                      color: Color(0xFF2563EB),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.camera_alt_rounded,
                      color: Colors.white,
                      size: 20,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 32),

            // --- FORM CHỈNH SỬA ---
            _buildTextFieldRow('Họ và tên', _nameController),
            const SizedBox(height: 16),

            _buildReadOnlyField('Email', widget.currentEmail),
            const SizedBox(height: 16),
            _buildReadOnlyField('Chức vụ', widget.currentRole),

            const SizedBox(height: 24),
            const Text(
              'Lưu ý: Email và Chức vụ được quản lý bởi Hệ thống. Vui lòng liên hệ Quản trị viên nếu bạn muốn thay đổi.',
              style: TextStyle(
                color: Color(0xFF6B7280),
                fontSize: 12,
                fontStyle: FontStyle.italic,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTextFieldRow(String label, TextEditingController controller) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            color: Color(0xFF4B5563),
            fontSize: 14,
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: controller,
          decoration: InputDecoration(
            filled: true,
            fillColor: Colors.white,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 14,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide.none,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: Colors.grey.shade200),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: Color(0xFF3B82F6), width: 2),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildReadOnlyField(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            color: Color(0xFF9CA3AF),
            fontSize: 14,
          ),
        ),
        const SizedBox(height: 8),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
          decoration: BoxDecoration(
            color: const Color(0xFFF3F4F6),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.grey.shade200),
          ),
          child: Text(
            value,
            style: const TextStyle(color: Color(0xFF6B7280), fontSize: 16),
          ),
        ),
      ],
    );
  }
}
