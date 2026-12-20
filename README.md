# Agenda Check

Agenda de citas para negocios de servicios: salones de manicure, barberías, estéticas, consultorios y cualquier negocio que trabaje con citas. Se usa en una **tablet o teléfono Android** y también **desde el navegador**, en computadora o celular. La maneja solo la persona del negocio y guarda los datos **en la nube**: cada negocio entra con su cuenta y ve la misma agenda, al momento, en todos sus dispositivos.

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

<sub>Las capturas son de la v1.1: en la v2.0 ya no aparece la tarjeta Respaldo. Los nombres y teléfonos son ficticios, y las imágenes de la cita son muestras de color.</sub>

## Descarga

El APK firmado está en la sección [**Releases**](../../releases).

- **Requisitos:** Android 7.0 o más nuevo. Funciona en tablets de 32 y de 64 bits.
- **Instalación:** descarga `AgendaCheck-vX.Y.Z.apk` en la tablet, ábrelo y permite instalar apps de origen desconocido si Android lo pide.
- **Cuenta:** desde la v2.0 la app pide iniciar sesión y necesita internet. No hay registro público: las cuentas las da de alta quien administra el servidor.
- **Actualizar desde la v1:** la v2.0 no muestra los datos guardados en la tablet. Antes de instalarla, exporta un respaldo desde la v1; después súbelo en **Ajustes → Cuenta → Subir respaldo a la nube**. Si no tienes cuenta, quédate en la [v1.1.0](../../releases/tag/v1.1.0), que funciona sin servidor.

## Funciones

### Inicio tipo tablero
- Saludo con el nombre del negocio, resumen del día, la siguiente cita y los premios por entregar.
- Calendario con vista de día y de semana:
  - cada cita muestra las iniciales del cliente;
  - las completadas aparecen marcadas;
  - una línea indica la hora actual;
  - se desliza para cambiar de día o de semana.
- Tocar un hueco libre del calendario abre "Nueva cita" con ese día y esa hora ya puestos.
- Siete accesos con datos al momento. Por ejemplo: "6 hoy · 41 esta semana" o "3 huecos libres hoy".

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

### Cuenta y nube
- **Inicio de sesión** con correo y contraseña. La primera vez se entra con una contraseña temporal y la app pide cambiarla.
- **Cambios al momento:** lo que se guarda en un dispositivo aparece en los demás.
- **Sin choques:** el servidor revisa cada cita, así que dos dispositivos no pueden ocupar la misma hora.
- **Sin conexión** la app lo avisa y no pierde lo escrito en el formulario; para guardar hace falta internet.
- **Subir respaldo a la nube:** pasa los datos de la v1 a un negocio vacío. Se guarda todo o nada.

### Versión web
- Es la misma app, con la misma cuenta y los mismos datos que en Android.
- Se puede agregar a la pantalla de inicio del teléfono.
- Avisa si la hora del equipo es de otra zona que la del negocio, y antes de perder una cita a medio llenar.
- No incluye "Subir respaldo a la nube".

### Personalización
- Nombre del negocio.
- **Logo del negocio:** se elige de la galería y se ajusta con zoom y arrastre dentro de un recuadro, como una foto de perfil. Aparece en el inicio y en la barra lateral; si no hay logo se muestran las iniciales.
- Modo claro u oscuro.
- Color principal y color del texto, con aviso si el contraste es bajo.

### Diseño
- **En celular** hay un menú fijo abajo (Citas, Clientes, Agenda, Fidelidad y Más) y una pantalla de citas por semana.
- Interfaz redondeada y animaciones cortas y ligeras, pensadas para tablets modestas.
- Barra lateral para saltar entre secciones en pantallas anchas. En pantallas angostas el acomodo se adapta.
- Ícono adaptativo con versión monocromática para Android 13 y más nuevos.

## Privacidad

