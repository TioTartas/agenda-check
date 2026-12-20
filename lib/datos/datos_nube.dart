import 'dart:async';
import 'dart:io' show Directory;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:supabase_flutter/supabase_flutter.dart';

import 'avisos_cambios.dart';
import 'base_de_datos.dart';
import 'contexto_nube.dart';
import 'datos.dart';
import 'datos_locales.dart';
import 'errores_datos.dart';
import 'nube_adjuntos.dart';
import 'nube_catalogo.dart';
import 'nube_citas.dart';
import 'nube_fidelidad.dart';
import 'nube_otros.dart';
import 'nube_subida.dart';
import 'sesion.dart';

// Implementación de [Datos] sobre Supabase para un negocio.
//
// Todo es real salvo el logo, que sigue en la base local hasta la fase 27b-2.
class DatosNube implements DatosConCierre {
  DatosNube({
    required this.cliente,
    required this.negocio,
    required this.baseLocal,
    // Donde se guarda la caché de imágenes (en una subcarpeta propia).
    required Directory carpetaCache,
    bool escucharServidor = true,
    AvisosCambios? avisos,
    Duration tiempoLectura = const Duration(seconds: 20),
    Duration tiempoEscritura = const Duration(seconds: 20),
    Duration tiempoSubida = SubidaNube.tiempoSubida,
  }) : avisos = avisos ?? AvisosCambios() {
    final contexto = ContextoNube(
      cliente: cliente,
      negocioId: negocio.id,
      avisos: this.avisos,
      tiempoLectura: tiempoLectura,
      tiempoEscritura: tiempoEscritura,
    );
    final horarios = HorariosNube(contexto);
    final bloqueos = BloqueosNube(contexto);
    this.horarios = horarios;
    this.bloqueos = bloqueos;
    clientes = ClientesNube(contexto);
    servicios = ServiciosNube(contexto);
    promociones = PromocionesNube(contexto);
    ajustes = AjustesNube(contexto);
    adjuntos = AdjuntosNube(contexto, carpetaCache);
    final citasNube = CitasNube(contexto, horarios, bloqueos, adjuntos);
    citas = citasNube;
    fidelidad = FidelidadNube(contexto);
    tablero = TableroNube(contexto, horarios, bloqueos, citasNube);
    subida = SubidaNube(contexto, tiempo: tiempoSubida);
    _local = DatosLocales(baseLocal);
    if (escucharServidor) _escucharServidor();
  }

  final SupabaseClient cliente;
  final NegocioActivo negocio;
  final AvisosCambios avisos;

  @override
  final BaseDeDatos baseLocal;

  late final DatosLocales _local;
  RealtimeChannel? _canal;
  bool _yaSuscrito = false;
  bool _cerrado = false;

  @override
  late final DatosClientes clientes;
  @override
  late final DatosServicios servicios;
  @override
  late final DatosHorarios horarios;
  @override
  late final DatosBloqueos bloqueos;
  @override
  late final DatosPromociones promociones;
  @override
  late final DatosAjustes ajustes;
  @override
  late final DatosCitas citas;
  @override
  late final DatosFidelidad fidelidad;
  @override
  late final DatosTablero tablero;
  @override
  late final DatosSubida subida;

  @override
  ValueListenable<ErrorDatos?> get problema => avisos.problema;

  @override
  Future<void> refrescar() => avisos.refrescarTodo();

  // Fase 27b-2: el logo sigue en la base local.
  @override
  DatosLogo get logo => _local.logo;
  @override
  late final AdjuntosNube adjuntos;

  // Un canal por negocio. Los eventos solo avisan de la tabla que cambió (no se
  // usa su contenido): la app vuelve a leer. Un fallo de Realtime nunca rompe
  // la app: sin avisos en vivo, las escrituras propias siguen avisando.
  void _escucharServidor() {
    try {
      final canal = cliente.channel('catalogo-negocio-${negocio.id}');
      void alta(String tabla, String columna) {
        final filtro = PostgresChangeFilter(
          type: PostgresChangeFilterType.eq,
          column: columna,
          value: negocio.id,
        );
        for (final evento in [
          PostgresChangeEvent.insert,
          PostgresChangeEvent.update,
        ]) {
          canal.onPostgresChanges(
            event: evento,
            schema: 'public',
            table: tabla,
            filter: filtro,
            callback: (_) => _avisarSeguro(tabla),
          );
        }
      }

      alta('negocios', 'id');
      for (final tabla in [
        'clientes',
        'servicios',
        'horarios_base',
        'bloqueos',
        'promociones',
        'ajustes',
        'citas',
        'cita_adjuntos',
        'premios',
      ]) {
        alta(tabla, 'negocio_id');
      }
      // Los borrados no se pueden filtrar por negocio (solo traen la llave):
      // se escuchan sin filtro y únicamente donde se borra de verdad.
      for (final tabla in ['bloqueos', 'ajustes', 'premios', 'cita_adjuntos']) {
        canal.onPostgresChanges(
          event: PostgresChangeEvent.delete,
          schema: 'public',
          table: tabla,
          callback: (_) => _avisarSeguro(tabla),
        );
      }
      canal.subscribe((estado, _) {
        if (estado != RealtimeSubscribeStatus.subscribed || _cerrado) return;
        // Al suscribirse (y al reconectar) se relee todo para recuperar lo que
        // pasó sin avisos. La primera vez no se repiten las lecturas en curso.
        final primera = !_yaSuscrito;
        _yaSuscrito = true;
        unawaited(avisos.refrescarTodo(omitirEnCurso: primera));
      });
      _canal = canal;
    } catch (_) {
      // Sin avisos en vivo la app sigue funcionando.
    }
  }

  void _avisarSeguro(String tabla) {
    try {
      avisos.avisar({tabla});
    } catch (_) {}
  }

  @override
  void cerrar() {
    if (_cerrado) return;
    _cerrado = true;
    avisos.cerrar();
    unawaited(adjuntos.cerrar());
    final canal = _canal;
    _canal = null;
    if (canal != null) {
      try {
        unawaited(cliente.removeChannel(canal).then((_) {}, onError: (_) {}));
      } catch (_) {}
    }
  }
}
