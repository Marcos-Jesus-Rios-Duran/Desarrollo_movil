import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:practica_permisos_moviles/feature/reports/data/report_device.dart';

class GalleryPage extends StatefulWidget {
  const GalleryPage({super.key, required this.device});

  final ReportDevice device;

  @override
  State<GalleryPage> createState() => _GalleryPageState();
}

class _GalleryPageState extends State<GalleryPage> {
  int page = 0;
  late Future<List<AssetEntity>> photos = widget.device.galleryPage(page);
  late final AppLifecycleListener lifecycle;

  @override
  void initState() {
    super.initState();
    // Al salir de la galería, se descarta la lista. El siguiente toque
    // vuelve a validar el permiso y la selección de fotos de Android.
    lifecycle = AppLifecycleListener(
      onHide: () {
        if (ModalRoute.of(context)?.isCurrent == true) Navigator.pop(context);
      },
    );
  }

  @override
  void dispose() {
    lifecycle.dispose();
    super.dispose();
  }

  void _showPage(int index) {
    setState(() {
      page = index;
      photos = widget.device.galleryPage(index);
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Elegir una foto')),
    body: SafeArea(
      child: FutureBuilder<List<AssetEntity>>(
        future: photos,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return const Center(
              child: Text(
                'No se pudieron leer las fotos. Revisa el permiso de multimedia.',
              ),
            );
          }
          final assets = snapshot.requireData;
          return Column(
            children: [
              Expanded(
                child: assets.isEmpty
                    ? const Center(
                        child: Text(
                          'No hay fotos disponibles con este permiso.',
                        ),
                      )
                    : GridView.builder(
                        key: ValueKey(page),
                        padding: const EdgeInsets.all(12),
                        gridDelegate:
                            const SliverGridDelegateWithMaxCrossAxisExtent(
                              maxCrossAxisExtent: 160,
                              crossAxisSpacing: 6,
                              mainAxisSpacing: 6,
                            ),
                        itemCount: assets
                            .take(ReportDevice.galleryPageSize)
                            .length,
                        itemBuilder: (_, i) => Semantics(
                          button: true,
                          label:
                              'Elegir foto ${page * ReportDevice.galleryPageSize + i + 1}',
                          child: InkWell(
                            onTap: () => Navigator.pop(context, assets[i]),
                            child: FutureBuilder<Uint8List?>(
                              future: widget.device.readPhoto(assets[i], 256),
                              builder: (_, thumb) => thumb.data == null
                                  ? const ColoredBox(
                                      color: Color(0xffe1e9e3),
                                      child: Icon(Icons.image_outlined),
                                    )
                                  : Image.memory(
                                      thumb.data!,
                                      fit: BoxFit.cover,
                                    ),
                            ),
                          ),
                        ),
                      ),
              ),
              if (page > 0 || assets.length > ReportDevice.galleryPageSize)
                Wrap(
                  spacing: 16,
                  children: [
                    TextButton(
                      onPressed: page > 0 ? () => _showPage(page - 1) : null,
                      child: const Text('Anterior'),
                    ),
                    TextButton(
                      onPressed: assets.length > ReportDevice.galleryPageSize
                          ? () => _showPage(page + 1)
                          : null,
                      child: const Text('Siguiente'),
                    ),
                  ],
                ),
            ],
          );
        },
      ),
    ),
  );
}
