import 'package:material_ui/material_ui.dart';

import '../datos/base_de_datos.dart';
import '../datos/datos.dart';
import '../logica/texto.dart';
import '../widgets/avatar_iniciales.dart';
import '../widgets/buscador_pildora.dart';
import '../widgets/error_carga.dart';
import '../widgets/esqueleto.dart';
import '../widgets/fila_tarjeta.dart';

/// Lista con búsqueda para elegir un cliente existente. Devuelve el [Cliente]
/// elegido con `Navigator.pop`. Se usa para ligar una cita de invitado.
class ElegirClientePagina extends StatefulWidget {
  const ElegirClientePagina({super.key, required this.datos});

  final Datos datos;

  @override
  State<ElegirClientePagina> createState() => _ElegirClientePaginaState();
}

class _ElegirClientePaginaState extends State<ElegirClientePagina> {
  final _busqueda = TextEditingController();
  late Future<List<Cliente>> _clientes = widget.datos.clientes.leerClientes();

  @override
  void dispose() {
    _busqueda.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final e = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Ligar a un cliente')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
            child: Row(
              children: [
                Icon(Icons.info_outline, size: 18, color: e.onSurfaceVariant),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Solo se ligará esta cita.',
                    style: Theme.of(context).textTheme.bodyMedium
                        ?.copyWith(color: e.onSurfaceVariant),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: BuscadorPildora(
              controlador: _busqueda,
              ayuda: 'Buscar por nombre o teléfono',
              onChanged: (_) => setState(() {}),
            ),
          ),
          Expanded(
            child: FutureBuilder<List<Cliente>>(
              future: _clientes,
              builder: (context, snapshot) {
                if (cargando(snapshot)) return const EsqueletoLista(filas: 6);
                if (snapshot.hasError) {
                  return ErrorCarga(
                    error: snapshot.error!,
                    datos: widget.datos,
                    alReintentar: () => setState(
                      () => _clientes = widget.datos.clientes.leerClientes(),
                    ),
                  );
                }
                final filtradas = (snapshot.data ?? [])
                    .where(
                      (c) => coincideCliente(
                        nombre: c.nombre,
                        telefono: c.telefono,
                        busqueda: _busqueda.text,
                      ),
                    )
                    .toList();
                if (filtradas.isEmpty) {
                  return const Center(child: Text('No hay clientes.'));
                }
                return ListView.separated(
                  padding: rellenoLista(conBotonFlotante: false),
                  itemCount: filtradas.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(height: separacionFilas),
                  itemBuilder: (context, i) {
                    final c = filtradas[i];
                    return FilaTarjeta(
                      inicio: AvatarIniciales(nombre: c.nombre),
                      titulo: c.nombre,
                      subtitulo: c.telefono,
                      onTap: () => Navigator.pop(context, c),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
