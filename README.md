# Agenda Check

Agenda de citas para negocios de servicios: salones de manicure, barberías, estéticas, consultorios y cualquier negocio que trabaje con citas. Está pensada para usarse en una **tablet Android en horizontal**, la maneja solo la persona del negocio y guarda **todos los datos en el propio dispositivo**, sin cuentas, sin servidores y sin suscripciones.

<p align="center">
  <img src="docs/capturas/inicio.png" width="90%" alt="Pantalla de inicio: saludo, siguiente cita, calendario de la semana y tarjetas de acceso con datos del día">
</p>

<table>
  <tr>
    <td width="50%"><img src="docs/capturas/nueva-cita.png" alt="Nueva cita por pasos, eligiendo la hora entre las horas libres"></td>
    <td width="50%"><img src="docs/capturas/fidelidad.png" alt="Ficha de cliente con su avance en el programa de fidelidad"></td>
  </tr>
  <tr>
    <td align="center">Nueva cita por pasos: solo ofrece horas libres</td>
    <td align="center">Avance de fidelidad en la ficha del cliente</td>
  </tr>
  <tr>
    <td width="50%"><img src="docs/capturas/varios-servicios.png" alt="Nueva cita eligiendo dos servicios, numerados en el orden en que se marcaron"></td>
    <td width="50%"><img src="docs/capturas/cita-imagenes.png" alt="Detalle de una cita con dos servicios y tres imágenes de referencia"></td>
  </tr>
  <tr>
    <td align="center">Varios servicios en una misma cita</td>
    <td align="center">Imágenes de referencia en la cita</td>
  </tr>
  <tr>
    <td width="50%"><img src="docs/capturas/clientes.png" alt="Lista de clientes con buscador y barra lateral"></td>
    <td width="50%"><img src="docs/capturas/inicio-oscuro.png" alt="Pantalla de inicio en modo oscuro"></td>
  </tr>
  <tr>
    <td align="center">Clientes con buscador y barra lateral</td>
    <td align="center">Modo oscuro</td>
  </tr>
</table>

<sub>Las capturas usan los datos de ejemplo de la app; los nombres y teléfonos son ficticios, y las imágenes de la cita son muestras de color.</sub>

## Descarga

El APK firmado está en la sección [**Releases**](../../releases).

- **Requisitos:** Android 7.0 o más nuevo. Funciona en tablets de 32 y de 64 bits.
- **Instalación:** descarga `AgendaCheck-vX.Y.Z.apk` en la tablet, ábrelo y permite instalar apps de origen desconocido si Android lo pide.
- **Actualizaciones:** instala la versión nueva encima de la anterior y los datos se conservan.

## Funciones

### Inicio tipo tablero
- Saludo con el nombre del negocio, resumen del día, la siguiente cita y los premios por entregar.
- Calendario con vista de día y de semana:
  - cada cita muestra las iniciales del cliente;
  - las completadas aparecen marcadas;
  - una línea indica la hora actual;
  - se desliza para cambiar de día o de semana.
- Tocar un hueco libre del calendario abre "Nueva cita" con ese día y esa hora ya puestos.
- Ocho accesos con datos al momento. Por ejemplo: "6 hoy · 41 esta semana", "3 huecos libres hoy" o "Hace 8 días · toca respaldar".

### Citas
- **Nueva cita por pasos:** Cliente → Servicios → Día → Hora.
  - Se pueden elegir **varios servicios** en una misma cita, en el orden en que se marcan.
  - La duración es la suma de todos los servicios y solo se ofrecen horas en las que caben completos.
  - La hora de fin se calcula sola.
- **Imágenes:** hasta 5 imágenes de la galería por cita, por ejemplo una foto de referencia del diseño.
  - Se agregan en el mismo paso de las notas al crear la cita, o después desde el detalle.
  - Se ven en pantalla completa, deslizando entre ellas y con zoom.
  - Se borran solas 7 días después de que la cita se completa, se cancela o el cliente no asiste. El detalle avisa la fecha de borrado.
- **Estados:** programada, completada, cancelada y no asistió. Cancelar no borra la cita: queda en el historial y libera el horario.
- **Reprogramar:** revisa que el nuevo horario esté libre y conserva la duración.
- **Tolerancia:** una hora se puede seguir agendando hasta 15 minutos después de su inicio.

### Clientes
- Nombre, teléfono, cumpleaños y notas.
- Buscador por nombre o teléfono, sin importar acentos ni mayúsculas.
- Ficha con citas próximas y anteriores, última visita y los servicios que más pide.
- Botón "Agendar cita" con el cliente ya elegido.

### Servicios
- Catálogo con nombre, duración y precio opcional.

### Horarios y disponibilidad
- **Jornada laboral:** horas de cada día de la semana, con opción de aplicar el mismo horario a todos los días.
- **Bloqueos:** comida, vacaciones, pendientes personales.
  - Pueden ser de unas horas, de todo el día o de varios días.
  - Pueden repetirse ciertos días de la semana.
- **Disponibilidad:** horarios libres para un servicio en una fecha, cada 15 minutos. Considera la jornada, los bloqueos y las citas ya agendadas.

