import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../datos/ajustes_respaldo.dart';
import '../datos/datos.dart';
import '../widgets/esqueleto.dart';
import '../widgets/barra_lateral.dart';
import '../widgets/icono_redondeado.dart';
import '../datos/datos_ejemplo.dart';
import '../datos/respaldo_repo.dart';
import '../logica/formato.dart';
import '../logica/recordatorio.dart';
import '../servicios/notificaciones.dart';
import '../widgets/mensajes.dart';

String _dos(int n) => n.toString().padLeft(2, '0');

String _marcaArchivo(DateTime d) =>
    '${d.year}-${_dos(d.month)}-${_dos(d.day)}_${_dos(d.hour)}${_dos(d.minute)}';

String _haceCuanto(DateTime fecha, DateTime ahora) {
  final dias = DateTime(
    ahora.year,
    ahora.month,
    ahora.day,
  ).difference(DateTime(fecha.year, fecha.month, fecha.day)).inDays;
  if (dias <= 0) return 'hoy';
  if (dias == 1) return 'ayer';
  return 'hace $dias días';
}

class RespaldoPagina extends StatefulWidget {
  const RespaldoPagina({super.key, required this.datos, this.copiaAutomatica});

  final Datos datos;

  /// Guarda la copia automática previa; recibe el prefijo del archivo.
  /// Si es null se guarda en la carpeta de documentos de la app.
  final Future<void> Function(String prefijo)? copiaAutomatica;

  @override
  State<RespaldoPagina> createState() => _RespaldoPaginaState();
}

