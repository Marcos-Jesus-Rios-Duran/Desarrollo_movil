import 'dart:typed_data';

import 'package:flutter_contacts/flutter_contacts.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:photo_manager/photo_manager.dart';

class ReportDevice {
  const ReportDevice();

  static const galleryPageSize = 48;

  Future<List<AssetEntity>> galleryPage(int page) =>
      PhotoManager.getAssetListRange(
        start: page * galleryPageSize,
        end: (page + 1) * galleryPageSize + 1,
        type: RequestType.image,
      );

  Future<Uint8List?> readPhoto(AssetEntity asset, int size) =>
      asset.thumbnailDataWithSize(ThumbnailSize.square(size), quality: 88);

  Future<bool> canReadPhoto(String id) async =>
      await AssetEntity.fromId(id) != null;

  Future<String?> chooseContact() async {
    final contact = await FlutterContacts.native.showPicker(
      properties: {ContactProperty.phone},
    );
    if (contact == null) return null;
    return [
      contact.displayName,
      contact.phones.firstOrNull?.number,
    ].whereType<String>().where((value) => value.trim().isNotEmpty).join(' · ');
  }

  Future<({LatLng point, bool approximate})?> currentLocation() async {
    if (!await Geolocator.isLocationServiceEnabled()) return null;
    final approximate =
        await Geolocator.getLocationAccuracy() ==
        LocationAccuracyStatus.reduced;
    final position = await Geolocator.getCurrentPosition(
      locationSettings: LocationSettings(
        accuracy: approximate ? LocationAccuracy.low : LocationAccuracy.high,
        timeLimit: const Duration(seconds: 25),
      ),
    );
    return (
      point: LatLng(position.latitude, position.longitude),
      approximate: approximate,
    );
  }
}
