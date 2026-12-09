import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:latlong2/latlong.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:practica_permisos_moviles/common/permissions/permission_service.dart';
import 'package:practica_permisos_moviles/feature/reports/data/report_device.dart';
import 'package:practica_permisos_moviles/feature/reports/views/map_picker_page.dart';
import 'package:practica_permisos_moviles/feature/reports/views/photo_capture_page.dart';
import 'package:practica_permisos_moviles/feature/reports/data/weather_service.dart';
import 'package:practica_permisos_moviles/feature/reports/views/report_page.dart';

class FakeDevice extends ReportDevice {
  int galleryVisits = 0;
  int contactVisits = 0;
  int gpsReads = 0;
  bool selectedPhotoAccessible = true;
  String? selectedContact;
  ({LatLng point, bool approximate})? fix;

  @override
  Future<List<AssetEntity>> galleryPage(int page) async {
    galleryVisits++;
    return [AssetEntity(id: 'foto-1', typeInt: 1, width: 1, height: 1)];
  }

  @override
  Future<Uint8List?> readPhoto(
    AssetEntity asset,
    int size,
  ) async => base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jRZkAAAAASUVORK5CYII=',
  );

  @override
  Future<bool> canReadPhoto(String id) async => selectedPhotoAccessible;

  @override
  Future<String?> chooseContact() async {
    contactVisits++;
    return selectedContact;
  }

  @override
  Future<({LatLng point, bool approximate})?> currentLocation() async {
    gpsReads++;
    return fix;
  }
}

class FakeGateway implements PermissionGateway {
  PermissionStatus current = PermissionStatus.denied;
  PermissionStatus response = PermissionStatus.denied;
  bool previous = false;
  int requests = 0;
  final checks = <ReportPermission>[];
  final statuses = <ReportPermission, PermissionStatus>{};

  @override
  Future<PermissionStatus> status(ReportPermission feature) async {
    checks.add(feature);
    return statuses[feature] ?? current;
  }

  @override
  Future<bool> needsRationale(ReportPermission feature) async => previous;

  @override
  Future<PermissionStatus> request(ReportPermission feature) async {
    requests++;
    return statuses[feature] = response;
  }
}

