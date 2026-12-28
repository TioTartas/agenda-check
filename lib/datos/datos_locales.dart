import 'dart:typed_data';

import 'package:flutter/foundation.dart' show ValueListenable;

import 'adjuntos_almacen.dart';
import 'adjuntos_repo.dart' as adjuntos_repo;
import 'ajustes_repo.dart' as ajustes_repo;
import 'base_de_datos.dart';
import 'bloqueos_repo.dart' as bloqueos_repo;
import 'citas_repo.dart' as citas_repo;
import 'clientes_repo.dart' as clientes_repo;
import 'datos.dart';
import 'errores_datos.dart';
import 'disponibilidad_repo.dart' as disponibilidad_repo;
import 'fidelidad_repo.dart' as fidelidad_repo;
import 'horarios_repo.dart' as horarios_repo;
import 'promociones_repo.dart' as promociones_repo;
import 'servicios_repo.dart' as servicios_repo;
import 'tablas.dart';
import 'tablero_repo.dart' as tablero_repo;

// Implementación local de [Datos]: delega en las funciones de los repos sobre
// la base de Drift.
class DatosLocales implements Datos {
  DatosLocales(this._bd)
    : clientes = _ClientesLocales(_bd),
      servicios = _ServiciosLocales(_bd),
      horarios = _HorariosLocales(_bd),
      bloqueos = _BloqueosLocales(_bd),
      promociones = _PromocionesLocales(_bd),
      ajustes = _AjustesLocales(_bd),
      logo = _LogoLocal(_bd),
      citas = _CitasLocales(_bd),
      fidelidad = _FidelidadLocal(_bd),
      tablero = _TableroLocal(_bd),
      _adjuntos = _AdjuntosLocales(_bd);

  final BaseDeDatos _bd;

  @override
  final DatosClientes clientes;
  @override
  final DatosServicios servicios;
  @override
  final DatosHorarios horarios;
  @override
  final DatosBloqueos bloqueos;
  @override
  final DatosPromociones promociones;
  @override
  final DatosAjustes ajustes;
  @override
  final DatosLogo logo;
  @override
  final DatosCitas citas;
  @override
  final DatosFidelidad fidelidad;
  @override
  final DatosTablero tablero;
  final DatosAdjuntos _adjuntos;
  @override
  DatosAdjuntos get adjuntos => _adjuntos;

  @override
  DatosSubida? get subida => null;

  @override
  BaseDeDatos get baseLocal => _bd;

  @override
  ValueListenable<ErrorDatos?> get problema => const SinProblemaDatos();

  @override
  Future<void> refrescar() => Future<void>.value();
}

class _ClientesLocales implements DatosClientes {
  _ClientesLocales(this._bd);
  final BaseDeDatos _bd;

  @override
  Stream<List<Cliente>> verClientes() => clientes_repo.verClientes(_bd);

  @override
  Future<List<Cliente>> leerClientes() => clientes_repo.leerClientes(_bd);

  @override
  Future<Cliente?> leerCliente(int id) => clientes_repo.leerCliente(_bd, id);

  @override
  Future<int> crearCliente({
    required String nombre,
    String? telefono,
    DateTime? cumpleanos,
    String? notas,
  }) => clientes_repo.crearCliente(
    _bd,
    nombre: nombre,
    telefono: telefono,
    cumpleanos: cumpleanos,
    notas: notas,
  );

  @override
  Future<void> editarCliente(
    int id, {
    required String nombre,
    String? telefono,
    DateTime? cumpleanos,
    String? notas,
  }) => clientes_repo.editarCliente(
    _bd,
    id,
    nombre: nombre,
    telefono: telefono,
    cumpleanos: cumpleanos,
    notas: notas,
  );
}

class _ServiciosLocales implements DatosServicios {
  _ServiciosLocales(this._bd);
  final BaseDeDatos _bd;

  @override
  Stream<List<Servicio>> verServiciosActivos() =>
      servicios_repo.verServiciosActivos(_bd);

  @override
  Future<List<Servicio>> leerServiciosActivos() =>
      servicios_repo.leerServiciosActivos(_bd);

