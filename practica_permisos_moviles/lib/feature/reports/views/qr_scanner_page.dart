import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

class QrScannerPage extends StatefulWidget {
  const QrScannerPage({super.key});

  @override
  State<QrScannerPage> createState() => _QrScannerPageState();
}

class _QrScannerPageState extends State<QrScannerPage>
    with WidgetsBindingObserver {
  final controller = MobileScannerController(formats: [BarcodeFormat.qrCode]);
  bool finished = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  void _finish([String? folio]) {
    if (!mounted || finished || ModalRoute.of(context)?.isCurrent != true) {
      return;
    }
    finished = true;
    Navigator.pop(context, folio);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) _finish();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Escanear folio')),
    body: MobileScanner(
      controller: controller,
      onDetect: (capture) {
        for (final code in capture.barcodes) {
          final value = code.rawValue?.trim();
          if (value != null && value.isNotEmpty) {
            _finish(value);
            return;
          }
        }
      },
      errorBuilder: (_, error) => Center(
        child: TextButton(
          onPressed: _finish,
          child: const Text('Cámara no disponible. Escribir folio'),
        ),
      ),
    ),
  );
}
