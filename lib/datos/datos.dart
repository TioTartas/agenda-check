import 'dart:typed_data';

import 'package:flutter/foundation.dart' show ValueListenable;

import 'ajustes_repo.dart' show AjustesNegocio;
import 'base_de_datos.dart';
import 'citas_repo.dart' show CitaDetalle;
import 'errores_datos.dart' show ErrorDatos;
import 'fidelidad_repo.dart' show ResumenFidelidad;
import 'promociones_repo.dart' show PremiosDeCliente;
import 'subida_respaldo.dart' show SubidaPreparada;
import 'tablas.dart';
import 'tablero_repo.dart' show ResumenTablero;

// Acceso a los datos que usan las pantallas. Cada área es una interfaz con los
// mismos nombres y parámetros que las funciones de los repos; hoy la
// implementación es local (DatosLocales, sobre Drift).
abstract class Datos {
  DatosClientes get clientes;
  DatosServicios get servicios;
  DatosHorarios get horarios;
  DatosBloqueos get bloqueos;
  DatosPromociones get promociones;
  DatosAjustes get ajustes;
  DatosLogo get logo;
  DatosCitas get citas;
  DatosFidelidad get fidelidad;
  DatosTablero get tablero;
  // Imágenes de las citas. Null si no están disponibles (nube, hasta la fase 27).
  DatosAdjuntos get adjuntos;

  // Subida de un respaldo a la nube. Null con datos locales.
  DatosSubida? get subida;

  // Base local de Drift. Solo para respaldo, importación y recordatorio
  // (funciones que trabajan sobre la base completa); las pantallas no deben
  // usarla para leer o escribir datos de negocio.
  BaseDeDatos get baseLocal;

  // Problema de conexión vivo (una lectura falló por la red y aún no se
  // recupera), o null. Con datos locales es siempre null.
  ValueListenable<ErrorDatos?> get problema;

  // Vuelve a leer lo que se está viendo (Reintentar). Local: no hace nada.
  Future<void> refrescar();
}

// Problema constante para los datos locales: nunca hay.
class SinProblemaDatos implements ValueListenable<ErrorDatos?> {
  const SinProblemaDatos();

  @override
  ErrorDatos? get value => null;

  @override
  void addListener(void Function() listener) {}

  @override
  void removeListener(void Function() listener) {}
}

// Datos que guardan recursos (como la conexión en vivo con el servidor) y
// deben cerrarse al dejar de usarse.
abstract interface class DatosConCierre implements Datos {
  void cerrar();
}

abstract class DatosClientes {
  // Ordenados por nombre.
  Stream<List<Cliente>> verClientes();
  Future<List<Cliente>> leerClientes();
  Future<Cliente?> leerCliente(int id);
  Future<int> crearCliente({
    required String nombre,
    String? telefono,
    DateTime? cumpleanos,
    String? notas,
  });
  // Los valores nulos se escriben: borran el campo.
  Future<void> editarCliente(
    int id, {
    required String nombre,
    String? telefono,
    DateTime? cumpleanos,
    String? notas,
  });
}

abstract class DatosServicios {
  // Solo los activos, ordenados por nombre.
  Stream<List<Servicio>> verServiciosActivos();
  Future<List<Servicio>> leerServiciosActivos();
  Future<int> crearServicio({
    required String nombre,
    required int duracionMinutos,
    double? precio,
  });
  Future<void> editarServicio(
    int id, {
    required String nombre,
    required int duracionMinutos,
    double? precio,
  });
  Future<void> desactivarServicio(int id);
}

abstract class DatosHorarios {
  Stream<List<HorarioDia>> verHorarios();
  Future<HorarioDia?> leerHorarioDia(int diaSemana);
  Future<void> guardarHorarioDia({
    required int diaSemana,
    required bool abierto,
    required int inicioMinutos,
    required int finMinutos,
  });
  Future<void> aplicarATodosLosDias({
    required int inicioMinutos,
    required int finMinutos,
  });
}

abstract class DatosBloqueos {
  Future<int> crearBloqueo({
    required DateTime inicio,
    required DateTime fin,
    String? motivo,
    bool todoElDia = false,
  });
  Future<int> crearSerieBloqueos({
    required DateTime desde,
    required DateTime hasta,
    required Set<int> diasSemana,
    required int inicioMinutos,
    required int finMinutos,
    String? motivo,
  });
  Future<void> borrarBloqueo(int id);
  Future<int> borrarSerieDesde(String serieId, DateTime desde);
  Stream<List<Bloqueo>> verBloqueosDesde(DateTime desde);
  // Los que se cruzan con [desde, hasta); tocar el borde no cuenta.
  Stream<List<Bloqueo>> verBloqueosEntre(DateTime desde, DateTime hasta);
}

