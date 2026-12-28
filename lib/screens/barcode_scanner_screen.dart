import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../core/theme/app_theme.dart';

class BarcodeScannerScreen extends StatefulWidget {
  const BarcodeScannerScreen({this.onBarcodeDetected, super.key});

  final Future<bool> Function(String barcode)? onBarcodeDetected;

  @override
  State<BarcodeScannerScreen> createState() => _BarcodeScannerScreenState();
}

class _BarcodeScannerScreenState extends State<BarcodeScannerScreen> {
  bool _handled = false;
  String? _cameraMessage;
  String? _scanMessage;
  bool _scanSucceeded = false;
  Timer? _scanResetTimer;

  Future<void> _onDetect(BarcodeCapture capture) async {
    if (_handled) return;
    for (final barcode in capture.barcodes) {
      final value = barcode.rawValue?.trim();
      if (value == null || value.isEmpty) continue;
      _handled = true;
      final handler = widget.onBarcodeDetected;
      if (handler == null) {
        Navigator.of(context).pop(value);
        return;
      }

      final succeeded = await handler(value);
      if (!mounted) return;
      setState(() {
        _scanSucceeded = succeeded;
        _scanMessage = succeeded
            ? 'Barang masuk keranjang'
            : 'Barang tidak ditemukan';
      });
      _scanResetTimer?.cancel();
      _scanResetTimer = Timer(const Duration(milliseconds: 1100), () {
        if (!mounted) return;
        setState(() {
          _handled = false;
          _scanMessage = null;
        });
      });
      return;
    }
  }

  @override
  void dispose() {
    _scanResetTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.deepForest,
    appBar: AppBar(
      title: const Text('Scan Barang yang Dibeli'),
      foregroundColor: AppColors.white,
      backgroundColor: AppColors.deepForest,
      iconTheme: const IconThemeData(color: AppColors.white),
    ),
    body: Stack(
      fit: StackFit.expand,
      children: [
        MobileScanner(
          onDetect: _onDetect,
          onDetectError: (error, _) {
            if (!mounted) return;
            setState(() => _cameraMessage = 'Kamera tidak tersedia');
          },
          errorBuilder: (context, error) => _CameraUnavailable(
            message: error.errorCode == MobileScannerErrorCode.permissionDenied
                ? 'Izin kamera diperlukan'
                : 'Kamera tidak tersedia',
          ),
        ),
        IgnorePointer(
          child: Center(
            child: Container(
              width: 260,
              height: 150,
              decoration: BoxDecoration(
                border: Border.all(color: AppColors.orange, width: 2),
                borderRadius: BorderRadius.circular(18),
              ),
            ),
          ),
        ),
        if (_cameraMessage != null)
          _CameraUnavailable(message: _cameraMessage!),
        if (_scanMessage != null)
          Positioned(
            left: 20,
            right: 20,
            bottom: 62,
            child: Center(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: _scanSucceeded ? AppColors.primary : AppColors.red,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  child: Text(
                    _scanMessage!,
                    style: const TextStyle(
                      color: AppColors.white,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
          ),
        Positioned(
          left: 20,
          right: 20,
          bottom: 24,
          child: const Text(
            'Arahkan kamera ke barcode barang',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.white, fontSize: 14),
          ),
        ),
      ],
    ),
  );
}

class _CameraUnavailable extends StatelessWidget {
  const _CameraUnavailable({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: AppColors.deepForest,
    child: Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.no_photography_outlined,
              color: AppColors.white,
              size: 44,
            ),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.white),
            ),
          ],
        ),
      ),
    ),
  );
}
