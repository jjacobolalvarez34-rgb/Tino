// Latido: que Supabase no pause los proyectos. En el plan gratis, un proyecto sin actividad 7 días
// se pausa y Tino deja de abrir. Vercel llama esta ruta una vez al día (web/vercel.json, "crons") y
// aquí se hace una consulta mínima a cada base: la que usa la web y las de TINO_LATIDO_EXTRA.
//
// TINO_LATIDO_EXTRA (opcional, en Vercel): otras bases que hay que mantener despiertas, separadas
// por coma, cada una «url|llave pública». Ej.: la de producción mientras la web apunta a pruebas.
// Solo lleva llaves públicas (las mismas que ya van en el navegador), nunca la de servicio.
//
// Si CRON_SECRET está puesto en Vercel, solo responde a Vercel (que manda ese secreto). La consulta
// no lee datos: pide la lista de permisos con la llave pública, que sin sesión devuelve vacío.
import { NextResponse, type NextRequest } from "next/server";

export const dynamic = "force-dynamic";

type Base = { url: string; llave: string };

function bases(): Base[] {
  const lista: Base[] = [];
  const url = process.env.NEXT_PUBLIC_SUPABASE_URL;
  const llave = process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY ?? process.env.NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY;
  if (url && llave) lista.push({ url, llave });
  for (const par of (process.env.TINO_LATIDO_EXTRA ?? "").split(",")) {
    const [u, k] = par.split("|").map((s) => s.trim());
    if (u && k && !lista.some((b) => b.url === u)) lista.push({ url: u, llave: k });
  }
  return lista;
}

async function latir({ url, llave }: Base) {
  const proyecto = new URL(url).hostname.split(".")[0];
  try {
    const r = await fetch(`${url.replace(/\/$/, "")}/rest/v1/permiso?select=codigo&limit=1`, {
      headers: { apikey: llave, Authorization: `Bearer ${llave}` },
      cache: "no-store",
      signal: AbortSignal.timeout(15000),
    });
    // Cualquier respuesta de la base (aunque sea «sin permiso») cuenta como actividad.
    return { proyecto, despierto: r.status < 500, estado: r.status };
  } catch {
    return { proyecto, despierto: false, estado: 0 };
  }
}

export async function GET(req: NextRequest) {
  const secreto = process.env.CRON_SECRET;
  if (secreto && req.headers.get("authorization") !== `Bearer ${secreto}`) {
    return NextResponse.json({ error: "No autorizado" }, { status: 401 });
  }
  const resultados = await Promise.all(bases().map(latir));
  const todos = resultados.length > 0 && resultados.every((r) => r.despierto);
  return NextResponse.json({ cuando: new Date().toISOString(), bases: resultados }, { status: todos ? 200 : 502 });
}
