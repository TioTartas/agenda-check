import 'dart:typed_data';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:material_ui/material_ui.dart';

import '../datos/datos.dart';
import '../logica/texto.dart';

// Último logo conocido de cada origen de datos. Sirve de valor inicial para que
// el cuadro no pase de iniciales a logo al abrir una pantalla.
class _Conocido {
  Uint8List? bytes;
}

final _conocidos = Expando<_Conocido>('logo');

// En la nube cada negocio tiene su propio logo, distinto del de la base local.
Object _origen(Datos datos) =>
    datos is DatosConCierre ? datos : datos.baseLocal;

/// Último logo leído de [datos] (null si no hay o aún no se ha leído).
Uint8List? logoConocido(Datos datos) => _conocidos[_origen(datos)]?.bytes;

/// Lee el logo y lo deja como valor inicial; llamar antes de `runApp`.
Future<void> precargarLogo(Datos datos) async {
  try {
    _recordar(datos, await datos.logo.leerLogoNegocio());
  } catch (_) {
    // Sin logo precargado se verán las iniciales hasta que llegue el stream.
  }
}

// Guarda el logo y devuelve la instancia ya conocida si los bytes son iguales,
// para que Image.memory no lo vuelva a decodificar ni parpadee.
Uint8List? _recordar(Datos datos, Uint8List? bytes) {
  final c = _conocidos[_origen(datos)] ??= _Conocido();
  final previo = c.bytes;
  if (previo != null && bytes != null && listEquals(previo, bytes)) {
    return previo;
  }
  c.bytes = bytes;
  return bytes;
}

/// Stream del logo que además mantiene el valor inicial para las pantallas.
Stream<Uint8List?> flujoLogoNegocio(Datos datos) =>
    datos.logo.verLogoNegocio().map((b) => _recordar(datos, b));

/// Cuadro del negocio: su logo (sobre fondo blanco) o, sin logo, las iniciales
/// del [nombre]. Mide [tamano] x [tamano] (52 por defecto) con esquinas
/// redondeadas proporcionales.
class LogoNegocio extends StatefulWidget {
  const LogoNegocio({
    super.key,
    required this.datos,
    required this.nombre,
    this.tamano = 52,
  });

  final Datos datos;
  final String nombre;
  final double tamano;

  @override
  State<LogoNegocio> createState() => _LogoNegocioState();
}

class _LogoNegocioState extends State<LogoNegocio> {
  late final Stream<Uint8List?> _flujo = flujoLogoNegocio(widget.datos);

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final e = tema.colorScheme;
    final t = widget.tamano;
    final radio = BorderRadius.circular(18 * t / 52);
    final px = (t * MediaQuery.devicePixelRatioOf(context)).round();
    return StreamBuilder<Uint8List?>(
      stream: _flujo,
      initialData: logoConocido(widget.datos),
      builder: (context, snap) {
        final logo = snap.data;
        if (logo != null) {
          return Container(
            width: t,
            height: t,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(color: Colors.white, borderRadius: radio),
            child: Image.memory(
              logo,
              key: const ValueKey('logo_negocio_imagen'),
              fit: BoxFit.cover,
              cacheWidth: px,
              gaplessPlayback: true,
              excludeFromSemantics: true,
              errorBuilder: (context, _, _) => const SizedBox.shrink(),
            ),
          );
        }
        return Container(
          width: t,
          height: t,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: e.primaryContainer,
            borderRadius: radio,
          ),
          child: Text(
            iniciales(widget.nombre),
            style: tema.textTheme.titleMedium?.copyWith(
              fontSize: 18 * t / 52,
              fontWeight: FontWeight.w800,
              color: e.onPrimaryContainer,
            ),
          ),
        );
      },
    );
  }
}
