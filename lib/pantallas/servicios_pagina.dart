import 'package:material_ui/material_ui.dart';

import '../datos/datos.dart';
import '../datos/base_de_datos.dart';
import '../widgets/error_carga.dart';
import '../widgets/esqueleto.dart';
import '../widgets/guardado.dart';
import '../widgets/estado_vacio.dart';
import '../widgets/fila_animada.dart';
import '../widgets/fila_tarjeta.dart';
import '../widgets/hoja_inferior.dart';
import '../widgets/barra_lateral.dart';
import '../widgets/icono_redondeado.dart';
import '../widgets/mensajes.dart';

// Lee un precio escrito con punto o coma decimal ("150", "150.5", "150,50").
// Devuelve null si no es un número válido y no negativo.
double? leerPrecio(String texto) {
  final limpio = texto.trim();
  if (!RegExp(r'^\d+([.,]\d+)?$').hasMatch(limpio)) return null;
  return double.tryParse(limpio.replaceFirst(',', '.'));
}

// Lista de servicios activos.
class ServiciosPagina extends StatefulWidget {
  const ServiciosPagina({super.key, required this.datos});

  final Datos datos;

  @override
  State<ServiciosPagina> createState() => _ServiciosPaginaState();
}

class _ServiciosPaginaState extends State<ServiciosPagina> {
  final _vistos = IdsVistos();
  final _animar = <Object>{};

  Future<void> _abrirFormulario([Servicio? servicio]) async {
    final ok = await abrirHoja<bool>(
      context,
      titulo: servicio == null ? 'Nuevo servicio' : 'Editar servicio',
      contenido: (ctx) => ServicioFormulario(
        datos: widget.datos,
        servicio: servicio,
        alTerminar: () => Navigator.pop(ctx, true),
      ),
    );
    if (ok == true && mounted) mostrarMensaje(context, 'Servicio guardado.');
  }

  @override
  Widget build(BuildContext context) {
    final datos = widget.datos;
    final consulta = datos.servicios.verServiciosActivos();

    return ConBarraLateral(
      datos: widget.datos,
      seccion: Seccion.servicios,
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: !usaBarraLateral(context),
          title: const Row(
            children: [
              Hero(
                tag: 'seccion-servicios',
                child: IconoRedondeado(
                  icono: Icons.design_services,
                  tamano: 36,
                  suave: true,
                ),
              ),
              SizedBox(width: 12),
              Text('Servicios'),
            ],
          ),
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: _abrirFormulario,
          icon: const Icon(Icons.add),
          label: const Text('Nuevo servicio'),
        ),
        body: StreamBuilder<List<Servicio>>(
          stream: consulta,
          builder: (context, snapshot) {
            if (cargando(snapshot)) return const EsqueletoLista();
            if (snapshot.hasError && !snapshot.hasData) {
              return ErrorCarga(error: snapshot.error!, datos: datos);
            }
            final servicios = snapshot.data ?? [];
            _animar.addAll(_vistos.registrar(servicios.map((s) => s.id)));
            if (servicios.isEmpty) {
              return EstadoVacio(
                icono: Icons.design_services,
                titulo: 'Aún no tienes servicios',
                texto: 'Agrega los servicios que ofreces con su duración y precio.',
                accion: 'Agregar el primero',
                onAccion: _abrirFormulario,
              );
            }
            return ListView.separated(
              padding: rellenoLista(),
              separatorBuilder: (_, _) =>
                  const SizedBox(height: separacionFilas),
              itemCount: servicios.length,
              itemBuilder: (context, i) {
                final s = servicios[i];
                final precio = s.precio == null
                    ? 'Sin precio'
                    : '\$${s.precio!.toStringAsFixed(2)}';
                return FilaAnimada(
                  key: ValueKey(s.id),
                  animarEntrada: _animar.contains(s.id),
                  child: FilaTarjeta(
                    inicio: const IconoRedondeado(
                      icono: Icons.design_services,
                      tamano: 40,
                      suave: true,
                    ),
                    titulo: s.nombre,
                    subtitulo: '${s.duracionMinutos} min · $precio',
                    onTap: () => _abrirFormulario(s),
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

// Formulario (contenido de una hoja) para crear un servicio o editar uno
// existente. [alTerminar] cierra la hoja al guardar o quitar.
class ServicioFormulario extends StatefulWidget {
  const ServicioFormulario({
    super.key,
    required this.datos,
    this.servicio,
    required this.alTerminar,
  });

  final Datos datos;
  final Servicio? servicio;
  final VoidCallback alTerminar;

  @override
  State<ServicioFormulario> createState() => _ServicioFormularioState();
}

class _ServicioFormularioState extends State<ServicioFormulario>
    with GuardadoEnCurso {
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

    final ok = await guardarSeguro(() async {
      if (widget.servicio == null) {
        await widget.datos.servicios.crearServicio(
          nombre: nombre,
          duracionMinutos: duracion,
          precio: precio,
        );
      } else {
        await widget.datos.servicios.editarServicio(
          widget.servicio!.id,
          nombre: nombre,
          duracionMinutos: duracion,
          precio: precio,
        );
      }
    });
    if (ok && mounted) widget.alTerminar();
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

    final ok = await guardarSeguro(
      () => widget.datos.servicios.desactivarServicio(widget.servicio!.id),
    );
    if (ok && mounted) widget.alTerminar();
  }

  @override
  Widget build(BuildContext context) {
    final editando = widget.servicio != null;
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextFormField(
            controller: _nombre,
            onFieldSubmitted: alEnter(_guardar),
            decoration: const InputDecoration(labelText: 'Nombre del servicio'),
            validator: (v) =>
                (v == null || v.trim().isEmpty) ? 'Escribe un nombre' : null,
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _duracion,
            onFieldSubmitted: alEnter(_guardar),
            decoration: const InputDecoration(labelText: 'Duración (minutos)'),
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
            onFieldSubmitted: alEnter(_guardar),
            decoration: const InputDecoration(labelText: 'Precio (opcional)'),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            validator: (v) {
              final texto = v?.trim() ?? '';
              if (texto.isEmpty) return null;
              if (leerPrecio(texto) == null) {
                return 'Escribe un precio válido';
              }
              return null;
            },
          ),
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
              onPressed: guardando ? null : _desactivar,
              child: const Text('Quitar servicio'),
            ),
          ],
        ],
      ),
    );
  }
}
