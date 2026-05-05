import 'dart:io';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:image_picker/image_picker.dart';

class TicketDetailScreen extends StatefulWidget {
  final Map<String, dynamic> ticket;
  const TicketDetailScreen({super.key, required this.ticket});

  @override
  State<TicketDetailScreen> createState() => _TicketDetailScreenState();
}

class _TicketDetailScreenState extends State<TicketDetailScreen> {
  final supabase = Supabase.instance.client;
  final ImagePicker _picker = ImagePicker();

  bool _isLoading = true;
  bool _canChangeStatus = false;
  bool _canAssignTicket = false;
  bool _isTicketClosed = false;
  String _userRole = 'USER';

  late String _currentStatus;
  String? _handlerId;

  String _handlerName = 'Chưa phân công';
  List<Map<String, dynamic>> _technicians = [];

  final _chatController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  List<Map<String, dynamic>> _comments = [];

  bool _isLoadingComments = false;
  bool _isUploadingImage = false;

  @override
  void initState() {
    super.initState();
    _currentStatus = widget.ticket['status'] ?? 'OPEN';
    _handlerId = widget.ticket['handler_id'];
    _isTicketClosed = _currentStatus == 'CLOSED';
    _initData();
    _fetchComments();
  }

  @override
  void dispose() {
    _chatController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  String _formatDate(String? dateStr) {
    if (dateStr == null) return '...';
    final dt = DateTime.parse(dateStr).toLocal();
    return '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')} ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
  }

  void _scrollToBottom() {
    if (_scrollController.hasClients) {
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    }
  }

  // ==========================================
  // LOGIC CHI TIẾT & TIN NHẮN HỆ THỐNG
  // ==========================================
  Future<void> _initData() async {
    try {
      final userId = supabase.auth.currentUser!.id;
      if (_handlerId != null) {
        final handlerProfile = await supabase
            .from('profiles')
            .select('full_name')
            .eq('id', _handlerId!)
            .maybeSingle();
        if (handlerProfile != null)
          _handlerName = handlerProfile['full_name'] ?? 'Kỹ thuật viên';
      }

      final profile = await supabase
          .from('profiles')
          .select('role')
          .eq('id', userId)
          .maybeSingle();
      if (profile != null && profile['role'] != null) {
        _userRole = profile['role'].toString().toUpperCase();
        if (!_isTicketClosed) {
          if (_userRole == 'MANAGER' ||
              _userRole == 'HANDLER' ||
              _userRole == 'ADMIN')
            _canChangeStatus = true;
          if (_userRole == 'MANAGER' || _userRole == 'ADMIN')
            _canAssignTicket = true;
        }
      }

      if (_canAssignTicket || _isTicketClosed) {
        final res = await supabase
            .from('profiles')
            .select('id, full_name, role');
        if (mounted) {
          setState(() {
            _technicians = List<Map<String, dynamic>>.from(res)
                .where(
                  (user) => user['role'].toString().toUpperCase() == 'HANDLER',
                )
                .toList();
          });
        }
      }
    } catch (e) {
      print('Lỗi: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _saveChanges() async {
    try {
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (_) => const Center(child: CircularProgressIndicator()),
      );

      String? oldHandlerId = widget.ticket['handler_id'];
      String oldStatus = widget.ticket['status'];

      await supabase
          .from('tickets')
          .update({'status': _currentStatus, 'handler_id': _handlerId})
          .eq('id', widget.ticket['id']);

      if (oldStatus != _currentStatus) {
        await _sendSystemMessage(
          " Trạng thái phiếu thay đổi thành: $_currentStatus",
        );
      }
      if (oldHandlerId != _handlerId && _handlerId != null) {
        final newTech = _technicians.firstWhere((t) => t['id'] == _handlerId);
        await _sendSystemMessage(
          " Kỹ thuật viên ${newTech['full_name']} đã được phân công xử lý.",
        );
      }

      _isTicketClosed = _currentStatus == 'CLOSED';
      if (mounted) Navigator.pop(context);
      _fetchComments();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Cập nhật thành công!'),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      if (mounted) Navigator.pop(context);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Lỗi: $e'), backgroundColor: Colors.red),
      );
    }
  }

  Future<void> _sendSystemMessage(String content) async {
    final userId = supabase.auth.currentUser!.id;
    await supabase.from('ticket_comments').insert({
      'ticket_id': widget.ticket['id'],
      'user_id': userId,
      'content': '[SYSTEM] $content',
    });
  }

  // ==========================================
  // LOGIC CHAT & GỬI ẢNH
  // ==========================================
  Future<void> _fetchComments() async {
    setState(() => _isLoadingComments = true);
    try {
      final res = await supabase
          .from('ticket_comments')
          .select('*, profiles(full_name)')
          .eq('ticket_id', widget.ticket['id'])
          .order('created_at', ascending: true);
      if (mounted) {
        setState(() => _comments = List<Map<String, dynamic>>.from(res));
        WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToBottom());
      }
    } catch (e) {
      print(e);
    } finally {
      if (mounted) setState(() => _isLoadingComments = false);
    }
  }

  Future<void> _sendComment({String? text, String? imagePath}) async {
    if (text == null && imagePath == null) return;
    try {
      final userId = supabase.auth.currentUser!.id;
      await supabase.from('ticket_comments').insert({
        'ticket_id': widget.ticket['id'],
        'user_id': userId,
        'content': text ?? '',
        'image_path': imagePath,
      });
      _chatController.clear();
      _fetchComments();
    } catch (e) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Lỗi: $e')));
    }
  }

  Future<void> _pickAndSendImage() async {
    final XFile? pickedFile = await _picker.pickImage(
      source: ImageSource.camera,
      imageQuality: 50,
    );
    if (pickedFile == null) return;

    setState(() => _isUploadingImage = true);
    try {
      final userId = supabase.auth.currentUser!.id;
      final fileName =
          'chat_${userId}_${DateTime.now().millisecondsSinceEpoch}.jpg';
      final path = 'tickets/$fileName';

      await supabase.storage
          .from('ticket_images')
          .upload(path, File(pickedFile.path));
      final imageUrl = supabase.storage
          .from('ticket_images')
          .getPublicUrl(path);

      await _sendComment(imagePath: imageUrl);
    } catch (e) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Lỗi gửi ảnh: $e')));
    } finally {
      setState(() => _isUploadingImage = false);
    }
  }

  // ==========================================
  // GIAO DIỆN
  // ==========================================
  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: const Color(0xFFF9FAFB),
        appBar: AppBar(
          title: Text(
            'Sự cố #INC-${widget.ticket['id'].toString().substring(0, 8).toUpperCase()}',
            style: const TextStyle(
              color: Colors.black,
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
          backgroundColor: Colors.white,
          iconTheme: const IconThemeData(color: Colors.black),
          elevation: 0,
          bottom: const TabBar(
            labelColor: Color(0xFF2563EB),
            unselectedLabelColor: Color(0xFF6A7785),
            indicatorColor: Color(0xFF2563EB),
            tabs: [
              Tab(text: 'Thông tin'),
              Tab(text: 'Trao đổi'),
            ],
          ),
        ),
        body: TabBarView(children: [_buildDetailsTab(), _buildChatTab()]),
      ),
    );
  }

  Widget _buildDetailsTab() {
    if (_isLoading) return const Center(child: CircularProgressIndicator());
    final imagePath = widget.ticket['image_path'];
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFE5E7EB)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.ticket['title'] ?? 'Sự cố thiết bị',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),

                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF3F4F6),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.engineering_rounded,
                        color: Color(0xFF6A7785),
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Phụ trách: $_handlerName',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF191F26),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                Text(
                  widget.ticket['description'] ?? '',
                  style: const TextStyle(color: Color(0xFF4B5563)),
                ),
                if (imagePath != null) ...[
                  const SizedBox(height: 16),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.network(imagePath),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 20),
          if (_canChangeStatus) _buildControlPanel(),
        ],
      ),
    );
  }

  Widget _buildControlPanel() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF2563EB)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Cập nhật phiếu',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            value: _currentStatus,
            items: const [
              DropdownMenuItem(value: 'OPEN', child: Text('Đang mở')),
              DropdownMenuItem(value: 'PENDING', child: Text('Chờ tiếp nhận')),
              DropdownMenuItem(value: 'IN_PROGRESS', child: Text('Đang xử lý')),
              DropdownMenuItem(value: 'RESOLVED', child: Text('Đã khắc phục')),
              DropdownMenuItem(value: 'CLOSED', child: Text('Hoàn thành')),
              DropdownMenuItem(value: 'REJECTED', child: Text('Từ chối')),
            ],
            onChanged: (v) => setState(() => _currentStatus = v!),
          ),

          if (_canAssignTicket) ...[
            const SizedBox(height: 16),

            //  NÚT HỦY PHÂN CÔNG
            DropdownButtonFormField<String?>(
              value: _handlerId,
              hint: const Text('Chọn kỹ thuật viên'),
              items: [
                // 1. Tùy chọn đặc biệt để Hủy người phụ trách (Gắn value = null)
                const DropdownMenuItem<String?>(
                  value: null,
                  child: Text(
                    'Bỏ phân công (Đưa về hàng đợi)',
                    style: TextStyle(
                      color: Colors.red,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                // 2. Rải danh sách các Kỹ thuật viên ra bên dưới
                ..._technicians.map(
                  (t) => DropdownMenuItem<String?>(
                    value: t['id'].toString(),
                    child: Text(t['full_name']),
                  ),
                ),
              ],
              onChanged: (v) {
                setState(() {
                  _handlerId = v;
                  // Tiện ích tự động: Nếu Admin chọn "Bỏ phân công" thì tự gạt Trạng thái về lại "Đang mở" (OPEN)
                  if (v == null) {
                    _currentStatus = 'OPEN';
                  }
                });
              },
            ),
          ],

          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: _saveChanges,
              child: const Text('Lưu thay đổi'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildChatTab() {
    final myUserId = supabase.auth.currentUser!.id;

    // ĐIỂM CHỐT QUAN TRỌNG: Kiểm tra xem người dùng hiện tại có quyền chat không
    // Chỉ Người gửi báo cáo (requester_id) HOẶC Kỹ thuật viên (handler_id) mới được chat
    final bool canChat =
        (myUserId == widget.ticket['requester_id'] || myUserId == _handlerId);

    return Column(
      children: [
        Expanded(
          child: _isLoadingComments
              ? const Center(child: CircularProgressIndicator())
              : ListView.builder(
                  controller: _scrollController,
                  padding: const EdgeInsets.all(16),
                  itemCount: _comments.length,
                  itemBuilder: (context, index) {
                    final msg = _comments[index];
                    final isMe = msg['user_id'] == myUserId;
                    final isSystem = msg['content'].toString().startsWith(
                      '[SYSTEM]',
                    );

                    if (isSystem) {
                      return Center(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          child: Text(
                            msg['content'].toString().replaceAll(
                              '[SYSTEM] ',
                              '',
                            ),
                            style: const TextStyle(
                              fontSize: 12,
                              color: Colors.grey,
                              fontStyle: FontStyle.italic,
                            ),
                          ),
                        ),
                      );
                    }

                    return Align(
                      alignment: isMe
                          ? Alignment.centerRight
                          : Alignment.centerLeft,
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        constraints: BoxConstraints(
                          maxWidth: MediaQuery.of(context).size.width * 0.75,
                        ),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: isMe ? const Color(0xFF2563EB) : Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: isMe
                              ? null
                              : Border.all(color: Colors.grey.shade300),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (!isMe)
                              Text(
                                msg['profiles']?['full_name'] ?? 'KTV',
                                style: const TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.orange,
                                ),
                              ),
                            if (msg['image_path'] != null)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(8),
                                  child: Image.network(msg['image_path']),
                                ),
                              ),
                            if (msg['content'].isNotEmpty)
                              Text(
                                msg['content'],
                                style: TextStyle(
                                  color: isMe ? Colors.white : Colors.black,
                                ),
                              ),

                            Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Text(
                                _formatDate(msg['created_at']),
                                style: TextStyle(
                                  fontSize: 10,
                                  color: isMe ? Colors.white70 : Colors.grey,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),

        // Ẩn thanh gợi ý trả lời nhanh nếu không có quyền chat hoặc phiếu đã đóng
        if (!_isTicketClosed && canChat) _buildQuickReplies(),

        // Hiển thị thanh chat hoặc thông báo cấm chat
        _buildChatInput(canChat),
      ],
    );
  }

  Widget _buildQuickReplies() {
    final replies = _userRole == 'HANDLER'
        ? [
            "Tôi đang di chuyển lên",
            "Đã tiếp nhận xử lý",
            "Bạn thử khởi động lại máy",
          ]
        : ["Cảm ơn bạn", "Máy đã chạy tốt", "Vẫn còn lỗi bạn ơi"];

    return SizedBox(
      height: 40,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        children: replies
            .map(
              (r) => Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ActionChip(
                  label: Text(r, style: const TextStyle(fontSize: 12)),
                  onPressed: () => _sendComment(text: r),
                  backgroundColor: Colors.white,
                ),
              ),
            )
            .toList(),
      ),
    );
  }

  // Cập nhật hàm này để nhận thêm biến canChat
  Widget _buildChatInput(bool canChat) {
    if (!canChat) {
      return Container(
        padding: const EdgeInsets.all(16),
        color: Colors.grey.shade100,
        child: const Center(
          child: Text(
            'Chế độ xem: Bạn không thể gửi tin nhắn.',
            style: TextStyle(color: Colors.grey, fontStyle: FontStyle.italic),
          ),
        ),
      );
    }

    if (_isTicketClosed) {
      return Container(
        padding: const EdgeInsets.all(16),
        color: Colors.grey.shade100,
        child: const Center(
          child: Text(
            'Phiếu đã đóng, cuộc trò chuyện kết thúc.',
            style: TextStyle(color: Colors.grey, fontStyle: FontStyle.italic),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(12),
      color: Colors.white,
      child: SafeArea(
        child: Row(
          children: [
            IconButton(
              icon: _isUploadingImage
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.camera_alt_rounded, color: Colors.blue),
              onPressed: _pickAndSendImage,
            ),
            Expanded(
              child: TextField(
                controller: _chatController,
                decoration: const InputDecoration(
                  hintText: 'Nhập tin nhắn...',
                  border: InputBorder.none,
                ),
              ),
            ),
            IconButton(
              icon: const Icon(Icons.send_rounded, color: Colors.blue),
              onPressed: () => _sendComment(text: _chatController.text),
            ),
          ],
        ),
      ),
    );
  }
}
