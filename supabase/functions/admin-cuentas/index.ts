// Edge Function "admin-cuentas": acciones de administrador sobre cuentas.
// La protege un token de administrador (encabezado x-admin-token), no un JWT.
// Cuerpo JSON con "accion":
//   "alta_negocio"         { negocio, correo, zona_horaria?, simular? }
//   "reiniciar_contrasena" { correo, simular? }
// No manda correos: crea o reinicia la cuenta con una contraseña temporal que
// el administrador entrega en persona. La app obliga a cambiarla al entrar.
import { createClient } from "npm:@supabase/supabase-js@2";

const cabeceras = {
  "Content-Type": "application/json; charset=utf-8",
  "Cache-Control": "no-store",
};

function responder(estado: number, cuerpo: Record<string, unknown>): Response {
  return new Response(JSON.stringify(cuerpo), { status: estado, headers: cabeceras });
}

function fallo(estado: number, codigo: string, mensaje: string): Response {
  return responder(estado, { error: codigo, mensaje });
}

// Compara dos textos sin cortar en la primera diferencia (tiempo constante).
// Se comparan los hashes SHA-256 para que ambos midan lo mismo.
async function tokenValido(recibido: string, esperado: string): Promise<boolean> {
  const codificador = new TextEncoder();
  const [a, b] = await Promise.all([
    crypto.subtle.digest("SHA-256", codificador.encode(recibido)),
    crypto.subtle.digest("SHA-256", codificador.encode(esperado)),
  ]);
  const va = new Uint8Array(a);
  const vb = new Uint8Array(b);
  let diferencia = 0;
  for (let i = 0; i < va.length; i++) diferencia |= va[i] ^ vb[i];
  return diferencia === 0;
}

function zonaValida(zona: string): boolean {
  try {
    new Intl.DateTimeFormat("es-MX", { timeZone: zona });
    return true;
  } catch {
    return false;
  }
}

// Contraseña temporal de 12 caracteres en 3 grupos de 4 (ej. K7mP-2Q9x-R4tb).
// Sin caracteres ambiguos (0/O, 1/l/I). Se evita el sesgo descartando bytes altos.
const ALFABETO = "ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz23456789";
function contrasenaTemporal(): string {
  const limite = 256 - (256 % ALFABETO.length);
  const letras: string[] = [];
  while (letras.length < 12) {
    const bytes = crypto.getRandomValues(new Uint8Array(24));
    for (const b of bytes) {
      if (b < limite && letras.length < 12) letras.push(ALFABETO[b % ALFABETO.length]);
    }
  }
  return `${letras.slice(0, 4).join("")}-${letras.slice(4, 8).join("")}-${letras.slice(8).join("")}`;
}

function leerCorreo(cuerpo: Record<string, unknown>): string | null {
  const correo = typeof cuerpo.correo === "string" ? cuerpo.correo.trim().toLowerCase() : "";
  if (correo.length > 254 || !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(correo)) return null;
  return correo;
}

