import 'package:material_ui/material_ui.dart';

import 'presionable.dart';

/// Separación vertical entre filas de una lista de tarjetas.
const separacionFilas = 10.0;

/// Relleno estándar de las listas; deja espacio bajo el botón flotante.
EdgeInsets rellenoLista({bool conBotonFlotante = true}) =>
    EdgeInsets.fromLTRB(16, 8, 16, conBotonFlotante ? 96 : 16);

/// Fila de lista en tarjeta: [inicio] (avatar/ícono), título, subtítulo y [fin].
/// Si hay [onTap] se hunde al tocar y, sin [fin], muestra un chevron.
/// [tachado] tacha el título; [atenuado] baja la opacidad a 0.5.
///
/// Ejemplo:
///   ListView.separated(
///     padding: rellenoLista(),
///     itemCount: n,
///     separatorBuilder: (_, _) => const SizedBox(height: separacionFilas),
///     itemBuilder: (_, i) => FilaTarjeta(
///       inicio: AvatarIniciales(nombre: nombre),
///       titulo: nombre,
///       subtitulo: telefono,
///       onTap: () => abrir(i),
///     ),
///   )
class FilaTarjeta extends StatelessWidget {
  const FilaTarjeta({
    super.key,
    this.inicio,
    required this.titulo,
    this.subtitulo,
    this.subtituloWidget,
    this.fin,
    this.etiqueta,
    this.onTap,
    this.tachado = false,
    this.atenuado = false,
  });

  final Widget? inicio;
  final String titulo;
  // Píldora que va pegada al final del título (p. ej. EtiquetaInvitado).
  final Widget? etiqueta;
  final String? subtitulo;
  // Reemplaza al subtítulo de texto (para contenido que se adapta al ancho).
  final Widget? subtituloWidget;
  final Widget? fin;
  final VoidCallback? onTap;
  final bool tachado;
  final bool atenuado;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final e = tema.colorScheme;
    final trailing =
        fin ??
        (onTap != null
            ? Icon(Icons.chevron_right, color: e.onSurfaceVariant)
            : null);
    final estiloTitulo = tema.textTheme.titleMedium?.copyWith(
      fontWeight: FontWeight.w700,
      decoration: tachado ? TextDecoration.lineThrough : null,
    );
    Widget tarjeta = Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(24),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              if (inicio != null) ...[inicio!, const SizedBox(width: 14)],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (etiqueta == null)
                      Text(
                        titulo,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: estiloTitulo,
                      )
                    else
                      // La etiqueta fluye con el texto: si no cabe, baja de renglón.
                      Text.rich(
                        TextSpan(
                          text: titulo,
                          children: [
                            WidgetSpan(
                              alignment: PlaceholderAlignment.middle,
                              child: Padding(
                                padding: const EdgeInsets.only(left: 8),
                                child: etiqueta,
                              ),
                            ),
                          ],
                        ),
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: estiloTitulo,
                      ),
                    if (subtituloWidget != null)
                      DefaultTextStyle(
                        style: (tema.textTheme.bodyMedium ?? const TextStyle())
                            .copyWith(color: e.onSurfaceVariant),
                        child: subtituloWidget!,
                      ),
                    if (subtitulo != null)
                      Text(
                        subtitulo!,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: tema.textTheme.bodyMedium?.copyWith(
                          color: e.onSurfaceVariant,
                        ),
                      ),
                  ],
                ),
              ),
              if (trailing != null) ...[const SizedBox(width: 8), trailing],
            ],
          ),
        ),
      ),
    );
    if (atenuado) tarjeta = Opacity(opacity: 0.5, child: tarjeta);
    return onTap != null ? Presionable(child: tarjeta) : tarjeta;
  }
}
