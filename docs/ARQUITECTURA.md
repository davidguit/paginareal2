# Arquitectura

## 1. Capas
Arquitectura limpia por módulos: presentación -> dominio (Dart puro) <- datos.
El documento de diseño (medidas, caras, capas) es la única fuente de verdad;
2D, 3D y exportación solo lo leen.

## 2. Librerías (se verifica compatibilidad al entrar cada fase)
| Uso | Librería |
|---|---|
| Persistencia inicial | shared_preferences |
| Estado del editor | flutter_riverpod |
| Geometría | vector_math y Dart propio |
| Editor 2D | CustomPainter propio, image_picker |
| 3D | flutter_scene (Flutter 3.47+, requiere activar Flutter GPU) |
| PDF / hojas | pdf, printing |
| SVG | generador propio; flutter_svg para importar logos |
| PNG | dart:ui |
| Nube | supabase_flutter |

## 3. Editor 2D
Cada cara tiene su lista de capas (imagen, texto, forma) con posición,
tamaño y rotación en mm. CustomPainter las dibuja con recorte a la cara;
los gestos convierten píxeles a mm. Deshacer/rehacer usa comandos.
Las imágenes originales se conservan; el recorte es no destructivo.

## 4. Geometría 3D
El constructor produce paneles (polígonos en mm) y pliegues. En 3D cada
cara es una malla con sus dimensiones reales; su textura es el render de
esa misma cara del editor. La ventana es un hueco en la malla más un plano
translúcido (acetato). Primer paso de la Fase 4: prototipo en un Android
físico, porque el soporte GPU es el mayor riesgo técnico.

## 5. Escala 1:1
pt = mm * 72 / 25.4. PNG: px = mm * dpi / 25.4. SVG: width/height en mm y
viewBox en las mismas unidades. Nunca se escala para que quepa: se rota,
se pasa a otra hoja o se divide con solape y marcas de unión. Regla de
10 cm en el PDF; imprimir al 100 %, sin "ajustar a página".

## 6. Carpetas
    lib/
      core/        unidades, tema
      data/        repositorios, almacenamiento
      domain/      box, design, layout
      features/    home, builder, editor, viewer3d, sheets, export, auth
    test/

(En la Fase 1 features/ es plana y domain/ aparece en la Fase 2.)

## 7. Supabase (Fase 7)
Tablas con user_id y RLS (auth.uid() = user_id), bucket privado por usuario.
La app solo lleva la URL y la clave pública; nunca la service_role.

## Plan
1 Interfaz y proyectos. 2 Geometría y plano. 3 Editor. 4 3D. 5 Hojas.
6 Exportación. 7 Nube. 8 Pruebas y optimización.
Cada fase se cierra con pruebas propias antes de avanzar.
