"use client";
// Verificar transferencias en vivo (0025, docs/REGLAS/verificacion_transferencias.md «En vivo»).
// La asesora anota lo que el cliente dice que transfirió y Tino le avisa cuando llega el aviso del
// banco: ✔ llegó, ⏳ esperando, ✘ no ha llegado. Es una señal para el punto: la conciliación de
// la mañana con el extracto sigue siendo la que confirma.
// Abajo, según los permisos: los avisos sin pareja (quien confirma conciliaciones) y conectar el
// correo del banco (quien configura la empresa).
import { useCallback, useEffect, useRef, useState } from "react";
import { Marco, useMarco } from "@/components/Marco";
import { Icono } from "@/components/Iconos";
import { puntos as leerPuntos } from "@/lib/datos";
import { fechaHora, horaBogota, hoyBogota, pesos } from "@/lib/formato";
import { base, mensaje, textoDeError } from "@/lib/supabase";

export default function PaginaVerificar() {
  return <Marco><Verificar /></Marco>;
}

type Fila = { id: string; punto_id: string; monto: number; cliente: string | null; registrada_en: string; estado: string;
  como: string | null; nota: string | null; aviso_en: string | null; pagador: string | null; minutos_espera: number };

const CADA = 10000; // cada cuánto se pregunta, en milisegundos (liviano: solo lo del día del punto)
const CLAVE_PUNTO = "tino-verificar-punto";
const aPesos = (t: string) => { const n = t.replace(/\D/g, ""); return n ? "$ " + Number(n).toLocaleString("es-CO") : ""; };
const inicioDeHoy = () => `${hoyBogota()}T00:00:00-05:00`;

// Un «din» corto: el navegador solo deja sonar después de que la persona tocó algo.
let audio: AudioContext | null = null;
function prepararSonido() {
  try { audio = audio ?? new AudioContext(); if (audio.state === "suspended") void audio.resume(); } catch { audio = null; }
}
function sonar() {
  if (!audio) return;
  const ahora = audio.currentTime;
  [880, 1320].forEach((f, i) => {
    const o = audio!.createOscillator(); const g = audio!.createGain();
    o.frequency.value = f; g.gain.setValueAtTime(0.0001, ahora + i * 0.18);
    g.gain.exponentialRampToValueAtTime(0.3, ahora + i * 0.18 + 0.02); g.gain.exponentialRampToValueAtTime(0.0001, ahora + i * 0.18 + 0.16);
    o.connect(g).connect(audio!.destination); o.start(ahora + i * 0.18); o.stop(ahora + i * 0.18 + 0.17);
  });
  try { navigator.vibrate?.([120, 60, 120]); } catch { /* sin vibración */ }
}

