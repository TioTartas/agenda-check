import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';

import '../datos/datos.dart';
import '../datos/adjuntos_almacen.dart';
import '../datos/ajustes_repo.dart';
import '../datos/formato_imagen.dart';
import '../datos/sesion.dart';
import '../datos/subida_respaldo.dart';
import '../logica/formato.dart';
import '../logica/tema.dart';
import '../servicios/archivo_respaldo.dart';
import '../widgets/guardado.dart';
import '../widgets/logo_negocio.dart';
import '../widgets/mensajes.dart';
import '../widgets/selector_capsula.dart';
import '../widgets/sesion_scope.dart';
import 'ajustar_logo_pagina.dart';
import 'borrar_datos.dart';
import 'elige_contrasena_pagina.dart';

class AjustesPagina extends StatefulWidget {
  const AjustesPagina({
    super.key,
    required this.datos,
    this.elegirImagenes = elegirUnaImagenDeGaleria,
    this.elegirRespaldo = elegirArchivoDeRespaldo,
    this.copiaAutomatica,
  });

  final Datos datos;
  // Abre la galería para elegir el logo (se sustituye en pruebas).
  final ElegirImagenes elegirImagenes;
  // Abre el selector de archivos para subir un respaldo (se sustituye en
  // pruebas).
  final ElegirRespaldo elegirRespaldo;
  // Copia previa al borrado (se sustituye en pruebas).
  final CopiaAutomatica? copiaAutomatica;

  @override
  State<AjustesPagina> createState() => _AjustesPaginaState();
}

class _AjustesPaginaState extends State<AjustesPagina> {
  final _nombre = TextEditingController();
  late final Stream<AjustesNegocio> _flujo = widget.datos.ajustes
      .verAjustesNegocio();
  late final Stream<Uint8List?> _flujoLogo = flujoLogoNegocio(widget.datos);
  bool _nombreCargado = false;
  bool _guardandoNombre = false;
  bool _subiendo = false;
  bool _borrando = false;

  @override
  void initState() {
    super.initState();
    widget.datos.ajustes.leerAjustesNegocio().then(
      (a) {
        if (!mounted || _nombreCargado) return;
        _nombreCargado = true;
        _nombre.text = a.nombre;
      },
      onError: (Object _) {
        // Sin el nombre actual el campo queda vacío; el aviso de conexión lo cubre.
      },
    );
  }

  @override
  void dispose() {
    _nombre.dispose();
    super.dispose();
  }

  void _mensaje(String texto, {bool error = false}) {
    if (!mounted) return;
    mostrarMensaje(context, texto, error: error);
  }

  String _textoError(Object e) => textoErrorGuardado(e);

  // Salida de emergencia escondida: toque largo en el título.
  Future<void> _borrarTodo() async {
    if (_borrando) return;
    _borrando = true;
    try {
      final borrado = await borrarDatosDeLaTablet(
        context,
        widget.datos,
        copiaAutomatica: widget.copiaAutomatica,
      );
      if (!borrado) return;
      _mensaje('Se borraron todos los datos de la tablet.');
      if (!widget.datos.enNube && mounted) {
        _nombre.text = nombreNegocioPorDefecto;
      }
    } catch (e) {
      _mensaje(_textoError(e), error: true);
    } finally {
      _borrando = false;
    }
  }

  Future<void> _guardarNombre() async {
    if (_guardandoNombre) return;
    setState(() => _guardandoNombre = true);
    try {
      await widget.datos.ajustes.guardarNombreNegocio(_nombre.text);
      _nombreCargado = true;
      if (mounted) _nombre.text = _nombre.text.trim();
      _mensaje('Nombre guardado.');
    } catch (e) {
      _mensaje(_textoError(e), error: true);
    } finally {
      if (mounted) setState(() => _guardandoNombre = false);
    }
  }

