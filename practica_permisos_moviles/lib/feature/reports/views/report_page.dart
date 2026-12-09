import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:practica_permisos_moviles/common/permissions/permission_service.dart';
import 'package:practica_permisos_moviles/common/permissions/permissions_page.dart';
import 'package:practica_permisos_moviles/common/widgets/permission_dialog.dart';
import 'package:practica_permisos_moviles/feature/reports/data/report_device.dart';
import 'package:practica_permisos_moviles/feature/reports/data/weather_service.dart';
import 'package:practica_permisos_moviles/feature/reports/views/dictation_dialog.dart';
import 'package:practica_permisos_moviles/feature/reports/views/gallery_page.dart';
import 'package:practica_permisos_moviles/feature/reports/views/map_picker_page.dart';
import 'package:practica_permisos_moviles/feature/reports/views/qr_scanner_page.dart';
import 'package:practica_permisos_moviles/feature/reports/views/photo_capture_page.dart';
import 'package:practica_permisos_moviles/feature/reports/views/voice_note_dialog.dart';

class ReportPage extends StatefulWidget {
  const ReportPage({
    super.key,
    required this.permissions,
    required this.weather,
    this.device = const ReportDevice(),
  });
  final PermissionService permissions;
  final WeatherService weather;
  final ReportDevice device;

  @override
  State<ReportPage> createState() => _ReportPageState();
}

class _ReportPageState extends State<ReportPage> {
  double? temperature;
  final folio = TextEditingController();
  final notes = TextEditingController();
  final contact = TextEditingController();
  ImageProvider? photo;
  String? galleryId;
  late final AppLifecycleListener lifecycle;
  LatLng? point;
  String? source;
  bool busy = false;

  @override
  void initState() {
    super.initState();
    lifecycle = AppLifecycleListener(onResume: _refreshGalleryPhoto);
  }

  Future<bool> _stillAllowed(
    ReportPermission feature, {
    String? photoId,
  }) async {
    final status = await widget.permissions.gateway.status(feature);
    if (!mounted || !feature.allows(status)) return false;
    return !status.isLimited ||
        photoId == null ||
        await widget.device.canReadPhoto(photoId);
  }

  Future<void> _refreshGalleryPhoto() async {
    final id = galleryId;
    if (id == null) return;
    try {
      if (await _stillAllowed(ReportPermission.multimedia, photoId: id)) return;
    } catch (_) {
      // No conservamos la vista previa si Android no puede confirmar el acceso.
    }
    if (mounted && id == galleryId) {
      setState(() {
        galleryId = null;
        photo = null;
      });
      _message('La foto ya no está disponible con el permiso actual.');
    }
  }

  @override
  void dispose() {
    lifecycle.dispose();
    folio.dispose();
    notes.dispose();
    contact.dispose();
    super.dispose();
  }

  void _message(String text, {SnackBarAction? action}) {
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(SnackBar(content: Text(text), action: action));
  }

  Future<void> _settings() async {
    try {
      if (await openAppSettings()) return;
    } catch (_) {
      // Algunos dispositivos administrados impiden abrir los ajustes.
    }
    if (mounted) _message('Abre Ajustes de Android y busca Bitácora de campo.');
  }

