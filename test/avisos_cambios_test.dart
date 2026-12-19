import 'dart:async';

import 'package:agenda_check/datos/avisos_cambios.dart';
import 'package:agenda_check/datos/errores_datos.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';

// Escucha un stream y guarda lo que llega (datos o errores).
class _Registro<T> {
  _Registro(Stream<T> flujo) {
    sub = flujo.listen(
      valores.add,
      onError: errores.add,
      onDone: () => cerrado = true,
    );
  }
  late final StreamSubscription<T> sub;
  final valores = <T>[];
  final errores = <Object>[];
  bool cerrado = false;
}

void main() {
  test('la misma clave da la misma instancia y no vuelve a consultar', () {
    fakeAsync((async) {
      final avisos = AvisosCambios();
      var lecturas = 0;
      Future<int> leer() async => ++lecturas;

      final a = avisos.ver('x', {'t'}, leer);
      final b = avisos.ver('x', {'t'}, leer);
      expect(identical(a, b), isTrue);

      final r1 = _Registro(a);
      async.flushMicrotasks();
      expect(r1.valores, [1]);

      // Un oyente nuevo recibe enseguida el último valor, sin otra consulta.
      final r2 = _Registro(avisos.ver('x', {'t'}, leer));
      async.flushMicrotasks();
      expect(r2.valores, [1]);
      expect(lecturas, 1);

      r1.sub.cancel();
      r2.sub.cancel();
      avisos.cerrar();
    });
  });

  test('al cambiar la tabla relee y agrupa avisos seguidos', () {
    fakeAsync((async) {
      final avisos = AvisosCambios();
      var lecturas = 0;
      final r = _Registro(avisos.ver('x', {'t'}, () async => ++lecturas));
      async.flushMicrotasks();
      expect(r.valores, [1]);

      avisos.avisar({'t'});
      avisos.avisar({'t'});
      async.elapse(const Duration(milliseconds: 50));
      avisos.avisar({'t'});
      async.elapse(const Duration(milliseconds: 49));
      expect(lecturas, 1);
      async.elapse(const Duration(milliseconds: 60));
      async.flushMicrotasks();
      expect(lecturas, 2);
      expect(r.valores, [1, 2]);

      // Otra tabla no hace nada.
      avisos.avisar({'otra'});
      async.elapse(const Duration(seconds: 1));
      expect(lecturas, 2);

      r.sub.cancel();
      avisos.cerrar();
    });
  });

  test('una respuesta vieja nunca pisa a una más nueva', () {
    fakeAsync((async) {
      final avisos = AvisosCambios();
      final pendientes = <Completer<String>>[];
      Future<String> leer() {
        final c = Completer<String>();
        pendientes.add(c);
        return c.future;
      }

      final r = _Registro(avisos.ver('x', {'t'}, leer));
      async.flushMicrotasks();
      expect(pendientes, hasLength(1));

      // Segunda lectura mientras la primera sigue en camino.
      avisos.avisar({'t'});
      async.elapse(const Duration(milliseconds: 200));
      expect(pendientes, hasLength(2));

      pendientes[1].complete('nueva');
      async.flushMicrotasks();
      pendientes[0].complete('vieja');
      async.flushMicrotasks();
      expect(r.valores, ['nueva']);

      r.sub.cancel();
      avisos.cerrar();
    });
  });

  test('si la lectura falla emite ErrorDatos y conserva el valor', () {
    fakeAsync((async) {
      final avisos = AvisosCambios();
      var fallar = false;
      var n = 0;
      Future<int> leer() async {
        n++;
        if (fallar) throw StateError('falla');
        return n;
      }

      final r = _Registro(avisos.ver('x', {'t'}, leer));
      async.flushMicrotasks();
      expect(r.valores, [1]);

      fallar = true;
      avisos.avisar({'t'});
      async.elapse(const Duration(milliseconds: 200));
      async.flushMicrotasks();
      expect(r.errores, hasLength(1));
      expect(r.errores.single, isA<ErrorDatos>());

      // El siguiente oyente recibe el valor anterior.
      final r2 = _Registro(avisos.ver('x', {'t'}, leer));
      async.flushMicrotasks();
      expect(r2.valores, [1]);
      expect(r2.errores, isEmpty);

      // Una lectura posterior con éxito vuelve a emitir datos.
      fallar = false;
      avisos.avisar({'t'});
      async.elapse(const Duration(milliseconds: 200));
      async.flushMicrotasks();
      expect(r.valores, [1, 3]);
      expect(r2.valores, [1, 3]);

      r.sub.cancel();
      r2.sub.cancel();
      avisos.cerrar();
    });
  });

  test(
    'sin valor y con error, un oyente nuevo recibe el error sin consultar',
    () {
      fakeAsync((async) {
        final avisos = AvisosCambios();
        var lecturas = 0;
        Future<int> leer() async {
          lecturas++;
          throw StateError('falla');
        }

        final r = _Registro(avisos.ver('x', {'t'}, leer));
        async.flushMicrotasks();
        expect(r.errores, hasLength(1));
        final r2 = _Registro(avisos.ver('x', {'t'}, leer));
        async.flushMicrotasks();
        expect(r2.errores, hasLength(1));
        expect(lecturas, 1);

        // Reintentar relee.
        var llamo = false;
        avisos.refrescarTodo().then((_) => llamo = true);
        async.flushMicrotasks();
        expect(lecturas, 2);
        expect(llamo, isTrue);

        r.sub.cancel();
        r2.sub.cancel();
        avisos.cerrar();
      });
    },
  );

  test('sin oyentes durante 30 s se descarta', () {
    fakeAsync((async) {
      final avisos = AvisosCambios();
      var lecturas = 0;
      Future<int> leer() async => ++lecturas;

      final flujo = avisos.ver('x', {'t'}, leer);
      final r = _Registro(flujo);
      async.flushMicrotasks();
      r.sub.cancel();

      // Antes de los 30 s sigue guardada.
      async.elapse(const Duration(seconds: 29));
      expect(avisos.consultasActivas, 1);
      final r2 = _Registro(avisos.ver('x', {'t'}, leer));
      async.flushMicrotasks();
      expect(r2.valores, [1]);
      expect(lecturas, 1);
      r2.sub.cancel();

      async.elapse(const Duration(seconds: 31));
      expect(avisos.consultasActivas, 0);
      final r3 = _Registro(avisos.ver('x', {'t'}, leer));
      async.flushMicrotasks();
      expect(r3.valores, [2]);

      r3.sub.cancel();
      avisos.cerrar();
    });
  });

  test('un cambio sin oyentes obliga a releer al volver', () {
    fakeAsync((async) {
      final avisos = AvisosCambios();
      var lecturas = 0;
      Future<int> leer() async => ++lecturas;
      final r = _Registro(avisos.ver('x', {'t'}, leer));
      async.flushMicrotasks();
      r.sub.cancel();

      avisos.avisar({'t'});
      async.elapse(const Duration(seconds: 1));
      expect(lecturas, 1);

      final r2 = _Registro(avisos.ver('x', {'t'}, leer));
      async.flushMicrotasks();
      // Primero el valor guardado y luego el nuevo.
      expect(r2.valores, [1, 2]);

      r2.sub.cancel();
      avisos.cerrar();
    });
  });

  test('refrescarTodo relee y puede omitir las lecturas en curso', () {
    fakeAsync((async) {
      final avisos = AvisosCambios();
      final pendientes = <Completer<int>>[];
      Future<int> leer() {
        final c = Completer<int>();
        pendientes.add(c);
        return c.future;
      }

      final r = _Registro(avisos.ver('x', {'t'}, leer));
      async.flushMicrotasks();
      expect(pendientes, hasLength(1));

      avisos.refrescarTodo(omitirEnCurso: true);
      async.flushMicrotasks();
      expect(pendientes, hasLength(1));

      pendientes[0].complete(1);
      async.flushMicrotasks();
      avisos.refrescarTodo();
      async.flushMicrotasks();
      expect(pendientes, hasLength(2));
      pendientes[1].complete(2);
      async.flushMicrotasks();
      expect(r.valores, [1, 2]);

      r.sub.cancel();
      avisos.cerrar();
    });
  });

  test('cerrar cancela temporizadores y cierra los streams', () {
    fakeAsync((async) {
      final avisos = AvisosCambios();
      final r = _Registro(avisos.ver('x', {'t'}, () async => 1));
      async.flushMicrotasks();
      avisos.avisar({'t'});
      avisos.cerrar();
      async.flushMicrotasks();
      expect(r.cerrado, isTrue);
      expect(async.pendingTimers, isEmpty);
      // Después de cerrar ya no se emite nada.
      final r2 = _Registro(avisos.ver('y', {'t'}, () async => 2));
      async.flushMicrotasks();
      expect(r2.valores, isEmpty);
      avisos.avisar({'t'});
      expect(async.pendingTimers, isEmpty);
    });
  });
}
