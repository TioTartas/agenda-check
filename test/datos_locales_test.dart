import 'package:agenda_check/datos/base_de_datos.dart';
import 'package:agenda_check/datos/datos_locales.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late BaseDeDatos bd;
  late DatosLocales datos;

  setUp(() {
    bd = BaseDeDatos(NativeDatabase.memory());
    datos = DatosLocales(bd);
  });
  tearDown(() => bd.close());

  test('servicios activos: filtra los quitados y ordena por nombre', () async {
    await datos.servicios.crearServicio(nombre: 'Tinte', duracionMinutos: 60);
    final corte = await datos.servicios.crearServicio(
      nombre: 'Corte',
      duracionMinutos: 30,
      precio: 100,
    );
    final viejo = await datos.servicios.crearServicio(
      nombre: 'Antiguo',
      duracionMinutos: 15,
    );
    await datos.servicios.desactivarServicio(viejo);

    final lista = await datos.servicios.leerServiciosActivos();
    expect([for (final s in lista) s.nombre], ['Corte', 'Tinte']);
    expect(lista.first.id, corte);
    final flujo = await datos.servicios.verServiciosActivos().first;
    expect([for (final s in flujo) s.nombre], ['Corte', 'Tinte']);

    await datos.servicios.editarServicio(
      corte,
      nombre: 'Corte fino',
      duracionMinutos: 40,
    );
    final editado = (await datos.servicios.leerServiciosActivos()).first;
    expect(editado.nombre, 'Corte fino');
    expect(editado.duracionMinutos, 40);
    expect(editado.precio, isNull);
  });

  test('editarCliente escribe los nulos y leerClientes ordena', () async {
    final id = await datos.clientes.crearCliente(
      nombre: 'Zoe',
      telefono: '555',
      cumpleanos: DateTime(1990, 5, 1),
      notas: 'alérgica',
    );
    await datos.clientes.crearCliente(nombre: 'Ana');
    expect(
      [for (final c in await datos.clientes.leerClientes()) c.nombre],
      ['Ana', 'Zoe'],
    );

    await datos.clientes.editarCliente(id, nombre: 'Zoe M.');
    final c = await datos.clientes.leerCliente(id);
    expect(c!.nombre, 'Zoe M.');
    expect(c.telefono, isNull);
    expect(c.cumpleanos, isNull);
    expect(c.notas, isNull);
    expect(await datos.clientes.leerCliente(9999), isNull);
  });

  test('verBloqueosEntre: tocar el borde no cuenta', () async {
    final desde = DateTime(2026, 6, 10);
    final hasta = DateTime(2026, 6, 11);
    Future<void> poner(DateTime i, DateTime f) => bd
        .into(bd.bloqueos)
        .insert(
          BloqueosCompanion.insert(inicio: i, fin: f, motivo: Value('$i')),
        );
    await poner(DateTime(2026, 6, 9, 20), desde); // termina justo al inicio
    await poner(
      DateTime(2026, 6, 11),
      DateTime(2026, 6, 11, 5),
    ); // empieza al fin
    await poner(DateTime(2026, 6, 10, 12), DateTime(2026, 6, 10, 13)); // dentro
    await poner(
      DateTime(2026, 6, 9, 23),
      DateTime(2026, 6, 10, 1),
    ); // cruza inicio
    await poner(
      DateTime(2026, 6, 10, 23),
      DateTime(2026, 6, 11, 2),
    ); // cruza fin

    final lista = await datos.bloqueos.verBloqueosEntre(desde, hasta).first;
    expect(
      [for (final b in lista) b.inicio],
      [
        DateTime(2026, 6, 9, 23),
        DateTime(2026, 6, 10, 12),
        DateTime(2026, 6, 10, 23),
      ],
    );
  });

  test('leerHorarioDia devuelve el día pedido o null', () async {
    await datos.horarios.guardarHorarioDia(
      diaSemana: 3,
      abierto: true,
      inicioMinutos: 600,
      finMinutos: 900,
    );
    final h = await datos.horarios.leerHorarioDia(3);
    expect(h!.abierto, isTrue);
    expect(h.horaInicioMinutos, 600);
    expect(h.horaFinMinutos, 900);
    // El resto de los días depende de los valores iniciales de la base.
    final otro = await datos.horarios.leerHorarioDia(99);
    expect(otro, isNull);
  });

  test('baseLocal es la base con la que se creó', () {
    expect(datos.baseLocal, same(bd));
  });
}
