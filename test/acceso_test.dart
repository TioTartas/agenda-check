import 'package:agenda_check/datos/datos_locales.dart';
import 'package:agenda_check/datos/base_de_datos.dart';
import 'package:agenda_check/datos/sesion.dart';
import 'package:agenda_check/main.dart';
import 'package:agenda_check/pantallas/puerta_sesion.dart';
import 'package:agenda_check/widgets/sesion_scope.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthApiException;

import 'sesion_falsa.dart';

Future<void> _esperar(WidgetTester tester) async {
  await tester.runAsync(
    () => Future.delayed(const Duration(milliseconds: 300)),
  );
  await tester.pump(const Duration(seconds: 1));
  await tester.pump(const Duration(seconds: 1));
}

Future<void> _tocar(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pump();
  await tester.tap(f);
  await tester.pump(const Duration(milliseconds: 400));
}

Future<void> _escribir(WidgetTester tester, String etiqueta, String t) async {
  final f = find.widgetWithText(TextField, etiqueta);
  await tester.ensureVisible(f);
  await tester.enterText(f, t);
  await tester.pump();
}

Future<ControlSesion> _montarPuerta(
  WidgetTester tester,
  SesionFalsa sesion,
) async {
  final control = ControlSesion(sesion);
  await tester.pumpWidget(
    MaterialApp(
      home: PuertaSesion(
        control: control,
        construirApp: (_, n) => Text('APP ${n.nombre}'),
      ),
    ),
  );
  await _esperar(tester);
  return control;
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  void tablet(WidgetTester tester) {
    tester.view.physicalSize = const Size(1152, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  group('Entrar', () {
    testWidgets('entra con éxito y muestra la app', (tester) async {
      tablet(tester);
      final sesion = SesionFalsa(negocios: [negocioA]);
      await _montarPuerta(tester, sesion);
      expect(find.text('Entrar'), findsOneWidget);

      await _escribir(tester, 'Correo', 'ana@ejemplo.com');
      await _escribir(tester, 'Contraseña', 'secreta123');
      await _tocar(tester, find.widgetWithText(FilledButton, 'Entrar'));
      await _esperar(tester);

      expect(sesion.llamadas, contains('entrar:ana@ejemplo.com:secreta123'));
      expect(find.text('APP Negocio A'), findsOneWidget);
    });

    testWidgets('con error muestra el mensaje y se puede reintentar', (
      tester,
    ) async {
      tablet(tester);
      final sesion = SesionFalsa()
        ..errorEntrar = const ErrorSesion(
          TipoErrorSesion.credenciales,
          'El correo o la contraseña son incorrectos.',
        );
      await _montarPuerta(tester, sesion);
      await _escribir(tester, 'Correo', 'ana@ejemplo.com');
      await _escribir(tester, 'Contraseña', 'mala');
      await _tocar(tester, find.widgetWithText(FilledButton, 'Entrar'));
      await _esperar(tester);

      expect(
        find.text('El correo o la contraseña son incorrectos.'),
        findsOneWidget,
      );
      expect(
        tester
            .widget<FilledButton>(find.widgetWithText(FilledButton, 'Entrar'))
            .onPressed,
        isNotNull,
      );
    });

    testWidgets('sin escribir nada pide correo y contraseña', (tester) async {
      tablet(tester);
      final sesion = SesionFalsa();
      await _montarPuerta(tester, sesion);
      await _tocar(tester, find.widgetWithText(FilledButton, 'Entrar'));
      expect(find.text('Escribe tu correo y tu contraseña.'), findsOneWidget);
      expect(sesion.llamadas, isEmpty);
    });

    testWidgets('mostrar y ocultar la contraseña', (tester) async {
      tablet(tester);
      await _montarPuerta(tester, SesionFalsa());
      TextField campo() => tester.widget<TextField>(
        find.widgetWithText(TextField, 'Contraseña'),
      );
      expect(campo().obscureText, isTrue);
      await _tocar(tester, find.byIcon(Icons.visibility));
      expect(campo().obscureText, isFalse);
    });
  });

  group('Contraseña', () {
    final guardar = find.widgetWithText(FilledButton, 'Guardar y entrar');

    testWidgets('primer ingreso con temporal: pantalla obligatoria y entra', (
      tester,
    ) async {
      tablet(tester);
      final sesion = SesionFalsa(negocios: [negocioA], debeCambiar: true);
      await _montarPuerta(tester, sesion);
      await _escribir(tester, 'Correo', 'ana@ejemplo.com');
      await _escribir(tester, 'Contraseña', 'temporal1');
      await _tocar(tester, find.widgetWithText(FilledButton, 'Entrar'));
      await _esperar(tester);

      expect(find.text('Elige tu contraseña'), findsOneWidget);
      expect(
        find.text(
          'Entraste con una contraseña temporal. Elige una nueva para '
          'continuar.',
        ),
        findsOneWidget,
      );
      // No se carga el negocio ni se puede saltar: solo cerrar sesión.
      expect(sesion.llamadas, isNot(contains('negocios')));
      expect(find.text('Cancelar'), findsNothing);
      expect(find.text('Cerrar sesión'), findsOneWidget);

      await _escribir(tester, 'Contraseña nueva', 'definitiva1');
      await _escribir(tester, 'Repite la contraseña', 'definitiva1');
      await _tocar(tester, guardar);
      await _esperar(tester);
      expect(sesion.llamadas, contains('cambiar:definitiva1'));
      expect(find.text('APP Negocio A'), findsOneWidget);
    });

    testWidgets('con sesión guardada y temporal pendiente abre la pantalla', (
      tester,
    ) async {
      tablet(tester);
      final sesion = SesionFalsa(
        usuario: usuarioPrueba,
        negocios: [negocioA],
        debeCambiar: true,
      );
      await _montarPuerta(tester, sesion);
      expect(find.text('Elige tu contraseña'), findsOneWidget);
      await _tocar(tester, find.text('Cerrar sesión'));
      await _esperar(tester);
      expect(find.widgetWithText(FilledButton, 'Entrar'), findsOneWidget);
    });

    testWidgets('validaciones: 8 o más caracteres y que coincidan', (
      tester,
    ) async {
      tablet(tester);
      final sesion = SesionFalsa(usuario: usuarioPrueba, debeCambiar: true);
      await _montarPuerta(tester, sesion);

      await _escribir(tester, 'Contraseña nueva', 'corta');
      await _escribir(tester, 'Repite la contraseña', 'corta');
      await _tocar(tester, guardar);
      expect(find.textContaining('al menos 8 caracteres'), findsOneWidget);

      await _escribir(tester, 'Contraseña nueva', 'larga1234');
      await _escribir(tester, 'Repite la contraseña', 'otra12345');
      await _tocar(tester, guardar);
      expect(find.text('Las contraseñas no coinciden.'), findsOneWidget);
      expect(sesion.llamadas, isNot(contains(startsWith('cambiar'))));
    });

    testWidgets('contraseña igual a la temporal muestra el aviso', (
      tester,
    ) async {
      tablet(tester);
      final sesion = SesionFalsa(usuario: usuarioPrueba, debeCambiar: true)
        ..errorContrasena = traducirErrorSesion(
          const AuthApiException(
            'New password should be different from the old password.',
            statusCode: '422',
            code: 'same_password',
          ),
        );
      await _montarPuerta(tester, sesion);
      await _escribir(tester, 'Contraseña nueva', 'temporal1');
      await _escribir(tester, 'Repite la contraseña', 'temporal1');
      await _tocar(tester, guardar);
      await _esperar(tester);
      expect(
        find.text('La contraseña nueva debe ser distinta de la temporal.'),
        findsOneWidget,
      );
      expect(find.text('Elige tu contraseña'), findsOneWidget);
    });

    testWidgets('Olvidé mi contraseña muestra el aviso', (tester) async {
      tablet(tester);
      final sesion = SesionFalsa();
      await _montarPuerta(tester, sesion);
      expect(find.text('Tengo un código de invitación'), findsNothing);
      await _tocar(tester, find.text('Olvidé mi contraseña'));
      expect(
        find.text(
          'Pide a quien te dio de alta en Agenda Check que reinicie tu '
          'contraseña. Te dará una temporal para entrar.',
        ),
        findsOneWidget,
      );
      await _tocar(tester, find.text('Entendido'));
      expect(find.text('Entendido'), findsNothing);
    });
  });

  group('Puerta', () {
    testWidgets('sin sesión muestra Entrar', (tester) async {
      await _montarPuerta(tester, SesionFalsa());
      expect(find.text('Agenda Check'), findsOneWidget);
      expect(find.widgetWithText(FilledButton, 'Entrar'), findsOneWidget);
    });

    testWidgets('0 negocios: Sin negocio, y se puede salir', (tester) async {
      final sesion = SesionFalsa(usuario: usuarioPrueba);
      await _montarPuerta(tester, sesion);
      expect(
        find.text('Tu cuenta todavía no tiene un negocio'),
        findsOneWidget,
      );
      await _tocar(tester, find.text('Cerrar sesión'));
      await _esperar(tester);
      expect(sesion.llamadas, contains('salir'));
      expect(find.widgetWithText(FilledButton, 'Entrar'), findsOneWidget);
    });

    testWidgets('1 negocio entra directo y lo recuerda', (tester) async {
      final sesion = SesionFalsa(usuario: usuarioPrueba, negocios: [negocioA]);
      final control = await _montarPuerta(tester, sesion);
      expect(find.text('APP Negocio A'), findsOneWidget);
      expect(control.negocio, negocioA);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(claveNegocioGuardado), contains('Negocio A'));
    });

    testWidgets('varios negocios: elegir y entrar', (tester) async {
      final sesion = SesionFalsa(
        usuario: usuarioPrueba,
        negocios: [negocioA, negocioB],
      );
      final control = await _montarPuerta(tester, sesion);
      expect(find.text('Elige un negocio'), findsOneWidget);
      await _tocar(tester, find.text('Negocio B'));
      await _esperar(tester);
      expect(find.text('APP Negocio B'), findsOneWidget);
      expect(control.negocio, negocioB);
    });

    testWidgets('varios negocios: marca el último elegido', (tester) async {
      SharedPreferences.setMockInitialValues({
        claveNegocioGuardado:
            '{"usuarioId":"u1","negocio":{"id":2,"nombre":"Negocio B",'
            '"zonaHoraria":"UTC","rol":"empleado"}}',
      });
      final sesion = SesionFalsa(
        usuario: usuarioPrueba,
        negocios: [negocioA, negocioB],
      );
      await _montarPuerta(tester, sesion);
      expect(find.text('Último que usaste'), findsOneWidget);
    });

    testWidgets('sin red con negocio guardado entra igual', (tester) async {
      SharedPreferences.setMockInitialValues({
        claveNegocioGuardado:
            '{"usuarioId":"u1","negocio":{"id":2,"nombre":"Negocio B",'
            '"zonaHoraria":"UTC","rol":"empleado"}}',
      });
      final sesion = SesionFalsa(
        usuario: usuarioPrueba,
        errorNegocios: const ErrorSesion(
          TipoErrorSesion.sinConexion,
          'Sin conexión a internet.',
        ),
      );
      await _montarPuerta(tester, sesion);
      expect(find.text('APP Negocio B'), findsOneWidget);
    });

    testWidgets('sin red y sin negocio guardado: Sin conexión y Reintentar', (
      tester,
    ) async {
      final sesion = SesionFalsa(
        usuario: usuarioPrueba,
        errorNegocios: const ErrorSesion(
          TipoErrorSesion.sinConexion,
          'Sin conexión a internet.',
        ),
      );
      await _montarPuerta(tester, sesion);
      expect(find.text('Sin conexión'), findsOneWidget);

      sesion
        ..errorNegocios = null
        ..negocios = [negocioA];
      await _tocar(tester, find.text('Reintentar'));
      await _esperar(tester);
      expect(find.text('APP Negocio A'), findsOneWidget);
    });

    testWidgets('el negocio guardado de otro usuario no se usa', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({
        claveNegocioGuardado:
            '{"usuarioId":"otro","negocio":{"id":2,"nombre":"Negocio B",'
            '"zonaHoraria":"UTC","rol":"empleado"}}',
      });
      final sesion = SesionFalsa(
        usuario: usuarioPrueba,
        errorNegocios: const ErrorSesion(
          TipoErrorSesion.sinConexion,
          'Sin conexión a internet.',
        ),
      );
      await _montarPuerta(tester, sesion);
      expect(find.text('Sin conexión'), findsOneWidget);
    });
  });

  testWidgets('Ajustes muestra la cuenta y cierra sesión con confirmación', (
    tester,
  ) async {
    tablet(tester);
    final sesion = SesionFalsa(usuario: usuarioPrueba, negocios: [negocioA]);
    final bd = (await tester.runAsync(
      () async => BaseDeDatos(NativeDatabase.memory()),
    ))!;
    await tester.pumpWidget(
      AgendaCheckApp(datos: DatosLocales(bd), control: ControlSesion(sesion)),
    );
    await _esperar(tester);

    await tester.tap(find.byIcon(Icons.settings));
    await tester.pump(const Duration(seconds: 1));
    await _esperar(tester);
    expect(find.text('Cuenta'), findsOneWidget);
    expect(find.text('ana@ejemplo.com'), findsOneWidget);
    expect(find.text('Negocio A'), findsOneWidget);

    // Cambiar contraseña: voluntario, se puede cancelar.
    await _tocar(
      tester,
      find.widgetWithText(OutlinedButton, 'Cambiar contraseña'),
    );
    await _esperar(tester);
    expect(find.text('Elige una contraseña nueva.'), findsOneWidget);
    await _tocar(tester, find.text('Cancelar'));
    await _esperar(tester);
    expect(find.text('Elige una contraseña nueva.'), findsNothing);
    expect(find.text('Cuenta'), findsOneWidget);
    expect(sesion.llamadas, isNot(contains(startsWith('cambiar'))));

    // Cancelar no cierra la sesión.
    await _tocar(tester, find.widgetWithText(OutlinedButton, 'Cerrar sesión'));
    expect(find.text('¿Cerrar sesión?'), findsOneWidget);
    await _tocar(tester, find.text('Cancelar'));
    expect(sesion.llamadas, isNot(contains('salir')));

    await _tocar(tester, find.widgetWithText(OutlinedButton, 'Cerrar sesión'));
    await _tocar(tester, find.widgetWithText(FilledButton, 'Cerrar sesión'));
    await _esperar(tester);
    expect(sesion.llamadas, contains('salir'));
    expect(find.widgetWithText(FilledButton, 'Entrar'), findsOneWidget);
    expect(find.text('Ajustes'), findsNothing);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
    await tester.runAsync(() => bd.close());
  });
}
