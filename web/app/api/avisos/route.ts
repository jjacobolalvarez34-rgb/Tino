// Recibe los avisos del banco que manda el Apps Script de Gmail (web/public/avisos-gmail.gs) y los
// pasa a la base (recibir_avisos, 0025). La clave del canal es la que autoriza: la base guarda solo
// su huella y solo escribe avisos de la empresa de ese canal. Usa la llave pública (sin sesión),
// así no necesita la llave de servicio.
import { createClient } from "@supabase/supabase-js";
import { NextResponse, type NextRequest } from "next/server";

export const dynamic = "force-dynamic";

const URL_BASE = process.env.NEXT_PUBLIC_SUPABASE_URL!;
const PUBLICA = (process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY ?? process.env.NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY)!;

export async function POST(req: NextRequest) {
  const b = await req.json().catch(() => null) as { clave?: unknown; avisos?: unknown } | null;
  const clave = typeof b?.clave === "string" ? b.clave : "";
  const avisos = Array.isArray(b?.avisos) ? b!.avisos as unknown[] : null;
  if (!/^tino_[0-9a-f]{64}$/.test(clave)) return NextResponse.json({ error: "Falta la clave del canal" }, { status: 401 });
  if (!avisos || avisos.length === 0) return NextResponse.json({ nuevos: 0 });
  if (avisos.length > 200) return NextResponse.json({ error: "Mande hasta 200 avisos por vez" }, { status: 400 });
  const base = createClient(URL_BASE, PUBLICA, { auth: { persistSession: false, autoRefreshToken: false } });
  const { data, error } = await base.rpc("recibir_avisos", { p_clave: clave, p_avisos: avisos });
  if (error) {
    const estado = error.code === "42501" ? 401 : 400;
    if (estado !== 401) console.error("[Tino] avisos", error);
    return NextResponse.json({ error: estado === 401 ? "Clave de canal no válida o canal apagado" : "No se pudieron guardar los avisos" }, { status: estado });
  }
  return NextResponse.json({ nuevos: data });
}
