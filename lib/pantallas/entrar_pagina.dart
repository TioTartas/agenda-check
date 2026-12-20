import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';

import '../datos/sesion.dart';
import '../widgets/marco_acceso.dart';

// Puerta de entrada con correo y contraseña. Al entrar no navega: la puerta
// (PuertaSesion) escucha los cambios de sesión y muestra la app.
class EntrarPagina extends StatefulWidget {
  const EntrarPagina({super.key, required this.sesion});

  final ServicioSesion sesion;

  @override
  State<EntrarPagina> createState() => _EntrarPaginaState();
}

class _EntrarPaginaState extends State<EntrarPagina> {
  final _correo = TextEditingController();
  final _contrasena = TextEditingController();
  bool _ver = false;
  bool _cargando = false;
  String? _error;

  @override
  void dispose() {
    _correo.dispose();
    _contrasena.dispose();
    super.dispose();
  }

  Future<void> _entrar() async {
    if (_cargando) return;
    final correo = _correo.text.trim();
    if (correo.isEmpty || _contrasena.text.isEmpty) {
      setState(() => _error = 'Escribe tu correo y tu contraseña.');
      return;
    }
    setState(() {
      _cargando = true;
      _error = null;
    });
    try {
      await widget.sesion.entrar(correo, _contrasena.text);
      // La puerta cambia de pantalla sola; si este widget sigue aquí, se
      // restablece el botón.
      if (mounted) setState(() => _cargando = false);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _cargando = false;
        _error = e is ErrorSesion ? e.mensaje : traducirErrorSesion(e).mensaje;
      });
    }
  }

  void _olvide() {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Olvidé mi contraseña'),
        content: const Text(
          'Pide a quien te dio de alta en Agenda Check que reinicie tu '
          'contraseña. Te dará una temporal para entrar.',
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Entendido'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pagina = MarcoAcceso(
      titulo: 'Agenda Check',
      subtitulo: 'Entra con tu cuenta para ver tu agenda.',
      children: [
        CajaError(mensaje: _error),
        TextField(
          controller: _correo,
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.next,
          autofillHints: const [AutofillHints.username],
          enabled: !_cargando,
          decoration: const InputDecoration(
            labelText: 'Correo',
            prefixIcon: Icon(Icons.mail_outline),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _contrasena,
          obscureText: !_ver,
          textInputAction: TextInputAction.done,
          autofillHints: const [AutofillHints.password],
          enabled: !_cargando,
          onSubmitted: (_) => _entrar(),
          decoration: InputDecoration(
            labelText: 'Contraseña',
            prefixIcon: const Icon(Icons.lock_outline),
            suffixIcon: IconButton(
              tooltip: _ver ? 'Ocultar contraseña' : 'Mostrar contraseña',
              icon: Icon(_ver ? Icons.visibility_off : Icons.visibility),
              onPressed: () => setState(() => _ver = !_ver),
            ),
          ),
        ),
        const SizedBox(height: 20),
        BotonCarga(texto: 'Entrar', cargando: _cargando, onPressed: _entrar),
        const SizedBox(height: 8),
        TextButton(
          onPressed: _cargando ? null : _olvide,
          child: const Text('Olvidé mi contraseña'),
        ),
      ],
    );
    // Junta los dos campos en un formulario. Al quitarse esta pantalla (solo
    // pasa al entrar) el navegador ofrece guardar la contraseña.
    return kIsWeb ? AutofillGroup(child: pagina) : pagina;
  }
}
