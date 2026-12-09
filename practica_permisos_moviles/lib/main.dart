import 'package:flutter/material.dart';
import 'package:practica_permisos_moviles/common/permissions/permission_service.dart';
import 'package:practica_permisos_moviles/feature/reports/data/weather_service.dart';
import 'package:practica_permisos_moviles/feature/reports/views/report_page.dart';

void main() => runApp(const FieldLogApp());

class FieldLogApp extends StatelessWidget {
  const FieldLogApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Bitácora de campo',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xff256458)),
      scaffoldBackgroundColor: const Color(0xfff2f5f0),
      appBarTheme: const AppBarTheme(
        backgroundColor: Color(0xff164d41),
        foregroundColor: Colors.white,
        centerTitle: false,
      ),
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
      ),
      inputDecorationTheme: const InputDecorationTheme(
        border: OutlineInputBorder(),
      ),
    ),
    home: ReportPage(
      permissions: PermissionService(AndroidPermissionGateway()),
      weather: const WeatherService(),
    ),
  );
}
