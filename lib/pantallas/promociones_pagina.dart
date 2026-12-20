import 'package:material_ui/material_ui.dart';

import '../datos/datos.dart';
import '../datos/base_de_datos.dart';
import '../datos/promociones_repo.dart';
import '../datos/tablas.dart' show TipoPremio, TipoPremioEtiqueta;
import '../widgets/error_carga.dart';
import '../widgets/esqueleto.dart';
import '../widgets/estado_vacio.dart';
import '../widgets/fila_animada.dart';
import '../widgets/fila_tarjeta.dart';
import '../widgets/guardado.dart';
import '../widgets/hoja_inferior.dart';
import '../widgets/barra_lateral.dart';
import '../widgets/icono_redondeado.dart';
import '../widgets/mensajes.dart';
import '../widgets/selector_capsula.dart';

// Lista de promociones activas del catálogo.
class PromocionesPagina extends StatefulWidget {
  const PromocionesPagina({super.key, required this.datos});

  final Datos datos;

  @override
  State<PromocionesPagina> createState() => _PromocionesPaginaState();
}

class _PromocionesPaginaState extends State<PromocionesPagina> {
  final _vistos = IdsVistos();
  final _animar = <Object>{};

  Future<void> _abrirFormulario([Promocion? promocion]) async {
    final ok = await abrirHoja<bool>(
      context,
      titulo: promocion == null ? 'Nueva promoción' : 'Editar promoción',
      contenido: (ctx) => PromocionFormulario(
        datos: widget.datos,
        promocion: promocion,
        alTerminar: () => Navigator.pop(ctx, true),
      ),
    );
    if (ok == true && mounted) mostrarMensaje(context, 'Promoción guardada.');
  }