void main() {
  late FakeGateway gateway;
  late FakeDevice device;
  setUp(() {
    gateway = FakeGateway();
    device = FakeDevice();
  });

  Future<void> launch(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: ReportPage(
          permissions: PermissionService(gateway),
          weather: const WeatherService(),
          device: device,
        ),
      ),
    );
  }

  testWidgets('La captura manual permite continuar sin pedir permisos', (
    tester,
  ) async {
    await launch(tester);
    await tester.enterText(find.byType(TextFormField).first, 'A-17');
    expect(find.text('A-17'), findsOneWidget);
    expect(gateway.checks, isEmpty);
    expect(gateway.requests, 0);
  });

  testWidgets(
    'Permisos muestra el acceso de cada función y refleja la revocación al volver de Ajustes',
    (tester) async {
      final channel = const MethodChannel(
        'flutter.baseflow.com/permissions/methods',
      );
      var settingsVisits = 0;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
        call,
      ) async {
        expect(call.method, 'openAppSettings');
        settingsVisits++;
        return true;
      });
      gateway.statuses.addAll({
        ReportPermission.camera: PermissionStatus.granted,
        ReportPermission.contacts: PermissionStatus.permanentlyDenied,
      });
      await launch(tester);
      await tester.tap(find.text('Permisos'));
      await tester.pumpAndSettle();
      Finder stateOf(String title, String state) => find.descendant(
        of: find.widgetWithText(ListTile, title),
        matching: find.text(state),
      );
      expect(stateOf('Cámara', 'Permitido'), findsOneWidget);
      expect(stateOf('Contactos', 'Bloqueado'), findsOneWidget);
      expect(stateOf('Micrófono', 'Sin permiso'), findsOneWidget);
      expect(stateOf('Multimedia', 'Sin permiso'), findsOneWidget);
      expect(gateway.checks, ReportPermission.values);
      await tester.tap(find.text('Editar en Ajustes'));
      await tester.pump();
      expect(settingsVisits, 1);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      gateway.statuses[ReportPermission.camera] = PermissionStatus.denied;
      gateway.statuses[ReportPermission.microphone] = PermissionStatus.granted;
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(stateOf('Cámara', 'Sin permiso'), findsOneWidget);
      expect(stateOf('Micrófono', 'Permitido'), findsOneWidget);
      expect(gateway.requests, 0);
      expect(settingsVisits, 1);
    },
  );

  testWidgets('Ahora no cancela antes del prompt de Android', (tester) async {
    await launch(tester);
    await openCameraDialog(tester);
    expect(find.text('Acceso a cámara'), findsOneWidget);
    await tester.tap(find.text('Ahora no'));
    await tester.pumpAndSettle();
    expect(gateway.requests, 0);
    expect(gateway.checks, [ReportPermission.camera]);
  });

  testWidgets('Tras denegar solo una nueva acción permite reintentar', (
    tester,
  ) async {
    await launch(tester);
    await openCameraDialog(tester);
    await tester.tap(find.text('Continuar'));
    await tester.pumpAndSettle();
    expect(gateway.requests, 1);
    expect(find.textContaining('Permiso denegado'), findsOneWidget);
    gateway.previous = true;
    gateway.response = PermissionStatus.permanentlyDenied;
    await openCameraDialog(tester);
    expect(find.textContaining('Antes elegiste'), findsOneWidget);
    await tester.tap(find.text('Continuar'));
    await tester.pumpAndSettle();
    expect(gateway.requests, 2);
    expect(find.text('Ajustes'), findsOneWidget);
  });

  for (final (label, feature) in [
    ('Tomar foto', ReportPermission.camera),
    ('Abrir galería', ReportPermission.multimedia),
    ('Usar mi ubicación', ReportPermission.location),
    ('Grabar audio', ReportPermission.microphone),
    ('Elegir contacto', ReportPermission.contacts),
  ]) {
    testWidgets('$label solicita solo su permiso y respeta la denegación', (
      tester,
    ) async {
      await launch(tester);
      await tapAction(tester, label);
      await tester.tap(find.text('Continuar'));
      await tester.pumpAndSettle();
      expect(gateway.checks, [feature]);
      expect(gateway.requests, 1);
      expect(find.textContaining('Permiso denegado'), findsOneWidget);
      expect(device.gpsReads + device.contactVisits + device.galleryVisits, 0);
    });
  }

  testWidgets(
    'Con multimedia limitada y cámara bloqueada se puede elegir una foto y cancelar la siguiente selección',
    (tester) async {
      await launch(tester);
      gateway.current = PermissionStatus.permanentlyDenied;
      gateway.statuses[ReportPermission.multimedia] = PermissionStatus.limited;
      await tapAction(tester, 'Abrir galería');
      await tester.tap(find.bySemanticsLabel('Elegir foto 1'));
      await tester.pumpAndSettle();
      await tapAction(tester, 'Abrir galería');
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget is Image && widget.semanticLabel == 'Foto del reporte',
        ),
        findsOneWidget,
      );
      expect(device.galleryVisits, 2);
      expect(gateway.checks.toSet(), {ReportPermission.multimedia});
      expect(gateway.requests, 0);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      device.selectedPhotoAccessible = false;
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('Foto del reporte'), findsNothing);
      expect(
        find.textContaining('La foto ya no está disponible'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'Bloquear todos los permisos fuera de la app impide volver a abrir la galería',
    (tester) async {
      gateway.statuses[ReportPermission.multimedia] = PermissionStatus.denied;
      gateway.response = PermissionStatus.granted;
      await launch(tester);
      await tapAction(tester, 'Abrir galería');
      expect(find.text('Acceso a multimedia'), findsOneWidget);
      await tester.tap(find.text('Continuar'));
      await tester.pumpAndSettle();
      expect(find.text('Elegir una foto'), findsOneWidget);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      gateway.statuses.clear();
      gateway.current = PermissionStatus.permanentlyDenied;
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(find.text('Elegir una foto'), findsNothing);
      await tapAction(tester, 'Abrir galería');
      expect(find.text('Ajustes'), findsOneWidget);
      expect(device.galleryVisits, 1);
      expect(gateway.requests, 1);
    },
  );

  testWidgets('Al conceder acceso se rellena el contacto seleccionado', (
    tester,
  ) async {
    await launch(tester);
    gateway.response = PermissionStatus.granted;
    device.selectedContact = 'Ana · 5550100';
    await tapAction(tester, 'Elegir contacto');
    await tester.tap(find.text('Continuar'));
    await tester.pumpAndSettle();
    expect(find.text('Ana · 5550100'), findsOneWidget);
    expect(device.contactVisits, 1);
    expect(gateway.requests, 1);
    device.selectedContact = null;
    await tapAction(tester, 'Elegir contacto');
    await tester.pumpAndSettle();
    expect(find.text('Ana · 5550100'), findsOneWidget);
    expect(gateway.requests, 1);
  });

  testWidgets('GPS apagado muestra una alternativa y libera el formulario', (
    tester,
  ) async {
    gateway.current = PermissionStatus.granted;
    await launch(tester);
    await tapAction(tester, 'Usar mi ubicación');
    await tester.pumpAndSettle();
    expect(find.textContaining('ubicación está desactivada'), findsOneWidget);
    expect(device.gpsReads, 1);
    expect(find.byType(MapPickerPage), findsNothing);
    expect(gateway.requests, 0);
  });

  testWidgets(
    'La posición aproximada abre el mapa con ese punto seleccionado',
    (tester) async {
      gateway.current = PermissionStatus.granted;
      const location = LatLng(20.1, -97.5);
      device.fix = (point: location, approximate: true);
      await launch(tester);
      await tapAction(tester, 'Usar mi ubicación');
      await tester.pump(const Duration(milliseconds: 450));
      expect(
        tester.widget<MapPickerPage>(find.byType(MapPickerPage)).initial,
        location,
      );
      await tester.tap(find.text('Usar este punto'));
      await tester.pumpAndSettle();
      expect(find.text('Aproximada · 20.10000, -97.50000'), findsOneWidget);
      expect(gateway.requests, 0);
    },
  );

  testWidgets(
    'Un permiso bloqueado no abre la cámara ni lanza otra solicitud',
    (tester) async {
      gateway.current = PermissionStatus.permanentlyDenied;
      await launch(tester);
      await tapAction(tester, 'Tomar foto');
      await tester.pumpAndSettle();
      expect(find.byType(PhotoCapturePage), findsNothing);
      expect(find.text('Ajustes'), findsOneWidget);
      expect(gateway.requests, 0);
    },
  );

  test('Consulta de nuevo tras revocación externa', () async {
    final service = PermissionService(gateway);
    gateway.current = PermissionStatus.granted;
    expect(
      await service.authorize(
        ReportPermission.location,
        explain: (_) => fail('Permiso ya concedido'),
      ),
      PermissionDecision.allowed,
    );
    gateway.current = PermissionStatus.permanentlyDenied;
    expect(
      await service.authorize(
        ReportPermission.location,
        explain: (_) => fail('Permiso bloqueado'),
      ),
      PermissionDecision.blocked,
    );
    expect(gateway.requests, 0);
    expect(gateway.checks.length, 2);
  });

  test(
    'El clima usa el punto redondeado y lee la temperatura actual',
    () async {
      final temperature = await http.runWithClient(
        () => const WeatherService().temperatureAt(
          const LatLng(20.23456, -97.87654),
        ),
        () => MockClient((request) async {
          expect(request.url.host, 'api.open-meteo.com');
          expect(request.url.queryParameters['latitude'], '20.23');
          expect(request.url.queryParameters['longitude'], '-97.88');
          expect(request.url.queryParameters['current'], 'temperature_2m');
          return http.Response('{"current":{"temperature_2m":21.5}}', 200);
        }),
      );
      expect(temperature, 21.5);
    },
  );
}

Future<void> openCameraDialog(WidgetTester tester) async {
  await tester.tap(find.text('Escanear QR'));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
}

Future<void> tapAction(WidgetTester tester, String label) async {
  final target = find.text(label);
  await tester.scrollUntilVisible(
    target,
    200,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
}
