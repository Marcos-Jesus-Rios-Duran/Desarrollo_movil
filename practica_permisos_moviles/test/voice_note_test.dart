import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:practica_permisos_moviles/common/permissions/permission_service.dart';
import 'package:practica_permisos_moviles/feature/reports/data/weather_service.dart';
import 'package:practica_permisos_moviles/feature/reports/views/report_page.dart';

import 'widget_test.dart' show FakeGateway, FakeDevice, tapAction;

void main() {
  for (final background in [false, true]) {
    testWidgets(
      background
          ? 'Pasar a segundo plano libera el micrófono y descarta la nota'
          : 'Grabar, detener y escuchar usa el mismo archivo temporal',
      (tester) async {
        final messenger = tester.binding.defaultBinaryMessenger;
        final folder = Directory.systemTemp.createTempSync('test-nota-');
        addTearDown(() => folder.deleteSync(recursive: true));
        String? clip;
        String? played;
        final calls = <String>[];
        void handle(String channel, Future<Object?> Function(MethodCall) fn) {
          messenger.setMockMethodCallHandler(MethodChannel(channel), fn);
        }

        handle('plugins.flutter.io/path_provider', (_) async => folder.path);
        handle('com.llfbandit.record/messages', (call) async {
          calls.add('record.${call.method}');
          switch (call.method) {
            case 'create':
              handle(
                'com.llfbandit.record/events/${call.arguments['recorderId']}',
                (_) async => null,
              );
            case 'start':
              clip = call.arguments['path'] as String;
              File(clip!).writeAsBytesSync([1, 2, 3]);
            case 'stop':
              return clip;
          }
          return null;
        });
        handle('xyz.luan/audioplayers.global', (_) async => null);
        handle('xyz.luan/audioplayers.global/events', (_) async => null);
        handle('xyz.luan/audioplayers', (call) async {
          calls.add('player.${call.method}');
          final events =
              'xyz.luan/audioplayers/events/${call.arguments['playerId']}';
          if (call.method == 'create') handle(events, (_) async => null);
          if (call.method == 'setSourceUrl') {
            played = call.arguments['url'] as String;
            await messenger.handlePlatformMessage(
              events,
              const StandardMethodCodec().encodeSuccessEnvelope({
                'event': 'audio.onPrepared',
                'value': true,
              }),
              null,
            );
          }
          return null;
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
        await tapAction(tester, 'Grabar audio');
        await tester.tap(find.text('Continuar'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pump();
        expect(find.text('Grabando…'), findsOneWidget);
        expect(File(clip!).parent.path, folder.path);
        if (background) {
          tester.binding.handleAppLifecycleStateChanged(
            AppLifecycleState.inactive,
          );
          tester.binding.handleAppLifecycleStateChanged(
            AppLifecycleState.hidden,
          );
          tester.binding.handleAppLifecycleStateChanged(
            AppLifecycleState.paused,
          );
          await tester.pump();
          expect(calls, contains('record.cancel'));
          tester.binding.handleAppLifecycleStateChanged(
            AppLifecycleState.hidden,
          );
          tester.binding.handleAppLifecycleStateChanged(
            AppLifecycleState.inactive,
          );
          tester.binding.handleAppLifecycleStateChanged(
            AppLifecycleState.resumed,
          );
        } else {
          await tester.tap(find.text('Detener'));
          await tester.pump();
          await tester.tap(find.text('Escuchar'));
          await tester.pump();
          expect(played, clip);
          expect(
            calls,
            containsAllInOrder([
              'record.start',
              'record.stop',
              'player.resume',
            ]),
          );
          await tester.pump(const Duration(milliseconds: 300));
          expect(find.text('Reproduciendo…'), findsOneWidget);
          await tester.tap(find.text('Cerrar'));
        }
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pump();
        expect(find.text('Nota de voz'), findsNothing);
        for (var i = 0; i < 50 && File(clip!).existsSync(); i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 10)),
          );
          await tester.pump(const Duration(milliseconds: 20));
        }
        expect(calls.toSet(), contains('record.dispose'));
        expect(File(clip!).existsSync(), false);
        expect(gateway.checks, [ReportPermission.microphone]);
      },
    );
  }
}
