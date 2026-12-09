import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

class MapPickerPage extends StatefulWidget {
  final LatLng? initial;
  const MapPickerPage({super.key, this.initial});

  @override
  State<MapPickerPage> createState() => _MapPickerPageState();
}

class _MapPickerPageState extends State<MapPickerPage> {
  late LatLng? point = widget.initial;
  bool reportedTileError = false;

  void _tileError() {
    if (!mounted || reportedTileError) return;
    reportedTileError = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'No se pudo cargar parte del mapa. Revisa tu conexión.',
            ),
          ),
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Marcar ubicación')),
    body: Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: Text(
            point == null
                ? 'Toca el sitio del reporte en el mapa.'
                : '${point!.latitude.toStringAsFixed(5)}, ${point!.longitude.toStringAsFixed(5)} · Toca para mover el marcador.',
          ),
        ),
        Expanded(
          child: FlutterMap(
            options: MapOptions(
              initialCenter: point ?? const LatLng(20.25, -97.96),
              initialZoom: 14,
              onTap: (_, location) => setState(() => point = location),
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName:
                    'com.utxj.practica.practica_permisos_moviles',
                maxNativeZoom: 19,
                errorTileCallback: (_, _, _) => _tileError(),
              ),
              if (point case final selected?)
                MarkerLayer(
                  markers: [
                    Marker(
                      point: selected,
                      width: 40,
                      height: 40,
                      alignment: Alignment.topCenter,
                      child: const Icon(
                        Icons.place,
                        size: 36,
                        color: Colors.deepOrange,
                      ),
                    ),
                  ],
                ),
              const SimpleAttributionWidget(
                source: Text('© OpenStreetMap contributors'),
              ),
            ],
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: FilledButton(
              onPressed: point == null
                  ? null
                  : () => Navigator.pop(context, point),
              child: const Text('Usar este punto'),
            ),
          ),
        ),
      ],
    ),
  );
}