class _RespaldoPaginaState extends State<RespaldoPagina> {
  AjustesRespaldo? _ajustes;
  int _minutos = minutosPorDefecto;
  bool _esFinDeJornada = false;
  bool _ocupado = false;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    final ajustes = await AjustesRespaldo.cargar();
    final efectiva = await ajustes.horaEfectiva(widget.datos.baseLocal);
    if (!mounted) return;
    setState(() {
      _ajustes = ajustes;
      _minutos = efectiva.minutos;
      _esFinDeJornada = efectiva.esFinDeJornada;
    });
  }

  void _mensaje(String texto) {
    if (!mounted) return;
    mostrarMensaje(context, texto);
  }

  String _textoError(Object e) =>
      e is ArgumentError ? '${e.message}' : 'Ocurrió un error: $e';

  Future<void> _elegirDestino(DestinoRespaldo? destino) async {
    final ajustes = _ajustes;
    if (destino == null || ajustes == null) return;
    await ajustes.guardarDestino(destino);
    if (mounted) setState(() {});
  }

  Future<void> _respaldarAhora() async {
    final ajustes = _ajustes;
    if (ajustes == null || _ocupado) return;
    setState(() => _ocupado = true);
    try {
      final info = await PackageInfo.fromPlatform();
      final version = '${info.version}+${info.buildNumber}';
      final ahora = DateTime.now();
      final texto = respaldoATexto(
        await exportarRespaldo(
          widget.datos.baseLocal,
          versionApp: version,
          ahora: ahora,
        ),
      );
      final nombre = 'AgendaCheck_respaldo_${_marcaArchivo(ahora)}.json';
      final bytes = utf8.encode(texto);
      var hecho = false;
      if (ajustes.destino == DestinoRespaldo.local) {
        final destino = await FilePicker.saveFile(
          fileName: nombre,
          bytes: bytes,
          mimeType: 'application/json',
          dialogTitle: 'Guardar respaldo',
        );
        hecho = destino != null;
      } else {
        final temporal = await getTemporaryDirectory();
        final ruta = p.join(temporal.path, nombre);
        await File(ruta).writeAsBytes(bytes, flush: true);
        final resultado = await SharePlus.instance.share(
          ShareParams(
            files: [XFile(ruta, mimeType: 'application/json')],
            subject: 'Respaldo Agenda Check',
          ),
        );
        hecho = resultado.status != ShareResultStatus.dismissed;
      }
      if (hecho) {
        await ajustes.guardarUltimoRespaldo(ahora);
        await reprogramarRecordatorio(widget.datos.baseLocal);
        _mensaje('Respaldo guardado.');
      }
    } catch (e) {
      _mensaje(_textoError(e));
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  Future<void> _avisarPermiso() async {
    final ok = await Notificaciones.pedirPermiso();
    if (!ok) {
      _mensaje(
        'Activa las notificaciones de Agenda Check en los ajustes de la tablet para recibir el recordatorio.',
      );
    }
  }

  Future<void> _cambiarDia(int? dia) async {
    final ajustes = _ajustes;
    if (dia == null || ajustes == null) return;
    await ajustes.guardarRecordatorio(dia, null);
    final efectiva = await ajustes.horaEfectiva(widget.datos.baseLocal);
    if (mounted) {
      setState(() {
        _minutos = efectiva.minutos;
        _esFinDeJornada = efectiva.esFinDeJornada;
      });
    }
    await reprogramarRecordatorio(widget.datos.baseLocal);
    await _avisarPermiso();
  }

  Future<void> _cambiarHora() async {
    final ajustes = _ajustes;
    if (ajustes == null) return;
    final elegida = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: _minutos ~/ 60, minute: _minutos % 60),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (elegida == null) return;
    final minutos = elegida.hour * 60 + elegida.minute;
    await ajustes.guardarRecordatorio(ajustes.diaRecordatorio, minutos);
    if (mounted) {
      setState(() {
        _minutos = minutos;
        _esFinDeJornada = false;
      });
    }
    await reprogramarRecordatorio(widget.datos.baseLocal);
    await _avisarPermiso();
  }

  Future<void> _importar() async {
    try {
      final elegidos = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['json'],
      );
      if (elegidos.isEmpty) return;
      final bytes = await elegidos.first.readAsBytes();
      final texto = utf8.decode(bytes);
      final resumen = leerResumen(
        texto,
        versionBaseDeDatosActual: widget.datos.baseLocal.schemaVersion,
      );
      if (!mounted) return;
      final confirmado = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Importar respaldo'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(_describir(resumen)),
              const SizedBox(height: 12),
              Text(
                'Tus datos actuales se reemplazarán. Antes se guardará una copia automática.',
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Importar'),
            ),
          ],
        ),
      );
      if (confirmado != true) return;
      setState(() => _ocupado = true);
      await _hacerCopia('antes_de_importar');
      await importarRespaldo(widget.datos.baseLocal, texto);
      final creado = resumen.creadoEl;
      if (creado != null) {
        final ajustes = await AjustesRespaldo.cargar();
        await ajustes.guardarUltimoSiMasReciente(creado);
      }
      await reprogramarRecordatorio(widget.datos.baseLocal);
      await _cargar();
      _mensaje('Respaldo importado.');
    } catch (e) {
      _mensaje(_textoError(e));
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  String _describir(ResumenRespaldo r) {
    final c = r.creadoEl;
    final cuando = c == null
        ? 'Respaldo'
        : 'Respaldo del ${fechaCorta(c)} ${hora(c)}';
    return '$cuando · versión ${r.versionApp} · ${r.clientes} clientes, '
        '${r.citas} citas, ${r.servicios} servicios, ${r.promociones} promociones, '
        '${r.premios} premios, ${r.bloqueos} bloqueos';
  }

  Future<void> _hacerCopia(String prefijo) {
    final inyectada = widget.copiaAutomatica;
    return inyectada != null ? inyectada(prefijo) : _copiaAutomatica(prefijo);
  }

  Future<void> _borrarTodo() async {
    try {
      final resumen = await resumenActual(widget.datos.baseLocal);
      if (!mounted) return;
      final confirmado = await showDialog<bool>(
        context: context,
        builder: (context) => _DialogoBorrar(resumen: resumen),
      );
      if (confirmado != true) return;
      setState(() => _ocupado = true);
      await _hacerCopia('antes_de_borrar');
      await borrarTodosLosDatos(widget.datos.baseLocal);
      await reprogramarRecordatorio(widget.datos.baseLocal);
      await _cargar();
      _mensaje('Se borraron todos los datos.');
    } catch (e) {
      _mensaje(_textoError(e));
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  Future<void> _cargarEjemplo() async {
    try {
      final confirmado = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('¿Cargar datos de ejemplo?'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Se crearán clientes, servicios, promociones, citas y premios '
                'de ejemplo para probar la app.',
              ),
              const SizedBox(height: 12),
              Text(
                'Esto reemplaza TODOS los datos actuales. Antes se guardará '
                'una copia automática.',
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Cargar'),
            ),
          ],
        ),
      );
      if (confirmado != true) return;
      setState(() => _ocupado = true);
      await _hacerCopia('antes_de_datos_ejemplo');
      await cargarDatosDeEjemplo(widget.datos.baseLocal);
      await reprogramarRecordatorio(widget.datos.baseLocal);
      await _cargar();
      _mensaje('Datos de ejemplo cargados.');
    } catch (e) {
      _mensaje(_textoError(e));
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  Future<void> _copiaAutomatica(String prefijo) async {
    final ahora = DateTime.now();
    final info = await PackageInfo.fromPlatform();
    final texto = respaldoATexto(
      await exportarRespaldo(
        widget.datos.baseLocal,
        versionApp: '${info.version}+${info.buildNumber}',
        ahora: ahora,
      ),
    );
    final docs = await getApplicationDocumentsDirectory();
    final carpeta = Directory(p.join(docs.path, 'respaldos_automaticos'));
    await carpeta.create(recursive: true);
    await File(p.join(carpeta.path, '${prefijo}_${_marcaArchivo(ahora)}.json'))
        .writeAsString(texto, flush: true);
  }

  Widget _seccionUltimo(AjustesRespaldo ajustes) {
    final tema = Theme.of(context);
    final ahora = DateTime.now();
    final ultimo = ajustes.ultimoRespaldo;
    final avisar = debeAvisar(
      dia: ajustes.diaRecordatorio,
      minutos: _minutos,
      ahora: ahora,
      ultimoRespaldo: ultimo,
    );
    final texto = ultimo == null
        ? 'Todavía no has hecho ningún respaldo.'
        : '${diaSemanaNombre(ultimo.weekday)} ${fechaCorta(ultimo)} a las '
              '${hora(ultimo)} (${_haceCuanto(ultimo, ahora)})';
    final color = avisar ? tema.colorScheme.error : null;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Último respaldo', style: tema.textTheme.titleMedium),
            const SizedBox(height: 8),
            Row(
              children: [
                if (avisar) ...[
                  Icon(Icons.warning_amber, color: color),
                  const SizedBox(width: 8),
                ],
                Expanded(
                  child: Text(texto, style: TextStyle(color: color)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _seccionRespaldar(AjustesRespaldo ajustes) {
    final tema = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Respaldar', style: tema.textTheme.titleMedium),
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: RadioGroup<DestinoRespaldo>(
                    groupValue: ajustes.destino,
                    onChanged: _elegirDestino,
                    child: const Column(
                      children: [
                        RadioListTile<DestinoRespaldo>(
                          value: DestinoRespaldo.local,
                          title: Text('Local'),
                          subtitle: Text(
                            'Guardar el archivo en una carpeta de la tablet',
                          ),
                        ),
                        RadioListTile<DestinoRespaldo>(
                          value: DestinoRespaldo.nube,
                          title: Text('En la nube'),
                          subtitle: Text(
                            'Enviar a Google Drive, correo o WhatsApp',
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                if (_ocupado)
                  const SizedBox(
                    width: 32,
                    height: 32,
                    child: CircularProgressIndicator(),
                  )
                else
                  FilledButton.icon(
                    onPressed: _respaldarAhora,
                    icon: const Icon(Icons.backup),
                    label: const Text('Respaldar ahora'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _seccionRecordatorio(AjustesRespaldo ajustes) {
    final tema = Theme.of(context);
    final siguiente = proximosRecordatorios(
      dia: ajustes.diaRecordatorio,
      minutos: _minutos,
      ahora: DateTime.now(),
      ultimoRespaldo: ajustes.ultimoRespaldo,
      cuantos: 1,
    ).first;
    final porJornada = ajustes.minutosRecordatorio == null;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Recordatorio semanal', style: tema.textTheme.titleMedium),
            const SizedBox(height: 12),
            Wrap(
              spacing: 16,
              runSpacing: 12,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                DropdownButton<int>(
                  value: ajustes.diaRecordatorio,
                  items: [
                    for (var d = 1; d <= 7; d++)
                      DropdownMenuItem(
                        value: d,
                        child: Text(diaSemanaNombre(d)),
                      ),
                  ],
                  onChanged: _cambiarDia,
                ),
                OutlinedButton.icon(
                  onPressed: _cambiarHora,
                  icon: const Icon(Icons.access_time),
                  label: Text(horaMinutos(_minutos)),
                ),
                if (porJornada)
                  Text(
                    _esFinDeJornada
                        ? '(fin de tu jornada)'
                        : '(hora por defecto)',
                  ),
              ],
            ),
            const SizedBox(height: 8),
            const Text(
              'Te avisaremos ese día a esa hora si no has respaldado en la semana.',
            ),
            const SizedBox(height: 8),
            Text(
              'Próximo recordatorio: ${diaSemanaNombre(siguiente.weekday)} '
              '${fechaCorta(siguiente)} a las ${hora(siguiente)}',
              style: tema.textTheme.bodyMedium,
            ),
          ],
        ),
      ),
    );
  }

  Widget _seccionImportar() {
    final tema = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Divider(height: 32),
        Row(
          children: [
            Icon(Icons.warning_amber, color: tema.colorScheme.error),
            const SizedBox(width: 8),
            Text('Importar respaldo', style: tema.textTheme.titleMedium),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          'Reemplaza TODOS los datos de esta tablet con los del archivo.',
          style: TextStyle(color: tema.colorScheme.error),
        ),
        const SizedBox(height: 12),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton(
            style: OutlinedButton.styleFrom(
              foregroundColor: tema.colorScheme.error,
            ),
            onPressed: _ocupado ? null : _importar,
            child: const Text('Importar respaldo…'),
          ),
        ),
        const Divider(height: 32),
        Row(
          children: [
            Icon(Icons.delete_forever, color: tema.colorScheme.error),
            const SizedBox(width: 8),
            Text('Borrar todos los datos', style: tema.textTheme.titleMedium),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          'Elimina clientes, citas, servicios, jornada, bloqueos, promociones '
          'y premios de esta tablet. También regresa el nombre del negocio a '
          '"Agenda Check" y los colores a los originales. No se puede deshacer.',
          style: TextStyle(color: tema.colorScheme.error),
        ),
        const SizedBox(height: 12),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: tema.colorScheme.error,
              side: BorderSide(color: tema.colorScheme.error),
            ),
            onPressed: _ocupado ? null : _borrarTodo,
            icon: const Icon(Icons.delete_forever),
            label: const Text('Borrar todos los datos…'),
          ),
        ),
        const Divider(height: 32),
        Row(
          children: [
            Icon(Icons.science_outlined, color: tema.colorScheme.error),
            const SizedBox(width: 8),
            Text('Cargar datos de ejemplo', style: tema.textTheme.titleMedium),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          'Reemplaza TODOS los datos de esta tablet con datos de ejemplo '
          'para probar la app.',
          style: TextStyle(color: tema.colorScheme.error),
        ),
        const SizedBox(height: 12),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: tema.colorScheme.error,
              side: BorderSide(color: tema.colorScheme.error),
            ),
            onPressed: _ocupado ? null : _cargarEjemplo,
            icon: const Icon(Icons.science_outlined),
            label: const Text('Cargar datos de ejemplo'),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final ajustes = _ajustes;
    return ConBarraLateral(
      datos: widget.datos,
      seccion: Seccion.respaldo,
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: !usaBarraLateral(context),
          title: const Row(
            children: [
              Hero(
                tag: 'seccion-respaldo',
                child: IconoRedondeado(
                  icono: Icons.backup,
                  tamano: 36,
                  suave: true,
                ),
              ),
              SizedBox(width: 12),
              Text('Respaldo'),
            ],
          ),
        ),
        body: ajustes == null
            ? const Padding(
                padding: EdgeInsets.all(16),
                child: EsqueletoTarjeta(alto: 160),
              )
            : Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 700),
                  child: ListView(
                    padding: const EdgeInsets.all(24),
                    children: [
                      _seccionUltimo(ajustes),
                      const SizedBox(height: 16),
                      _seccionRespaldar(ajustes),
                      const SizedBox(height: 16),
                      _seccionRecordatorio(ajustes),
                      _seccionImportar(),
                    ],
                  ),
                ),
              ),
      ),
    );
  }
}

class _DialogoBorrar extends StatefulWidget {
  const _DialogoBorrar({required this.resumen});

  final ResumenRespaldo resumen;

  @override
  State<_DialogoBorrar> createState() => _DialogoBorrarState();
}

class _DialogoBorrarState extends State<_DialogoBorrar> {
  final _controlador = TextEditingController();

  @override
  void dispose() {
    _controlador.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.resumen;
    final error = Theme.of(context).colorScheme.error;
    final habilitado = _controlador.text.trim().toUpperCase() == 'BORRAR';
    return AlertDialog(
      title: const Text('¿Borrar todos los datos?'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Se borrarán ${r.clientes} clientes, ${r.citas} citas, '
            '${r.servicios} servicios, ${r.promociones} promociones, '
            '${r.premios} premios y ${r.bloqueos} bloqueos, además de tu '
            'jornada laboral. También el nombre del negocio volverá a '
            '"Agenda Check" y los colores a los originales.',
          ),
          const SizedBox(height: 12),
          const Text('Antes se guardará una copia automática en la tablet.'),
          const SizedBox(height: 12),
          TextField(
            controller: _controlador,
            autofocus: true,
            decoration: const InputDecoration(
              labelText: 'Escribe BORRAR para confirmar',
            ),
            onChanged: (_) => setState(() {}),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: error),
          onPressed: habilitado ? () => Navigator.pop(context, true) : null,
          child: const Text('Borrar todo'),
        ),
      ],
    );
  }
}