function Verificar() {
  const { yo, avisar, config, puede } = useMarco();
  const t = config.textos;
  const [puntos, setPuntos] = useState<Record<string, string>>({});
  const [punto, setPunto] = useState<string>(yo.punto_id ?? "");
  const [filas, setFilas] = useState<Fila[] | null>(null);
  const [error, setError] = useState("");
  const [monto, setMonto] = useState("");
  const [cliente, setCliente] = useState("");
  const [ocupado, setOcupado] = useState(false);
  const [anulando, setAnulando] = useState<string | null>(null);
  const [ahora, setAhora] = useState(Date.now());
  const antes = useRef<Record<string, string>>({});

  useEffect(() => {
    leerPuntos().then((p) => {
      setPuntos(p);
      if (!yo.punto_id) {
        const guardado = window.localStorage.getItem(CLAVE_PUNTO);
        if (guardado && p[guardado]) setPunto(guardado);
        else if (Object.keys(p).length === 1) setPunto(Object.keys(p)[0]);
      }
    }).catch((e) => setError(textoDeError(e)));
  }, [yo.punto_id]);

  const cargar = useCallback(async () => {
    if (!punto) return;
    const { data, error: er } = await base().rpc("transferencias_vivo", { p_punto: punto });
    if (er) { setError(mensaje(er)); return; }
    setError("");
    const nuevas = (data as Fila[]) ?? [];
    // ¿Alguna que esperaba ya llegó? Suena y avisa.
    const llegaron = nuevas.filter((f) => f.estado === "llego" && antes.current[f.id] === "esperando");
    if (llegaron.length) { sonar(); avisar(`Llegó la transferencia de ${pesos(llegaron[0].monto)}`); }
    antes.current = Object.fromEntries(nuevas.map((f) => [f.id, f.estado]));
    setFilas(nuevas);
    setAhora(Date.now());
  }, [punto, avisar]);

  useEffect(() => {
    setFilas(null); antes.current = {};
    void cargar();
    const reloj = setInterval(() => { if (document.visibilityState === "visible") void cargar(); }, CADA);
    const volver = () => { if (document.visibilityState === "visible") void cargar(); };
    document.addEventListener("visibilitychange", volver);
    return () => { clearInterval(reloj); document.removeEventListener("visibilitychange", volver); };
  }, [cargar]);

  async function anotar(e: React.FormEvent) {
    e.preventDefault();
    prepararSonido();
    const valor = Number(monto.replace(/\D/g, ""));
    if (!punto) { avisar(`Elija el ${t.punto}.`); return; }
    if (!valor) { avisar("Escriba cuánto transfirió."); return; }
    setOcupado(true);
    const { error: er } = await base().from("transferencia_vivo")
      .insert({ empresa_id: yo.empresa_id, punto_id: punto, monto: valor, cliente: cliente.trim() || null });
    setOcupado(false);
    if (er) { avisar(mensaje(er)); return; }
    setMonto(""); setCliente("");
    await cargar();
  }

  async function anular(id: string, nota: string) {
    const { error: er } = await base().rpc("anular_transferencia_vivo", { p_transferencia: id, p_nota: nota });
    if (er) { avisar(mensaje(er)); return; }
    setAnulando(null); avisar("Anulada"); await cargar();
  }

  function estado(f: Fila) {
    const min = Math.floor((ahora - new Date(f.registrada_en).getTime()) / 60000);
    if (f.estado === "llego") {
      return <span className="chip c-ok"><Icono id="chulo" />Llegó · {horaBogota(f.aviso_en!)}{f.pagador ? ` · ${f.pagador}` : ""}{f.como === "manual" ? " · a mano" : ""}</span>;
    }
    if (f.estado === "anulada") return <span className="chip c-neu">Anulada{f.nota ? ` · ${f.nota}` : ""}</span>;
    if (min >= f.minutos_espera) return <span className="chip c-mal"><Icono id="alerta" />No ha llegado el aviso · hace {min} min</span>;
    return <span className="chip c-esp"><Icono id="reloj" />Esperando el aviso · {min < 1 ? "hace menos de 1 min" : `hace ${min} min`}</span>;
  }

  const esperando = (filas ?? []).filter((f) => f.estado === "esperando");
  const tarde = esperando.filter((f) => (ahora - new Date(f.registrada_en).getTime()) / 60000 >= f.minutos_espera);
  return (
    <>
      <header className="m-encabezado">
        <h1>Verificar transferencias</h1>
        <p className="m-contexto">Anote lo que el cliente dice que transfirió. Cuando el banco avise, aquí sale «✔ Llegó» con la hora y quién pagó, y suena.</p>
      </header>
      {!yo.punto_id && Object.keys(puntos).length > 1 && (
        <div className="campo"><label htmlFor="v-punto">{t.Punto}</label>
          <select id="v-punto" value={punto} onChange={(e) => { setPunto(e.target.value); window.localStorage.setItem(CLAVE_PUNTO, e.target.value); }}>
            <option value="">Elija el {t.punto}</option>
            {Object.entries(puntos).map(([k, v]) => <option key={k} value={k}>{v}</option>)}
          </select></div>
      )}
      {error && <div className="nota mal" role="alert"><b>{error}</b></div>}

      {punto && puede("registrar_caja") && (
        <form className="m-form m-tarjeta-suave" onSubmit={anotar}>
          <div className="m-dos">
            <div className="campo"><label htmlFor="v-monto">¿Cuánto transfirió?</label>
              <input id="v-monto" type="text" inputMode="numeric" className="num" placeholder="$ 0" autoComplete="off"
                value={monto} onChange={(e) => setMonto(aPesos(e.target.value))} style={{ fontSize: 22 }} /></div>
            <div className="campo"><label htmlFor="v-cliente">Cliente (opcional)</label>
              <input id="v-cliente" type="text" value={cliente} onChange={(e) => setCliente(e.target.value)} maxLength={80} /></div>
          </div>
          <div className="m-pie-acciones">
            <button type="submit" className="boton" disabled={ocupado}>{ocupado ? "Anotando…" : "Esperar el aviso"}</button>
          </div>
        </form>
      )}

      {tarde.length > 0 && (
        <div className="nota mal" role="alert"><span className="cuerpo">
          <b>{tarde.length === 1 ? "Una transferencia no tiene aviso del banco" : `${tarde.length} transferencias no tienen aviso del banco`}</b>
          <span>Pasaron {tarde[0].minutos_espera} minutos. Confírmelo con la encargada. Si el aviso llega después, cambia sola a ✔.</span>
        </span></div>
      )}

      {punto && !filas && !error && [0, 1].map((i) => <div key={i} className="m-esqueleto" style={{ height: 64 }} />)}
      {filas && filas.length === 0 && <p className="m-contexto">Hoy no hay transferencias anotadas en {puntos[punto] ?? `este ${t.punto}`}.</p>}
      {filas && filas.length > 0 && (
        <ul className="m-lista" aria-live="polite">
          {filas.map((f) => (
            <li key={f.id} className="m-usuario">
              <div className="m-usuario-quien">
                <span className="m-fila-texto">
                  <b className="num" style={{ fontSize: 20 }}>{pesos(f.monto)}</b>
                  <span>Anotada {horaBogota(f.registrada_en)}{f.cliente ? ` · ${f.cliente}` : ""}</span>
                  <span>{estado(f)}</span>
                </span>
              </div>
              {f.estado === "esperando" && (anulando === f.id
                ? <Nota etiqueta="¿Por qué la anula?" boton="Anular" alCancelar={() => setAnulando(null)} alListo={(n) => anular(f.id, n)} />
                : <div className="m-compromiso-acciones"><button className="boton texto compacto" onClick={() => setAnulando(f.id)}>Anular (me equivoqué)</button></div>)}
            </li>
          ))}
        </ul>
      )}

      {puede("confirmar_conciliacion") && <AvisosSinPareja puntos={puntos} recargar={cargar} />}
      {puede("ajustes_empresa") && <Canales puntos={puntos} />}
    </>
  );
}