abstract class DatosPromociones {
  Stream<List<Promocion>> verPromociones({bool soloActivas = true});
  // Lectura fresca al servidor (no el último valor guardado de verPromociones).
  Future<List<Promocion>> leerPromociones({bool soloActivas = true});
  Future<int> crearPromocion({
    required String nombre,
    required int visitasNecesarias,
    required TipoPremio tipoPremio,
    int? descuentoPorcentaje,
  });
  Future<void> editarPromocion(
    int promocionId, {
    required String nombre,
    required int visitasNecesarias,
    required TipoPremio tipoPremio,
    int? descuentoPorcentaje,
  });
  Future<void> quitarPromocion(int promocionId);
}

abstract class DatosAjustes {
  Stream<AjustesNegocio> verAjustesNegocio();
  Future<AjustesNegocio> leerAjustesNegocio();
  Future<void> guardarNombreNegocio(String nombre);
  Future<void> guardarModoOscuro(bool oscuro);
  Future<void> guardarColores({
    int? principal,
    int? textoClaro,
    int? textoOscuro,
  });
  Future<void> restablecerApariencia();
}

abstract class DatosLogo {
  Stream<Uint8List?> verLogoNegocio();
  Future<Uint8List?> leerLogoNegocio();
  Future<void> guardarLogoNegocio(Uint8List png);
  Future<void> quitarLogoNegocio();
}

abstract class DatosCitas {
  // [imagenes] son los bytes de cada foto. Si la cita se guarda pero no
  // todas sus imágenes, lanza [ErrorImagenesCita].
  Future<int> crearCita({
    int? clienteId,
    String? invitadoNombre,
    required List<int> servicioIds,
    required DateTime inicio,
    String? notas,
    List<Uint8List> imagenes = const [],
  });
  // Cita de invitado: sin [clienteId] y con [invitadoNombre] (uno de los dos).
  Future<void> reprogramarCita(int citaId, DateTime nuevoInicio);
  Future<void> cancelarCita(int citaId);
  Future<Premio?> marcarEstado(
    int citaId,
    EstadoCita estado, {
    bool usarPremio = false,
  });
  // Liga una cita de invitado completada a un cliente (solo esa cita).
  Future<Premio?> ligarCitaInvitado(int citaId, int clienteId);
  Stream<List<CitaDetalle>> verCitasEntre(DateTime desde, DateTime hasta);
  Stream<List<CitaDetalle>> verCitasDeCliente(int clienteId);
  Stream<CitaDetalle?> verCita(int citaId);
  // Horas en que puede empezar un servicio de [duracionMinutos] en [fecha].
  Future<List<DateTime>> horasDisponibles({
    required DateTime fecha,
    required int duracionMinutos,
    int? excluirCitaId,
  });
}

abstract class DatosFidelidad {
  Stream<ResumenFidelidad> verFidelidad(int clienteId);
  // Lectura fresca (no el último valor guardado de verFidelidad).
  Future<ResumenFidelidad> leerFidelidad(int clienteId);
  Stream<Map<int, ({int visitas, int? meta})>> verVisitasPorCliente();
  Future<void> reiniciarContador(int clienteId);
  Future<void> suscribir(
    int clienteId,
    int promocionId, {
    required bool conservarVisitas,
  });
  Future<void> desuscribir(int clienteId);
  // Premios.
  Stream<List<Premio>> verPremios(int clienteId);
  Future<List<Premio>> leerPremios(int clienteId);
  Stream<List<PremiosDeCliente>> verPremiosPendientes();
  Future<List<Cita>> citasParaReclamar(int clienteId);
  Future<void> reclamarPremio(int premioId, int citaId);
}

abstract class DatosTablero {
  Stream<ResumenTablero> verTablero({DateTime Function()? reloj});
  Future<ResumenTablero> leerTablero(DateTime ahora);
}

abstract class DatosSubida {
  // Sube el respaldo a un negocio vacío de la nube. Si no se pudo, lanza un
  // ErrorDatos con el mensaje en español y no se guarda nada.
  Future<void> subir(SubidaPreparada s);
}

abstract class DatosAdjuntos {
  Stream<List<CitaAdjunto>> verAdjuntos(int citaId);
  Future<void> agregarAdjuntos(int citaId, List<Uint8List> imagenes);
  Future<void> quitarAdjunto(int adjuntoId);
  // Los bytes de la imagen; en la nube la baja si hace falta.
  Future<Uint8List> leer(CitaAdjunto a);
}

// En modo nube no hay respaldo ni recordatorio locales: solo verían la base de
// la tablet, no los datos del negocio.
extension ModoDatos on Datos {
  bool get enNube => this is DatosConCierre;
}
