import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../datos/ajustes_respaldo.dart';
import '../datos/base_de_datos.dart';
import '../datos/datos.dart';
import '../datos/respaldo_repo.dart';

// Borrado de todos los datos de la tablet. Es una salida de emergencia
// escondida (toque largo en el título de Ajustes).
// PENDIENTE: eliminar este archivo y su acceso cuando el negocio real ya esté
// en la nube.

/// Guarda una copia automática; recibe el prefijo del archivo.
typedef CopiaAutomatica = Future<void> Function(String prefijo);

String _dos(int n) => n.toString().padLeft(2, '0');

/// Fecha y hora para nombres de archivo: "2026-12-19_1548".
String marcaArchivo(DateTime d) =>
    '${d.year}-${_dos(d.month)}-${_dos(d.day)}_${_dos(d.hour)}${_dos(d.minute)}';

/// Guarda el respaldo de [bd] en la carpeta de documentos de la app.
Future<void> guardarCopiaAutomatica(BaseDeDatos bd, String prefijo) async {
  final ahora = DateTime.now();
  final info = await PackageInfo.fromPlatform();
  final texto = respaldoATexto(
    await exportarRespaldo(
      bd,
      versionApp: '${info.version}+${info.buildNumber}',
      ahora: ahora,
    ),
  );
  final docs = await getApplicationDocumentsDirectory();
  final carpeta = Directory(p.join(docs.path, 'respaldos_automaticos'));
  await carpeta.create(recursive: true);
  await File(p.join(carpeta.path, '${prefijo}_${marcaArchivo(ahora)}.json'))
      .writeAsString(texto, flush: true);
}

/// Pide confirmación y borra los datos guardados en la tablet (nunca los de la
/// nube), con una copia automática antes. Devuelve si se borraron; lanza si
/// algo falla.
Future<bool> borrarDatosDeLaTablet(
  BuildContext context,
  Datos datos, {
  CopiaAutomatica? copiaAutomatica,
}) async {
  final bd = datos.baseLocal;
  final resumen = await resumenActual(bd);
  if (!context.mounted) return false;
  final confirmado = await showDialog<bool>(
    context: context,
    builder: (context) =>
        _DialogoBorrar(resumen: resumen, enNube: datos.enNube),
  );
  if (confirmado != true) return false;
  await (copiaAutomatica?.call('antes_de_borrar') ??
      guardarCopiaAutomatica(bd, 'antes_de_borrar'));
  await borrarTodosLosDatos(bd);
  if (!datos.enNube) await reprogramarRecordatorio(bd);
  return true;
}

class _DialogoBorrar extends StatefulWidget {
  const _DialogoBorrar({required this.resumen, required this.enNube});

  final ResumenRespaldo resumen;
  final bool enNube;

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
    final alcance = widget.enNube
        ? 'Son los datos guardados en esta tablet; los de la nube no se tocan.'
        : 'También el nombre del negocio volverá a "Agenda Check" y los '
              'colores a los originales.';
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
            'jornada laboral. $alcance',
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
