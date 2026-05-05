import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:qr_flutter/qr_flutter.dart';

class AssetManagementScreen extends StatefulWidget {
  const AssetManagementScreen({super.key});

  @override
  State<AssetManagementScreen> createState() => _AssetManagementScreenState();
}

class _AssetManagementScreenState extends State<AssetManagementScreen> {
  final supabase = Supabase.instance.client;
  String _searchQuery = '';
  String _selectedCategoryFilter = 'Tất cả';

  // HÀM: Xóa dấu Tiếng Việt để tìm kiếm dễ dàng hơn
  String removeDiacritics(String str) {
    const withDia =
        'áàảãạăắằẳẵặâấầẩẫậéèẻẽẹêếềểễệíìỉĩịóòỏõọôốồổỗộơớờởỡợúùủũụưứừửữựýỳỷỹỵđÁÀẢÃẠĂẮẰẲẴẶÂẤẦẨẪẬÉÈẺẼẸÊẾỀỂỄỆÍÌỈĨỊÓÒỎÕỌÔỐỒỔỖỘƠỚỜỞỠỢÚÙỦŨỤƯỨỪỬỮỰÝỲỶỸỴĐ';
    const withoutDia =
        'aaaaaaaaaaaaaaaaaeeeeeeeeeeeiiiiiooooooooooooooooouuuuuuuuuuuyyyyydAAAAAAAAAAAAAAAAAEEEEEEEEEEEIIIIIOOOOOOOOOOOOOOOOOUUUUUUUUUUUYYYYYD';

    String result = str;
    for (int i = 0; i < withDia.length; i++) {
      result = result.replaceAll(withDia[i], withoutDia[i]);
    }
    return result;
  }

