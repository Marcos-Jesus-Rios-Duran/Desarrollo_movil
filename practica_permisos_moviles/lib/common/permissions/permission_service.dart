import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:photo_manager/photo_manager.dart';

enum ReportPermission {
  camera(
    Permission.camera,
    'Cámara',
    'Usa la cámara para tomar una foto o leer el QR del folio.',
    'Puedes elegir una foto de la galería o escribir el folio.',
  ),
  location(
    Permission.locationWhenInUse,
    'Ubicación',
    'El mapa de OpenStreetMap se abre en tu posición. La ubicación aproximada es suficiente. Si consultas el clima, enviaremos las coordenadas redondeadas a Open-Meteo.',
    'También puedes marcar un punto en el mapa.',
  ),
  multimedia(
    Permission.photos,
    'Multimedia',
    'La galería muestra las fotos que autorizas para elegir una como evidencia del reporte.',
    'Puedes continuar sin adjuntar una foto.',
  ),
  microphone(
    Permission.microphone,
    'Micrófono',
    'Puedes grabar y escuchar una nota temporal. Si eliges dictar, el servicio de voz de Android puede procesar el audio en línea.',
    'También puedes escribir las observaciones.',
  ),
  contacts(
    Permission.contacts,
    'Contactos',
    'Elige de tu agenda el nombre y el teléfono de una persona para el reporte.',
    'También puedes escribir el contacto.',
  );

  const ReportPermission(
    this.permission,
    this.title,
    this.purpose,
    this.alternative,
  );
  final Permission permission;
  final String title;
  final String purpose;
  final String alternative;

  bool allows(PermissionStatus status) =>
      status.isGranted || (this == multimedia && status.isLimited);
}

abstract interface class PermissionGateway {
  Future<PermissionStatus> status(ReportPermission feature);
  Future<bool> needsRationale(ReportPermission feature);
  Future<PermissionStatus> request(ReportPermission feature);
}

class AndroidPermissionGateway implements PermissionGateway {
  Future<Permission> _permission(ReportPermission feature) async {
    if (feature == ReportPermission.multimedia &&
        int.parse(await PhotoManager.systemVersion()) < 33) {
      return Permission.storage;
    }
    return feature.permission;
  }

  // Android puede conceder COARSE y denegar FINE en una misma solicitud.
  Future<bool> _hasForegroundLocation() async {
    final access = await Geolocator.checkPermission();
    return access == LocationPermission.whileInUse ||
        access == LocationPermission.always;
  }

  @override
  Future<PermissionStatus> status(ReportPermission feature) async {
    if (feature == ReportPermission.location &&
        await _hasForegroundLocation()) {
      return PermissionStatus.granted;
    }
    return (await _permission(feature)).status;
  }

  @override
  Future<bool> needsRationale(ReportPermission feature) async =>
      (await _permission(feature)).shouldShowRequestRationale;

  @override
  Future<PermissionStatus> request(ReportPermission feature) async {
    if (feature == ReportPermission.multimedia) {
      final sdk = int.parse(await PhotoManager.systemVersion());
      if (sdk < 34) {
        return (sdk < 33 ? Permission.storage : Permission.photos).request();
      }
      // Android 14 solicita en conjunto acceso a imágenes y a la selección parcial.
      await PhotoManager.requestPermissionExtend(
        requestOption: const PermissionRequestOption(
          androidPermission: AndroidPermission(
            type: RequestType.image,
            mediaLocation: false,
          ),
        ),
      );
      return status(feature);
    }
    final result = await feature.permission.request();
    if (feature == ReportPermission.location &&
        await _hasForegroundLocation()) {
      return PermissionStatus.granted;
    }
    return result;
  }
}

enum PermissionDecision { allowed, cancelled, denied, blocked }

class PermissionService {
  const PermissionService(this.gateway);
  final PermissionGateway gateway;

  Future<PermissionDecision> authorize(
    ReportPermission feature, {
    required Future<bool> Function(bool previouslyDenied) explain,
  }) async {
    var status = await gateway.status(feature);
    if (status.isDenied) {
      final previous = await gateway.needsRationale(feature);
      if (!await explain(previous)) return PermissionDecision.cancelled;
      status = await gateway.request(feature);
    }
    if (feature.allows(status)) return PermissionDecision.allowed;
    if (status.isPermanentlyDenied) return PermissionDecision.blocked;
    return PermissionDecision.denied;
  }
}