  @override
  Future<int> crearServicio({
    required String nombre,
    required int duracionMinutos,
    double? precio,
  }) => servicios_repo.crearServicio(
    _bd,
    nombre: nombre,
    duracionMinutos: duracionMinutos,
    precio: precio,
  );

  @override
  Future<void> editarServicio(
    int id, {
    required String nombre,
    required int duracionMinutos,
    double? precio,
  }) => servicios_repo.editarServicio(
    _bd,
    id,
    nombre: nombre,
    duracionMinutos: duracionMinutos,
    precio: precio,
  );

  @override
  Future<void> desactivarServicio(int id) =>
      servicios_repo.desactivarServicio(_bd, id);
}

class _HorariosLocales implements DatosHorarios {
  _HorariosLocales(this._bd);
  final BaseDeDatos _bd;

  @override
  Stream<List<HorarioDia>> verHorarios() => horarios_repo.verHorarios(_bd);

  @override
  Future<HorarioDia?> leerHorarioDia(int diaSemana) =>
      horarios_repo.leerHorarioDia(_bd, diaSemana);

  @override
  Future<void> guardarHorarioDia({
    required int diaSemana,
    required bool abierto,
    required int inicioMinutos,
    required int finMinutos,
  }) => horarios_repo.guardarHorarioDia(
    _bd,
    diaSemana: diaSemana,
    abierto: abierto,
    inicioMinutos: inicioMinutos,
    finMinutos: finMinutos,
  );

  @override
  Future<void> aplicarATodosLosDias({
    required int inicioMinutos,
    required int finMinutos,
  }) => horarios_repo.aplicarATodosLosDias(
    _bd,
    inicioMinutos: inicioMinutos,
    finMinutos: finMinutos,
  );
}

class _BloqueosLocales implements DatosBloqueos {
  _BloqueosLocales(this._bd);
  final BaseDeDatos _bd;

  @override
  Future<int> crearBloqueo({
    required DateTime inicio,
    required DateTime fin,
    String? motivo,
    bool todoElDia = false,
  }) => bloqueos_repo.crearBloqueo(
    _bd,
    inicio: inicio,
    fin: fin,
    motivo: motivo,
    todoElDia: todoElDia,
  );

  @override
  Future<int> crearSerieBloqueos({
    required DateTime desde,
    required DateTime hasta,
    required Set<int> diasSemana,
    required int inicioMinutos,
    required int finMinutos,
    String? motivo,
  }) => bloqueos_repo.crearSerieBloqueos(
    _bd,
    desde: desde,
    hasta: hasta,
    diasSemana: diasSemana,
    inicioMinutos: inicioMinutos,
    finMinutos: finMinutos,
    motivo: motivo,
  );

  @override
  Future<void> borrarBloqueo(int id) => bloqueos_repo.borrarBloqueo(_bd, id);

  @override
  Future<int> borrarSerieDesde(String serieId, DateTime desde) =>
      bloqueos_repo.borrarSerieDesde(_bd, serieId, desde);

  @override
  Stream<List<Bloqueo>> verBloqueosDesde(DateTime desde) =>
      bloqueos_repo.verBloqueosDesde(_bd, desde);

  @override
  Stream<List<Bloqueo>> verBloqueosEntre(DateTime desde, DateTime hasta) =>
      bloqueos_repo.verBloqueosEntre(_bd, desde, hasta);
}

class _PromocionesLocales implements DatosPromociones {
  _PromocionesLocales(this._bd);
  final BaseDeDatos _bd;

  @override
  Stream<List<Promocion>> verPromociones({bool soloActivas = true}) =>
      promociones_repo.verPromociones(_bd, soloActivas: soloActivas);

  @override
  Future<List<Promocion>> leerPromociones({bool soloActivas = true}) =>
      verPromociones(soloActivas: soloActivas).first;

  @override
  Future<int> crearPromocion({
    required String nombre,
    required int visitasNecesarias,
    required TipoPremio tipoPremio,
    int? descuentoPorcentaje,
  }) => promociones_repo.crearPromocion(
    _bd,
    nombre: nombre,
    visitasNecesarias: visitasNecesarias,
    tipoPremio: tipoPremio,
    descuentoPorcentaje: descuentoPorcentaje,
  );

