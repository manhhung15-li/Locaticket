import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class CreateTicketScreen extends StatefulWidget {
  final String assetId; // Nhận mã thiết bị từ màn hình Quét QR
  const CreateTicketScreen({super.key, required this.assetId});

  @override
  State<CreateTicketScreen> createState() => _CreateTicketScreenState();
}

class _CreateTicketScreenState extends State<CreateTicketScreen> {
  final _assetIdController = TextEditingController();
  final _titleController = TextEditingController();
  final _descController = TextEditingController();
  String _selectedPriority = 'MEDIUM'; // Mặc định

  @override
  void initState() {
    super.initState();
    // Nếu có mã truyền vào từ QR, điền sẵn vào ô nhập liệu
    if (widget.assetId.isNotEmpty) {
      _assetIdController.text = widget.assetId;
    }
  }

  @override
  void dispose() {
    _assetIdController.dispose();
    _titleController.dispose();
    _descController.dispose();
    super.dispose();
  }

  Future<void> _submitTicket() async {
    final inputAssetId = _assetIdController.text.trim();
    final title = _titleController.text.trim();
    final desc = _descController.text.trim();

    if (inputAssetId.isEmpty || title.isEmpty || desc.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Vui lòng nhập đầy đủ Mã tài sản, tiêu đề và mô tả!'),
          ),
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
      final userId = supabase.auth.currentUser!.id;

      // 1. Lấy workspace_id của người dùng hiện tại
      final profile = await supabase
          .from('profiles')
          .select('workspace_id')
          .eq('id', userId)
          .single();

      // 2. Tìm thiết bị trong DB dựa vào mã người dùng nhập (hoặc quét)
      // Kiểm tra xem inputAssetId có phải là định dạng UUID hay không
      final isUuid = RegExp(
        r'^[0-9a-f]{8}-[0-9a-f]{4}-[1-5][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
        caseSensitive: false,
      ).hasMatch(inputAssetId);

      dynamic assetData;

      if (isUuid) {
        // Nếu là mã UUID, tìm ở cột 'id' HOẶC 'qr_code_data'
        assetData = await supabase
            .from('assets')
            .select('id')
            .or('id.eq.$inputAssetId,qr_code_data.eq.$inputAssetId')
            .maybeSingle();
      } else {
        // Nếu là mã thường (như PRT-001), CHỈ tìm ở cột 'qr_code_data' để tránh lỗi UUID
        assetData = await supabase
            .from('assets')
            .select('id')
            .eq('qr_code_data', inputAssetId)
            .maybeSingle();
      }
      // Nếu không tìm thấy máy nào có mã này
      if (assetData == null) {
        if (!mounted) return;
        Navigator.pop(context); // Tắt vòng xoay loading
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Lỗi: Tài sản mang mã $inputAssetId không tồn tại trong hệ thống!',
            ),
          ),
        );
        return; // Dừng lại, không tạo phiếu
      }

      // Lấy được UUID của máy in
      final realAssetUuid = assetData['id'];

      await supabase.from('tickets').insert({
        'workspace_id': profile['workspace_id'],
        'asset_id': realAssetUuid,
        'created_by': userId,
        'requester_id': userId,
        'title': title,
        'description': desc,
        'priority': _selectedPriority,
        'status': 'OPEN', // Mặc định là Đang mở
      });

      if (!mounted) return;
      Navigator.pop(context); //  Tắt vòng xoay loading

      // Hiện thông báo thành công
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Tạo phiếu báo lỗi thành công!')),
      );
      Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Lỗi: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // Biến để kiểm tra xem có khóa ô nhập mã tài sản hay không
    final isReadOnly = widget.assetId.isNotEmpty;

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text(
          'Báo cáo sự cố',
          style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.white,
        iconTheme: const IconThemeData(color: Colors.black),
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Thay thế thẻ Container cũ bằng TextFormField
            const Text(
              'Mã tài sản / Thiết bị',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: _assetIdController,
              readOnly: isReadOnly,
              decoration: InputDecoration(
                hintText: 'Nhập mã thiết bị (VD: PRINTER-01)...',
                prefixIcon: Icon(
                  Icons.qr_code,
                  color: isReadOnly ? const Color(0xFF3B82F6) : Colors.grey,
                ),
                filled: true,
                fillColor: isReadOnly ? const Color(0xFFEEF2FF) : Colors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: isReadOnly
                      ? const BorderSide(color: Color(0xFF3B82F6))
                      : const BorderSide(color: Colors.grey),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: isReadOnly
                      ? const BorderSide(color: Color(0xFF3B82F6))
                      : BorderSide(color: Colors.grey.shade400),
                ),
              ),
            ),
            const SizedBox(height: 24),

            const Text(
              'Tiêu đề sự cố',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _titleController,
              decoration: InputDecoration(
                hintText: 'VD: Máy in kẹt giấy',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
            const SizedBox(height: 20),

            const Text(
              'Mức độ ưu tiên',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              initialValue: _selectedPriority,
              decoration: InputDecoration(
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              items: const [
                DropdownMenuItem(value: 'LOW', child: Text('Thấp (Low)')),
                DropdownMenuItem(
                  value: 'MEDIUM',
                  child: Text('Trung bình (Medium)'),
                ),
                DropdownMenuItem(value: 'HIGH', child: Text('Cao (High)')),
                DropdownMenuItem(
                  value: 'URGENT',
                  child: Text(
                    'Khẩn cấp (Urgent)',
                    style: TextStyle(color: Colors.red),
                  ),
                ),
              ],
              onChanged: (val) => setState(() => _selectedPriority = val!),
            ),
            const SizedBox(height: 20),

            const Text(
              'Mô tả chi tiết',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _descController,
              maxLines: 4,
              decoration: InputDecoration(
                hintText: 'Mô tả rõ tình trạng thiết bị...',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
            const SizedBox(height: 32),

            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _submitTicket,
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF2563EB),
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Text(
                  'Gửi báo cáo',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
