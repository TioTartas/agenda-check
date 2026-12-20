import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';

import '../datos/sesion.dart';
import '../widgets/marco_acceso.dart';

const largoMinimoContrasena = 8;

// Para que el navegador no rellene aquí la contraseña de siempre.
const _pistas = kIsWeb ? [AutofillHints.newPassword] : <String>[];

// Cambio de contraseña. Obligatorio en el primer ingreso con la contraseña
// temporal (sin forma de saltarlo: solo se puede cerrar sesión) y voluntario
// desde Ajustes (con botón para cancelar).
class EligeContrasenaPagina extends StatefulWidget {
  const EligeContrasenaPagina({
    super.key,
    required this.sesion,
    required this.obligatorio,
    this.onListo,
    this.onSalir,
  });

  final ServicioSesion sesion;
  final bool obligatorio;
  // Se llama al guardar la contraseña. Sin él, la página se cierra sola.
  final VoidCallback? onListo;
  final Future<void> Function()? onSalir;

  @override
  State<EligeContrasenaPagina> createState() => _EligeContrasenaPaginaState();
}

class _EligeContrasenaPaginaState extends State<EligeContrasenaPagina> {
  final _nueva = TextEditingController();
  final _repetir = TextEditingController();
  bool _ver = false;
  bool _cargando = false;
  String? _error;

  @override
  void dispose() {
    _nueva.dispose();
    _repetir.dispose();
    super.dispose();
  }

  String? _validar() {
    if (_nueva.text.length < largoMinimoContrasena) {
      return 'La contraseña debe tener al menos $largoMinimoContrasena '
          'caracteres.';
    }
    if (_nueva.text != _repetir.text) return 'Las contraseñas no coinciden.';
    return null;
  }

  Future<void> _guardar() async {
    if (_cargando) return;
    final problema = _validar();
    if (problema != null) {
      setState(() => _error = problema);
      return;
    }
    setState(() {
      _cargando = true;
      _error = null;
    });
    try {
      await widget.sesion.cambiarContrasena(_nueva.text);
      if (!mounted) return;
      if (widget.onListo != null) {
        widget.onListo!();
      } else {
        Navigator.of(context).pop(true);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _cargando = false;
        _error = traducirErrorSesion(e).mensaje;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !widget.obligatorio,
      child: MarcoAcceso(
        conAppBar: !widget.obligatorio,
        icono: Icons.lock_reset,
        titulo: widget.obligatorio
            ? 'Elige tu contraseña'
            : 'Cambiar contraseña',
        subtitulo: widget.obligatorio
            ? 'Entraste con una contraseña temporal. Elige una nueva para '
                  'continuar.'
            : 'Elige una contraseña nueva.',
        children: [
          CajaError(mensaje: _error),
          TextField(
            controller: _nueva,
            obscureText: !_ver,
            textInputAction: TextInputAction.next,
            autofillHints: _pistas,
            enabled: !_cargando,
            decoration: InputDecoration(
              labelText: 'Contraseña nueva',
              helperText: 'Mínimo $largoMinimoContrasena caracteres',
              prefixIcon: const Icon(Icons.lock_outline),
              suffixIcon: IconButton(
                tooltip: _ver ? 'Ocultar contraseña' : 'Mostrar contraseña',
                icon: Icon(_ver ? Icons.visibility_off : Icons.visibility),
                onPressed: () => setState(() => _ver = !_ver),
              ),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _repetir,
            obscureText: !_ver,
            textInputAction: TextInputAction.done,
            autofillHints: _pistas,
            enabled: !_cargando,
            onSubmitted: (_) => _guardar(),
            decoration: const InputDecoration(
              labelText: 'Repite la contraseña',
              prefixIcon: Icon(Icons.lock_outline),
            ),
          ),
          const SizedBox(height: 20),
          BotonCarga(
            texto: 'Guardar y entrar',
            cargando: _cargando,
            onPressed: _guardar,
          ),
          if (widget.obligatorio && widget.onSalir != null) ...[
            const SizedBox(height: 8),
            TextButton(
              onPressed: _cargando ? null : widget.onSalir,
              child: const Text('Cerrar sesión'),
            ),
          ] else if (!widget.obligatorio) ...[
            const SizedBox(height: 8),
            TextButton(
              onPressed: _cargando ? null : () => Navigator.of(context).pop(),
              child: const Text('Cancelar'),
            ),
          ],
        ],
      ),
    );
  }
}
