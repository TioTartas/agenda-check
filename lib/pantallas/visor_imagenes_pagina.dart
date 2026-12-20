import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../widgets/imagen_adjunta.dart';
import '../widgets/mensajes.dart';

// Visor de imágenes a pantalla completa. Con [onQuitar] muestra "Quitar", que
// pide confirmación y llama a [onQuitar] con el archivo; si ya no quedan
// imágenes se cierra.
class VisorImagenesPagina extends StatefulWidget {
  const VisorImagenesPagina({
    super.key,
    required this.archivos,
    this.inicial = 0,
    this.onQuitar,
    this.descargar,
  });

  final List<File> archivos;
  final int inicial;
  final Future<void> Function(File archivo)? onQuitar;
  // Trae al equipo una imagen que todavía no está (ver [ImagenAdjunta]).
  final Future<void> Function(File archivo)? descargar;

  @override
  State<VisorImagenesPagina> createState() => _VisorImagenesPaginaState();
}

class _VisorImagenesPaginaState extends State<VisorImagenesPagina> {
  late final List<File> _archivos = [...widget.archivos];
  late final PageController _control = PageController(
    initialPage: widget.inicial,
  );
  late int _pagina = widget.inicial;
  final _zoom = TransformationController();
  bool _ampliada = false;
  bool _quitando = false;

  @override
  void initState() {
    super.initState();
    _zoom.addListener(() {
      final ampliada = _zoom.value.getMaxScaleOnAxis() > 1.01;
      if (ampliada != _ampliada) setState(() => _ampliada = ampliada);
    });
  }

  // Doble toque detectado a mano con un Listener (que no entra en la arena de
  // gestos): un GestureDetector con onDoubleTap hacía perder los deslizamientos
  // rápidos del PageView.
  Offset _bajada = Offset.zero;
  Duration _bajadaEn = Duration.zero;
  Offset? _ultimoToque;
  Duration _ultimoToqueEn = Duration.zero;

  void _alSoltar(PointerUpEvent e) {
    final fueToque =
        (e.position - _bajada).distance < 20 &&
        e.timeStamp - _bajadaEn < const Duration(milliseconds: 300);
    if (!fueToque) {
      _ultimoToque = null;
      return;
    }
    final previo = _ultimoToque;
    if (previo != null &&
        e.timeStamp - _ultimoToqueEn < const Duration(milliseconds: 350) &&
        (e.position - previo).distance < 60) {
      _ultimoToque = null;
      _alternarZoom(e.localPosition);
    } else {
      _ultimoToque = e.position;
      _ultimoToqueEn = e.timeStamp;
    }
  }

  // Doble toque: amplía a 2.5x sobre el punto tocado, o restablece.
  void _alternarZoom(Offset punto) {
    if (_ampliada) {
      _zoom.value = Matrix4.identity();
    } else {
      const s = 2.5;
      _zoom.value = Matrix4.identity()
        ..translateByDouble(-punto.dx * (s - 1), -punto.dy * (s - 1), 0, 1)
        ..scaleByDouble(s, s, 1, 1);
    }
  }

  Widget _imagen(File archivo) => Center(
    child: ImagenAdjunta(
      key: ValueKey(archivo.path),
      archivo: archivo,
      descargar: widget.descargar,
      fit: BoxFit.contain,
      alFallar: const Icon(
        Icons.broken_image_outlined,
        color: Colors.white54,
        size: 64,
      ),
    ),
  );

  // Sin zoom la página NO lleva InteractiveViewer: así su reconocedor de
  // escala no compite con el deslizamiento del PageView (en gestos rápidos
  // ganaba la arena). El zoom empieza con doble toque; ya ampliada, el
  // InteractiveViewer permite arrastrar y pellizcar.
  Widget _construirPagina(int i) {
    final archivo = _archivos[i];
    final conZoom = i == _pagina && _ampliada;
    if (!conZoom) return _imagen(archivo);
    return InteractiveViewer(
      transformationController: _zoom,
      minScale: 1,
      maxScale: 5,
      child: _imagen(archivo),
    );
  }

  @override
  void dispose() {
    _zoom.dispose();
    _control.dispose();
    super.dispose();
  }

  Future<void> _quitar() async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('¿Quitar esta imagen?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('No'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Sí, quitar'),
          ),
        ],
      ),
    );
    if (confirmar != true || !mounted) return;
    final archivo = _archivos[_pagina];
    setState(() => _quitando = true);
    try {
      await widget.onQuitar!(archivo);
    } catch (e) {
      if (!mounted) return;
      mostrarMensaje(
        context,
        e is ArgumentError ? '${e.message}' : 'No se pudo quitar la imagen.',
        error: true,
      );
      return;
    } finally {
      if (mounted) setState(() => _quitando = false);
    }
    if (!mounted) return;
    if (_archivos.length == 1) {
      Navigator.pop(context);
      return;
    }
    setState(() {
      _archivos.removeAt(_pagina);
      if (_pagina >= _archivos.length) _pagina = _archivos.length - 1;
    });
    _control.jumpToPage(_pagina);
    _zoom.value = Matrix4.identity();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        iconTheme: const IconThemeData(color: Colors.white),
        titleTextStyle: Theme.of(context).textTheme.titleLarge
            ?.copyWith(color: Colors.white),
        title: Text('${_pagina + 1} de ${_archivos.length}'),
        actions: [
          if (widget.onQuitar != null)
            TextButton.icon(
              onPressed: _quitando ? null : _quitar,
              icon: const Icon(Icons.delete_outline),
              label: const Text('Quitar'),
              style: TextButton.styleFrom(foregroundColor: Colors.white),
            ),
        ],
      ),
      body: Listener(
        onPointerDown: (e) {
          _bajada = e.position;
          _bajadaEn = e.timeStamp;
        },
        onPointerUp: _alSoltar,
        child: PageView.builder(
          controller: _control,
          // Con zoom el arrastre mueve la imagen, no cambia de página.
          physics: _ampliada ? const NeverScrollableScrollPhysics() : null,
          itemCount: _archivos.length,
          onPageChanged: (i) => setState(() {
            _pagina = i;
            _zoom.value = Matrix4.identity();
          }),
          itemBuilder: (context, i) => _construirPagina(i),
        ),
      ),
    );
  }
}
