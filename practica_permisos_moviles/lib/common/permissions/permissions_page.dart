import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:practica_permisos_moviles/common/permissions/permission_service.dart';

class PermissionsPage extends StatefulWidget {
  const PermissionsPage({
    super.key,
    required this.gateway,
    required this.openSettings,
  });

  final PermissionGateway gateway;
  final Future<void> Function() openSettings;

  @override
  State<PermissionsPage> createState() => _PermissionsPageState();
}

class _PermissionsPageState extends State<PermissionsPage> {
  late Future<Map<ReportPermission, PermissionStatus?>> statuses;
  late final AppLifecycleListener lifecycle;

  @override
  void initState() {
    super.initState();
    statuses = _readPermissions();
    lifecycle = AppLifecycleListener(
      onResume: () => setState(() {
        statuses = _readPermissions();
      }),
    );
  }

  Future<Map<ReportPermission, PermissionStatus?>> _readPermissions() async {
    final result = <ReportPermission, PermissionStatus?>{};
    final gateway = widget.gateway;
    for (final feature in ReportPermission.values) {
      try {
        result[feature] = await gateway.status(feature);
      } catch (_) {
        result[feature] = null;
      }
    }
    return result;
  }

  @override
  void dispose() {
    lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Permisos de la app')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  child:
                      FutureBuilder<Map<ReportPermission, PermissionStatus?>>(
                        future: statuses,
                        builder: (context, snapshot) => Column(
                          children: [
                            for (final feature in ReportPermission.values)
                              ListTile(
                                leading: Icon(switch (feature) {
                                  ReportPermission.camera =>
                                    Icons.camera_alt_outlined,
                                  ReportPermission.location =>
                                    Icons.location_on_outlined,
                                  ReportPermission.microphone => Icons.mic_none,
                                  ReportPermission.contacts =>
                                    Icons.contacts_outlined,
                                  ReportPermission.multimedia =>
                                    Icons.photo_library_outlined,
                                }, color: colors.primary),
                                title: Text(feature.title),
                                subtitle: Text(
                                  snapshot.connectionState !=
                                          ConnectionState.done
                                      ? 'Consultando…'
                                      : switch (snapshot.data?[feature]) {
                                          PermissionStatus.granted =>
                                            'Permitido',
                                          PermissionStatus.denied =>
                                            'Sin permiso',
                                          PermissionStatus.permanentlyDenied =>
                                            'Bloqueado',
                                          PermissionStatus.restricted =>
                                            'Restringido por el sistema',
                                          PermissionStatus.limited =>
                                            'Acceso limitado',
                                          PermissionStatus.provisional =>
                                            'Permiso provisional',
                                          null => 'Estado no disponible',
                                        },
                                ),
                              ),
                          ],
                        ),
                      ),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: widget.openSettings,
                  icon: const Icon(Icons.settings_outlined),
                  label: const Text('Editar en Ajustes'),
                ),
                const Padding(
                  padding: EdgeInsets.all(12),
                  child: Text(
                    'En Ajustes, toca Permisos y elige el acceso que quieras cambiar.',
                    textAlign: TextAlign.center,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
