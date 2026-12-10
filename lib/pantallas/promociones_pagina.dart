import 'package:material_ui/material_ui.dart';

import '../datos/base_de_datos.dart';
import '../datos/promociones_repo.dart';
import '../datos/tablas.dart' show TipoPremio, TipoPremioEtiqueta;
import '../widgets/esqueleto.dart';
import '../widgets/fila_animada.dart';
import '../widgets/icono_redondeado.dart';
import '../widgets/mensajes.dart';

// Lista de promociones activas del catálogo.
class PromocionesPagina extends StatefulWidget {
  const PromocionesPagina({super.key, required this.bd});

  final BaseDeDatos bd;

  @override
  State<PromocionesPagina> createState() => _PromocionesPaginaState();
}

class _PromocionesPaginaState extends State<PromocionesPagina> {
  final _vistos = IdsVistos();
  final _animar = <Object>{};

  @override
  Widget build(BuildContext context) {
    final bd = widget.bd;
    return Scaffold(
      appBar: AppBar(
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
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => PromocionFormularioPagina(bd: bd)),
        ),
        icon: const Icon(Icons.add),
        label: const Text('Nueva promoción'),
      ),
      body: StreamBuilder<List<Promocion>>(
        stream: verPromociones(bd),
        builder: (context, snapshot) {
          if (cargando(snapshot)) return const EsqueletoLista();
          final promociones = snapshot.data ?? [];
          _animar.addAll(_vistos.registrar(promociones.map((p) => p.id)));
          if (promociones.isEmpty) {
            return const Center(
              child: Text(
                'Todavía no hay promociones. Crea la primera con el botón Nueva promoción.',
              ),
            );
          }
          return ListView.builder(
            itemCount: promociones.length,
            itemBuilder: (context, i) {
              final p = promociones[i];
              return FilaAnimada(
                key: ValueKey(p.id),
                animarEntrada: _animar.contains(p.id),
                child: ListTile(
                  title: Text(p.nombre),
                  subtitle: Text(
                    'Después de ${p.visitasNecesarias} visitas: ${descripcionPremio(p)}',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) =>
                          PromocionFormularioPagina(bd: bd, promocion: p),
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

// Formulario para crear una promoción (si no se pasa una) o editar una existente.
class PromocionFormularioPagina extends StatefulWidget {
  const PromocionFormularioPagina({
    super.key,
    required this.bd,
    this.promocion,
  });

  final BaseDeDatos bd;
  final Promocion? promocion;

  @override
  State<PromocionFormularioPagina> createState() =>
      _PromocionFormularioPaginaState();
}

class _PromocionFormularioPaginaState extends State<PromocionFormularioPagina> {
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

  @override
  void dispose() {
    _nombre.dispose();
    _visitas.dispose();
    _descuento.dispose();
    super.dispose();
  }

  void _avisar(Object e) {
    final mensaje = e is ArgumentError ? '${e.message}' : '$e';
    mostrarMensaje(context, mensaje);
  }

  Future<void> _guardar() async {
    if (!_formKey.currentState!.validate()) return;

    final nombre = _nombre.text.trim();
    final visitas = int.parse(_visitas.text.trim());
    final porcentaje = _tipo == TipoPremio.descuento
        ? int.parse(_descuento.text.trim())
        : null;

    try {
      if (widget.promocion == null) {
        await crearPromocion(
          widget.bd,
          nombre: nombre,
          visitasNecesarias: visitas,
          tipoPremio: _tipo,
          descuentoPorcentaje: porcentaje,
        );
      } else {
        await editarPromocion(
          widget.bd,
          widget.promocion!.id,
          nombre: nombre,
          visitasNecesarias: visitas,
          tipoPremio: _tipo,
          descuentoPorcentaje: porcentaje,
        );
      }
    } on ArgumentError catch (e) {
      if (mounted) _avisar(e);
      return;
    }
    if (mounted) Navigator.pop(context);
  }

  Future<void> _quitar() async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('¿Quitar la promoción?'),
        content: const Text(
          'Ya no se ofrecerá a nuevas clientas. Las clientas que ya la tienen la conservan.',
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

    try {
      await quitarPromocion(widget.bd, widget.promocion!.id);
    } on ArgumentError catch (e) {
      if (mounted) _avisar(e);
      return;
    }
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final editando = widget.promocion != null;
    return Scaffold(
      appBar: AppBar(
        title: Text(editando ? 'Editar promoción' : 'Nueva promoción'),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            TextFormField(
              controller: _nombre,
              decoration: const InputDecoration(labelText: 'Nombre'),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Escribe un nombre' : null,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _visitas,
              decoration: const InputDecoration(
                labelText: 'Visitas necesarias',
              ),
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
                  'Si cambias este número, aplica a todas las clientas con esta promoción.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            const SizedBox(height: 16),
            const Text('Premio'),
            const SizedBox(height: 8),
            SegmentedButton<TipoPremio>(
              segments: [
                for (final t in TipoPremio.values)
                  ButtonSegment(value: t, label: Text(t.etiqueta)),
              ],
              selected: {_tipo},
              onSelectionChanged: (s) => setState(() => _tipo = s.first),
            ),
            if (_tipo == TipoPremio.descuento) ...[
              const SizedBox(height: 16),
              TextFormField(
                controller: _descuento,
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
            const SizedBox(height: 32),
            FilledButton(onPressed: _guardar, child: const Text('Guardar')),
            if (editando) ...[
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: _quitar,
                child: const Text('Quitar promoción'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
