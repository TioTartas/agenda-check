import 'contexto_nube.dart';
import 'datos.dart';
import 'errores_datos.dart';
import 'subida_respaldo.dart';

// Sube un respaldo al negocio con la función importar_respaldo del servidor.
class SubidaNube implements DatosSubida {
  SubidaNube(this._c, {this.tiempo = tiempoSubida});
  final ContextoNube _c;
  final Duration tiempo;

  // Subir miles de citas tarda más que una escritura normal.
  static const tiempoSubida = Duration(seconds: 60);

  // Todo lo que la subida puede cambiar.
  static const tablasAfectadas = {
    'negocios',
    'ajustes',
    'servicios',
    'horarios_base',
    'bloqueos',
    'promociones',
    'clientes',
    'citas',
    'cita_servicios',
    'premios',
  };

  static const textoConteosDistintos =
      'La nube guardó una cantidad distinta de la esperada. Revisa los datos '
      'del negocio antes de volver a subir el respaldo.';

  @override
  Future<void> subir(SubidaPreparada s) async {
    if (s.hayEncimadas) throw ErrorDatos(textoCitasEncimadasSubida);
    final respuesta = await _c.escribir(tablasAfectadas, () async {
      return await _c.cliente.rpc(
        'importar_respaldo',
        params: {'p_negocio_id': _c.negocioId, 'p_datos': s.datos},
      );
    }, tiempo: tiempo);
    if (respuesta is! Map) throw ErrorDatos(textoConteosDistintos);
    for (final e in s.conteos.entries) {
      final devuelto = respuesta[e.key];
      if (devuelto is! num || devuelto.toInt() != e.value) {
        throw ErrorDatos(textoConteosDistintos);
      }
    }
  }
}
