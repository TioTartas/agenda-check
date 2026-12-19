import 'package:material_ui/material_ui.dart';

// Filas de lista que entran y salen con animación.
//
// Uso en una lista que se actualiza por Stream:
//
//   final _vistos = IdsVistos();                       // en el State
//   final _claves = <int, GlobalKey<FilaAnimadaState>>{}; // solo si hay borrado
//
//   // En el builder, con la lista ya recibida:
//   final nuevos = _vistos.registrar(lista.map((c) => c.id));
//   ...
//   FilaAnimada(
//     key: _claves.putIfAbsent(c.id, GlobalKey<FilaAnimadaState>.new),
//     animarEntrada: nuevos.contains(c.id),  // false en el primer lote
//     child: Tarjeta(...),
//   )
//
//   // Al borrar: primero sale la fila y luego se borra el dato.
//   await _claves[c.id]?.currentState?.salir();
//   await repo.borrar(c.id);
//
// Si no hace falta animar la salida, basta con una Key normal (ValueKey(id)).

/// Fila que al montarse hace fundido + deslizamiento de 8 px (250 ms), y que
/// puede salir con [FilaAnimadaState.salir] (fundido + colapso de altura,
/// 200 ms). Con `animarEntrada: false` (o con animaciones desactivadas en el
/// sistema) aparece sin animar.
class FilaAnimada extends StatefulWidget {
  const FilaAnimada({
    required Key super.key,
    required this.child,
    this.animarEntrada = true,
  });

  final Widget child;
  final bool animarEntrada;

  @override
  State<FilaAnimada> createState() => FilaAnimadaState();
}

class FilaAnimadaState extends State<FilaAnimada>
    with SingleTickerProviderStateMixin {
  // Controlador de la salida (1 = visible, 0 = oculta). Solo se usa al salir.
  late final AnimationController _salida = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 200),
    value: 1,
  );
  bool _saliendo = false;

  /// Anima la salida (fundido + colapso) y termina cuando acaba. Después la
  /// fila queda invisible: quien la llamó debe quitar el dato de la lista.
  Future<void> salir() async {
    if (_saliendo || !mounted) return;
    _saliendo = true;
    if (MediaQuery.disableAnimationsOf(context)) {
      _salida.value = 0;
      return;
    }
    await _esperar(_salida.reverse());
  }

  // Si la fila se desmonta a media animación, el ticker se cancela y su
  // Future nunca completa: se atrapa para no dejar esperando a quien llamó.
  Future<void> _esperar(TickerFuture f) async {
    try {
      await f.orCancel;
    } on TickerCanceled {
      // Sin fila ya no hay nada que animar.
    }
  }

  /// Deshace [salir] (por ejemplo, si el borrado falló y la fila debe volver a
  /// verse).
  Future<void> volver() async {
    if (!_saliendo || !mounted) return;
    _saliendo = false;
    if (MediaQuery.disableAnimationsOf(context)) {
      _salida.value = 1;
      return;
    }
    await _esperar(_salida.forward());
  }

  @override
  void dispose() {
    _salida.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    Widget contenido = widget.child;
    if (widget.animarEntrada && !MediaQuery.disableAnimationsOf(context)) {
      contenido = TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOutCubic,
        builder: (context, t, hijo) => Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(0, 8 * (1 - t)),
            child: hijo,
          ),
        ),
        child: contenido,
      );
    }
    return SizeTransition(
      sizeFactor: _salida,
      alignment: Alignment.topCenter,
      child: FadeTransition(opacity: _salida, child: contenido),
    );
  }
}

/// Recuerda qué ids ya se vieron en una lista para saber cuáles son nuevos.
/// El primer lote nunca cuenta como nuevo (no se anima la carga inicial).
class IdsVistos {
  final Set<Object> _ids = {};
  bool _primeraCarga = true;

  /// True hasta que se llama a [registrar] por primera vez.
  bool get primeraCarga => _primeraCarga;

  /// Registra el lote actual y devuelve los ids NUEVOS (vacío en el primer
  /// lote). Llámalo una vez por reconstrucción con datos.
  Set<Object> registrar(Iterable<Object> ids) {
    final nuevos = _primeraCarga
        ? <Object>{}
        : ids.where((id) => !_ids.contains(id)).toSet();
    _ids.addAll(ids);
    _primeraCarga = false;
    return nuevos;
  }

  /// True si [id] no estaba en lotes anteriores (siempre false en el primero).
  /// Úsalo solo si NO llamas a [registrar]; no registra nada.
  bool esNuevo(Object id) => !_primeraCarga && !_ids.contains(id);

  /// Olvida todo (p. ej. al cambiar de filtro y recargar desde cero).
  void reiniciar() {
    _ids.clear();
    _primeraCarga = true;
  }
}
