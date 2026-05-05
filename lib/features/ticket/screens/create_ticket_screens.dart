import 'dart:io';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:convert';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:google_generative_ai/google_generative_ai.dart';
import 'ticket_detail_screen.dart';

// =========================================================================
// MÀN HÌNH 1: FORM BÁO LỖI VÀ CHỤP ẢNH
// =========================================================================
class SmartTicketFormScreen extends StatefulWidget {
  final String assetId;
  const SmartTicketFormScreen({super.key, required this.assetId});

  @override
  State<SmartTicketFormScreen> createState() => _SmartTicketFormScreenState();
}

class _SmartTicketFormScreenState extends State<SmartTicketFormScreen> {
  final supabase = Supabase.instance.client;
  final _descriptionController = TextEditingController();

  bool _isLoadingAsset = true;

  String _assetName = 'Đang tải...';
  String _assetLocation = '...';
  String? _workspaceId;
  String? _realAssetId;

  // --- Biến xử lý hình ảnh ---
  File? _imageFile;
  final ImagePicker _picker = ImagePicker();

  @override
  void initState() {
    super.initState();
    _loadAssetInfo();
  }

  Future<void> _loadAssetInfo() async {
    try {
      bool isUuid = RegExp(
        r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
      ).hasMatch(widget.assetId);
      var query = supabase
          .from('assets')
          .select('id, name, location, workspace_id');

      if (isUuid) {
        query = query.eq('id', widget.assetId);
      } else {
        query = query.eq('qr_code_data', widget.assetId);
      }

      final res = await query.maybeSingle();

      if (res != null) {
        setState(() {
          _realAssetId = res['id'];
          _assetName = res['name'] ?? 'Thiết bị không tên';
          _assetLocation = res['location'] ?? 'Vị trí không xác định';
          _workspaceId = res['workspace_id'].toString();
          _isLoadingAsset = false;
        });
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Không tìm thấy thiết bị này.'),
              backgroundColor: Colors.red,
            ),
          );
          Navigator.pop(context);
        }
      }
    } catch (e) {
      if (mounted) {
        Navigator.pop(context);
      }
    }
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final pickedFile = await _picker.pickImage(
        source: source,
        imageQuality: 70,
        maxWidth: 1080,
      );
      if (pickedFile != null) {
        setState(() => _imageFile = File(pickedFile.path));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Lỗi chọn ảnh: $e')),
        );
      }
    }
  }

  void _showImageSourceDialog() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (context) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(
                Icons.camera_alt_rounded,
                color: Color(0xFF2563EB),
              ),
              title: const Text(
                'Chụp ảnh mới',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              onTap: () {
                if (mounted) {
                  Navigator.pop(context);
                }
                _pickImage(ImageSource.camera);
              },
            ),
            ListTile(
              leading: const Icon(
                Icons.photo_library_rounded,
                color: Color(0xFF2563EB),
              ),
              title: const Text(
                'Chọn từ thư viện',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              onTap: () {
                if (mounted) {
                  Navigator.pop(context);
                }
                _pickImage(ImageSource.gallery);
              },
            ),
          ],
        ),
      ),
    );
  }

  // --- HÀM GỌI AI ---
  void _goToAiWorkflow() {
    if (_descriptionController.text.trim().isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Vui lòng nhập mô tả sự cố.'),
            backgroundColor: Colors.amber,
          ),
        );
      }
      return;
    }

    // Chuyển sang màn hình AI và CẦM THEO BỨC ẢNH (_imageFile)
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => AiProcessingScreen(
          assetId: _realAssetId!,
          workspaceId: _workspaceId!,
          assetName: _assetName,
          description: _descriptionController.text.trim(),
          imageFile: _imageFile,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF9FAFB),
      appBar: AppBar(
        title: const Text(
          'Gửi báo cáo sự cố (1/2)',
          style: TextStyle(
            color: Colors.black,
            fontWeight: FontWeight.bold,
            fontSize: 18,
          ),
        ),
        backgroundColor: Colors.white,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.black),
      ),
      body: _isLoadingAsset
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEEF2FF),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFC7D2FE)),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.qr_code_2_rounded,
                          color: Color(0xFF4F46E5),
                          size: 32,
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _assetName,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16,
                                  color: Color(0xFF312E81),
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Vị trí: $_assetLocation',
                                style: const TextStyle(
                                  color: Color(0xFF4F46E5),
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),

                  const Text(
                    'Hình ảnh sự cố (Tùy chọn)',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                  ),
                  const SizedBox(height: 12),
                  GestureDetector(
                    onTap: _showImageSourceDialog,
                    child: Container(
                      width: double.infinity,
                      height: 160,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFD1D5DB)),
                        image: _imageFile != null
                            ? DecorationImage(
                                image: FileImage(_imageFile!),
                                fit: BoxFit.cover,
                              )
                            : null,
                      ),
                      child: _imageFile == null
                          ? const Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.add_a_photo_outlined,
                                  size: 40,
                                  color: Color(0xFF9CA3AF),
                                ),
                                SizedBox(height: 8),
                                Text(
                                  'Nhấn để chụp hoặc chọn ảnh',
                                  style: TextStyle(color: Color(0xFF6B7280)),
                                ),
                              ],
                            )
                          : Stack(
                              children: [
                                Positioned(
                                  top: 8,
                                  right: 8,
                                  child: GestureDetector(
                                    onTap: () =>
                                        setState(() => _imageFile = null),
                                    child: Container(
                                      padding: const EdgeInsets.all(4),
                                      decoration: const BoxDecoration(
                                        color: Colors.black54,
                                        shape: BoxShape.circle,
                                      ),
                                      child: const Icon(
                                        Icons.close,
                                        color: Colors.white,
                                        size: 16,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                    ),
                  ),
                  const SizedBox(height: 24),

                  const Text(
                    'Mô tả sự cố *',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _descriptionController,
                    maxLines: 5,
                    decoration: InputDecoration(
                      hintText: 'Mô tả chi tiết tình trạng...',
                      filled: true,
                      fillColor: Colors.white,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
                      ),
                    ),
                  ),
                  const SizedBox(height: 40),

                  // NÚT PHÂN TÍCH AI
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _goToAiWorkflow,
                      icon: const Icon(Icons.psychology_rounded),
                      label: const Text(
                        'Tiếp tục (Phân tích AI)',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF2563EB),
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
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

// =========================================================================
// MÀN HÌNH 2: XỬ LÝ AI
// =========================================================================
class AiProcessingScreen extends StatefulWidget {
  final String assetId, workspaceId, assetName, description;
  final File? imageFile; // Khai báo thêm biến nhận file ảnh

  const AiProcessingScreen({
    super.key,
    required this.assetId,
    required this.workspaceId,
    required this.assetName,
    required this.description,
    this.imageFile,
  });

  @override
  State<AiProcessingScreen> createState() => _AiProcessingScreenState();
}

class _AiProcessingScreenState extends State<AiProcessingScreen> {
  final supabase =
      Supabase.instance.client; // Khai báo supabase để gọi Database

  @override
  void initState() {
    super.initState();
    _analyzeWithGemini();
  }

  // --- BƯỚC 1: HÀM LẤY LỊCH SỬ SỬA CHỮA (RETRIEVAL) ---
  Future<String> _fetchAssetHistory() async {
    try {
      // Truy vấn 3 phiếu báo lỗi gần nhất của thiết bị này từ bảng tickets
      final response = await supabase
          .from('tickets')
          .select('created_at, ai_category, description, status')
          .eq('asset_id', widget.assetId)
          .order('created_at', ascending: false)
          .limit(3);

      final List<dynamic> pastTickets = response;

      if (pastTickets.isEmpty) {
        return "Thiết bị này chưa có lịch sử hỏng hóc nào trước đây. Đây là lần đầu tiên báo lỗi.";
      }

      // Đóng gói dữ liệu thành một đoạn văn bản dễ đọc cho AI
      StringBuffer historyText = StringBuffer();
      historyText.writeln(
        "Dưới đây là lịch sử 3 lần hỏng gần nhất của thiết bị này:",
      );

      for (var i = 0; i < pastTickets.length; i++) {
        final t = pastTickets[i];
        final date = DateTime.parse(t['created_at']).toLocal();
        final dateStr = '${date.day}/${date.month}/${date.year}';

        historyText.writeln("- Ngày $dateStr | Trạng thái: ${t['status']}");
        historyText.writeln("  + Lỗi từng ghi nhận: ${t['ai_category']}");
        historyText.writeln("  + Mô tả lúc đó: ${t['description']}");
      }

      return historyText.toString();
    } catch (e) {
      debugPrint('Lỗi khi lấy lịch sử: $e');
      return "Không thể truy xuất lịch sử thiết bị lúc này.";
    }
  }

  // --- BƯỚC 2: TÍCH HỢP RAG VÀO PROMPT (AUGMENTED GENERATION) ---
  Future<void> _analyzeWithGemini() async {
    final apiKey = dotenv.env['GEMINI_API_KEY'];
    if (apiKey == null || apiKey.isEmpty) {
      debugPrint('Lỗi: Chưa có API Key');
      return;
    }

    final model = GenerativeModel(model: 'gemini-2.5-flash', apiKey: apiKey);

    try {
      // 1. CHỜ LẤY DỮ LIỆU LỊCH SỬ TỪ SUPABASE TRƯỚC
      final duLieuHoTro = await _fetchAssetHistory();

      // 2. NHÉT DỮ LIỆU VÀO KHUÔN MẪU (PROMPT)
      final prompt =
          '''
      Bạn là một Chuyên gia Support (Trợ lý kỹ thuật) xuất sắc. 
      Nhiệm vụ của bạn là đọc mô tả sự cố hiện tại, đối chiếu với lịch sử hỏng hóc của thiết bị để đưa ra phân loại và mức độ ưu tiên chuẩn xác nhất.

      [THÔNG TIN THIẾT BỊ]: 
      - Tên thiết bị: ${widget.assetName}
      
      [DỮ LIỆU HỖ TRỢ: LỊCH SỬ SỬA CHỮA (RAG)]: 
      $duLieuHoTro
      
      [MÔ TẢ CỦA NGƯỜI DÙNG HIỆN TẠI]: 
      "${widget.description}"

      QUY TRÌNH PHÂN TÍCH BẮT BUỘC:
      1. Đọc "Mô tả hiện tại" để hiểu người dùng đang bị gì.
      2. Đối chiếu với "Lịch sử sửa chữa". Nếu lỗi hiện tại lặp lại lỗi cũ (bị đi bị lại nhiều lần nếu lỗi quá nghiêm trọng bắt buộc phải tăng mức độ ưu tiên (Priority) lên HIGH hoặc URGENT).
      3. Đặt tên "ai_category" sao cho kỹ thuật viên đọc vào là hiểu ngay nguyên nhân có thể xảy ra (VD: "Lỗi rulo cuốn giấy (Tái phát)", "Mất mạng cục bộ"...).
      4. CHỈ TRẢ VỀ JSON THUẦN TÚY. KHÔNG markdown, KHÔNG giải thích.
      
      Định dạng JSON:
      {
        "ai_category": "Tên loại lỗi ngắn gọn",
        "priority": "CHỈ ĐIỀN 1 CHỮ: LOW, MEDIUM, HIGH hoặc URGENT"
      }
      ''';

      // 3. GỌI AI PHÂN TÍCH
      final response = await model.generateContent([Content.text(prompt)]);
      final responseText = response.text;

      if (responseText != null) {
        final startIndex = responseText.indexOf('{');
        final endIndex = responseText.lastIndexOf('}');

        if (startIndex != -1 && endIndex != -1) {
          final cleanJson = responseText.substring(startIndex, endIndex + 1);
          final Map<String, dynamic> aiResult = jsonDecode(cleanJson);

          if (mounted) {
            Navigator.pushReplacement(
              context,
              MaterialPageRoute(
                builder: (context) => AiConfirmationScreen(
                  assetId: widget.assetId,
                  workspaceId: widget.workspaceId,
                  assetName: widget.assetName,
                  description: widget.description,
                  aiCategory:
                      aiResult['ai_category']?.toString() ??
                      'Lỗi không xác định',
                  priority: aiResult['priority']?.toString() ?? 'MEDIUM',
                  imageFile: widget.imageFile,
                ),
              ),
            );
          }
        } else {
          throw Exception('AI không trả về chuẩn JSON');
        }
      }
    } catch (e) {
      debugPrint('Lỗi gọi AI: $e');
      if (mounted) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (context) => AiConfirmationScreen(
              assetId: widget.assetId,
              workspaceId: widget.workspaceId,
              assetName: widget.assetName,
              description: widget.description,
              aiCategory: 'Cần phân tích thủ công',
              priority: 'MEDIUM',
              imageFile: widget.imageFile,
            ),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: Colors.white,
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 24),
            Text(
              'AI đang tra cứu lịch sử và phân tích...',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
          ],
        ),
      ),
    );
  }
}

