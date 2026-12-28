# EVROM 3D: integración de la Fase 3

## Abrir en VS Code
    flutter pub get
    flutter analyze
    flutter test
    flutter build apk --release

## Nuevos
lib/features/editor/{editor_page,face_painter}.dart, lib/data/asset_store.dart,
lib/domain/design/design.dart, lib/core/theme.dart, test/design_test.dart,
.github/workflows/build.yml, docs/INTEGRACION.md

## Modificados
- lib/data/app_store.dart: diseño por proyecto (clave design_<id>).
- lib/features/dialogs.dart: copia el diseño al crear desde plantilla.
- lib/features/builder/builder_page.dart: botón DISEÑAR.
- lib/main.dart: tema y nombre EVROM 3D. home_shell.dart: título.
- pubspec.yaml: image_picker y path_provider.
- AndroidManifest.xml: nombre visible EVROM 3D.
Sin cambios: project.dart, geometría, unidades, applicationId.

## Errores corregidos
Ninguno detectado en tu código de Fase 2.

## Verificación realizada
- dart analyze (Dart 3.14.5) de lib/ contra Flutter 3.47.9: sin problemas.
  No equivale a flutter analyze; test/ no se analizó.
- Geometría, JSON del diseño e historial ejecutados con Dart.
- NO ejecutados: flutter pub get, analyze, test, build apk.

## Avisos
- El APK release se firma con la clave de depuración (configuración actual).
  Si el APK viene de otro equipo o de GitHub no actualizará tu app instalada;
  desinstalarla BORRA los proyectos.
- Flutter posterior a 3.47 marca material.dart como obsoleto.
- Android no requiere permiso para la galería. No hay carpeta ios/: en una
  Mac, `flutter create --platforms=ios .` y agregar
  NSPhotoLibraryUsageDescription en Info.plist.
- Las imágenes sin uso aún no se borran.

## Pendiente
Recorte, marcos, agrupar, selección múltiple, alineación entre elementos,
distribución, fondos, biblioteca de fotos, tipografías, espaciado de letra y
línea, guías entre elementos, exportación.