  Future<void> _use(
    ReportPermission feature,
    Future<void> Function() action,
  ) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      final decision = await widget.permissions.authorize(
        feature,
        explain: (previous) async =>
            mounted && await showPermissionDialog(context, feature, previous),
      );
      if (!mounted) return;
      switch (decision) {
        case PermissionDecision.allowed:
          await action();
        case PermissionDecision.cancelled:
          break;
        case PermissionDecision.denied:
          _message(
            'Permiso denegado · ${feature.title}. ${feature.alternative}',
          );
        case PermissionDecision.blocked:
          _message(
            'Permiso bloqueado · ${feature.title}. ${feature.alternative}',
            action: SnackBarAction(label: 'Ajustes', onPressed: _settings),
          );
      }
    } catch (_) {
      if (mounted) {
        _message('${feature.title} no disponible. ${feature.alternative}');
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _scan() async {
    final code = await Navigator.push<String>(
      context,
      MaterialPageRoute(builder: (_) => const QrScannerPage()),
    );
    if (mounted && code != null) folio.text = code;
  }

  Future<void> _photo() async {
    final path = await Navigator.push<String>(
      context,
      MaterialPageRoute(builder: (_) => const PhotoCapturePage()),
    );
    if (mounted && path != null) {
      setState(() {
        galleryId = null;
        photo = ResizeImage.resizeIfNeeded(1080, null, FileImage(File(path)));
      });
    }
  }

  Future<void> _gallery() async {
    final selected = await Navigator.push<AssetEntity>(
      context,
      MaterialPageRoute(builder: (_) => GalleryPage(device: widget.device)),
    );
    if (!mounted || selected == null) return;
    final bytes = await widget.device.readPhoto(selected, 1600);
    if (!mounted) return;
    if (bytes == null ||
        !await _stillAllowed(
          ReportPermission.multimedia,
          photoId: selected.id,
        )) {
      if (mounted)
        _message('La foto no está disponible con el permiso actual.');
      return;
    }
    if (mounted) {
      setState(() {
        galleryId = selected.id;
        photo = MemoryImage(bytes);
      });
    }
  }

  Future<void> _contact() async {
    final selected = await widget.device.chooseContact();
    if (!mounted || selected == null) return;
    if (!await _stillAllowed(ReportPermission.contacts)) {
      if (mounted)
        _message(
          'Ya no tienes acceso a contactos. Puedes escribir el contacto.',
        );
      return;
    }
    if (!mounted) return;
    if (selected.isEmpty) {
      _message('El contacto no tiene nombre ni teléfono. Puedes escribirlo.');
    } else {
      contact.text = selected;
    }
  }

  Future<void> _dictate() async {
    final words = await showDialog<String>(
      context: context,
      builder: (_) => const DictationDialog(),
    );
    if (mounted && words != null) {
      notes.text = [
        notes.text.trim(),
        words,
      ].where((s) => s.isNotEmpty).join(' ');
    }
  }

  Future<void> _locate() async {
    final ({LatLng point, bool approximate})? fix;
    try {
      fix = await widget.device.currentLocation();
    } on TimeoutException {
      if (mounted) {
        _message('No llegó la señal GPS. Puedes marcar el lugar en el mapa.');
      }
      return;
    }
    if (!mounted) return;
    final position = fix;
    if (position == null) {
      _message(
        'La ubicación está desactivada. Puedes marcar el lugar en el mapa.',
      );
      return;
    }
    if (!await _stillAllowed(ReportPermission.location)) {
      if (mounted)
        _message(
          'Ya no tienes acceso a ubicación. Puedes marcar el lugar en el mapa.',
        );
      return;
    }
    if (!mounted) return;
    setState(() {
      point = position.point;
      source = position.approximate ? 'Aproximada' : 'Precisa';
      temperature = null;
    });
    await _pickPoint();
  }

  Future<void> _pickPoint() async {
    final selected = await Navigator.push<LatLng>(
      context,
      MaterialPageRoute(builder: (_) => MapPickerPage(initial: point)),
    );
    if (mounted && selected != null && selected != point) {
      setState(() {
        point = selected;
        temperature = null;
        source = 'Manual';
      });
    }
  }

  Future<void> _showWeather(LatLng location) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      final value = await widget.weather.temperatureAt(location);
      if (mounted) setState(() => temperature = value);
    } catch (_) {
      if (mounted) {
        _message('No se pudo consultar el clima. Inténtalo de nuevo.');
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Bitácora de campo'),
        leading: const Icon(Icons.book_outlined),
        actions: [
          TextButton.icon(
            onPressed: busy
                ? null
                : () => Navigator.of(context).push<void>(
                    MaterialPageRoute(
                      builder: (_) => PermissionsPage(
                        gateway: widget.permissions.gateway,
                        openSettings: _settings,
                      ),
                    ),
                  ),
            style: TextButton.styleFrom(
              foregroundColor: theme.appBarTheme.foregroundColor,
            ),
            icon: const Icon(Icons.shield_outlined),
            label: const Text('Permisos'),
          ),
        ],
        bottom: busy
            ? const PreferredSize(
                preferredSize: Size.fromHeight(3),
                child: LinearProgressIndicator(minHeight: 3),
              )
            : null,
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
              children: [
                _Section(
                  title: 'Registro de campo',
                  icon: Icons.assignment_outlined,
                  children: [
                    TextFormField(
                      controller: folio,
                      readOnly: busy,
                      decoration: const InputDecoration(labelText: 'Folio'),
                    ),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        onPressed: busy
                            ? null
                            : () => _use(ReportPermission.camera, _scan),
                        icon: const Icon(Icons.qr_code_scanner),
                        label: const Text('Escanear QR'),
                      ),
                    ),
                  ],
                ),
                _Section(
                  title: 'Evidencia fotográfica',
                  icon: Icons.photo_camera_outlined,
                  children: [
                    if (photo case final image?)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(16),
                          child: ColoredBox(
                            color: theme.colorScheme.surfaceContainer,
                            child: SizedBox(
                              height: 200,
                              width: double.infinity,
                              child: Image(
                                image: image,
                                fit: BoxFit.contain,
                                semanticLabel: 'Foto del reporte',
                                errorBuilder: (_, _, _) => const Center(
                                  child: Text(
                                    'No se pudo mostrar la foto. Elige otra.',
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    Wrap(
                      spacing: 10,
                      runSpacing: 6,
                      children: [
                        FilledButton.icon(
                          onPressed: busy
                              ? null
                              : () => _use(ReportPermission.camera, _photo),
                          icon: const Icon(Icons.camera_alt_outlined),
                          label: const Text('Tomar foto'),
                        ),
                        OutlinedButton.icon(
                          onPressed: busy
                              ? null
                              : () =>
                                    _use(ReportPermission.multimedia, _gallery),
                          icon: const Icon(Icons.photo_library_outlined),
                          label: const Text('Abrir galería'),
                        ),
                      ],
                    ),
                  ],
                ),
                _Section(
                  title: 'Ubicación',
                  icon: Icons.explore_outlined,
                  children: [
                    if (point case final selected?)
                      Text(
                        '$source · ${selected.latitude.toStringAsFixed(5)}, ${selected.longitude.toStringAsFixed(5)}',
                      ),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        FilledButton.tonalIcon(
                          onPressed: busy
                              ? null
                              : () => _use(ReportPermission.location, _locate),
                          icon: const Icon(Icons.my_location),
                          label: const Text('Usar mi ubicación'),
                        ),
                        TextButton.icon(
                          onPressed: busy ? null : _pickPoint,
                          icon: const Icon(Icons.map_outlined),
                          label: const Text('Marcar en mapa'),
                        ),
                      ],
                    ),
                    if (point case final selected?)
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton.icon(
                          onPressed: busy ? null : () => _showWeather(selected),
                          icon: const Icon(Icons.thermostat_outlined),
                          label: const Text('Consultar clima en Open-Meteo'),
                        ),
                      ),
                    if (temperature case final value?)
                      Text(
                        'Temperatura actual · ${value.toStringAsFixed(1)} °C · Open-Meteo',
                      ),
                  ],
                ),
                _Section(
                  title: 'Observaciones',
                  icon: Icons.graphic_eq_rounded,
                  children: [
                    TextFormField(
                      controller: notes,
                      readOnly: busy,
                      minLines: 2,
                      maxLines: 5,
                      decoration: const InputDecoration(
                        labelText: 'Notas del reporte',
                        alignLabelWithHint: true,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        FilledButton.tonalIcon(
                          onPressed: busy
                              ? null
                              : () => _use(
                                  ReportPermission.microphone,
                                  () => showDialog<void>(
                                    context: context,
                                    builder: (_) => const VoiceNoteDialog(),
                                  ),
                                ),
                          icon: const Icon(Icons.mic_none),
                          label: const Text('Grabar audio'),
                        ),
                        TextButton.icon(
                          onPressed: busy
                              ? null
                              : () =>
                                    _use(ReportPermission.microphone, _dictate),
                          icon: const Icon(Icons.record_voice_over_outlined),
                          label: const Text('Dictar observaciones'),
                        ),
                      ],
                    ),
                  ],
                ),
                _Section(
                  title: 'Contacto',
                  icon: Icons.contacts_outlined,
                  children: [
                    TextFormField(
                      controller: contact,
                      readOnly: busy,
                      decoration: const InputDecoration(
                        labelText: 'Nombre o teléfono',
                      ),
                    ),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        onPressed: busy
                            ? null
                            : () => _use(ReportPermission.contacts, _contact),
                        icon: const Icon(Icons.person_search_outlined),
                        label: const Text('Elegir contacto'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({
    required this.title,
    required this.icon,
    required this.children,
  });
  final String title;
  final IconData icon;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: theme.colorScheme.outlineVariant),
      ),
      color: theme.colorScheme.surface,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 18,
                  backgroundColor: theme.colorScheme.primaryContainer,
                  child: Icon(
                    icon,
                    size: 20,
                    color: theme.colorScheme.onPrimaryContainer,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    title,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            ...children,
          ],
        ),
      ),
    );
  }
}