  Future<void> _elegirLogo() async {
    try {
      final elegidas = await widget.elegirImagenes(1);
      if (elegidas.isEmpty || !mounted) return;
      final bytes = elegidas.first;
      final motivo = motivoImagenNoAdmitida(bytes);
      if (motivo != null) {
        _mensaje(motivo, error: true);
        return;
      }
      final png = await Navigator.push<Uint8List>(
        context,
        MaterialPageRoute(builder: (_) => AjustarLogoPagina(bytes: bytes)),
      );
      if (png == null || !mounted) return;
      // En la nube subirlo puede tardar.
      _mensaje('Guardando el logo…');
      await widget.datos.logo.guardarLogoNegocio(png);
      _mensaje('Logo guardado.');
    } catch (e) {
      _mensaje(_textoError(e), error: true);
    }
  }

  Future<void> _quitarLogo() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('¿Quitar el logo?'),
        content: const Text('Se volverán a mostrar las iniciales del negocio.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Quitar'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await widget.datos.logo.quitarLogoNegocio();
      _mensaje('Logo quitado.');
    } catch (e) {
      _mensaje(_textoError(e), error: true);
    }
  }

  Future<void> _cambiarContrasena(ControlSesion control) async {
    final cambio = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) =>
            EligeContrasenaPagina(sesion: control.servicio, obligatorio: false),
      ),
    );
    if (cambio == true) _mensaje('Contraseña cambiada.');
  }

  // Elegir archivo, mostrar el resumen y subir el respaldo a la nube.
  Future<void> _subirRespaldo(ControlSesion control) async {
    final subida = widget.datos.subida;
    if (subida == null || _subiendo) return;
    setState(() => _subiendo = true);
    try {
      final texto = await widget.elegirRespaldo();
      if (texto == null || !mounted) return;
      final preparada = prepararSubida(
        texto,
        versionBaseDeDatosActual: widget.datos.baseLocal.schemaVersion,
      );
      if (preparada.hayEncimadas) {
        await showDialog<void>(
          context: context,
          builder: (_) => _DialogoEncimadas(subida: preparada),
        );
        return;
      }
      final confirmado = await showDialog<bool>(
        context: context,
        builder: (_) => _DialogoSubida(
          subida: preparada,
          negocio: control.negocio?.nombre ?? '',
        ),
      );
      if (confirmado != true || !mounted) return;
      // Progreso que no se puede cerrar hasta que termine la subida.
      final navegador = Navigator.of(context, rootNavigator: true);
      unawaited(
        showDialog<void>(
          context: context,
          barrierDismissible: false,
          builder: (_) => const PopScope(
            canPop: false,
            child: AlertDialog(
              content: Row(
                children: [
                  SizedBox(
                    width: 28,
                    height: 28,
                    child: CircularProgressIndicator(),
                  ),
                  SizedBox(width: 16),
                  Expanded(child: Text('Subiendo el respaldo…')),
                ],
              ),
            ),
          ),
        ),
      );
      try {
        await subida.subir(preparada);
      } finally {
        navegador.pop();
      }
      if (!mounted) return;
      final nuevo = preparada.nombreNegocio;
      if (nuevo != null) {
        _nombreCargado = true;
        _nombre.text = nuevo;
      }
      final r = preparada.conteos;
      _mensaje(
        'Respaldo subido: ${r['clientes']} clientes, ${r['citas']} citas, '
        '${r['servicios']} servicios, ${r['promociones']} promociones, '
        '${r['premios']} premios, ${r['bloqueos']} bloqueos.',
      );
    } catch (e) {
      _mensaje(
        textoErrorGuardado(
          e,
          generico: 'No se pudo subir el respaldo. Inténtalo de nuevo.',
        ),
        error: true,
      );
    } finally {
      if (mounted) setState(() => _subiendo = false);
    }
  }

  Future<void> _cerrarSesion(ControlSesion control) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('¿Cerrar sesión?'),
        content: const Text(
          // En web no hay datos guardados en el equipo.
          '${kIsWeb ? '' : 'Tus datos guardados en este dispositivo no se borran. '}'
          'Para volver a entrar necesitarás tu correo y tu contraseña.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Cerrar sesión'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final navegador = Navigator.of(context);
    try {
      await control.servicio.salir();
      // La puerta vuelve a Entrar sola; aquí se cierran las páginas apiladas.
      navegador.popUntil((r) => r.isFirst);
    } catch (e) {
      _mensaje(e is ErrorSesion ? e.mensaje : _textoError(e), error: true);
    }
  }

  Future<void> _elegirColor(
    String titulo,
    int actual,
    Future<void> Function(int) guardar,
    List<int> paleta,
  ) async {
    final elegido = await showDialog<int>(
      context: context,
      builder: (context) =>
          _DialogoColor(titulo: titulo, inicial: actual, paleta: paleta),
    );
    if (elegido == null) return;
    try {
      await guardar(elegido);
    } catch (e) {
      _mensaje(_textoError(e), error: true);
    }
  }

  Future<void> _restablecer() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('¿Restablecer colores?'),
        content: const Text(
          'El modo volverá a Claro y los colores a los originales de la app.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Restablecer'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await widget.datos.ajustes.restablecerApariencia();
      _mensaje('Colores restablecidos.');
    } catch (e) {
      _mensaje(_textoError(e), error: true);
    }
  }

  Widget _filaColor(
    String titulo,
    int color,
    Future<void> Function(int) guardar,
    List<int> paleta,
  ) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: _Muestra(color: color, tamano: 36),
      title: Text(titulo),
      subtitle: Text(colorAHex(color)),
      trailing: const Icon(Icons.edit),
      onTap: () => _elegirColor(titulo, color, guardar, paleta),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final control = SesionScope.maybeDe(context);
    return Scaffold(
      appBar: AppBar(
        title: GestureDetector(
          // Borra los datos de la tablet: en web no hay.
          onLongPress: kIsWeb ? null : _borrarTodo,
          child: const Text('Ajustes'),
        ),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 700),
          child: StreamBuilder<AjustesNegocio>(
            stream: _flujo,
            initialData: const AjustesNegocio(),
            builder: (context, snap) {
              final a = snap.data ?? const AjustesNegocio();
              return ListView(
                padding: const EdgeInsets.all(24),
                children: [
                  if (control != null) ...[
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Cuenta', style: tema.textTheme.titleMedium),
                            const SizedBox(height: 8),
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: const Icon(Icons.mail_outline),
                              title: const Text('Correo'),
                              subtitle: Text(
                                control.servicio.usuarioActual?.correo ?? '',
                              ),
                            ),
                            if (control.negocio != null)
                              ListTile(
                                contentPadding: EdgeInsets.zero,
                                leading: const Icon(Icons.storefront_outlined),
                                title: const Text('Negocio activo'),
                                subtitle: Text(control.negocio!.nombre),
                              ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 12,
                              runSpacing: 8,
                              children: [
                                OutlinedButton.icon(
                                  onPressed: () => _cambiarContrasena(control),
                                  icon: const Icon(Icons.lock_outline),
                                  label: const Text('Cambiar contraseña'),
                                ),
                                OutlinedButton.icon(
                                  onPressed: () => _cerrarSesion(control),
                                  icon: const Icon(Icons.logout),
                                  label: const Text('Cerrar sesión'),
                                ),
                                if (!kIsWeb &&
                                    widget.datos.subida != null &&
                                    control.negocio?.esDueno == true)
                                  OutlinedButton.icon(
                                    onPressed: _subiendo
                                        ? null
                                        : () => _subirRespaldo(control),
                                    icon: const Icon(
                                      Icons.cloud_upload_outlined,
                                    ),
                                    label: const Text(
                                      'Subir respaldo a la nube',
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Negocio', style: tema.textTheme.titleMedium),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _nombre,
                                  maxLength: largoMaximoNombreNegocio,
                                  decoration: const InputDecoration(
                                    labelText: 'Nombre del negocio',
                                  ),
                                  onSubmitted: (_) => _guardarNombre(),
                                ),
                              ),
                              const SizedBox(width: 12),
                              FilledButton(
                                onPressed: _guardandoNombre
                                    ? null
                                    : _guardarNombre,
                                child: const Text('Guardar'),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          StreamBuilder<Uint8List?>(
                            stream: _flujoLogo,
                            initialData: logoConocido(widget.datos),
                            builder: (context, snapLogo) {
                              final hayLogo = snapLogo.data != null;
                              return Row(
                                children: [
                                  LogoNegocio(
                                    datos: widget.datos,
                                    nombre: a.nombre,
                                    tamano: 64,
                                  ),
                                  const SizedBox(width: 16),
                                  Expanded(
                                    child: Wrap(
                                      spacing: 12,
                                      runSpacing: 8,
                                      children: [
                                        OutlinedButton.icon(
                                          onPressed: _elegirLogo,
                                          icon: const Icon(Icons.image),
                                          label: Text(
                                            hayLogo
                                                ? 'Cambiar logo'
                                                : 'Elegir logo',
                                          ),
                                        ),
                                        if (hayLogo)
                                          TextButton(
                                            onPressed: _quitarLogo,
                                            child: const Text('Quitar logo'),
                                          ),
                                      ],
                                    ),
                                  ),
                                ],
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Colores', style: tema.textTheme.titleMedium),
                          const SizedBox(height: 4),
                          const SizedBox(height: 8),
                          // Wrap: en un teléfono angosto el selector baja de renglón.
                          Wrap(
                            spacing: 16,
                            runSpacing: 8,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              const Text('Modo'),
                              SelectorCapsula<bool>(
                                opciones: const [
                                  (false, 'Claro'),
                                  (true, 'Oscuro'),
                                ],
                                iconos: const [
                                  Icons.light_mode,
                                  Icons.dark_mode,
                                ],
                                valor: a.oscuro,
                                // Controlado por el valor guardado: si falla,
                                // el selector sigue mostrando el modo real.
                                onChanged: (v) => intentarGuardar(
                                  context,
                                  () =>
                                      widget.datos.ajustes.guardarModoOscuro(v),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          _filaColor(
                            'Color principal',
                            a.colorPrincipal,
                            (c) => widget.datos.ajustes.guardarColores(
                              principal: c,
                            ),
                            _paleta,
                          ),
                          _filaColor(
                            'Color del texto',
                            a.colorTexto,
                            (c) => a.oscuro
                                ? widget.datos.ajustes.guardarColores(
                                    textoOscuro: c,
                                  )
                                : widget.datos.ajustes.guardarColores(
                                    textoClaro: c,
                                  ),
                            _paletaTexto,
                          ),
                          if (contraste(
                                    Color(a.colorTexto),
                                    Color(a.colorFondo),
                                  ) <
                                  contrasteMinimo ||
                              contraste(Color(a.colorTexto), colorTarjeta(a)) <
                                  contrasteMinimo)
                            Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.info_outline,
                                    size: 18,
                                    color: tema.colorScheme.error,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      'El texto podría leerse mal con este fondo',
                                      style: TextStyle(
                                        color: tema.colorScheme.error,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          const Divider(height: 24),
                          Text(
                            'Vista previa',
                            style: tema.textTheme.titleSmall,
                          ),
                          const SizedBox(height: 8),
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: tema.colorScheme.surface,
                              border: Border.all(
                                color: tema.colorScheme.outlineVariant,
                              ),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Wrap(
                              spacing: 12,
                              runSpacing: 12,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(
                                  'Texto de ejemplo',
                                  style: tema.textTheme.bodyLarge,
                                ),
                                Card(
                                  margin: EdgeInsets.zero,
                                  child: Padding(
                                    padding: const EdgeInsets.all(12),
                                    child: Text(
                                      'Tarjeta de ejemplo',
                                      style: tema.textTheme.bodyMedium,
                                    ),
                                  ),
                                ),
                                FilledButton(
                                  onPressed: () {},
                                  child: const Text('Botón'),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: OutlinedButton.icon(
                              onPressed: _restablecer,
                              icon: const Icon(Icons.restart_alt),
                              label: const Text('Restablecer colores'),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

// Resumen de lo que se va a subir, con Cancelar y Subir.
class _DialogoSubida extends StatelessWidget {
  const _DialogoSubida({required this.subida, required this.negocio});

  final SubidaPreparada subida;
  final String negocio;

  @override
  Widget build(BuildContext context) {
    final r = subida.resumen;
    final c = r.creadoEl;
    final cuando = c == null
        ? 'Respaldo'
        : 'Respaldo del ${fechaCorta(c)} ${hora(c)}';
    final nuevoNombre = subida.nombreNegocio;
    return AlertDialog(
      title: const Text('Subir respaldo a la nube'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '$cuando: ${r.clientes} clientes, ${r.citas} citas, '
              '${r.servicios} servicios, ${r.promociones} promociones, '
              '${r.premios} premios, ${r.bloqueos} bloqueos.',
            ),
            const SizedBox(height: 12),
            Text('Negocio de destino: $negocio'),
            if (nuevoNombre != null && nuevoNombre != negocio) ...[
              const SizedBox(height: 4),
              Text('El negocio se llamará "$nuevoNombre".'),
            ],
            const SizedBox(height: 12),
            const Text('Solo funciona si el negocio de la nube está vacío.'),
            const SizedBox(height: 4),
            const Text(
              'El logo y las imágenes de las citas no se suben todavía.',
            ),
            const SizedBox(height: 4),
            const Text('Tus datos de este dispositivo no se modifican.'),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: const Text('Subir'),
        ),
      ],
    );
  }
}

// Citas encimadas del respaldo: no se puede subir hasta corregirlas.
class _DialogoEncimadas extends StatelessWidget {
  const _DialogoEncimadas({required this.subida});

  final SubidaPreparada subida;

  static const _maximo = 20;

  String _linea(CitaEncimada c) {
    final cliente = c.cliente.isEmpty ? 'Sin nombre' : c.cliente;
    return '$cliente, ${fechaCorta(c.inicio)} ${hora(c.inicio)} a ${hora(c.fin)}';
  }

  @override
  Widget build(BuildContext context) {
    final pares = subida.encimadas.take(_maximo).toList();
    final restantes = subida.totalEncimadas - pares.length;
    return AlertDialog(
      title: const Text('El respaldo tiene citas encimadas'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'En la nube no puede haber dos citas a la misma hora. Corrige '
              'estas citas en la app, haz un respaldo nuevo y vuelve a '
              'intentarlo. No se subió nada.',
            ),
            const SizedBox(height: 12),
            for (final p in pares)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text('${_linea(p.primera)}\n${_linea(p.segunda)}'),
              ),
            if (restantes > 0) Text('y $restantes más'),
          ],
        ),
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Entendido'),
        ),
      ],
    );
  }
}

class _Muestra extends StatelessWidget {
  const _Muestra({required this.color, required this.tamano, this.marcada});

  final int color;
  final double tamano;
  final bool? marcada;

  @override
  Widget build(BuildContext context) {
    final c = Color(color);
    return Container(
      width: tamano,
      height: tamano,
      decoration: BoxDecoration(
        color: c,
        shape: BoxShape.circle,
        border: Border.all(
          color: marcada == true
              ? Theme.of(context).colorScheme.onSurface
              : Theme.of(context).colorScheme.outlineVariant,
          width: marcada == true ? 3 : 1,
        ),
      ),
      child: marcada == true
          ? Icon(
              Icons.check,
              size: tamano * 0.55,
              color: c.computeLuminance() > 0.5 ? Colors.black : Colors.white,
            )
          : null,
    );
  }
}

const _paleta = <int>[
  0xFF4F5BD5, // índigo (por defecto)
  0xFFF8BBD0, // rosa pastel
  0xFFE91E63, // rosa
  0xFFC2185B, // rosa fuerte
  0xFFEF5350, // rojo claro
  0xFFC62828, // rojo
  0xFF8E24AA, // morado
  0xFF5E35B1, // morado profundo
  0xFFB39DDB, // lila
  0xFFCE93D8, // lila rosado
  0xFF42A5F5, // azul claro
  0xFF1565C0, // azul
  0xFF26A69A, // verde azulado
  0xFF43A047, // verde
  0xFFC9A227, // dorado
  0xFF8D6E63, // café claro
  0xFF4E342E, // café
  0xFF757575, // gris
  0xFF000000, // negro
];

class _DialogoColor extends StatefulWidget {
  const _DialogoColor({
    required this.titulo,
    required this.inicial,
    required this.paleta,
  });

  final List<int> paleta;

  final String titulo;
  final int inicial;

  @override
  State<_DialogoColor> createState() => _DialogoColorState();
}

class _DialogoColorState extends State<_DialogoColor> {
  late HSVColor _hsv;
  late final TextEditingController _codigo;
  String? _error;

  @override
  void initState() {
    super.initState();
    _hsv = HSVColor.fromColor(Color(widget.inicial));
    _codigo = TextEditingController(text: colorAHex(widget.inicial));
  }

  @override
  void dispose() {
    _codigo.dispose();
    super.dispose();
  }

  int get _argb => _hsv.toColor().toARGB32();

  void _poner(HSVColor hsv) {
    setState(() {
      _hsv = hsv;
      _error = null;
      _codigo.text = colorAHex(_argb);
    });
  }

  void _cambioCodigo(String texto) {
    final c = hexAColor(texto);
    setState(() {
      if (c == null) {
        _error = 'Usa el formato #RRGGBB';
      } else {
        _error = null;
        _hsv = HSVColor.fromColor(Color(c));
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final actual = _argb;
    return AlertDialog(
      title: Text(widget.titulo),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (final c in widget.paleta)
                    GestureDetector(
                      key: ValueKey('paleta_${colorAHex(c)}'),
                      onTap: () => _poner(HSVColor.fromColor(Color(c))),
                      child: _Muestra(
                        color: c,
                        tamano: 36,
                        marcada: c == actual,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  _Muestra(color: actual, tamano: 48),
                  const SizedBox(width: 12),
                  Text(colorAHex(actual)),
                ],
              ),
              _deslizador(
                'Tono',
                _hsv.hue,
                360,
                (v) => _poner(_hsv.withHue(v)),
              ),
              _deslizador(
                'Saturación',
                _hsv.saturation,
                1,
                (v) => _poner(_hsv.withSaturation(v)),
              ),
              _deslizador(
                'Brillo',
                _hsv.value,
                1,
                (v) => _poner(_hsv.withValue(v)),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _codigo,
                decoration: InputDecoration(
                  labelText: 'Código',
                  hintText: '#RRGGBB',
                  errorText: _error,
                ),
                onChanged: _cambioCodigo,
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _error == null
              ? () => Navigator.pop(context, _argb)
              : null,
          child: const Text('Aplicar'),
        ),
      ],
    );
  }

  Widget _deslizador(
    String etiqueta,
    double valor,
    double maximo,
    ValueChanged<double> alCambiar,
  ) {
    return Row(
      children: [
        SizedBox(width: 90, child: Text(etiqueta)),
        Expanded(
          child: Slider(
            value: valor.clamp(0, maximo).toDouble(),
            min: 0,
            max: maximo,
            onChanged: alCambiar,
          ),
        ),
      ],
    );
  }
}

const _paletaTexto = <int>[
  0xFF1F1D24, // casi negro neutro (por defecto)
  0xFF000000, // negro
  0xFF212121, // gris muy oscuro
  0xFF4E342E, // café
  0xFF880E4F, // vino
  0xFF4A148C, // morado oscuro
  0xFF0D47A1, // azul oscuro
  0xFF1B5E20, // verde oscuro
  0xFFFFFFFF, // blanco
  0xFFF5F5F5, // gris claro
];
