import 'package:flutter/material.dart';
import 'package:practica_permisos_moviles/common/permissions/permission_service.dart';

Future<bool> showPermissionDialog(
  BuildContext context,
  ReportPermission feature,
  bool previouslyDenied,
) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text('Acceso a ${feature.title.toLowerCase()}'),
      content: Text(
        [
          if (previouslyDenied) 'Antes elegiste continuar sin este permiso.',
          feature.purpose,
          feature.alternative,
        ].join('\n\n'),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, false),
          child: const Text('Ahora no'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(dialogContext, true),
          child: const Text('Continuar'),
        ),
      ],
    ),
  );
  return result ?? false;
}