  @override
  Future<void> editarPromocion(
    int promocionId, {
    required String nombre,
    required int visitasNecesarias,
    required TipoPremio tipoPremio,
    int? descuentoPorcentaje,
  }) => promociones_repo.editarPromocion(
    _bd,
    promocionId,
    nombre: nombre,
    visitasNecesarias: visitasNecesarias,
    tipoPremio: tipoPremio,
    descuentoPorcentaje: descuentoPorcentaje,
  );

  @override
  Future<void> quitarPromocion(int promocionId) =>
      promociones_repo.quitarPromocion(_bd, promocionId);
}

class _AjustesLocales implements DatosAjustes {
  _AjustesLocales(this._bd);
  final BaseDeDatos _bd;

  @override
  Stream<ajustes_repo.AjustesNegocio> verAjustesNegocio() =>
      ajustes_repo.verAjustesNegocio(_bd);

  @override
  Future<ajustes_repo.AjustesNegocio> leerAjustesNegocio() =>
      ajustes_repo.leerAjustesNegocio(_bd);

  @override
  Future<void> guardarNombreNegocio(String nombre) =>
      ajustes_repo.guardarNombreNegocio(_bd, nombre);

  @override
  Future<void> guardarModoOscuro(bool oscuro) =>
      ajustes_repo.guardarModoOscuro(_bd, oscuro);

  @override
  Future<void> guardarColores({
    int? principal,
    int? textoClaro,
    int? textoOscuro,
  }) => ajustes_repo.guardarColores(
    _bd,
    principal: principal,
    textoClaro: textoClaro,
    textoOscuro: textoOscuro,
  );

  @override
  Future<void> restablecerApariencia() =>
      ajustes_repo.restablecerApariencia(_bd);
}

class _LogoLocal implements DatosLogo {
  _LogoLocal(this._bd);
  final BaseDeDatos _bd;

  @override
  Stream<Uint8List?> verLogoNegocio() => ajustes_repo.verLogoNegocio(_bd);

  @override
  Future<Uint8List?> leerLogoNegocio() => ajustes_repo.leerLogoNegocio(_bd);

  @override
  Future<void> guardarLogoNegocio(Uint8List png) =>
      ajustes_repo.guardarLogoNegocio(_bd, png);

  @override
  Future<void> quitarLogoNegocio() => ajustes_repo.quitarLogoNegocio(_bd);
}

class _CitasLocales implements DatosCitas {
  _CitasLocales(this._bd);
  final BaseDeDatos _bd;

  @override
  Future<int> crearCita({
    int? clienteId,
    String? invitadoNombre,
    required List<int> servicioIds,
    required DateTime inicio,
    String? notas,
    List<Uint8List> imagenes = const [],
  }) async {
    // Primero se guardan las imágenes en el almacén; si algo falla se borran.
    final almacen = almacenAdjuntos;
    final nombres = <String>[];
    try {
      for (final imagen in imagenes) {
        nombres.add(await almacen.guardar(imagen));
      }
      return await citas_repo.crearCita(
        _bd,
        clienteId: clienteId,
        invitadoNombre: invitadoNombre,
        servicioIds: servicioIds,
        inicio: inicio,
        notas: notas,
        adjuntos: nombres,
      );
    } catch (_) {
      await adjuntos_repo.borrarArchivos(almacen, nombres);
      rethrow;
    }
  }

  @override
  Future<void> reprogramarCita(int citaId, DateTime nuevoInicio) =>
      citas_repo.reprogramarCita(_bd, citaId, nuevoInicio);

  @override
  Future<Premio?> ligarCitaInvitado(int citaId, int clienteId) =>
      citas_repo.ligarCitaInvitado(_bd, citaId, clienteId);

  @override
  Future<void> cancelarCita(int citaId) => citas_repo.cancelarCita(_bd, citaId);

  @override
  Future<Premio?> marcarEstado(
    int citaId,
    EstadoCita estado, {
    bool usarPremio = false,
  }) => citas_repo.marcarEstado(_bd, citaId, estado, usarPremio: usarPremio);