### Programa de fidelidad
- **Promociones:** "a la visita N, servicio gratis" o un porcentaje de descuento.
- **Visitas:** se cuentan solas al completar una cita.
- **Avance:** se ve en la ficha del cliente ("Lleva 7 de 10 · Le faltan 3").
- **Premios:** se ganan al llegar a la meta y se pueden acumular. Se marcan como entregados al usarlos y quedan registrados con su fecha.
- **Premios por entregar:** pantalla con los clientes que tienen premios pendientes.
- Al completar una cita aparece una pequeña celebración cuando el cliente gana un premio.

### Respaldo de datos
- **Exportar** todo a un archivo JSON en una carpeta de la tablet, o compartirlo por Drive, correo o WhatsApp.
  - El respaldo **no incluye las imágenes** de las citas, para que el archivo siga siendo ligero. Sí incluye el logo del negocio.
- **Importar** un respaldo en la misma tablet o en otra.
  - Al importar en la misma tablet se conservan las imágenes que sigan ahí.
  - Antes de reemplazar los datos se muestra un resumen y se guarda una copia automática.
  - Un archivo dañado o de una versión más nueva no toca los datos actuales.
- **Recordatorio semanal:** aviso en el inicio y notificación el día y la hora que elijas, si no se hizo respaldo en la semana.
- Botón para cargar datos de ejemplo y conocer la app sin capturar nada.

### Personalización
- Nombre del negocio.
- **Logo del negocio:** se elige de la galería y se ajusta con zoom y arrastre dentro de un recuadro, como una foto de perfil. Aparece en el inicio y en la barra lateral; si no hay logo se muestran las iniciales.
- Modo claro u oscuro.
- Color principal y color del texto, con aviso si el contraste es bajo.

### Diseño
- Interfaz redondeada y animaciones cortas y ligeras, pensadas para tablets modestas.
- Barra lateral para saltar entre secciones en pantallas anchas. En pantallas angostas el acomodo se adapta.
- Ícono adaptativo con versión monocromática para Android 13 y más nuevos.

## Privacidad

Todos los datos (clientes, citas, servicios y ajustes) viven en una base de datos local dentro de la tablet. Las imágenes de las citas y el logo se guardan en la carpeta privada de la app y se eligen con el selector de fotos de Android, así que la app no pide permisos de almacenamiento. La app no tiene cuentas ni envía información a ningún servidor. Los respaldos solo salen del dispositivo cuando tú los compartes.

## Tecnología

| | |
|---|---|
| Framework | [Flutter](https://flutter.dev) (Dart) |
| Base de datos | SQLite con [Drift](https://drift.simonbinder.eu/), con migraciones versionadas y probadas |
| Notificaciones | `flutter_local_notifications` + `timezone` |
| Respaldo | JSON propio, `file_picker` y `share_plus` |
| Imágenes | `image_picker` (selector de fotos de Android), guardadas en la carpeta privada de la app |
| Ajustes locales | `shared_preferences` |
| Tipografía | Nunito (licencia OFL, incluida en `assets/fonts`) |
| Pruebas | Casi 400 pruebas automáticas: reglas de negocio, migraciones de la base de datos y pantallas |

La interfaz usa solo los componentes de Flutter, sin librerías de diseño extra, para que el APK no crezca.

### Estructura

```
lib/
├── datos/       Base de datos (tablas, migraciones), repositorios con las reglas de negocio y almacén de imágenes
├── logica/      Cálculo de disponibilidad, tema visual, formatos de fecha y texto
├── pantallas/   Una pantalla por sección
├── servicios/   Notificaciones
└── widgets/     Componentes reutilizables (avatares, logo, imágenes de la cita, hojas inferiores, animaciones…)
test/            Pruebas automáticas
drift_schemas/   Una copia de cada versión de la base de datos, para probar las migraciones
tool/            Generador de los íconos de la app
```

## Desarrollo

Requiere Flutter (canal estable) y el SDK de Android.

La app pide iniciar sesión con una cuenta del servidor (Supabase). Para ello hace falta crear `config/supabase.dev.json` (no se sube al repositorio) con la dirección y la llave pública de tu proyecto:

```json
{
  "SUPABASE_URL": "https://<ref>.supabase.co",
  "SUPABASE_PUBLISHABLE_KEY": "sb_publishable_..."
}
```

```
flutter pub get
flutter run --dart-define-from-file=config/supabase.dev.json
```

Sin ese archivo la app abre con el aviso "Falta la configuración del servidor".

### Pruebas

```
flutter test
```

### Generar el APK

```
flutter build apk --release --dart-define-from-file=config/supabase.dev.json
```

- Si existe `android/key.properties`, el APK se firma con la llave oficial. Si no existe, se firma con la llave de depuración, así que cualquiera puede compilar el proyecto.
- `key.properties` y las llaves (`*.jks`) nunca se suben al repositorio.
- Para generar APKs más ligeros, uno por tipo de procesador, agrega `--split-per-abi`.

### Base de datos

El código de la base de datos lo genera Drift. Si cambias las tablas, sube la versión del esquema y regenera:

```
dart run build_runner build --delete-conflicting-outputs
dart run drift_dev make-migrations
```

### Íconos

Para regenerar los íconos de la app:

```
flutter test tool/generar_iconos_test.dart
```

## Licencia

Código bajo la [licencia MIT](LICENSE). La fuente Nunito se distribuye con su propia licencia ([SIL OFL](assets/fonts/OFL.txt)).

## Autor

Hecho por Alan Zamora · [@TioTartas](https://github.com/TioTartas)
