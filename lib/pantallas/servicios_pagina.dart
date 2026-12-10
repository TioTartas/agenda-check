import 'package:drift/drift.dart' show OrderingTerm, Value;
import 'package:material_ui/material_ui.dart';

import '../datos/base_de_datos.dart';
import '../widgets/esqueleto.dart';
import '../widgets/fila_animada.dart';
import '../widgets/icono_redondeado.dart';

// Lee un precio escrito con punto o coma decimal ("150", "150.5", "150,50").
// Devuelve null si no es un número válido y no negativo.
double? leerPrecio(String texto) {
  final limpio = texto.trim();
  if (!RegExp(r'^\d+([.,]\d+)?$').hasMatch(limpio)) return null;
  return double.tryParse(limpio.replaceFirst(',', '.'));
}

// Lista de servicios activos.
class ServiciosPagina extends StatefulWidget {
  const ServiciosPagina({super.key, required this.bd});

  final BaseDeDatos bd;

  @override
  State<ServiciosPagina> createState() => _ServiciosPaginaState();
}

class _ServiciosPaginaState extends State<ServiciosPagina> {
  final _vistos = IdsVistos();
  final _animar = <Object>{};

  @override
  Widget build(BuildContext context) {
    final bd = widget.bd;
    final consulta = bd.select(bd.servicios)
      ..where((t) => t.activo.equals(true))
      ..orderBy([(t) => OrderingTerm(expression: t.nombre)]);

    return Scaffold(
      appBar: AppBar(
        title: const Row(
          children: [
            Hero(
              tag: 'seccion-servicios',
              child: IconoRedondeado(icono: Icons.spa, tamano: 36, suave: true),
            ),
            SizedBox(width: 12),
            Text('Servicios'),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => ServicioFormularioPagina(bd: bd)),
        ),
        icon: const Icon(Icons.add),
        label: const Text('Nuevo servicio'),
      ),
      body: StreamBuilder<List<Servicio>>(
        stream: consulta.watch(),
        builder: (context, snapshot) {
          if (cargando(snapshot)) return const EsqueletoLista();
          final servicios = snapshot.data ?? [];
          _animar.addAll(_vistos.registrar(servicios.map((s) => s.id)));
          if (servicios.isEmpty) {
            return const Center(
              child: Text(
                'Todavía no hay servicios. Agrega el primero con el botón de abajo.',
              ),
            );
          }
          return ListView.builder(
            itemCount: servicios.length,
            itemBuilder: (context, i) {
              final s = servicios[i];
              final precio = s.precio == null
                  ? 'Sin precio'
                  : '\$${s.precio!.toStringAsFixed(2)}';
              return FilaAnimada(
                key: ValueKey(s.id),
                animarEntrada: _animar.contains(s.id),
                child: ListTile(
                  title: Text(s.nombre),
                  subtitle: Text('${s.duracionMinutos} min · $precio'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) =>
                          ServicioFormularioPagina(bd: bd, servicio: s),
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

// Formulario para crear un servicio (si no se pasa uno) o editar uno existente.
class ServicioFormularioPagina extends StatefulWidget {
  const ServicioFormularioPagina({super.key, required this.bd, this.servicio});

  final BaseDeDatos bd;
  final Servicio? servicio;

  @override
  State<ServicioFormularioPagina> createState() =>
      _ServicioFormularioPaginaState();
}

class _ServicioFormularioPaginaState extends State<ServicioFormularioPagina> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nombre = TextEditingController(
    text: widget.servicio?.nombre ?? '',
  );
  late final TextEditingController _duracion = TextEditingController(
    text: widget.servicio?.duracionMinutos.toString() ?? '',
  );
  late final TextEditingController _precio = TextEditingController(
    text: widget.servicio?.precio?.toStringAsFixed(2) ?? '',
  );

  @override
  void dispose() {
    _nombre.dispose();
    _duracion.dispose();
    _precio.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    if (!_formKey.currentState!.validate()) return;

    final nombre = _nombre.text.trim();
    final duracion = int.parse(_duracion.text.trim());
    final precioTexto = _precio.text.trim();
    final precio = precioTexto.isEmpty ? null : leerPrecio(precioTexto);

    if (widget.servicio == null) {
      await widget.bd
          .into(widget.bd.servicios)
          .insert(
            ServiciosCompanion.insert(
              nombre: nombre,
              duracionMinutos: duracion,
              precio: Value(precio),
            ),
          );
    } else {
      await (widget.bd.update(
        widget.bd.servicios,
      )..where((t) => t.id.equals(widget.servicio!.id))).write(
        ServiciosCompanion(
          nombre: Value(nombre),
          duracionMinutos: Value(duracion),
          precio: Value(precio),
        ),
      );
    }
    if (mounted) Navigator.pop(context);
  }

  Future<void> _desactivar() async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('¿Quitar este servicio?'),
        content: const Text(
          'Ya no aparecerá en la lista. Las citas anteriores lo seguirán mostrando.',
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

    await (widget.bd.update(widget.bd.servicios)
          ..where((t) => t.id.equals(widget.servicio!.id)))
        .write(const ServiciosCompanion(activo: Value(false)));
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final editando = widget.servicio != null;
    return Scaffold(
      appBar: AppBar(
        title: Text(editando ? 'Editar servicio' : 'Nuevo servicio'),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            TextFormField(
              controller: _nombre,
              decoration: const InputDecoration(
                labelText: 'Nombre del servicio',
              ),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Escribe un nombre' : null,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _duracion,
              decoration: const InputDecoration(
                labelText: 'Duración (minutos)',
              ),
              keyboardType: TextInputType.number,
              validator: (v) {
                final n = int.tryParse(v?.trim() ?? '');
                if (n == null || n <= 0) {
                  return 'Escribe un número de minutos mayor que 0';
                }
                return null;
              },
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _precio,
              decoration: const InputDecoration(labelText: 'Precio (opcional)'),
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              validator: (v) {
                final texto = v?.trim() ?? '';
                if (texto.isEmpty) return null;
                if (leerPrecio(texto) == null) {
                  return 'Escribe un precio válido';
                }
                return null;
              },
            ),
            const SizedBox(height: 32),
            FilledButton(onPressed: _guardar, child: const Text('Guardar')),
            if (editando) ...[
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: _desactivar,
                child: const Text('Quitar servicio'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
