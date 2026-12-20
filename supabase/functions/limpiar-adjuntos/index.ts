// Edge Function "limpiar-adjuntos": borra las imágenes de citas cerradas hace
// más de 7 días y los archivos que se quedaron sin fila.
// La llama pg_cron una vez al día (migración limpieza_adjuntos) con el token
// que esa misma base guarda en Vault (encabezado x-limpieza-token).
// La base decide qué se borra; aquí solo se borra con la API de Storage.
import { createClient } from "npm:@supabase/supabase-js@2";

const POR_LOTE = 500;
// Tope por corrida; si queda algo, sigue al día siguiente.
const MAX_LOTES = 20;

type Pendiente = { adjunto_id: number | null; ruta: string };

function responder(estado: number, cuerpo: Record<string, unknown>): Response {
  return new Response(JSON.stringify(cuerpo), {
    status: estado,
    headers: {
      "Content-Type": "application/json; charset=utf-8",
      "Cache-Control": "no-store",
    },
  });
}

Deno.serve(async (req: Request): Promise<Response> => {
  if (req.method !== "POST") {
    return responder(405, { error: "metodo_no_permitido" });
  }
  const token = req.headers.get("x-limpieza-token") ?? "";
  // El token mide 64; se corta antes de consultar la base.
  if (token.length !== 64) return responder(401, { error: "no_autorizado" });

  const supabase = createClient(
    Deno.env.get("SUPABASE_URL")!,
    Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
    { auth: { persistSession: false, autoRefreshToken: false } },
  );

  let archivos = 0;
  let filas = 0;
  try {
    const valido = await supabase.rpc("token_limpieza_valido", { p_token: token });
    if (valido.error) throw valido.error;
    if (valido.data !== true) return responder(401, { error: "no_autorizado" });

    for (let lote = 0; lote < MAX_LOTES; lote++) {
      const r = await supabase.rpc("adjuntos_por_borrar", { p_limite: POR_LOTE });
      if (r.error) throw r.error;
      const pendientes = (r.data ?? []) as Pendiente[];
      if (pendientes.length === 0) break;

      // Primero el archivo y luego la fila: si algo falla entre los dos, la
      // fila sigue ahí y mañana se vuelve a intentar.
      const borrado = await supabase.storage
        .from("adjuntos")
        .remove(pendientes.map((p) => p.ruta));
      if (borrado.error) throw borrado.error;
      archivos += borrado.data.length;

      const ids = pendientes.flatMap((p) => p.adjunto_id === null ? [] : [p.adjunto_id]);
      if (ids.length > 0) {
        const quitadas = await supabase.rpc("borrar_filas_adjuntos", { p_ids: ids });
        if (quitadas.error) throw quitadas.error;
        filas += quitadas.data as number;
      }
      if (pendientes.length < POR_LOTE) break;
    }
  } catch (e) {
    console.error("limpiar-adjuntos:", e instanceof Error ? e.message : JSON.stringify(e));
    return responder(500, { error: "fallo", archivos, filas });
  }
  console.log(`limpiar-adjuntos: ${archivos} archivos y ${filas} filas`);
  return responder(200, { archivos, filas });
});
