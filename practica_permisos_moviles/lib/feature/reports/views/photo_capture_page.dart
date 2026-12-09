import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';

class PhotoCapturePage extends StatefulWidget {
  const PhotoCapturePage({super.key});

  @override
  State<PhotoCapturePage> createState() => _PhotoCapturePageState();
}

class _PhotoCapturePageState extends State<PhotoCapturePage>
    with WidgetsBindingObserver {
  CameraController? camera;
  XFile? shot;
  String? error;
  bool capturing = false;
  bool grid = true;
  bool closed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _open();
  }

  Future<void> _open() async {
    try {
      final lenses = await availableCameras();
      if (!mounted || closed || ModalRoute.of(context)?.isCurrent != true) {
        return;
      }
      if (lenses.isEmpty) {
        setState(() => error = 'Este dispositivo no tiene cámara disponible.');
        return;
      }
      final lens = lenses.firstWhere(
        (lens) => lens.lensDirection == CameraLensDirection.back,
        orElse: () => lenses.first,
      );
      final device = CameraController(
        lens,
        ResolutionPreset.high,
        enableAudio: false,
      );
      camera = device;
      await device.initialize();
      if (mounted && !closed) setState(() {});
    } on CameraException catch (e) {
      if (mounted && !closed) {
        setState(
          () => error = e.code == 'CameraAccessDenied'
              ? 'Android ha denegado el acceso a la cámara.'
              : 'No se pudo abrir la cámara. Puedes elegir una foto de la galería.',
        );
      }
    }
  }

  Future<void> _capture() async {
    if (capturing) return;
    setState(() => capturing = true);
    try {
      final photo = await camera!.takePicture();
      if (mounted) setState(() => shot = photo);
    } on CameraException {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No se pudo tomar la foto. Vuelve a intentarlo.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => capturing = false);
    }
  }

  Future<void> _focus(Offset point) async {
    try {
      await camera!.setFocusPoint(point);
    } on CameraException {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Usa el enfoque automático de esta cámara.'),
          ),
        );
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused &&
        ModalRoute.of(context)?.isCurrent == true) {
      _release();
      Navigator.pop(context);
    }
  }

  void _release() {
    if (closed) return;
    closed = true;
    camera?.dispose();
    camera = null;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _release();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final device = camera;
    final photo = shot;
    final ready = device != null && device.value.isInitialized;
    return Scaffold(
      backgroundColor: const Color(0xff10231f),
      appBar: AppBar(
        backgroundColor: const Color(0xff10231f),
        foregroundColor: Colors.white,
        title: Text(photo == null ? 'Tomar foto' : 'Revisar foto'),
        actions: [
          if (ready && photo == null)
            IconButton(
              tooltip: grid ? 'Ocultar cuadrícula' : 'Mostrar cuadrícula',
              icon: Icon(grid ? Icons.grid_on : Icons.grid_off),
              onPressed: () => setState(() => grid = !grid),
            ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: Center(
                child: photo != null
                    ? InteractiveViewer(
                        child: Image.file(
                          File(photo.path),
                          fit: BoxFit.contain,
                        ),
                      )
                    : error != null
                    ? Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          error!,
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Colors.white),
                        ),
                      )
                    : !ready
                    ? const CircularProgressIndicator(color: Colors.white)
                    : CameraPreview(
                        device,
                        child: LayoutBuilder(
                          builder: (_, box) {
                            return GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTapUp:
                                  device.value.focusPointSupported && !capturing
                                  ? (tap) => _focus(
                                      Offset(
                                        tap.localPosition.dx / box.maxWidth,
                                        tap.localPosition.dy / box.maxHeight,
                                      ),
                                    )
                                  : null,
                              child: grid
                                  ? const CustomPaint(painter: _ThirdsGrid())
                                  : null,
                            );
                          },
                        ),
                      ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: photo != null
                  ? Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 16,
                      children: [
                        TextButton(
                          onPressed: () => setState(() => shot = null),
                          child: const Text(
                            'Repetir',
                            style: TextStyle(color: Colors.white),
                          ),
                        ),
                        FilledButton.icon(
                          onPressed: () => Navigator.pop(context, photo.path),
                          icon: const Icon(Icons.check),
                          label: const Text('Usar foto'),
                        ),
                      ],
                    )
                  : error != null
                  ? FilledButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Volver al reporte'),
                    )
                  : IconButton.filled(
                      tooltip: 'Capturar foto',
                      onPressed: ready && !capturing ? _capture : null,
                      style: IconButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: const Color(0xff14584b),
                        minimumSize: const Size(64, 64),
                      ),
                      icon: const Icon(Icons.camera_alt_outlined, size: 30),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ThirdsGrid extends CustomPainter {
  const _ThirdsGrid();
  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..color = Colors.white54
      ..strokeWidth = 1;
    for (final fraction in [1 / 3, 2 / 3]) {
      final x = size.width * fraction;
      final y = size.height * fraction;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), line);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), line);
    }
  }

  @override
  bool shouldRepaint(_ThirdsGrid oldDelegate) => false;
}