Los datos de cada negocio (clientes, citas, servicios, ajustes, imágenes y logo) se guardan en un proyecto de [Supabase](https://supabase.com). Las reglas de acceso de la base de datos (RLS) hacen que cada cuenta vea solo su negocio, y las imágenes están en espacios privados. Las imágenes de las citas se borran del servidor 7 días después de cerrarse la cita.

Las imágenes se eligen con el selector de fotos de Android, así que la app no pide permisos de almacenamiento. La copia que guarda para verlas más rápido se borra al cerrar sesión. En la versión web esa copia solo vive en la memoria del navegador.

## Tecnología

| | |
|---|---|
| Framework | [Flutter](https://flutter.dev) (Dart) |
| Servidor | [Supabase](https://supabase.com): Postgres con RLS, Auth, Realtime, Storage y Edge Functions |
| Web | Flutter Web, publicada en [Cloudflare Workers](https://developers.cloudflare.com/workers/static-assets/) como archivos estáticos |
| Datos locales (modo sin servidor) | SQLite con [Drift](https://drift.simonbinder.eu/), con migraciones versionadas y probadas |
| Imágenes | `image_picker` (selector de fotos de Android) y Supabase Storage |
| Ajustes locales | `shared_preferences` |
| Tipografía | Nunito (licencia OFL, incluida en `assets/fonts`) |
| Pruebas | Más de 600 pruebas de la app y más de 700 de la base de datos, incluidas las que comprueban que un negocio no ve los datos de otro |

La interfaz usa solo los componentes de Flutter, sin librerías de diseño extra, para que el APK no crezca.

### Estructura

```
lib/
├── datos/       Acceso a los datos: interfaces, versión de la nube (Supabase) y versión local (Drift)
├── logica/      Cálculo de disponibilidad, tema visual, formatos de fecha y texto
├── pantallas/   Una pantalla por sección
├── servicios/   Notificaciones y selector de archivos
└── widgets/     Componentes reutilizables (avatares, logo, imágenes de la cita, hojas inferiores, animaciones…)
test/            Pruebas automáticas de la app
supabase/        Migraciones, pruebas de la base, Edge Functions y scripts de administración y respaldo
drift_schemas/   Una copia de cada versión de la base de datos, para probar las migraciones
tool/            Generador de los íconos y script para compilar la web
web/             Página, íconos y cabeceras de seguridad de la versión web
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
flutter run --dart-define-from-file=config/supabase.dev.json --dart-define=FUENTE_DATOS=nube
```

- `FUENTE_DATOS=nube` usa los datos del servidor. Sin ese parámetro la app guarda todo en el dispositivo, como en la v1, y conserva la pantalla Respaldo.
- El esquema del servidor está en `supabase/migrations` y se aplica con `supabase db push`.

Sin ese archivo la app abre con el aviso "Falta la configuración del servidor".

### Pruebas

```
flutter test
```

### Generar el APK

```
flutter build apk --release --dart-define-from-file=config/supabase.dev.json --dart-define=FUENTE_DATOS=nube
```

- Con la dirección de `config/supabase.prod.json` sale la app oficial. Con cualquier otra se llama **Agenda Check DEV** y se instala aparte, para tener las dos en el mismo equipo sin confundirlas.
- Si existe `android/key.properties`, el APK se firma con la llave oficial. Si no existe, se firma con la llave de depuración, así que cualquiera puede compilar el proyecto.
- `key.properties` y las llaves (`*.jks`) nunca se suben al repositorio.
- Para generar APKs más ligeros, uno por tipo de procesador, agrega `--split-per-abi`.

### Compilar y publicar la web

Para probarla en Chrome mientras se programa:

```
flutter run -d chrome --dart-define-from-file=config/supabase.dev.json --dart-define=FUENTE_DATOS=nube
```

Para publicarla se usa el script, en Windows:

```
powershell -ExecutionPolicy Bypass -File tool\publicar_web.ps1 -Entorno dev
```

- El script compila desde cero y pone la dirección de Supabase en las cabeceras de seguridad (`web/_headers`).
- Después revisa `build/web` y se detiene si encuentra claves secretas o datos del otro entorno. No sube nada.
- Necesita en `config/` los archivos `supabase.<entorno>.json` y `admin.<entorno>.json` (con `ADMIN_TOKEN`) de `dev` y de `prod`: los compara con lo compilado para comprobar que no se hayan colado.
- **Publicar:** en Cloudflare, *Workers & Pages* → el sitio → *Deployments* → *New Deployment*, y arrastrar `build/web`. Cada entorno tiene su propio sitio.
- **Volver atrás:** en *Deployments*, menú de la versión anterior → *Rollback*.

### Base de datos local

El código de la base de datos local lo genera Drift. Si cambias las tablas, sube la versión del esquema y regenera:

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