  @override
  Stream<List<citas_repo.CitaDetalle>> verCitasEntre(
    DateTime desde,
    DateTime hasta,
  ) => citas_repo.verCitasEntre(_bd, desde, hasta);

  @override
  Stream<List<citas_repo.CitaDetalle>> verCitasDeCliente(int clienteId) =>
      citas_repo.verCitasDeCliente(_bd, clienteId);

  @override
  Stream<citas_repo.CitaDetalle?> verCita(int citaId) =>
      citas_repo.verCita(_bd, citaId);

  @override
  Future<List<DateTime>> horasDisponibles({
    required DateTime fecha,
    required int duracionMinutos,
    int? excluirCitaId,
  }) => disponibilidad_repo.horasDisponibles(
    _bd,
    fecha: fecha,
    duracionMinutos: duracionMinutos,
    excluirCitaId: excluirCitaId,
  );
}

class _FidelidadLocal implements DatosFidelidad {
  _FidelidadLocal(this._bd);
  final BaseDeDatos _bd;

  @override
  Stream<fidelidad_repo.ResumenFidelidad> verFidelidad(int clienteId) =>
      fidelidad_repo.verFidelidad(_bd, clienteId);

  @override
  Future<fidelidad_repo.ResumenFidelidad> leerFidelidad(int clienteId) =>
      verFidelidad(clienteId).first;

  @override
  Stream<Map<int, ({int visitas, int? meta})>> verVisitasPorCliente() =>
      fidelidad_repo.verVisitasPorCliente(_bd);

  @override
  Future<void> reiniciarContador(int clienteId) =>
      fidelidad_repo.reiniciarContador(_bd, clienteId);

  @override
  Future<void> suscribir(
    int clienteId,
    int promocionId, {
    required bool conservarVisitas,
  }) => promociones_repo.suscribir(
    _bd,
    clienteId,
    promocionId,
    conservarVisitas: conservarVisitas,
  );

  @override
  Future<void> desuscribir(int clienteId) =>
      promociones_repo.desuscribir(_bd, clienteId);

  @override
  Stream<List<Premio>> verPremios(int clienteId) =>
      promociones_repo.verPremios(_bd, clienteId);

  @override
  Future<List<Premio>> leerPremios(int clienteId) =>
      verPremios(clienteId).first;

  @override
  Stream<List<promociones_repo.PremiosDeCliente>> verPremiosPendientes() =>
      promociones_repo.verPremiosPendientes(_bd);

  @override
  Future<List<Cita>> citasParaReclamar(int clienteId) =>
      promociones_repo.citasParaReclamar(_bd, clienteId);

  @override
  Future<void> reclamarPremio(int premioId, int citaId) =>
      promociones_repo.reclamarPremio(_bd, premioId, citaId);
}

class _TableroLocal implements DatosTablero {
  _TableroLocal(this._bd);
  final BaseDeDatos _bd;

  @override
  Stream<tablero_repo.ResumenTablero> verTablero({
    DateTime Function()? reloj,
  }) => tablero_repo.verTablero(_bd, reloj: reloj);

  @override
  Future<tablero_repo.ResumenTablero> leerTablero(DateTime ahora) =>
      tablero_repo.leerTablero(_bd, ahora);
}

class _AdjuntosLocales implements DatosAdjuntos {
  _AdjuntosLocales(this._bd);
  final BaseDeDatos _bd;

  // Usa el almacén global (en pruebas se reemplaza, como hasta ahora).
  AdjuntosAlmacen get _almacen => almacenAdjuntos;

  @override
  Stream<List<CitaAdjunto>> verAdjuntos(int citaId) =>
      adjuntos_repo.verAdjuntos(_bd, citaId);

  @override
  Future<void> agregarAdjuntos(int citaId, List<Uint8List> imagenes) =>
      adjuntos_repo.agregarAdjuntos(_bd, _almacen, citaId, imagenes);

  @override
  Future<void> quitarAdjunto(int adjuntoId) =>
      adjuntos_repo.quitarAdjunto(_bd, _almacen, adjuntoId);

  @override
  Future<Uint8List> leer(CitaAdjunto a) =>
      _almacen.archivo(a.archivo).readAsBytes();
}
