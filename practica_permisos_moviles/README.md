# Práctica Android de permisos en Flutter

La bitácora permite tomar o elegir una foto, ubicar el reporte en un mapa, grabar una nota temporal y elegir un contacto. También puedes escanear el folio por QR y dictar observaciones. Los campos se conservan durante la sesión.

## Los cinco pasos

| Paso | Qué sucede |
| --- | --- |
| 1. Verificar estado | Al tocar la función, la app consulta el permiso actual. Si ya está concedido, ejecuta la acción. |
| 2. Evaluar rationale | Si falta permiso, consulta `shouldShowRequestRationale` para saber si Android recomienda explicar de nuevo la solicitud. |
| 3. Mostrar el diálogo educativo | Un diálogo compartido explica el uso concreto y la alternativa manual. **Ahora no** devuelve al formulario. |
| 4. Lanzar el aviso del sistema | **Continuar** llama a `request()` mediante `permission_handler`. Android decide si corresponde mostrar el aviso nativo. |
| 5. Manejar la respuesta | Una concesión activa la función. Tras una denegación temporal, se puede continuar manualmente o reintentar en la próxima acción. Si el permiso está bloqueado, el aviso ofrece **Ajustes**. |

El flujo común está en [PermissionService](lib/common/permissions/permission_service.dart). El [diálogo educativo](lib/common/widgets/permission_dialog.dart) usa Material 3. Al regresar de Ajustes, el siguiente toque vuelve a consultar el estado.

## Matriz de permisos

| Permiso Android | Tipo | Función | Alternativa |
| --- | --- | --- | --- |
| CAMERA | Peligroso | Tomar una foto con encuadre y revisión, o leer el QR del folio. | Elegir una foto de la galería o escribir el folio. |
| READ_EXTERNAL_STORAGE (hasta Android 12L), READ_MEDIA_IMAGES (desde Android 13) y READ_MEDIA_VISUAL_USER_SELECTED (desde Android 14) | Lectura de multimedia | Abrir la galería del reporte con las fotos autorizadas. Android 14 y posteriores admiten una selección parcial. | Continuar sin foto. |
| ACCESS_COARSE_LOCATION y ACCESS_FINE_LOCATION | Peligrosos | Obtener un punto en primer plano. Android 12 o superior recibe ambos en una solicitud y permite elegir la ubicación aproximada. | Marcar un punto en el mapa. |
| RECORD_AUDIO | Peligroso | Grabar y escuchar una nota temporal o dictar observaciones. | Escribir con el teclado. |
| READ_CONTACTS | Peligroso | Seleccionar una persona y leer su nombre y primer teléfono. | Escribir el contacto. |
| INTERNET | Normal, concedido en la instalación | Cargar el mapa y consultar el clima. | Continuar con las funciones locales cuando falte conexión. |

Después de elegir un punto, **Consultar clima en Open-Meteo** muestra su temperatura actual. La consulta envía únicamente latitud y longitud redondeadas a dos decimales y los parámetros meteorológicos. El servicio público admite esta práctica sin cuenta ni clave. [Documentación de Open-Meteo](https://open-meteo.com/en/docs)

## Ejecutar

Desde esta carpeta, con un dispositivo Android conectado:

```sh
flutter pub get
flutter run
```

## Prueba guiada

1. Abre la app y escribe un folio. Toca **Tomar foto** y **Continuar**. Concede cámara, gira el teléfono, prueba la cuadrícula y toca para enfocar si el equipo lo admite. Captura, prueba **Repetir** y luego **Usar foto**. Verifica la miniatura en el reporte.
2. Revoca el permiso de cámara en Ajustes. Vuelve al reporte y prueba **Ahora no**. Luego repite la acción, continúa y deniega en Android. Comprueba que puedes seguir escribiendo y que el aviso no se repite automáticamente.
3. Bloquea el permiso y vuelve a tocar la función. Usa **Ajustes**, habilítalo y vuelve a intentarlo.
4. Con cámara y multimedia denegados, toca **Abrir galería**. Cancela o deniega la solicitud y verifica que no aparecen fotos. Repite y concede solo multimedia. Elige una foto y cancela una segunda selección para comprobar que conservas la primera. En Android 14 o posterior prueba también el acceso parcial. Desde los Ajustes del teléfono quita el acceso a esa foto o bloquea multimedia. Al volver, comprueba la vista previa, el estado en **Permisos** y que una galería bloqueada ya no abre.
5. Toca **Usar mi ubicación**. En Android 12 o superior, prueba con ubicación aproximada. Con conexión, el mapa debe abrir centrado en tu zona. Confirma el marcador y prueba también a moverlo. Desactiva el GPS y comprueba el aviso al volver a pedir tu ubicación.
6. Toca **Grabar audio**, concede micrófono, habla unos segundos, detén y escucha. Cierra y comprueba que la siguiente grabación empieza desde cero. Prueba también a salir al inicio de Android mientras grabas.
7. Toca **Elegir contacto** y concede lectura. Selecciona alguien de la agenda y comprueba su nombre y teléfono en el reporte. Abre de nuevo, cancela y verifica que se mantiene la selección.

Para verificar el código y las pruebas automatizadas, ejecuta `flutter analyze` y `flutter test`.
