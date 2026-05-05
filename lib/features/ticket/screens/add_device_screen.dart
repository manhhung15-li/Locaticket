import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:qr_flutter/qr_flutter.dart';

class AddDeviceScreen extends StatefulWidget {
  const AddDeviceScreen({super.key});

  @override
  State<AddDeviceScreen> createState() => _AddDeviceScreenState();
}

class _AddDeviceScreenState extends State<AddDeviceScreen> {
  final _nameController = TextEditingController();
  final _locationController = TextEditingController();
  final _qrCodeController = TextEditingController();
  String _selectedCategory = 'MÁY IN';
  bool _isLoading = false;

  final supabase = Supabase.instance.client;

  @override
  void dispose() {
    _nameController.dispose();
    _locationController.dispose(); // ĐÃ THÊM
    _qrCodeController.dispose();
    super.dispose();
  }

  Future<void> _createDeviceAndQR() async {
    final name = _nameController.text.trim();
    final location = _locationController.text.trim(); // Lấy giá trị vị trí
    final qrData = _qrCodeController.text.trim();

    // Kiểm tra không để trống
    if (name.isEmpty || location.isEmpty || qrData.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Vui lòng nhập đầy đủ tên, vị trí và mã thiết bị!'),
          ),
        );
      }
      return;
    }

    setState(() => _isLoading = true);

    try {
      final userId = supabase.auth.currentUser!.id;
      final profile = await supabase
          .from('profiles')
          .select('workspace_id')
          .eq('id', userId)
          .maybeSingle();

      // Lưu thiết bị mới lên DB với đủ dữ liệu (kể cả location và status)
      await supabase.from('assets').insert({
        'name': '[$_selectedCategory] $name',
        'location': location, // <--- TRUYỀN VỊ TRÍ VÀO DB
        'qr_code_data': qrData,
        'status': 'ACTIVE', // <--- TRUYỀN TRẠNG THÁI
        'workspace_id': profile?['workspace_id'],
      });

      setState(() => _isLoading = false);

      if (mounted) {
        _showQRCodeDialog(name, qrData);
      }
    } catch (e) {
      setState(() => _isLoading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Lỗi khi tạo thiết bị: $e')),
        );
      }
    }
  }

  // Popup hiển thị mã QR thành phẩm (Đã Fix lỗi Layout)
  void _showQRCodeDialog(String name, String qrData) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'Tạo mã QR thành công!',
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.green, fontWeight: FontWeight.bold),
        ),
        // BỌC TRONG SingleChildScrollView ĐỂ CHỐNG TRÀN MÀN HÌNH
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                name,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                'Mã: $qrData',
                style: const TextStyle(color: Colors.grey, fontSize: 12),
              ),
              const SizedBox(height: 24),

              // Khối vẽ mã QR được BỌC TRONG SIZEDBOX để ép kích thước cố định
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
              const Text(
                'Hãy lưu lại hoặc chụp màn hình mã QR này để dán lên thiết bị.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: Colors.grey),
              ),
            ],
          ),
        ),
        actions: [
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: () {
                if (mounted) {
                  Navigator.pop(context); // Tắt Dialog
                  Navigator.pop(context); // Quay về màn Admin Console
                }
              },
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF2563EB),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Text(
                'Hoàn tất',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text(
          'Thêm thiết bị mới',
          style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.white,
        iconTheme: const IconThemeData(color: Colors.black),
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFFEEF2FF),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Row(
                children: [
                  Icon(Icons.info_outline_rounded, color: Color(0xFF2563EB)),
                  SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Hệ thống sẽ tự động tạo mã QR dựa trên thông tin Mã quản lý mà bạn cung cấp bên dưới.',
                      style: TextStyle(color: Color(0xFF1E3A8A), fontSize: 13),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            const Text(
              'Tên thiết bị / Tài sản',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _nameController,
              decoration: InputDecoration(
                hintText: 'VD: Máy in đa năng',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
            const SizedBox(height: 20),

            // --- TRƯỜNG NHẬP VỊ TRÍ MỚI THÊM ---
            const Text(
              'Vị trí đặt thiết bị',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _locationController,
              decoration: InputDecoration(
                hintText: 'VD: Tầng 3, Phòng Hành chính',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
            const SizedBox(height: 20),

            const Text(
              'Danh mục',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              initialValue: _selectedCategory,
              decoration: InputDecoration(
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              items: const [
                DropdownMenuItem(
                  value: 'MÁY IN',
                  child: Text('Máy in / Photocopy'),
                ),
                DropdownMenuItem(
                  value: 'WIFI',
                  child: Text('Bộ phát Wifi / Router'),
                ),
                DropdownMenuItem(
                  value: 'MÁY LẠNH',
                  child: Text('Máy lạnh / Điều hòa'),
                ),
                DropdownMenuItem(value: 'ĐIỆN', child: Text('Hệ thống Điện')),
                DropdownMenuItem(value: 'KHÁC', child: Text('Tài sản khác')),
              ],
              onChanged: (val) => setState(() => _selectedCategory = val!),
            ),
            const SizedBox(height: 20),

            const Text(
              'Mã quản lý (QR Data)',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _qrCodeController,
              decoration: InputDecoration(
                hintText: 'VD: PRT-003, WIFI-A1...',
                helperText:
                    'Nên dùng mã ngắn gọn, không dấu. Mã này sẽ được nhúng vào QR.',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
            const SizedBox(height: 40),

            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _isLoading ? null : _createDeviceAndQR,
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF2563EB),
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                icon: _isLoading
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 2,
                        ),
                      )
                    : const Icon(Icons.qr_code_rounded),
                label: Text(
                  _isLoading ? 'Đang xử lý...' : 'Tạo thiết bị & Mã QR',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
