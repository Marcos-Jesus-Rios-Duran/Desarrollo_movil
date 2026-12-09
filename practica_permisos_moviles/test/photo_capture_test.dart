import 'dart:async';

import 'package:camera_platform_interface/camera_platform_interface.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:permission_handler/permission_handler.dart';

import 'widget_test.dart' show FakeGateway, FakeDevice, tapAction;
import 'package:practica_permisos_moviles/common/permissions/permission_service.dart';
import 'package:practica_permisos_moviles/feature/reports/data/weather_service.dart';
import 'package:practica_permisos_moviles/feature/reports/views/report_page.dart';

class _TestCamera extends CameraPlatform {
  final errors = StreamController<CameraErrorEvent>.broadcast();
  int captures = 0;
  bool? audioEnabled;
  bool released = false;

  @override
  Future<List<CameraDescription>> availableCameras() async => [
    const CameraDescription(
      name: 'test',
      lensDirection: CameraLensDirection.back,
      sensorOrientation: 90,
    ),
  ];

  @override
  Future<int> createCameraWithSettings(
    CameraDescription description,
    MediaSettings settings,
  ) async {
    audioEnabled = settings.enableAudio;
    return 1;
  }

  @override
  Stream<DeviceOrientationChangedEvent> onDeviceOrientationChanged() =>
      const Stream.empty();

  @override
  Stream<CameraErrorEvent> onCameraError(int cameraId) => errors.stream;

  @override
  Stream<CameraInitializedEvent> onCameraInitialized(int cameraId) =>
      Stream.value(
        CameraInitializedEvent(
          cameraId,
          1280,
          960,
          ExposureMode.auto,
          true,
          FocusMode.auto,
          true,
        ),
      );

  @override
  Future<void> initializeCamera(
    int cameraId, {
    ImageFormatGroup imageFormatGroup = ImageFormatGroup.unknown,
  }) async {}

  @override
  Widget buildPreview(int cameraId) => const ColoredBox(color: Colors.black);

  @override
  Future<XFile> takePicture(int cameraId) async {
    captures++;
    return XFile('android/app/src/main/res/mipmap-mdpi/ic_launcher.png');
  }

  @override
  Future<void> dispose(int cameraId) async {
    released = true;
  }
}

void main() {
  testWidgets(
    'Cámara concedida permite encuadrar, repetir y aceptar la foto sin activar audio',
    (tester) async {
      final original = CameraPlatform.instance;
      final camera = _TestCamera();
      CameraPlatform.instance = camera;
      addTearDown(() {
        CameraPlatform.instance = original;
      });
      final gateway = FakeGateway()..response = PermissionStatus.granted;
      await tester.pumpWidget(
        MaterialApp(
          home: ReportPage(
            permissions: PermissionService(gateway),
            weather: const WeatherService(),
            device: FakeDevice(),
          ),
        ),
      );
      await tapAction(tester, 'Tomar foto');
      await tester.tap(find.text('Continuar'));
      await tester.pump();
      await tester.pumpAndSettle();
      expect(camera.audioEnabled, false);
      await tester.tap(find.byTooltip('Ocultar cuadrícula'));
      await tester.pump();
      expect(find.byTooltip('Mostrar cuadrícula'), findsOneWidget);
      await tester.tap(find.byTooltip('Capturar foto'));
      await tester.pump();
      expect(find.text('Revisar foto'), findsOneWidget);
      await tester.tap(find.text('Repetir'));
      await tester.pump();
      await tester.tap(find.byTooltip('Capturar foto'));
      await tester.pump();
      await tester.tap(find.text('Usar foto'));
      await tester.pumpAndSettle();
      expect(camera.captures, 2);
      expect(camera.released, true);
      expect(gateway.checks, [ReportPermission.camera]);
      expect(
        find.byWidgetPredicate(
          (w) => w is Image && w.semanticLabel == 'Foto del reporte',
        ),
        findsOneWidget,
      );
    },
  );
}
