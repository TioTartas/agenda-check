import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

import 'avisos_cambios.dart';
import 'errores_datos.dart';

// Lo que comparten las áreas de DatosNube: el cliente de Supabase, el negocio
// (todas las lecturas y escrituras se filtran por su id) y los avisos de cambios.
class ContextoNube {
  ContextoNube({
    required this.cliente,
    required this.negocioId,
    required this.avisos,
    this.tiempoLectura = const Duration(seconds: 20),
    this.tiempoEscritura = const Duration(seconds: 20),
  });

  final SupabaseClient cliente;
  final int negocioId;
  final AvisosCambios avisos;
  // Tiempo máximo sin respuesta del servidor.
  final Duration tiempoLectura;
  final Duration tiempoEscritura;

  static const textoSinRespuesta =
      'No hubo respuesta del servidor. Revisa si el cambio se guardó antes de '
      'repetirlo.';

  // PostgREST corta cada respuesta en 1000 filas.
  static const tamanoPagina = 1000;

  // Ejecuta una lectura y traduce cualquier error a [ErrorDatos]. Los
  // ArgumentError (validaciones propias y ErrorDatos) pasan tal cual. Sin
  // respuesta en [tiempoLectura] es el error de red habitual.
  Future<T> proteger<T>(Future<T> Function() accion) async {
    try {
      return await accion().timeout(tiempoLectura);
    } on ArgumentError {
      rethrow;
    } catch (e) {
      throw traducirErrorDatos(e);
    }
  }

  // Escritura protegida: si sale bien, avisa de las [tablas] afectadas. Sin
  // respuesta en [tiempoEscritura] no se sabe si se guardó: avisa igualmente
  // para que las tablas se relean y lanza un error de red.
  // [tiempo] sustituye a [tiempoEscritura] en operaciones largas.
  Future<T> escribir<T>(
    Iterable<String> tablas,
    Future<T> Function() accion, {
    Duration? tiempo,
  }) async {
    final T resultado;
    try {
      resultado = await accion().timeout(tiempo ?? tiempoEscritura);
    } on TimeoutException {
      avisos.avisar(tablas);
      throw ErrorDatos(textoSinRespuesta, esProblemaDeRed: true);
    } on ArgumentError {
      rethrow;
    } catch (e) {
      throw traducirErrorDatos(e);
    }
    avisos.avisar(tablas);
    return resultado;
  }

  // Lee todas las filas por páginas hasta agotarlas. [pagina] arma la consulta
  // (con filtro y un orden estable) y aplica el rango pedido.
  Future<List<Map<String, dynamic>>> paginar(
    PostgrestTransformBuilder<PostgrestList> Function(int desde, int hasta)
    pagina,
  ) async {
    final todas = <Map<String, dynamic>>[];
    for (var desde = 0; ; desde += tamanoPagina) {
      final lote = await pagina(desde, desde + tamanoPagina - 1);
      todas.addAll(lote);
      if (lote.length < tamanoPagina) break;
    }
    return todas;
  }

  // Actualiza una fila del negocio por id. Si no toca ninguna fila (no existe
  // o no hay permiso) lanza [ErrorDatos] con [sinFilas].
  Future<void> actualizar(
    String tabla,
    int id,
    Map<String, Object?> valores,
    String sinFilas,
  ) => escribir({tabla}, () async {
    final filas = await cliente
        .from(tabla)
        .update(valores)
        .eq('negocio_id', negocioId)
        .eq('id', id)
        .select('id');
    if (filas.isEmpty) throw ErrorDatos(sinFilas);
  });

  // Inserta una fila del negocio y devuelve su id.
  Future<int> insertar(String tabla, Map<String, Object?> valores) =>
      escribir({tabla}, () async {
        final fila = await cliente
            .from(tabla)
            .insert({...valores, 'negocio_id': negocioId})
            .select('id')
            .single();
        return (fila['id'] as num).toInt();
      });
}
