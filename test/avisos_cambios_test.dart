import 'dart:async';
import 'dart:io' show SocketException;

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

  test(
    'con valor previo, un fallo no llega a los oyentes y conserva el valor',
    () {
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
        // El error no se emite (borraría lo que ya se ve).
        expect(r.errores, isEmpty);
        expect(r.valores, [1]);

        // Un oyente nuevo recibe el valor conservado y, como la consulta quedó
        // marcada para releer, se intenta de nuevo (aquí vuelve a fallar).
        final r2 = _Registro(avisos.ver('x', {'t'}, leer));
        async.flushMicrotasks();
        expect(r2.valores, [1]);
        expect(r2.errores, isEmpty);
        expect(n, 3);

        // Una lectura posterior con éxito vuelve a emitir datos.
        fallar = false;
        avisos.avisar({'t'});
        async.elapse(const Duration(milliseconds: 200));
        async.flushMicrotasks();
        expect(r.valores, [1, 4]);
        expect(r2.valores, [1, 4]);

        r.sub.cancel();
        r2.sub.cancel();
        avisos.cerrar();
      });
    },
  );

  test('sin valor y con error, el oyente recibe el error y uno nuevo reintenta '
      'sin recibir el error viejo', () {
    fakeAsync((async) {
      final avisos = AvisosCambios();
      var lecturas = 0;
      var fallar = true;
      Future<int> leer() async {
        lecturas++;
        if (fallar) throw StateError('falla');
        return lecturas;
      }

      final r = _Registro(avisos.ver('x', {'t'}, leer));
      async.flushMicrotasks();
      expect(r.errores, hasLength(1));
      expect(lecturas, 1);

      // El oyente nuevo vuelve a intentar: no recibe primero el error viejo.
      fallar = false;
      final r2 = _Registro(avisos.ver('x', {'t'}, leer));
      expect(r2.errores, isEmpty);
      async.flushMicrotasks();
      expect(lecturas, 2);
      expect(r2.errores, isEmpty);
      expect(r2.valores, [2]);
      expect(r.valores, [2]);

      r.sub.cancel();
      r2.sub.cancel();
      avisos.cerrar();
    });
  });

  test(
    'un oyente nuevo que reintenta y vuelve a fallar recibe el error nuevo',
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
        final r2 = _Registro(avisos.ver('x', {'t'}, leer));
        async.flushMicrotasks();
        expect(lecturas, 2);
        expect(r2.errores, hasLength(1));

        // Reintentar (refrescarTodo) relee.
        var llamo = false;
        avisos.refrescarTodo().then((_) => llamo = true);
        async.flushMicrotasks();
        expect(lecturas, 3);
        expect(llamo, isTrue);

        r.sub.cancel();
        r2.sub.cancel();
        avisos.cerrar();
      });
    },
  );

  group('problema', () {
    test(
      'se llena con una falla de red aun con valor y se limpia al recuperarse',
      () {
        fakeAsync((async) {
          final avisos = AvisosCambios();
          Object? falla;
          var n = 0;
          Future<int> leer() async {
            n++;
            if (falla != null) throw falla;
            return n;
          }

          final avisados = <ErrorDatos?>[];
          avisos.problema.addListener(
            () => avisados.add(avisos.problema.value),
          );
          final r = _Registro(avisos.ver('x', {'t'}, leer));
          async.flushMicrotasks();
          expect(avisos.problema.value, isNull);

          falla = const SocketException('sin red');
          avisos.avisar({'t'});
          async.elapse(const Duration(milliseconds: 200));
          async.flushMicrotasks();
          expect(avisos.problema.value, isNotNull);
          expect(avisos.problema.value!.esProblemaDeRed, isTrue);
          expect(r.errores, isEmpty);

          falla = null;
          avisos.avisar({'t'});
          async.elapse(const Duration(milliseconds: 200));
          async.flushMicrotasks();
          expect(avisos.problema.value, isNull);
          expect(avisados.length, 2);
          expect(r.valores, [1, 3]);

          r.sub.cancel();
          avisos.cerrar();
        });
      },
    );

    test('también se llena si falla la primera lectura (sin valor)', () {
      fakeAsync((async) {
        final avisos = AvisosCambios();
        var falla = true;
        Future<int> leer() async {
          if (falla) throw const SocketException('sin red');
          return 7;
        }

        final r = _Registro(avisos.ver('x', {'t'}, leer));
        async.flushMicrotasks();
        expect(avisos.problema.value, isNotNull);
        expect(r.errores, hasLength(1));

        falla = false;
        avisos.refrescarTodo();
        async.flushMicrotasks();
        expect(avisos.problema.value, isNull);
        expect(r.valores, [7]);

        r.sub.cancel();
        avisos.cerrar();
      });
    });

    test('un error que no es de red no llena el problema', () {
      fakeAsync((async) {
        final avisos = AvisosCambios();
        var n = 0;
        Future<int> leer() async {
          n++;
          if (n > 1) throw ErrorDatos('x');
          return n;
        }

        final r = _Registro(avisos.ver('x', {'t'}, leer));
        async.flushMicrotasks();
        avisos.avisar({'t'});
        async.elapse(const Duration(milliseconds: 200));
        async.flushMicrotasks();
        expect(avisos.problema.value, isNull);
        expect(r.errores, isEmpty);

        r.sub.cancel();
        avisos.cerrar();
      });
    });

    test('la falla de una consulta sin oyentes deja de contar', () {
      fakeAsync((async) {
        final avisos = AvisosCambios();
        var fallar = false;
        Future<int> leer() async {
          if (fallar) throw const SocketException('sin red');
          return 1;
        }

        final r = _Registro(avisos.ver('x', {'t'}, leer));
        async.flushMicrotasks();
        fallar = true;
        avisos.avisar({'t'});
        async.elapse(const Duration(milliseconds: 200));
        async.flushMicrotasks();
        expect(avisos.problema.value, isNotNull);

        r.sub.cancel();
        async.flushMicrotasks();
        expect(avisos.problema.value, isNull);
        avisos.cerrar();
      });
    });

    test('después de cerrar no notifica', () {
      fakeAsync((async) {
        final avisos = AvisosCambios();
        final pendiente = Completer<int>();
        var primera = true;
        Future<int> leer() {
          if (primera) {
            primera = false;
            return Future.value(1);
          }
          return pendiente.future;
        }

        var avisadas = 0;
        avisos.problema.addListener(() => avisadas++);
        final r = _Registro(avisos.ver('x', {'t'}, leer));
        async.flushMicrotasks();
        avisos.avisar({'t'});
        async.elapse(const Duration(milliseconds: 200));
        avisos.cerrar();
        pendiente.completeError(const SocketException('sin red'));
        async.flushMicrotasks();
        expect(avisadas, 0);
        expect(avisos.problema.value, isNull);
        expect(r.cerrado, isTrue);
      });
    });
  });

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