// =========================================================================
// MÀN HÌNH 3: XÁC NHẬN AI & GỬI DỮ LIỆU
// =========================================================================
class AiConfirmationScreen extends StatefulWidget {
  final String assetId,
      workspaceId,
      assetName,
      description,
      aiCategory,
      priority;
  final File? imageFile;

  const AiConfirmationScreen({
    super.key,
    required this.assetId,
    required this.workspaceId,
    required this.assetName,
    required this.description,
    required this.aiCategory,
    required this.priority,
    this.imageFile,
  });

  @override
  State<AiConfirmationScreen> createState() => _AiConfirmationScreenState();
}

class _AiConfirmationScreenState extends State<AiConfirmationScreen> {
  final supabase = Supabase.instance.client;
  bool _isLoading = false;

  late TextEditingController _categoryController;
  late String _finalPriority;

  @override
  void initState() {
    super.initState();
    _categoryController = TextEditingController(text: widget.aiCategory);
    _finalPriority = widget.priority;
    if (!['LOW', 'MEDIUM', 'HIGH', 'URGENT'].contains(_finalPriority)) {
      _finalPriority = 'MEDIUM';
    }
  }

  @override
  void dispose() {
    _categoryController.dispose();
    super.dispose();
  }

  // --- HÀM GỬI DỮ LIỆU CHÍNH THỨC ---
  Future<void> _submitTicket() async {
    setState(() => _isLoading = true);
    try {
      final userId = supabase.auth.currentUser!.id;
      String? imageUrl;

      // 1. Upload ảnh lên Supabase Storage (Nếu có ảnh)
      if (widget.imageFile != null) {
        final fileName = '${DateTime.now().millisecondsSinceEpoch}_$userId.jpg';
        final path = 'tickets/$fileName';
        await supabase.storage
            .from('ticket_images')
            .upload(path, widget.imageFile!);
        imageUrl = supabase.storage.from('ticket_images').getPublicUrl(path);
      }

      // 2. Lưu vào Database và LẤY LẠI THÔNG TIN PHIẾU VỪA TẠO
      // Thêm .select().single() để lấy data trả về từ Supabase
      final newTicket = await supabase
          .from('tickets')
          .insert({
            'workspace_id': widget.workspaceId,
            'requester_id': userId,
            'created_by': userId,
            'asset_id': widget.assetId,
            'title': 'Sự cố: ${widget.assetName}',
            'description': widget.description,
            'status': 'OPEN',
            'priority': _finalPriority,
            'image_path': imageUrl,
            'ai_category': _categoryController.text.trim(),
          })
          .select()
          .single();

      if (mounted) {
        // Truyền newTicket sang màn hình Thành công
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(
            builder: (context) => TicketSubmittedScreen(ticket: newTicket),
          ),
          (route) => route.isFirst,
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Lỗi gửi phiếu: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF9FAFB),
      appBar: AppBar(
        title: const Text(
          'Xác nhận báo cáo (2/2)',
          style: TextStyle(
            color: Colors.black,
            fontWeight: FontWeight.bold,
            fontSize: 18,
          ),
        ),
        backgroundColor: Colors.white,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.black),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Kết quả phân tích AI',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF191F26),
                    ),
                  ),
                  const SizedBox(height: 16),

                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFF3B82F6)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Row(
                          children: [
                            SizedBox(width: 10),
                            Text(
                              'Gợi ý lỗi từ AI',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF3B82F6),
                              ),
                            ),
                          ],
                        ),
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 12),
                          child: Divider(),
                        ),

                        const Text(
                          'Phân loại lỗi:',
                          style: TextStyle(
                            color: Color(0xFF6A7785),
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextFormField(
                          controller: _categoryController,
                          decoration: InputDecoration(
                            filled: true,
                            fillColor: const Color(0xFFF9FAFB),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                              borderSide: BorderSide.none,
                            ),
                          ),
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 16),

                        const Text(
                          'Mức độ ưu tiên:',
                          style: TextStyle(
                            color: Color(0xFF6A7785),
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 8),
                        DropdownButtonFormField<String>(
                          initialValue: _finalPriority,
                          decoration: InputDecoration(
                            filled: true,
                            fillColor: const Color(0xFFF9FAFB),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                              borderSide: BorderSide.none,
                            ),
                          ),
                          items: const [
                            DropdownMenuItem(
                              value: 'LOW',
                              child: Text(
                                'Thấp (Low)',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: Colors.green,
                                ),
                              ),
                            ),
                            DropdownMenuItem(
                              value: 'MEDIUM',
                              child: Text(
                                'Trung bình (Medium)',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: Colors.blue,
                                ),
                              ),
                            ),
                            DropdownMenuItem(
                              value: 'HIGH',
                              child: Text(
                                'Cao (High)',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: Colors.orange,
                                ),
                              ),
                            ),
                            DropdownMenuItem(
                              value: 'URGENT',
                              child: Text(
                                'Khẩn cấp (Urgent)',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: Colors.red,
                                ),
                              ),
                            ),
                          ],
                          onChanged: (val) {
                            if (val != null) {
                              setState(() => _finalPriority = val);
                            }
                          },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 40),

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
                        'Gửi phiếu chính thức',
                        style: TextStyle(
                          fontSize: 18,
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

// =========================================================================
// MÀN HÌNH 4: THÀNH CÔNG
// =========================================================================
// =========================================================================
// MÀN HÌNH 4: THÀNH CÔNG VÀ ĐIỀU HƯỚNG
// =========================================================================
class TicketSubmittedScreen extends StatelessWidget {
  final Map<String, dynamic>? ticket; // Nhận dữ liệu phiếu vừa tạo

  const TicketSubmittedScreen({super.key, this.ticket});

  @override
  Widget build(BuildContext context) {
    // Trích xuất mã ID ngắn để hiển thị (VD: #INC-A1B2C3D4)
    final shortId = ticket != null && ticket!['id'] != null
        ? ticket!['id'].toString().substring(0, 8).toUpperCase()
        : 'UNKNOWN';

    return Scaffold(
      backgroundColor: Colors.white,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(40.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.check_circle_rounded,
                size: 80,
                color: Color(0xFF10B981),
              ),
              const SizedBox(height: 24),
              const Text(
                'Đã gửi yêu cầu thành công!',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF191F26),
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              Text(
                'Mã phiếu của bạn là #INC-$shortId.\nKỹ thuật viên sẽ sớm kiểm tra và phản hồi.',
                style: const TextStyle(
                  color: Color(0xFF6A7785),
                  fontSize: 15,
                  height: 1.4,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 40),

              // NÚT 1: XEM CHI TIẾT PHIẾU VỪA TẠO
              if (ticket != null)
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: () {
                      // Bật sang màn hình Chi tiết (Có chứa Chat)
                      Navigator.pushReplacement(
                        context,
                        MaterialPageRoute(
                          builder: (context) =>
                              TicketDetailScreen(ticket: ticket!),
                        ),
                      );
                    },
                    icon: const Icon(Icons.receipt_long_rounded),
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF2563EB),
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    label: const Text(
                      'Xem phiếu vừa gửi',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),

              const SizedBox(height: 16),

              // NÚT 2: VỀ TRANG CHỦ
              SizedBox(
                width: double.infinity,
                child: TextButton(
                  onPressed: () =>
                      Navigator.popUntil(context, (route) => route.isFirst),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text(
                    'Về trang chủ',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF6A7785),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
