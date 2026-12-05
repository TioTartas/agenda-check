import 'package:drift/drift.dart' show OrderingTerm;
import 'package:material_ui/material_ui.dart';

import '../datos/base_de_datos.dart';
import '../logica/texto.dart';
import 'clienta_detalle_pagina.dart';

// Diálogo para elegir una clienta (o crear una nueva). Devuelve null si se cierra.
Future<Clienta?> elegirClienta(BuildContext context, BaseDeDatos bd) {
  return showDialog<Clienta>(
    context: context,
    builder: (_) => _ElegirClientaDialogo(bd: bd),
  );
}

class _ElegirClientaDialogo extends StatefulWidget {
  const _ElegirClientaDialogo({required this.bd});

  final BaseDeDatos bd;

  @override
  State<_ElegirClientaDialogo> createState() => _ElegirClientaDialogoState();
}

class _ElegirClientaDialogoState extends State<_ElegirClientaDialogo> {
  late Future<List<Clienta>> _clientas = _cargar();
  String _busqueda = '';

  Future<List<Clienta>> _cargar() {
    return (widget.bd.select(
      widget.bd.clientas,
    )..orderBy([(t) => OrderingTerm(expression: t.nombre)])).get();
  }

  Future<void> _crearNueva() async {
    final id = await Navigator.push<int>(
      context,
      MaterialPageRoute(builder: (_) => ClientaDetallePagina(bd: widget.bd)),
    );
    if (id == null || !mounted) return;
    final clienta = await (widget.bd.select(
      widget.bd.clientas,
    )..where((t) => t.id.equals(id))).getSingleOrNull();
    if (!mounted) return;
    if (clienta != null) {
      Navigator.pop(context, clienta);
    } else {
      setState(() => _clientas = _cargar());
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 500, maxHeight: 600),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Elegir clienta',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 16),
              TextField(
                decoration: const InputDecoration(
                  labelText: 'Buscar por nombre o teléfono',
                  prefixIcon: Icon(Icons.search),
                ),
                onChanged: (v) => setState(() => _busqueda = v),
              ),
              const SizedBox(height: 8),
              Flexible(
                child: FutureBuilder<List<Clienta>>(
                  future: _clientas,
                  builder: (context, snapshot) {
                    final todas = snapshot.data ?? [];
                    final filtradas = todas
                        .where(
                          (c) => coincideClienta(
                            nombre: c.nombre,
                            telefono: c.telefono,
                            busqueda: _busqueda,
                          ),
                        )
                        .toList();
                    return ListView.builder(
                      shrinkWrap: true,
                      itemCount: filtradas.length + 1,
                      itemBuilder: (context, i) {
                        if (i == 0) {
                          return ListTile(
                            leading: const Icon(Icons.person_add),
                            title: const Text('Crear nueva clienta'),
                            onTap: _crearNueva,
                          );
                        }
                        final c = filtradas[i - 1];
                        return ListTile(
                          title: Text(c.nombre),
                          subtitle: c.telefono == null
                              ? null
                              : Text(c.telefono!),
                          onTap: () => Navigator.pop(context, c),
                        );
                      },
                    );
                  },
                ),
              ),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cancelar'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
