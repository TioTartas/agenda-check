import 'package:drift/drift.dart' show OrderingTerm;
import 'package:material_ui/material_ui.dart';

import '../datos/base_de_datos.dart';
import '../datos/fidelidad_repo.dart';
import '../logica/texto.dart';
import '../widgets/avatar_iniciales.dart';
import '../widgets/buscador_pildora.dart';
import '../widgets/esqueleto.dart';
import '../widgets/estado_vacio.dart';
import '../widgets/fila_animada.dart';
import '../widgets/fila_tarjeta.dart';
import '../widgets/barra_lateral.dart';
import '../widgets/icono_redondeado.dart';
import 'cliente_detalle_pagina.dart';

// Lista de clientes ordenada por nombre, con buscador.
class ClientesPagina extends StatefulWidget {
  const ClientesPagina({super.key, required this.bd});

  final BaseDeDatos bd;

  @override
  State<ClientesPagina> createState() => _ClientesPaginaState();
}

class _ClientesPaginaState extends State<ClientesPagina> {
  final _controlador = TextEditingController();
  String _busqueda = '';
  final _vistos = IdsVistos();
  final _animar = <Object>{};

  @override
  void dispose() {
    _controlador.dispose();
    super.dispose();
  }

  void _nueva() => Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => ClienteDetallePagina(bd: widget.bd)),
  );

  @override
  Widget build(BuildContext context) {
    final bd = widget.bd;
    final consulta = bd.select(bd.clientes)
      ..orderBy([(t) => OrderingTerm(expression: t.nombre)]);

    return ConBarraLateral(
      bd: widget.bd,
      seccion: Seccion.clientes,
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: !usaBarraLateral(context),
          title: const Row(
            children: [
              Hero(
                tag: 'seccion-clientes',
                child: IconoRedondeado(
                  icono: Icons.people,
                  tamano: 36,
                  suave: true,
                ),
              ),
              SizedBox(width: 12),
              Text('Clientes'),
            ],
          ),
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: _nueva,
          icon: const Icon(Icons.add),
          label: const Text('Nuevo cliente'),
        ),
        body: StreamBuilder<List<Cliente>>(
          stream: consulta.watch(),
          builder: (context, snapshot) {
            if (cargando(snapshot)) return const EsqueletoLista();
            final clientes = snapshot.data ?? [];
            // Idempotente: lo ya marcado como nuevo se conserva entre builds.
            _animar.addAll(_vistos.registrar(clientes.map((c) => c.id)));
            if (clientes.isEmpty) {
              return EstadoVacio(
                icono: Icons.people_outline,
                titulo: 'Aún no tienes clientes',
                texto: 'Registra a tus clientes para agendar sus citas y llevar su fidelidad.',
                accion: 'Agregar el primero',
                onAccion: _nueva,
              );
            }
            final filtrados = clientes
                .where(
                  (c) => coincideCliente(
                    nombre: c.nombre,
                    telefono: c.telefono,
                    busqueda: _busqueda,
                  ),
                )
                .toList();
            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                  child: BuscadorPildora(
                    controlador: _controlador,
                    ayuda: 'Buscar por nombre o teléfono',
                    onChanged: (v) => setState(() => _busqueda = v),
                  ),
                ),
                Expanded(
                  child: filtrados.isEmpty
                      ? EstadoVacio(
                          icono: Icons.search_off,
                          titulo:
                              'No hay clientes que coincidan con "${_busqueda.trim()}".',
                        )
                      : _lista(filtrados),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _lista(List<Cliente> clientes) {
    final bd = widget.bd;
    return StreamBuilder<Map<int, ({int visitas, int? meta})>>(
      stream: verVisitasPorCliente(bd),
      builder: (context, snapVisitas) {
        final cargandoVisitas = cargando(snapVisitas);
        final visitas =
            snapVisitas.data ?? const <int, ({int visitas, int? meta})>{};
        final apagado = Theme.of(context).colorScheme.onSurfaceVariant;
        return ListView.separated(
          padding: rellenoLista(),
          itemCount: clientes.length,
          separatorBuilder: (_, _) => const SizedBox(height: separacionFilas),
          itemBuilder: (context, i) {
            final c = clientes[i];
            final n = visitas[c.id]?.visitas ?? 0;
            final meta = visitas[c.id]?.meta;
            return FilaAnimada(
              key: ValueKey(c.id),
              animarEntrada: _animar.contains(c.id),
              child: FilaTarjeta(
                inicio: AvatarIniciales(nombre: c.nombre),
                titulo: c.nombre,
                subtitulo: c.telefono ?? 'Sin teléfono',
                fin: Row(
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
                        style: n == 0 ? TextStyle(color: apagado) : null,
                      ),
                    const SizedBox(width: 8),
                    Icon(Icons.chevron_right, color: apagado),
                  ],
                ),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => ClienteDetallePagina(bd: bd, cliente: c),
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