function Nota({ etiqueta, boton, alCancelar, alListo }: { etiqueta: string; boton: string; alCancelar: () => void; alListo: (nota: string) => void }) {
  const [nota, setNota] = useState("");
  return (
    <form className="m-form" onSubmit={(e) => { e.preventDefault(); if (nota.trim()) alListo(nota.trim()); }}>
      <div className="campo"><label htmlFor="v-nota">{etiqueta}</label>
        <input id="v-nota" type="text" value={nota} onChange={(e) => setNota(e.target.value)} maxLength={200} autoFocus /></div>
      <div className="m-pie-acciones">
        <button type="button" className="boton secundario compacto" onClick={alCancelar}>Cancelar</button>
        <button type="submit" className="boton compacto" disabled={!nota.trim()}>{boton}</button>
      </div>
    </form>
  );
}

type Aviso = { id: string; recibido_en: string; monto: number | null; pagador: string | null; estado: string; texto: string };
type Esperando = { id: string; punto_id: string; monto: number; registrada_en: string; cliente: string | null };

// Para quien confirma conciliaciones: avisos de hoy que no se emparejaron solos.
function AvisosSinPareja({ puntos, recargar }: { puntos: Record<string, string>; recargar: () => Promise<void> }) {
  const { avisar } = useMarco();
  const [avisos, setAvisos] = useState<Aviso[] | null>(null);
  const [abierto, setAbierto] = useState<{ id: string; accion: "emparejar" | "descartar" } | null>(null);
  const [opciones, setOpciones] = useState<Esperando[]>([]);
  const [elegida, setElegida] = useState("");
  const [vuelta, setVuelta] = useState(0);

  useEffect(() => {
    const leer = () => base().from("aviso_banco").select("id,recibido_en,monto,pagador,estado,texto")
      .in("estado", ["libre", "por_revisar"]).eq("tipo", "entrada").gte("recibido_en", inicioDeHoy()).order("recibido_en", { ascending: false })
      .then(({ data, error }) => { if (!error) setAvisos((data as Aviso[]) ?? []); });
    void leer();
    const reloj = setInterval(() => { if (document.visibilityState === "visible") void leer(); }, CADA * 3);
    return () => clearInterval(reloj);
  }, [vuelta]);

  async function abrirEmparejar(a: Aviso) {
    setAbierto({ id: a.id, accion: "emparejar" }); setElegida("");
    const { data } = await base().from("transferencia_vivo").select("id,punto_id,monto,registrada_en,cliente")
      .eq("estado", "esperando").eq("monto", a.monto ?? 0).gte("registrada_en", inicioDeHoy()).order("registrada_en");
    setOpciones((data as Esperando[]) ?? []);
  }
  async function hacer(nombre: string, args: Record<string, unknown>, ok: string) {
    const { error } = await base().rpc(nombre, args);
    if (error) { avisar(mensaje(error)); return; }
    avisar(ok); setAbierto(null); setVuelta((v) => v + 1); await recargar();
  }

  if (!avisos || avisos.length === 0) return null;
  return (
    <section aria-labelledby="sin-pareja">
      <h2 id="sin-pareja" className="m-mas-grupo">Avisos del banco sin pareja hoy</h2>
      <p className="m-contexto">Llegaron y Tino no supo de qué transferencia son: nadie la anotó, o dos {Object.keys(puntos).length > 1 ? "puntos" : "anotaciones"} tienen el mismo valor.</p>
      <ul className="m-lista">
        {avisos.map((a) => (
          <li key={a.id} className="m-usuario">
            <span className="m-fila-texto">
              <b className="num">{pesos(a.monto)}</b>
              <span>{horaBogota(a.recibido_en)}{a.pagador ? ` · ${a.pagador}` : ""}</span>
              <span>{a.estado === "por_revisar" ? <span className="chip c-rev">Por revisar: hay más de una posible</span> : <span className="chip c-esp">Nadie la anotó</span>}</span>
            </span>
            {abierto?.id === a.id && abierto.accion === "emparejar" && (
              opciones.length === 0
                ? <p className="pequeno">No hay transferencias esperando por {pesos(a.monto)} hoy.</p>
                : <>
                    <fieldset className="m-opciones"><legend>¿De cuál es?</legend>
                      {opciones.map((o) => (
                        <label key={o.id} className="m-opcion">
                          <input type="radio" name={`op-${a.id}`} checked={elegida === o.id} onChange={() => setElegida(o.id)} />
                          {puntos[o.punto_id] ?? ""} · anotada {horaBogota(o.registrada_en)}{o.cliente ? ` · ${o.cliente}` : ""}
                        </label>
                      ))}
                    </fieldset>
                    {elegida && <Nota etiqueta="¿Cómo lo supo? (queda en la auditoría)" boton="Emparejar" alCancelar={() => setAbierto(null)}
                      alListo={(n) => hacer("emparejar_a_mano", { p_transferencia: elegida, p_aviso: a.id, p_nota: n }, "Emparejada")} />}
                  </>
            )}
            {abierto?.id === a.id && abierto.accion === "descartar" && (
              <Nota etiqueta="¿Por qué no es de un cliente?" boton="Descartar" alCancelar={() => setAbierto(null)}
                alListo={(n) => hacer("descartar_aviso", { p_aviso: a.id, p_nota: n }, "Aviso descartado")} />
            )}
            {abierto?.id !== a.id && (
              <div className="m-compromiso-acciones">
                <button className="boton secundario compacto" onClick={() => abrirEmparejar(a)}>Emparejar</button>
                <button className="boton texto compacto" onClick={() => setAbierto({ id: a.id, accion: "descartar" })}>No es de un cliente</button>
              </div>
            )}
          </li>
        ))}
      </ul>
    </section>
  );
}

