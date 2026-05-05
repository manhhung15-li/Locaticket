import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class ReportScreen extends StatefulWidget {
  const ReportScreen({super.key});

  @override
  State<ReportScreen> createState() => _ReportScreenState();
}

class _ReportScreenState extends State<ReportScreen> {
  final supabase = Supabase.instance.client;
  String _selectedPeriod = 'Tháng này';
  final List<String> _periods = [
    'Tháng này',
    'Tháng trước',
    'Năm nay',
    'Tất cả',
  ];

  int _totalTickets = 0;
  int _resolvedTickets = 0;
  int _resolutionRate = 0;
  String _slaText = '0 phút';

  List<MapEntry<String, int>> _allChartData = [];
  List<MapEntry<String, int>> _top5ChartData = [];
  int _maxCategoryValue = 1;

  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _fetchAndCalculateData();
  }

  Future<void> _fetchAndCalculateData() async {
    setState(() => _isLoading = true);

    try {
      // 1. LẤY WORKSPACE_ID CỦA USER HIỆN TẠI
      final userId = supabase.auth.currentUser!.id;
      final profileData = await supabase
          .from('profiles')
          .select('workspace_id')
          .eq('id', userId)
          .maybeSingle();

      final currentWorkspaceId = profileData?['workspace_id'];

      // Bảo vệ: Nếu chưa có công ty, trả về 0 luôn
      if (currentWorkspaceId == null) {
        if (mounted) setState(() => _isLoading = false);
        return;
      }

      // 2. TẢI DỮ LIỆU NHƯNG PHẢI GẮN BỘ LỌC .eq('workspace_id', ...)
      final ticketsData = await supabase
          .from('tickets')
          .select()
          .eq('workspace_id', currentWorkspaceId); // Bắt buộc lọc theo công ty

      final assetsData = await supabase
          .from('assets')
          .select('id, name')
          .eq('workspace_id', currentWorkspaceId); // Bắt buộc lọc theo công ty

      Map<String, String> assetCategoryMap = {};
      Set<String> validCategories = {};

      for (var a in assetsData) {
        String rawName = a['name'] ?? '';
        String category = 'Chưa rõ';
        if (rawName.startsWith('[')) {
          int closeIdx = rawName.indexOf(']');
          if (closeIdx != -1) {
            category = rawName.substring(1, closeIdx).toUpperCase().trim();
            validCategories.add(category);
          }
        }
        assetCategoryMap[a['id'].toString()] = category;
      }

      final now = DateTime.now();
      final filteredTickets = ticketsData.where((t) {
        if (t['created_at'] == null) return false;
        final date = DateTime.parse(t['created_at']);

        if (_selectedPeriod == 'Tháng này') {
          return date.year == now.year && date.month == now.month;
        } else if (_selectedPeriod == 'Tháng trước') {
          int prevMonth = now.month == 1 ? 12 : now.month - 1;
          int prevYear = now.month == 1 ? now.year - 1 : now.year;
          return date.year == prevYear && date.month == prevMonth;
        } else if (_selectedPeriod == 'Năm nay') {
          return date.year == now.year;
        }
        return true;
      }).toList();

      _totalTickets = filteredTickets.length;
      _resolvedTickets = filteredTickets
          .where((t) => t['status'] == 'CLOSED')
          .length;
      _resolutionRate = _totalTickets > 0
          ? ((_resolvedTickets / _totalTickets) * 100).round()
          : 0;

      Duration totalDuration = Duration.zero;
      int closedCount = 0;
      for (var t in filteredTickets) {
        if (t['status'] == 'CLOSED' &&
            t['created_at'] != null &&
            t['updated_at'] != null) {
          final created = DateTime.parse(t['created_at']);
          final updated = DateTime.parse(t['updated_at']);
          if (updated.isAfter(created)) {
            totalDuration += updated.difference(created);
            closedCount++;
          }
        }
      }

      if (closedCount > 0) {
        int avgMinutes = (totalDuration.inMinutes / closedCount).round();
        int hours = avgMinutes ~/ 60;
        int mins = avgMinutes % 60;
        _slaText = hours > 0 ? '$hours giờ $mins phút' : '$mins phút';
      } else {
        _slaText = 'Chưa có dữ liệu';
      }

      // Khởi tạo danh mục với số 0
      Map<String, int> rawCategories = {};
      for (String cat in validCategories) {
        String displayCat =
            cat[0].toUpperCase() + cat.substring(1).toLowerCase();
        rawCategories[displayCat] = 0;
      }

      for (var t in filteredTickets) {
        String catName = 'Chưa rõ';

        if (t['asset_id'] != null &&
            assetCategoryMap.containsKey(t['asset_id'].toString())) {
          catName = assetCategoryMap[t['asset_id'].toString()]!;
        }

        if (catName == 'Chưa rõ') {
          String title = (t['title'] ?? '').toString().toUpperCase();
          for (String validCat in validCategories) {
            if (title.contains(validCat)) {
              catName = validCat;
              break;
            }
          }
        }

        if (catName == 'Chưa rõ') {
          String titleLower = (t['title'] ?? '').toString().toLowerCase();
          if (titleLower.contains('wifi') || titleLower.contains('mạng')) {
            catName = 'WIFI';
          } else if (titleLower.contains('lạnh') ||
              titleLower.contains('điều hòa')) {
            catName = 'MÁY LẠNH';
          } else if (titleLower.contains('in')) {
            catName = 'MÁY IN';
          } else if (titleLower.contains('nước')) {
            catName = 'NƯỚC';
          }
        }

        String displayCat = catName == 'Chưa rõ'
            ? 'Chưa rõ'
            : catName[0].toUpperCase() + catName.substring(1).toLowerCase();

        rawCategories[displayCat] = (rawCategories[displayCat] ?? 0) + 1;
      }

      var sortedCats = rawCategories.entries.toList()
        ..sort((a, b) => b.value.compareTo(a.value));

      _allChartData = List.from(sortedCats);

      List<MapEntry<String, int>> finalChartData = [];
      int otherCount = 0;

      int chuaRoIndex = sortedCats.indexWhere((e) => e.key == 'Chưa rõ');
      if (chuaRoIndex != -1) {
        otherCount += sortedCats[chuaRoIndex].value;
        sortedCats.removeAt(chuaRoIndex);
      }

      int limit = (otherCount > 0 || sortedCats.length > 5) ? 4 : 5;

      for (int i = 0; i < sortedCats.length; i++) {
        if (i < limit) {
          finalChartData.add(sortedCats[i]);
        } else {
          otherCount += sortedCats[i].value;
        }
      }

      if (otherCount > 0 || sortedCats.length > limit) {
        finalChartData.add(MapEntry('Khác', otherCount));
      }

      _top5ChartData = finalChartData;

      _maxCategoryValue = _allChartData.isNotEmpty
          ? _allChartData.first.value
          : 1;
      if (_maxCategoryValue == 0) _maxCategoryValue = 1;
    } catch (e) {
      debugPrint('Lỗi tải báo cáo: $e');
    }

    if (mounted) {
      setState(() => _isLoading = false);
    }
  }

  void _showAllCategories() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return Container(
          padding: const EdgeInsets.all(20),
          height: MediaQuery.of(context).size.height * 0.6,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Tất cả nhóm thiết bị',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Expanded(
                child: ListView.builder(
                  itemCount: _allChartData.length,
                  itemBuilder: (context, index) {
                    final item = _allChartData[index];
                    final ratio = _maxCategoryValue > 0
                        ? (item.value / _maxCategoryValue)
                        : 0.0;

                    return Padding(
                      padding: const EdgeInsets.only(bottom: 16),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 80,
                            child: Text(
                              item.key,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 13,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(4),
                              child: LinearProgressIndicator(
                                value: ratio,
                                minHeight: 10,
                                backgroundColor: const Color(0xFFF3F4F6),
                                color: item.value == 0
                                    ? Colors.grey.shade400
                                    : const Color(0xFF3B82F6),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          SizedBox(
                            width: 30,
                            child: Text(
                              item.value.toString(),
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: item.value == 0
                                    ? Colors.grey
                                    : Colors.black,
                              ),
                              textAlign: TextAlign.right,
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final List<Color> chartColors = [
      const Color(0xFF6366F1),
      const Color(0xFF06B6D4),
      const Color(0xFFA855F7),
      const Color(0xFFF59E0B),
      const Color(0xFF10B981),
    ];

    return Scaffold(
      backgroundColor: const Color(0xFFF9FAFB),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        title: const Text(
          'Báo cáo & Thống kê',
          style: TextStyle(
            color: Color(0xFF191F26),
            fontWeight: FontWeight.bold,
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(
              Icons.file_download_outlined,
              color: Color(0xFF2563EB),
            ),
            onPressed: () {
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Tính năng xuất Excel đang phát triển.'),
                  ),
                );
              }
            },
          ),
        ],
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(color: Color(0xFF2563EB)),
            )
          : RefreshIndicator(
              onRefresh: _fetchAndCalculateData,
              color: const Color(0xFF2563EB),
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Kỳ báo cáo:',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF191F26),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: Colors.grey.shade300),
                          ),
                          child: DropdownButtonHideUnderline(
                            child: DropdownButton<String>(
                              value: _selectedPeriod,
                              icon: const Icon(
                                Icons.keyboard_arrow_down_rounded,
                                color: Color(0xFF2563EB),
                              ),
                              style: const TextStyle(
                                color: Color(0xFF2563EB),
                                fontWeight: FontWeight.bold,
                              ),
                              items: _periods
                                  .map(
                                    (p) => DropdownMenuItem(
                                      value: p,
                                      child: Text(p),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (val) {
                                if (val != null) {
                                  setState(() => _selectedPeriod = val);
                                  _fetchAndCalculateData();
                                }
                              },
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),

                    Container(
                      padding: const EdgeInsets.symmetric(vertical: 24),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF3B82F6), Color(0xFF2563EB)],
                        ),
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(
                              0xFF2563EB,
                            ).withAlpha((0.3 * 255).round()),
                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Row(
                        children: [
                          _buildSummaryItem(
                            'Tổng số vé',
                            _totalTickets.toString(),
                          ),
                          Container(
                            width: 1,
                            height: 40,
                            color: Colors.white.withAlpha((0.3 * 255).round()),
                          ),
                          _buildSummaryItem(
                            'Đã giải quyết',
                            _resolvedTickets.toString(),
                          ),
                          Container(
                            width: 1,
                            height: 40,
                            color: Colors.white.withAlpha((0.3 * 255).round()),
                          ),
                          _buildSummaryItem('Tỷ lệ', '$_resolutionRate%'),
                        ],
                      ),
                    ),
                    const SizedBox(height: 32),

                    const Text(
                      'Phân loại sự cố',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF191F26),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: Colors.grey.shade200),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'Theo nhóm thiết bị',
                                style: TextStyle(
                                  color: Color(0xFF6B7280),
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              if (_allChartData.length > 5)
                                InkWell(
                                  onTap: _showAllCategories,
                                  borderRadius: BorderRadius.circular(4),
                                  child: const Padding(
                                    padding: EdgeInsets.symmetric(
                                      horizontal: 4,
                                      vertical: 2,
                                    ),
                                    child: Text(
                                      'Xem tất cả',
                                      style: TextStyle(
                                        color: Color(0xFF2563EB),
                                        fontWeight: FontWeight.bold,
                                        fontSize: 13,
                                      ),
                                    ),
                                  ),
                                )
                              else
                                const Icon(
                                  Icons.bar_chart_rounded,
                                  color: Color(0xFF9CA3AF),
                                ),
                            ],
                          ),
                          const SizedBox(height: 24),
                          SizedBox(
                            height: 160,
                            child: _top5ChartData.isEmpty
                                ? const Center(
                                    child: Text(
                                      'Chưa có dữ liệu',
                                      style: TextStyle(color: Colors.grey),
                                    ),
                                  )
                                : Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceEvenly,
                                    children: _top5ChartData
                                        .asMap()
                                        .entries
                                        .map((entry) {
                                          int index = entry.key;
                                          String label = entry.value.key;
                                          int value = entry.value.value;

                                          Color columnColor =
                                              label == 'Khác' ||
                                                  label == 'Chưa rõ'
                                              ? const Color(0xFFD1D5DB)
                                              : chartColors[index %
                                                    chartColors.length];

                                          return _buildBarChartCol(
                                            label,
                                            value,
                                            columnColor,
                                          );
                                        })
                                        .toList(),
                                  ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 32),

                    const Text(
                      'Hiệu suất xử lý (SLA)',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF191F26),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: Colors.grey.shade200),
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: const Color(0xFFECFDF5),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Icon(
                              Icons.timer_rounded,
                              color: Color(0xFF10B981),
                              size: 32,
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _slaText,
                                  style: const TextStyle(
                                    fontSize: 24,
                                    fontWeight: FontWeight.bold,
                                    color: Color(0xFF191F26),
                                  ),
                                ),
                                const SizedBox(height: 4),
                                const Text(
                                  'Thời gian xử lý trung bình/vé',
                                  style: TextStyle(
                                    color: Color(0xFF6B7280),
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 40),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _buildSummaryItem(String label, String value) {
    return Expanded(
      child: Column(
        children: [
          Text(
            value,
            style: const TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              color: Colors.white.withAlpha((0.8 * 255).round()),
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBarChartCol(String label, int value, Color color) {
    // Ép một min height siêu nhỏ (0.02 = 2%) để vẽ ra một bệ đỡ mờ cho thiết bị chưa hư hỏng
    double heightFactor = _maxCategoryValue > 0
        ? (value / _maxCategoryValue).clamp(0.02, 1.0)
        : 0.02;

    return Expanded(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          // Luôn hiện số, nếu = 0 thì hiện màu xám
          Text(
            value.toString(),
            style: TextStyle(
              color: value == 0 ? Colors.grey : color,
              fontWeight: FontWeight.bold,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 6),
          Expanded(
            child: Align(
              alignment: Alignment.bottomCenter,
              child: FractionallySizedBox(
                heightFactor: heightFactor,
                child: Container(
                  width: 36,
                  decoration: BoxDecoration(
                    color: value == 0
                        ? Colors.grey.shade300
                        : color, // Màu xám nhạt nếu là 0
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(4),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: Text(
              label,
              style: const TextStyle(
                color: Color(0xFF6B7280),
                fontSize: 11,
                fontWeight: FontWeight.w500,
              ),
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}
