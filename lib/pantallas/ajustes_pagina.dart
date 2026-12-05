import 'package:material_ui/material_ui.dart';

import '../datos/ajustes_repo.dart';
import '../datos/base_de_datos.dart';
import '../logica/tema.dart';

class AjustesPagina extends StatefulWidget {
  const AjustesPagina({super.key, required this.bd});

  final BaseDeDatos bd;

  @override
  State<AjustesPagina> createState() => _AjustesPaginaState();
}

class _AjustesPaginaState extends State<AjustesPagina> {
  final _nombre = TextEditingController();
  late final Stream<AjustesNegocio> _flujo = verAjustesNegocio(widget.bd);
  bool _nombreCargado = false;

  @override
  void initState() {
    super.initState();
    leerAjustesNegocio(widget.bd).then((a) {
      if (!mounted || _nombreCargado) return;
      _nombreCargado = true;
      _nombre.text = a.nombre;
    });
  }

  @override
  void dispose() {
    _nombre.dispose();
    super.dispose();
  }

  void _mensaje(String texto) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(texto)));
  }

  String _textoError(Object e) =>
      e is ArgumentError ? '${e.message}' : 'Ocurrió un error: $e';

  Future<void> _guardarNombre() async {
    try {
      await guardarNombreNegocio(widget.bd, _nombre.text);
      _nombreCargado = true;
      _nombre.text = _nombre.text.trim();
      _mensaje('Nombre guardado.');
    } catch (e) {
      _mensaje(_textoError(e));
    }
  }

  Future<void> _elegirColor(
    String titulo,
    int actual,
    Future<void> Function(int) guardar,
    List<int> paleta,
  ) async {
    final elegido = await showDialog<int>(
      context: context,
      builder: (context) =>
          _DialogoColor(titulo: titulo, inicial: actual, paleta: paleta),
    );
    if (elegido == null) return;
    try {
      await guardar(elegido);
    } catch (e) {
      _mensaje(_textoError(e));
    }
  }

  Future<void> _restablecer() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('¿Restablecer colores?'),
        content: const Text(
          'El modo volverá a Claro y los colores a los originales de la app.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Restablecer'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await restablecerApariencia(widget.bd);
      _mensaje('Colores restablecidos.');
    } catch (e) {
      _mensaje(_textoError(e));
    }
  }

  Widget _filaColor(
    String titulo,
    int color,
    Future<void> Function(int) guardar,
    List<int> paleta,
  ) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: _Muestra(color: color, tamano: 36),
      title: Text(titulo),
      subtitle: Text(colorAHex(color)),
      trailing: const Icon(Icons.edit),
      onTap: () => _elegirColor(titulo, color, guardar, paleta),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Ajustes')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 700),
          child: StreamBuilder<AjustesNegocio>(
            stream: _flujo,
            initialData: const AjustesNegocio(),
            builder: (context, snap) {
              final a = snap.data ?? const AjustesNegocio();
              return ListView(
                padding: const EdgeInsets.all(24),
                children: [
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Negocio', style: tema.textTheme.titleMedium),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _nombre,
                                  maxLength: largoMaximoNombreNegocio,
                                  decoration: const InputDecoration(
                                    labelText: 'Nombre del negocio',
                                    border: OutlineInputBorder(),
                                  ),
                                  onSubmitted: (_) => _guardarNombre(),
                                ),
                              ),
                              const SizedBox(width: 12),
                              FilledButton(
                                onPressed: _guardarNombre,
                                child: const Text('Guardar'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Colores', style: tema.textTheme.titleMedium),
                          const SizedBox(height: 4),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              const Text('Modo'),
                              const SizedBox(width: 16),
                              SegmentedButton<bool>(
                                segments: const [
                                  ButtonSegment(
                                    value: false,
                                    label: Text('Claro'),
                                    icon: Icon(Icons.light_mode),
                                  ),
                                  ButtonSegment(
                                    value: true,
                                    label: Text('Oscuro'),
                                    icon: Icon(Icons.dark_mode),
                                  ),
                                ],
                                selected: {a.oscuro},
                                showSelectedIcon: false,
                                onSelectionChanged: (s) =>
                                    guardarModoOscuro(widget.bd, s.first),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          _filaColor(
                            'Color principal',
                            a.colorPrincipal,
                            (c) => guardarColores(widget.bd, principal: c),
                            _paleta,
                          ),
                          _filaColor(
                            'Color del texto',
                            a.colorTexto,
                            (c) => a.oscuro
                                ? guardarColores(widget.bd, textoOscuro: c)
                                : guardarColores(widget.bd, textoClaro: c),
                            _paletaTexto,
                          ),
                          if (contraste(
                                    Color(a.colorTexto),
                                    Color(a.colorFondo),
                                  ) <
                                  contrasteMinimo ||
                              contraste(Color(a.colorTexto), colorTarjeta(a)) <
                                  contrasteMinimo)
                            Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.info_outline,
                                    size: 18,
                                    color: tema.colorScheme.error,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      'El texto podría leerse mal con este fondo',
                                      style: TextStyle(
                                        color: tema.colorScheme.error,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          const Divider(height: 24),
                          Text(
                            'Vista previa',
                            style: tema.textTheme.titleSmall,
                          ),
                          const SizedBox(height: 8),
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: tema.colorScheme.surface,
                              border: Border.all(color: Colors.black26),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Wrap(
                              spacing: 12,
                              runSpacing: 12,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(
                                  'Texto de ejemplo',
                                  style: tema.textTheme.bodyLarge,
                                ),
                                Card(
                                  margin: EdgeInsets.zero,
                                  child: Padding(
                                    padding: const EdgeInsets.all(12),
                                    child: Text(
                                      'Tarjeta de ejemplo',
                                      style: tema.textTheme.bodyMedium,
                                    ),
                                  ),
                                ),
                                FilledButton(
                                  onPressed: () {},
                                  child: const Text('Botón'),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: OutlinedButton.icon(
                              onPressed: _restablecer,
                              icon: const Icon(Icons.restart_alt),
                              label: const Text('Restablecer colores'),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _Muestra extends StatelessWidget {
  const _Muestra({required this.color, required this.tamano, this.marcada});

  final int color;
  final double tamano;
  final bool? marcada;

  @override
  Widget build(BuildContext context) {
    final c = Color(color);
    return Container(
      width: tamano,
      height: tamano,
      decoration: BoxDecoration(
        color: c,
        shape: BoxShape.circle,
        border: Border.all(
          color: marcada == true
              ? Theme.of(context).colorScheme.onSurface
              : Colors.black26,
          width: marcada == true ? 3 : 1,
        ),
      ),
      child: marcada == true
          ? Icon(
              Icons.check,
              size: tamano * 0.55,
              color: c.computeLuminance() > 0.5 ? Colors.black : Colors.white,
            )
          : null,
    );
  }
}

const _paleta = <int>[
  0xFFF8BBD0, // rosa pastel
  0xFFE91E63, // rosa
  0xFFC2185B, // rosa fuerte
  0xFFEF5350, // rojo claro
  0xFFC62828, // rojo
  0xFF8E24AA, // morado
  0xFF5E35B1, // morado profundo
  0xFFB39DDB, // lila
  0xFFCE93D8, // lila rosado
  0xFF42A5F5, // azul claro
  0xFF1565C0, // azul
  0xFF26A69A, // verde azulado
  0xFF43A047, // verde
  0xFFC9A227, // dorado
  0xFF8D6E63, // café claro
  0xFF4E342E, // café
  0xFF757575, // gris
  0xFF000000, // negro
];

class _DialogoColor extends StatefulWidget {
  const _DialogoColor({
    required this.titulo,
    required this.inicial,
    required this.paleta,
  });

  final List<int> paleta;

  final String titulo;
  final int inicial;

  @override
  State<_DialogoColor> createState() => _DialogoColorState();
}

class _DialogoColorState extends State<_DialogoColor> {
  late HSVColor _hsv;
  late final TextEditingController _codigo;
  String? _error;

  @override
  void initState() {
    super.initState();
    _hsv = HSVColor.fromColor(Color(widget.inicial));
    _codigo = TextEditingController(text: colorAHex(widget.inicial));
  }

  @override
  void dispose() {
    _codigo.dispose();
    super.dispose();
  }

  int get _argb => _hsv.toColor().toARGB32();

  void _poner(HSVColor hsv) {
    setState(() {
      _hsv = hsv;
      _error = null;
      _codigo.text = colorAHex(_argb);
    });
  }

  void _cambioCodigo(String texto) {
    final c = hexAColor(texto);
    setState(() {
      if (c == null) {
        _error = 'Usa el formato #RRGGBB';
      } else {
        _error = null;
        _hsv = HSVColor.fromColor(Color(c));
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final actual = _argb;
    return AlertDialog(
      title: Text(widget.titulo),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (final c in widget.paleta)
                    GestureDetector(
                      key: ValueKey('paleta_${colorAHex(c)}'),
                      onTap: () => _poner(HSVColor.fromColor(Color(c))),
                      child: _Muestra(
                        color: c,
                        tamano: 36,
                        marcada: c == actual,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  _Muestra(color: actual, tamano: 48),
                  const SizedBox(width: 12),
                  Text(colorAHex(actual)),
                ],
              ),
              _deslizador(
                'Tono',
                _hsv.hue,
                360,
                (v) => _poner(_hsv.withHue(v)),
              ),
              _deslizador(
                'Saturación',
                _hsv.saturation,
                1,
                (v) => _poner(_hsv.withSaturation(v)),
              ),
              _deslizador(
                'Brillo',
                _hsv.value,
                1,
                (v) => _poner(_hsv.withValue(v)),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _codigo,
                decoration: InputDecoration(
                  labelText: 'Código',
                  hintText: '#RRGGBB',
                  errorText: _error,
                  border: const OutlineInputBorder(),
                ),
                onChanged: _cambioCodigo,
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _error == null
              ? () => Navigator.pop(context, _argb)
              : null,
          child: const Text('Aplicar'),
        ),
      ],
    );
  }

  Widget _deslizador(
    String etiqueta,
    double valor,
    double maximo,
    ValueChanged<double> alCambiar,
  ) {
    return Row(
      children: [
        SizedBox(width: 90, child: Text(etiqueta)),
        Expanded(
          child: Slider(
            value: valor.clamp(0, maximo).toDouble(),
            min: 0,
            max: maximo,
            onChanged: alCambiar,
          ),
        ),
      ],
    );
  }
}

const _paletaTexto = <int>[
  0xFF22191A, // casi negro rosado (original)
  0xFF000000, // negro
  0xFF212121, // gris muy oscuro
  0xFF4E342E, // café
  0xFF880E4F, // vino
  0xFF4A148C, // morado oscuro
  0xFF0D47A1, // azul oscuro
  0xFF1B5E20, // verde oscuro
  0xFFFFFFFF, // blanco
  0xFFF5F5F5, // gris claro
];