// Lo que la dueña necesita para conectar su correo sola: el programa ya armado con la dirección de
// Tino y la clave del canal, y los pasos en orden. La clave se ve una sola vez.
function ProgramaListo({ clave, alCerrar }: { clave: string; alCerrar: () => void }) {
  const { avisar } = useMarco();
  const [programa, setPrograma] = useState("");
  useEffect(() => {
    fetch("/avisos-gmail.gs").then((r) => r.text()).then((texto) => setPrograma(texto
      .replace("'https://SU-TINO.vercel.app'", `'${window.location.origin}'`)
      .replace("'tino_PEGUE_AQUI_LA_CLAVE'", `'${clave}'`))).catch(() => setPrograma(""));
  }, [clave]);
  const copiar = (texto: string, ok: string) => navigator.clipboard.writeText(texto).then(() => avisar(ok), () => avisar("No se pudo copiar: selecciónelo y cópielo a mano."));
  return (
    <div className="nota ok" role="status"><span className="cuerpo">
      <b>Listo. Ahora, desde un computador, en la cuenta de Gmail donde llegan las alertas del banco:</b>
      <ol className="pequeno" style={{ margin: 0, paddingLeft: 20, display: "flex", flexDirection: "column", gap: 4 }}>
        <li>Toque «Copiar el programa» (ya lleva la dirección de Tino y su clave).</li>
        <li>Abra <a href="https://script.google.com/home/projects/create" target="_blank" rel="noopener">script.google.com</a> con esa cuenta: se abre un proyecto nuevo.</li>
        <li>Borre lo que trae, pegue el programa y guarde (el ícono del disquete).</li>
        <li>Arriba, elija «instalar» y toque «Ejecutar». Google pide permiso para leer el correo: acéptelo.</li>
        <li>Haga una transferencia pequeña a su cuenta: en uno o dos minutos, aquí abajo cambia «Último aviso».</li>
      </ol>
      <span className="pequeno">Su clave: <code className="m-clave" style={{ wordBreak: "break-all" }}>{clave}</code></span>
      <span className="pequeno">La clave se muestra solo esta vez. Si se pierde, conecte otro correo y apague este.</span>
      <span className="m-compromiso-acciones">
        <button className="boton compacto" disabled={!programa} onClick={() => copiar(programa, "Programa copiado: péguelo en script.google.com")}><Icono id="copiar" />Copiar el programa</button>
        <button className="boton secundario compacto" onClick={() => copiar(clave, "Clave copiada")}>Copiar solo la clave</button>
        <button className="boton texto compacto" onClick={alCerrar}>Ya lo instalé</button>
      </span>
    </span></div>
  );
}