  Future<void> _deleteAsset(String assetId, String assetName) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Xác nhận xóa'),
        content: Text('Bạn có chắc chắn muốn xóa thiết bị "$assetName" không?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Hủy', style: TextStyle(color: Colors.grey)),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Xóa thiết bị'),
          ),
        ],
      ),
    );

    if (confirm != true) {
      return;
    }

    try {
      await supabase.from('assets').delete().eq('id', assetId);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Đã xóa thiết bị thành công!'),
            backgroundColor: Colors.green,
          ),
        );
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Lỗi khi xóa: $e')),
        );
      }
    }
  }

  void _showAssetDetails(Map<String, dynamic> asset, String cleanName) {
    final qrData = asset['qr_code_data'] ?? '';
    final location = asset['location'] ?? 'Chưa cập nhật vị trí';

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        contentPadding: const EdgeInsets.all(24),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              cleanName,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 4),
            Text(
              'Vị trí: $location',
              style: const TextStyle(color: Colors.grey, fontSize: 13),
            ),
            const SizedBox(height: 24),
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
            Text(
              'Mã QL: $qrData',
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                color: Color(0xFF2563EB),
              ),
            ),
          ],
        ),
        actions: [
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _deleteAsset(asset['id'], cleanName),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.red,
                    side: const BorderSide(color: Colors.red),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                  icon: const Icon(Icons.delete_outline, size: 18),
                  label: const Text('Xóa'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(
                  onPressed: () => Navigator.pop(context),
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF2563EB),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                  child: const Text('Đóng'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChips(List<String> categories) {
    return SizedBox(
      height: 40,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: categories.length,
        itemBuilder: (context, index) {
          final category = categories[index];
          final isSelected = _selectedCategoryFilter == category;

          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: InkWell(
              onTap: () {
                setState(() {
                  _selectedCategoryFilter = category;
                });
              },
              borderRadius: BorderRadius.circular(20),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: isSelected
                      ? const Color(0xFF2563EB)
                      : const Color(0xFFF3F4F6),
                  borderRadius: BorderRadius.circular(20),
                ),
                alignment: Alignment.center,
                child: Text(
                  category,
                  style: TextStyle(
                    color: isSelected ? Colors.white : const Color(0xFF6B7280),
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF9FAFB),
      appBar: AppBar(
        backgroundColor: Colors.white,
        iconTheme: const IconThemeData(color: Colors.black),
        title: const Text(
          'Danh sách Thiết bị',
          style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold),
        ),
        elevation: 0,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(70),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: TextField(
              onChanged: (val) => setState(
                () => _searchQuery = val,
              ), // Gọi setState ngay khi gõ
              decoration: InputDecoration(
                hintText: 'Tìm theo tên, mã QR hoặc vị trí...',
                prefixIcon: const Icon(Icons.search, color: Colors.grey),
                filled: true,
                fillColor: const Color(0xFFF3F4F6),
                contentPadding: const EdgeInsets.symmetric(vertical: 0),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
        ),
      ),
      body: StreamBuilder<List<Map<String, dynamic>>>(
        stream: supabase.from('assets').stream(primaryKey: ['id']),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          var assets = snapshot.data!;

          Set<String> uniqueCategories = {'Tất cả'};
          for (var asset in assets) {
            String rawName = asset['name'] ?? '';
            if (rawName.startsWith('[')) {
              int closeIdx = rawName.indexOf(']');
              if (closeIdx != -1) {
                uniqueCategories.add(rawName.substring(1, closeIdx));
              }
            } else {
              uniqueCategories.add('KHÁC');
            }
          }
          List<String> categoryList = uniqueCategories.toList();

          // 🌟 ÁP DỤNG HÀM XÓA DẤU KHI TÌM KIẾM
          if (_searchQuery.isNotEmpty) {
            final queryNoMark = removeDiacritics(
              _searchQuery,
            ).toLowerCase(); // Đổi từ khóa về chữ thường không dấu

            assets = assets.where((a) {
              final name = removeDiacritics(
                (a['name'] ?? '').toString(),
              ).toLowerCase();
              final qr = removeDiacritics(
                (a['qr_code_data'] ?? '').toString(),
              ).toLowerCase();
              final loc = removeDiacritics(
                (a['location'] ?? '').toString(),
              ).toLowerCase();

              // Giờ thì "may lanh" hay "ma" cũng sẽ khớp với "Máy lạnh"
              return name.contains(queryNoMark) ||
                  qr.contains(queryNoMark) ||
                  loc.contains(queryNoMark);
            }).toList();
          }

          if (_selectedCategoryFilter != 'Tất cả') {
            assets = assets.where((a) {
              String rawName = a['name'] ?? '';
              String cat = 'KHÁC';
              if (rawName.startsWith('[')) {
                int closeIdx = rawName.indexOf(']');
                if (closeIdx != -1) cat = rawName.substring(1, closeIdx);
              }
              return cat == _selectedCategoryFilter;
            }).toList();
          }

          return Column(
            children: [
              const SizedBox(height: 16),
              _buildFilterChips(categoryList),
              const SizedBox(height: 16),

              Expanded(
                child: assets.isEmpty
                    ? const Center(
                        child: Text(
                          'Không tìm thấy thiết bị nào.',
                          style: TextStyle(color: Colors.grey),
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        itemCount: assets.length,
                        itemBuilder: (context, index) {
                          final asset = assets[index];

                          String rawName = asset['name'] ?? '';
                          String cleanName = rawName;
                                      if (rawName.startsWith('[')) {
                                        int closeIdx = rawName.indexOf(']');
                                        if (closeIdx != -1) {
                                          cleanName = rawName
                                              .substring(closeIdx + 1)
                                              .trim();
                                        }
                                      }

                          return Card(
                            margin: const EdgeInsets.only(bottom: 12),
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                              side: BorderSide(color: Colors.grey.shade200),
                            ),
                            child: ListTile(
                              leading: Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFEEF2FF),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: const Icon(
                                  Icons.qr_code_2_rounded,
                                  color: Color(0xFF2563EB),
                                ),
                              ),
                              title: Text(
                                cleanName,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              subtitle: Text(
                                'Mã: ${asset['qr_code_data']} • ${asset['location'] ?? ''}',
                                style: const TextStyle(fontSize: 12),
                              ),
                              trailing: const Icon(
                                Icons.chevron_right,
                                color: Colors.grey,
                              ),
                              onTap: () => _showAssetDetails(asset, cleanName),
                            ),
                          );
                        },
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}