Deno.serve(async (req: Request): Promise<Response> => {
  if (req.method !== "POST") {
    return fallo(405, "metodo_no_permitido", "Solo se acepta POST.");
  }

  // 1. Autorización de administrador.
  const adminToken = Deno.env.get("ADMIN_TOKEN") ?? "";
  if (adminToken.length === 0) {
    return fallo(500, "sin_configurar", "El servidor no está configurado.");
  }
  const recibido = req.headers.get("x-admin-token") ?? "";
  if (recibido.length === 0 || !(await tokenValido(recibido, adminToken))) {
    return fallo(401, "no_autorizado", "No autorizado.");
  }

  // 2. Cuerpo y acción.
  let cuerpo: Record<string, unknown>;
  try {
    const leido = await req.json();
    if (leido === null || typeof leido !== "object" || Array.isArray(leido)) throw new Error();
    cuerpo = leido as Record<string, unknown>;
  } catch {
    return fallo(400, "cuerpo_invalido", "El cuerpo debe ser un JSON válido.");
  }
  const accion = cuerpo.accion;
  if (accion !== "alta_negocio" && accion !== "reiniciar_contrasena") {
    return fallo(400, "accion_desconocida", "La acción debe ser alta_negocio o reiniciar_contrasena.");
  }

  const correo = leerCorreo(cuerpo);
  if (correo === null) {
    return fallo(400, "correo_invalido", "El correo no tiene un formato válido.");
  }

  let negocio = "";
  let zona: string | undefined;
  if (accion === "alta_negocio") {
    negocio = typeof cuerpo.negocio === "string" ? cuerpo.negocio.trim() : "";
    // Se cuentan caracteres (no unidades UTF-16), igual que char_length en Postgres.
    const largo = [...negocio].length;
    if (largo < 1 || largo > 40) {
      return fallo(400, "negocio_invalido", "El nombre del negocio debe tener de 1 a 40 caracteres.");
    }
    if (cuerpo.zona_horaria !== undefined && cuerpo.zona_horaria !== null) {
      zona = typeof cuerpo.zona_horaria === "string" ? cuerpo.zona_horaria.trim() : "";
      if (zona.length === 0 || !zonaValida(zona)) {
        return fallo(400, "zona_invalida", "La zona horaria no es válida (ejemplo: America/Mexico_City).");
      }
    }
  }

  // Modo de prueba: valida todo y dice lo que haría, sin tocar nada.
  if (cuerpo.simular === true) {
    const simulado: Record<string, unknown> = { simulado: true, accion, correo };
    if (accion === "alta_negocio") {
      simulado.negocio = negocio;
      simulado.negocio_largo = [...negocio].length;
      simulado.zona_horaria = zona ?? "America/Mexico_City";
    }
    simulado.mensaje = "Todo es válido. No se creó ni se cambió nada.";
    return responder(200, simulado);
  }

  const url = Deno.env.get("SUPABASE_URL");
  const claveServicio = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!url || !claveServicio) {
    return fallo(500, "sin_configurar", "El servidor no está configurado.");
  }
  const admin = createClient(url, claveServicio, {
    auth: { autoRefreshToken: false, persistSession: false },
  });
  const temporal = contrasenaTemporal();

  if (accion === "alta_negocio") {
    // 3a. Crear la cuenta del dueño, ya confirmada y obligada a cambiar la contraseña.
    const { data: creado, error: errorUsuario } = await admin.auth.admin.createUser({
      email: correo,
      password: temporal,
      email_confirm: true,
      user_metadata: { debe_cambiar_contrasena: true },
    });
    if (errorUsuario || !creado?.user) {
      const texto = `${errorUsuario?.code ?? ""} ${errorUsuario?.message ?? ""}`.toLowerCase();
      if (
        errorUsuario?.status === 422 || texto.includes("already") || texto.includes("registered") ||
        texto.includes("exists")
      ) {
        return fallo(
          409,
          "correo_ya_registrado",
          "Ese correo ya está registrado. Cada dueño tiene un solo negocio.",
        );
      }
      console.error("Error al crear usuario:", errorUsuario?.code, errorUsuario?.status);
      return fallo(502, "alta_usuario_fallida", "No se pudo crear la cuenta. Intenta de nuevo.");
    }
    const usuarioId = creado.user.id;

    // 4. Negocio y membresía; si algo falla, se deshace todo.
    let negocioId: number | null = null;
    let falloAlta = false;
    try {
      const fila: Record<string, unknown> = { nombre: negocio };
      if (zona !== undefined) fila.zona_horaria = zona;
      const { data: n, error: errorNegocio } = await admin
        .from("negocios").insert(fila).select("id").single();
      if (errorNegocio || !n) throw new Error(errorNegocio?.code ?? "negocio");
      negocioId = n.id as number;

      const { error: errorMiembro } = await admin
        .from("miembros").insert({ usuario_id: usuarioId, negocio_id: negocioId, rol: "dueno" });
      if (errorMiembro) throw new Error(errorMiembro.code ?? "miembro");
    } catch (e) {
      falloAlta = true;
      console.error("Error al crear el negocio:", (e as Error).message);
    }
    if (falloAlta) {
      if (negocioId !== null) await admin.from("negocios").delete().eq("id", negocioId);
      const { error: errorBorrar } = await admin.auth.admin.deleteUser(usuarioId);
      if (errorBorrar) console.error("No se pudo borrar al usuario:", errorBorrar.code);
      return fallo(500, "alta_fallida", "No se pudo crear el negocio. No quedó nada a medias.");
    }
    return responder(200, {
      negocio_id: negocioId,
      usuario_id: usuarioId,
      correo,
      contrasena_temporal: temporal,
    });
  }

  // Reiniciar contraseña: se busca al usuario por correo con la API de admin.
  let usuario: { id: string; user_metadata?: Record<string, unknown> } | null = null;
  for (let pagina = 1; pagina <= 50 && usuario === null; pagina++) {
    const { data, error } = await admin.auth.admin.listUsers({ page: pagina, perPage: 1000 });
    if (error) {
      console.error("Error al listar usuarios:", error.code, error.status);
      return fallo(502, "busqueda_fallida", "No se pudo buscar la cuenta. Intenta de nuevo.");
    }
    usuario = data.users.find((u) => (u.email ?? "").toLowerCase() === correo) ?? null;
    if (data.users.length < 1000) break;
  }
  if (usuario === null) {
    return fallo(404, "usuario_no_existe", "No existe una cuenta con ese correo.");
  }
  const { error: errorCambio } = await admin.auth.admin.updateUserById(usuario.id, {
    password: temporal,
    user_metadata: { ...(usuario.user_metadata ?? {}), debe_cambiar_contrasena: true },
  });
  if (errorCambio) {
    console.error("Error al reiniciar:", errorCambio.code, errorCambio.status);
    return fallo(502, "reinicio_fallido", "No se pudo reiniciar la contraseña. Intenta de nuevo.");
  }
  return responder(200, { correo, contrasena_temporal: temporal });
});