type Canal = { id: string; nombre: string; tipo: string; activo: boolean; ultimo_aviso_en: string | null; punto_id: string | null };

// Para quien configura la empresa: por dónde llegan los avisos (el Gmail del banco).
function Canales({ puntos }: { puntos: Record<string, string> }) {
  const { avisar } = useMarco();
  const [canales, setCanales] = useState<Canal[] | null>(null);
  const [nuevo, setNuevo] = useState(false);
  const [nombre, setNombre] = useState("");
  const [clave, setClave] = useState("");
  const [vuelta, setVuelta] = useState(0);
  useEffect(() => {
    base().from("canal_aviso").select("id,nombre,tipo,activo,ultimo_aviso_en,punto_id").order("creado_en")
      .then(({ data, error }) => { if (!error) setCanales((data as Canal[]) ?? []); });
  }, [vuelta]);

  async function crear(e: React.FormEvent) {
    e.preventDefault();
    if (nombre.trim().length < 3) { avisar("Escriba un nombre, por ejemplo «Gmail de la tienda»."); return; }
    const { data, error } = await base().rpc("crear_canal_aviso", { p_nombre: nombre.trim() });
    if (error) { avisar(mensaje(error)); return; }
    setClave(String(data)); setNuevo(false); setNombre(""); setVuelta((v) => v + 1);
  }
  async function cambiar(c: Canal) {
    const { error } = await base().from("canal_aviso").update({ activo: !c.activo }).eq("id", c.id);
    if (error) { avisar(mensaje(error)); return; }
    avisar(c.activo ? "Canal apagado: sus avisos ya no entran" : "Canal prendido"); setVuelta((v) => v + 1);
  }

  return (
    <section aria-labelledby="canales">
      <h2 id="canales" className="m-mas-grupo">Correo del banco</h2>
      <p className="m-contexto">De dónde salen los avisos: el correo donde el banco manda las alertas de cada pago recibido. Un pequeño programa de Google (Apps Script) los reenvía a Tino cada minuto.</p>
      {clave && <ProgramaListo clave={clave} alCerrar={() => setClave("")} />}
      {canales && canales.length > 0 && (
        <ul className="m-lista">
          {canales.map((c) => (
            <li key={c.id} className="m-usuario">
              <span className="m-fila-texto">
                <b>{c.nombre}{c.punto_id ? ` · ${puntos[c.punto_id] ?? ""}` : ""}</b>
                <span>{c.ultimo_aviso_en ? `Último aviso: ${fechaHora(c.ultimo_aviso_en)}` : "Todavía no ha llegado ningún aviso"}</span>
                <span>{c.activo ? <span className="chip c-ok">Prendido</span> : <span className="chip c-neu">Apagado</span>}</span>
              </span>
              <div className="m-compromiso-acciones"><button className="boton texto compacto" onClick={() => cambiar(c)}>{c.activo ? "Apagar" : "Prender"}</button></div>
            </li>
          ))}
        </ul>
      )}
      {!nuevo
        ? <button className="boton secundario" style={{ alignSelf: "flex-start" }} onClick={() => setNuevo(true)}><Icono id="mas" />Conectar un correo</button>
        : <form className="m-form m-tarjeta-suave" onSubmit={crear}>
            <div className="campo"><label htmlFor="c-nombre">Nombre del canal</label>
              <input id="c-nombre" type="text" value={nombre} onChange={(e) => setNombre(e.target.value)} maxLength={80} autoFocus placeholder="Gmail de la tienda" /></div>
            <div className="m-pie-acciones">
              <button type="button" className="boton secundario" onClick={() => setNuevo(false)}>Cancelar</button>
              <button type="submit" className="boton">Crear y ver la clave</button>
            </div>
          </form>}
    </section>
  );
}
