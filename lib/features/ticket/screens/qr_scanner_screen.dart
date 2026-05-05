import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'create_ticket_screens.dart';

class QRScannerScreen extends StatefulWidget {
  const QRScannerScreen({super.key});

  @override
  State<QRScannerScreen> createState() => _QRScannerScreenState();
}

class _QRScannerScreenState extends State<QRScannerScreen> {
  bool _isNavigating = false; // Ngăn chặn việc quét 2 lần liên tục
  final _manualCodeController = TextEditingController();

  // Hàm chuyển sang trang tạo phiếu
  void _goToCreateTicket(String code) {
    final normalizedCode = code.trim();
    if (normalizedCode.isEmpty || _isNavigating) {
      return;
    }
    _isNavigating = true;

    // TẠM DỪNG CAMERA KHI CHUYỂN TRANG

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => SmartTicketFormScreen(assetId: normalizedCode),
      ),
    ).then((_) {
      if (mounted) {
        Navigator.pop(context, true);
      }
    });
  }

  // Hàm mở hộp thoại nhập tay cho Máy ảo
  void _showManualEntryDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Nhập mã thiết bị'),
        content: TextField(
          controller: _manualCodeController,
          decoration: const InputDecoration(hintText: 'VD: PRT-001'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () {
              final manualCode = _manualCodeController.text.trim();
              if (manualCode.isNotEmpty) {
                if (mounted) {
                  Navigator.pop(context); // Đóng hộp thoại sau khi nhập mã
                }
                _manualCodeController.clear();
                _goToCreateTicket(manualCode);
              } else {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Vui lòng nhập mã thiết bị')),
                  );
                }
              }
            },
            child: const Text('Tiếp tục'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Quét mã QR thiết bị'),
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
      ),
      body: Stack(
        children: [
          // Camera quét QR
          MobileScanner(
            onDetect: (capture) {
              final List<Barcode> barcodes = capture.barcodes;
              for (final barcode in barcodes) {
                if (barcode.rawValue != null) {
                  _goToCreateTicket(barcode.rawValue!);
                  break;
                }
              }
            },
          ),

          // Khung ngắm ở giữa màn hình
          Center(
            child: Container(
              width: 250,
              height: 250,
              decoration: BoxDecoration(
                border: Border.all(color: Colors.blue, width: 4),
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),

          // Nút nhập thủ công cho Máy ảo
          Positioned(
            bottom: 40,
            left: 0,
            right: 0,
            child: Center(
              child: FilledButton.icon(
                onPressed: _showManualEntryDialog,
                icon: const Icon(Icons.keyboard),
                label: const Text('Nhập mã thủ công'),
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: Colors.black,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 16,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