  @override
  Widget build(BuildContext context) {
    final datos = widget.datos;
    return ConBarraLateral(
      datos: widget.datos,
      seccion: Seccion.fidelidad,
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: !usaBarraLateral(context),
          title: const Row(
            children: [
              Hero(
                tag: 'seccion-fidelidad',
                child: IconoRedondeado(
                  icono: Icons.loyalty,
                  tamano: 36,
                  suave: true,
                ),
              ),
              SizedBox(width: 12),
              Text('Fidelidad'),
            ],
          ),
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: _abrirFormulario,
          icon: const Icon(Icons.add),
          label: const Text('Nueva promoción'),
        ),
        body: StreamBuilder<List<Promocion>>(
          stream: datos.promociones.verPromociones(),
          builder: (context, snapshot) {
            if (cargando(snapshot)) return const EsqueletoLista();
            if (snapshot.hasError && !snapshot.hasData) {
              return ErrorCarga(error: snapshot.error!, datos: datos);
            }
            final promociones = snapshot.data ?? [];
            _animar.addAll(_vistos.registrar(promociones.map((p) => p.id)));
            if (promociones.isEmpty) {
              return EstadoVacio(
                icono: Icons.loyalty,
                titulo: 'Todavía no hay promociones',
                texto: 'Crea una promoción para premiar a tus clientes frecuentes.',
                accion: 'Crear la primera',
                onAccion: _abrirFormulario,
              );
            }
            return ListView.separated(
              padding: rellenoLista(),
              separatorBuilder: (_, _) =>
                  const SizedBox(height: separacionFilas),
              itemCount: promociones.length,
              itemBuilder: (context, i) {
                final p = promociones[i];
                return FilaAnimada(
                  key: ValueKey(p.id),
                  animarEntrada: _animar.contains(p.id),
                  child: FilaTarjeta(
                    inicio: const IconoRedondeado(
                      icono: Icons.loyalty,
                      tamano: 40,
                      suave: true,
                    ),
                    titulo: p.nombre,
                    subtitulo:
                        'Después de ${p.visitasNecesarias} visitas: ${descripcionPremio(p)}',
                    onTap: () => _abrirFormulario(p),
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}

// Formulario (contenido de una hoja) para crear una promoción o editar una
// existente. [alTerminar] cierra la hoja al guardar o quitar.
class PromocionFormulario extends StatefulWidget {
  const PromocionFormulario({
    super.key,
    required this.datos,
    this.promocion,
    required this.alTerminar,
  });

  final Datos datos;
  final Promocion? promocion;
  final VoidCallback alTerminar;

  @override
  State<PromocionFormulario> createState() => _PromocionFormularioState();
}

class _PromocionFormularioState extends State<PromocionFormulario>
    with GuardadoEnCurso {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nombre = TextEditingController(
    text: widget.promocion?.nombre ?? '',
  );
  late final TextEditingController _visitas = TextEditingController(
    text: widget.promocion?.visitasNecesarias.toString() ?? '',
  );
  late final TextEditingController _descuento = TextEditingController(
    text: widget.promocion?.descuentoPorcentaje?.toString() ?? '',
  );
  late TipoPremio _tipo =
      widget.promocion?.tipoPremio ?? TipoPremio.servicioGratis;
  String? _error;

  @override
  void dispose() {
    _nombre.dispose();
    _visitas.dispose();
    _descuento.dispose();
    super.dispose();
  }

  // El error se muestra dentro de la hoja.
  void _avisar(String texto) => setState(() => _error = texto);

  Future<void> _guardar() async {
    if (!_formKey.currentState!.validate()) return;

    final nombre = _nombre.text.trim();
    final visitas = int.parse(_visitas.text.trim());
    final porcentaje = _tipo == TipoPremio.descuento
        ? int.parse(_descuento.text.trim())
        : null;

    final ok = await guardarSeguro(() async {
      if (widget.promocion == null) {
        await widget.datos.promociones.crearPromocion(
          nombre: nombre,
          visitasNecesarias: visitas,
          tipoPremio: _tipo,
          descuentoPorcentaje: porcentaje,
        );
      } else {
        await widget.datos.promociones.editarPromocion(
          widget.promocion!.id,
          nombre: nombre,
          visitasNecesarias: visitas,
          tipoPremio: _tipo,
          descuentoPorcentaje: porcentaje,
        );
      }
    }, alError: _avisar);
    if (ok && mounted) widget.alTerminar();
  }

  Future<void> _quitar() async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('¿Quitar la promoción?'),
        content: const Text(
          'Ya no se ofrecerá a nuevos clientes. Los clientes que ya la tienen la conservan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Quitar'),
          ),
        ],
      ),
    );
    if (confirmar != true) return;

    final ok = await guardarSeguro(
      () => widget.datos.promociones.quitarPromocion(widget.promocion!.id),
      alError: _avisar,
    );
    if (ok && mounted) widget.alTerminar();
  }

  @override
  Widget build(BuildContext context) {
    final editando = widget.promocion != null;
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextFormField(
            controller: _nombre,
            onFieldSubmitted: alEnter(_guardar),
            decoration: const InputDecoration(labelText: 'Nombre'),
            validator: (v) =>
                (v == null || v.trim().isEmpty) ? 'Escribe un nombre' : null,
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _visitas,
            onFieldSubmitted: alEnter(_guardar),
            decoration: const InputDecoration(labelText: 'Visitas necesarias'),
            keyboardType: TextInputType.number,
            validator: (v) {
              final n = int.tryParse(v?.trim() ?? '');
              if (n == null || n < 1) {
                return 'Escribe un número entero de visitas (1 o más)';
              }
              return null;
            },
          ),
          if (editando)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                'Si cambias este número, aplica a todos los clientes con esta promoción.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          const SizedBox(height: 16),
          const Text('Premio'),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: SelectorCapsula<TipoPremio>(
              opciones: [for (final t in TipoPremio.values) (t, t.etiqueta)],
              valor: _tipo,
              onChanged: (t) => setState(() => _tipo = t),
            ),
          ),
          if (_tipo == TipoPremio.descuento) ...[
            const SizedBox(height: 16),
            TextFormField(
              controller: _descuento,
              onFieldSubmitted: alEnter(_guardar),
              decoration: const InputDecoration(labelText: '% de descuento'),
              keyboardType: TextInputType.number,
              validator: (v) {
                final n = int.tryParse(v?.trim() ?? '');
                if (n == null || n < 1 || n > 100) {
                  return 'Escribe un porcentaje entero entre 1 y 100';
                }
                return null;
              },
            ),
          ],
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(
              _error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ],
          const SizedBox(height: 24),
          FilledButton(
            onPressed: guardando ? null : _guardar,
            child: const Text('Guardar'),
          ),
          if (editando) ...[
            const SizedBox(height: 12),
            TextButton(
              style: TextButton.styleFrom(
                foregroundColor: Theme.of(context).colorScheme.error,
              ),
              onPressed: guardando ? null : _quitar,
              child: const Text('Quitar promoción'),
            ),
          ],
        ],
      ),
    );
  }
}
