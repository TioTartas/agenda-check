import 'package:drift/drift.dart' show OrderingTerm;
import 'package:material_ui/material_ui.dart';

import '../datos/base_de_datos.dart';
import '../datos/fidelidad_repo.dart';
import '../logica/texto.dart';
import '../widgets/esqueleto.dart';
import '../widgets/fila_animada.dart';
import '../widgets/icono_redondeado.dart';
import 'clienta_detalle_pagina.dart';

// Lista de clientas ordenada por nombre, con buscador.
class ClientasPagina extends StatefulWidget {
  const ClientasPagina({super.key, required this.bd});

  final BaseDeDatos bd;

  @override
  State<ClientasPagina> createState() => _ClientasPaginaState();
}

class _ClientasPaginaState extends State<ClientasPagina> {
  final _controlador = TextEditingController();
  String _busqueda = '';
  final _vistos = IdsVistos();
  final _animar = <Object>{};

  @override
  void dispose() {
    _controlador.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bd = widget.bd;
    final consulta = bd.select(bd.clientas)
      ..orderBy([(t) => OrderingTerm(expression: t.nombre)]);

    return Scaffold(
      appBar: AppBar(
        title: const Row(
          children: [
            Hero(
              tag: 'seccion-clientas',
              child: IconoRedondeado(
                icono: Icons.people,
                tamano: 36,
                suave: true,
              ),
            ),
            SizedBox(width: 12),
            Text('Clientas'),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => ClientaDetallePagina(bd: bd)),
        ),
        icon: const Icon(Icons.add),
        label: const Text('Nueva clienta'),
      ),
      body: StreamBuilder<List<Clienta>>(
        stream: consulta.watch(),
        builder: (context, snapshot) {
          if (cargando(snapshot)) return const EsqueletoLista();
          final clientas = snapshot.data ?? [];
          // Idempotente: lo ya marcado como nuevo se conserva entre builds.
          _animar.addAll(_vistos.registrar(clientas.map((c) => c.id)));
          if (clientas.isEmpty) {
            return const Center(
              child: Text(
                'Todavía no hay clientas. Agrega la primera con el botón de abajo.',
              ),
            );
          }
          final filtradas = clientas
              .where(
                (c) => coincideClienta(
                  nombre: c.nombre,
                  telefono: c.telefono,
                  busqueda: _busqueda,
                ),
              )
              .toList();
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: TextField(
                  controller: _controlador,
                  decoration: InputDecoration(
                    labelText: 'Buscar por nombre o teléfono',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: _busqueda.isEmpty
                        ? null
                        : IconButton(
                            icon: const Icon(Icons.close),
                            onPressed: () {
                              _controlador.clear();
                              setState(() => _busqueda = '');
                            },
                          ),
                  ),
                  onChanged: (v) => setState(() => _busqueda = v),
                ),
              ),
              Expanded(
                child: filtradas.isEmpty
                    ? Center(
                        child: Text(
                          'No hay clientas que coincidan con "${_busqueda.trim()}".',
                        ),
                      )
                    : _lista(filtradas),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _lista(List<Clienta> clientas) {
    final bd = widget.bd;
    return StreamBuilder<Map<int, ({int visitas, int? meta})>>(
      stream: verVisitasPorClienta(bd),
      builder: (context, snapVisitas) {
        final cargandoVisitas = cargando(snapVisitas);
        final visitas =
            snapVisitas.data ?? const <int, ({int visitas, int? meta})>{};
        return ListView.builder(
          itemCount: clientas.length,
          itemBuilder: (context, i) {
            final c = clientas[i];
            final n = visitas[c.id]?.visitas ?? 0;
            final meta = visitas[c.id]?.meta;
            return FilaAnimada(
              key: ValueKey(c.id),
              animarEntrada: _animar.contains(c.id),
              child: ListTile(
                title: Text(c.nombre),
                subtitle: Text(c.telefono ?? 'Sin teléfono'),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (cargandoVisitas)
                      const EsqueletoLatido(
                        child: Esqueleto(ancho: 60, alto: 12),
                      )
                    else
                      Text(
                        meta != null
                            ? '$n de $meta'
                            : (n == 1 ? '1 visita' : '$n visitas'),
                        style: n == 0
                            ? TextStyle(
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurfaceVariant,
                              )
                            : null,
                      ),
                    const SizedBox(width: 8),
                    const Icon(Icons.chevron_right),
                  ],
                ),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => ClientaDetallePagina(bd: bd, clienta: c),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}
