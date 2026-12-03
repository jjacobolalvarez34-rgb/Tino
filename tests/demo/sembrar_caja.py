# -*- coding: utf-8 -*-
"""Siembra la caja de la empresa de demostración en tino-pruebas, con datos INVENTADOS, para que
los reportes se vean: un catálogo corto de productos, medios de pago, los días de noviembre hasta
ayer en los 4 puntos (venta por producto, pagos por medio, gastos y cuadre, algunos con descuadre)
y la liquidación de Bold con su comisión y retenciones desglosadas.

Corre después de sembrar_demo.py. Se puede repetir: la huella de cada archivo no depende del día en que
se corre, y si ya hay un archivo cargado con el mismo nombre no se vuelve a cargar.
Uso: python tests/demo/sembrar_caja.py <archivo de contraseñas fuera del repo>
"""
import datetime as dt
import hashlib
import json
import random
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "rls"))
from probar_supabase import PUBLICA, pedir  # noqa: E402
from sembrar_demo import EMPRESA, PUNTOS, ok  # noqa: E402

HOY = dt.datetime.now(dt.timezone(dt.timedelta(hours=-5))).date()
PRODUCTOS = [("D-SH300", "Shampoo nutritivo 300 ml", 38_000), ("D-AC300", "Acondicionador 300 ml", 36_000),
             ("D-MA250", "Mascarilla reparadora 250 g", 45_000), ("D-SE100", "Sérum de puntas 100 ml", 52_000),
             ("D-TE200", "Termoprotector 200 ml", 41_000), ("D-KIT01", "Kit cuidado diario", 99_000),
             ("D-PE050", "Perfume capilar 50 ml", 33_000), ("D-CE001", "Cepillo desenredante", 25_000)]
MEDIOS = [("D-EF", "Efectivo", "efectivo"), ("D-TA", "Datáfono", "tarjeta"), ("D-TR", "Transferencia", "transferencia")]
VERSION = "v1"


def main():
    claves = json.loads(Path(sys.argv[1]).read_text(encoding="utf-8"))
    estado, r = pedir("POST", "/auth/v1/token?grant_type=password", PUBLICA,
                      cuerpo={"email": claves["demo.dueno"]["correo"], "password": claves["demo.dueno"]["contrasena"]})
    tok = ok(estado, r, "entrar")["access_token"]

    def leer(tabla, q):
        return ok(*pedir("GET", f"/rest/v1/{tabla}?{q}", PUBLICA, tok), tabla)

    def crear(tabla, filas):
        return ok(*pedir("POST", f"/rest/v1/{tabla}", PUBLICA, tok, filas, "return=representation"), tabla)

    if not leer("producto", "select=id&limit=1"):
        crear("producto", [{"empresa_id": EMPRESA, "codigo": c, "nombre": n, "categoria": "Cuidado capilar"} for c, n, _ in PRODUCTOS])
    if not leer("medio_pago", "select=id&limit=1"):
        crear("medio_pago", [{"empresa_id": EMPRESA, "codigo": c, "nombre": n, "tipo": t} for c, n, t in MEDIOS])
    prod = {p["codigo"]: p["id"] for p in leer("producto", "select=id,codigo")}

    # Catálogo (0019): tres secciones, el orden y el precio de cada producto, si todavía no lo tienen.
    if leer("seccion_producto", "select=id&limit=1") is not None:
        secciones = {s["nombre"]: s["id"] for s in leer("seccion_producto", "select=id,nombre")}
        for orden, nombre in enumerate(("Lavado", "Tratamientos", "Accesorios y kits")):
            if nombre not in secciones:
                secciones[nombre] = crear("seccion_producto", {"empresa_id": EMPRESA, "nombre": nombre, "orden": orden * 10})[0]["id"]
        donde = {"D-SH300": "Lavado", "D-AC300": "Lavado", "D-MA250": "Tratamientos", "D-SE100": "Tratamientos",
                 "D-TE200": "Tratamientos", "D-PE050": "Tratamientos", "D-KIT01": "Accesorios y kits", "D-CE001": "Accesorios y kits"}
        for i, (codigo, _, precio) in enumerate(PRODUCTOS):
            ok(*pedir("PATCH", f"/rest/v1/producto?id=eq.{prod[codigo]}", PUBLICA, tok,
                      {"seccion_id": secciones[donde[codigo]], "orden": i * 10}), "sección " + codigo)
            if not leer("precio_producto", f"select=id&producto_id=eq.{prod[codigo]}&limit=1"):
                ok(*pedir("POST", "/rest/v1/rpc/cambiar_precio", PUBLICA, tok,
                          {"p_producto": prod[codigo], "p_precio": precio, "p_desde": "2026-10-01"}), "precio " + codigo)
        vieja = secciones.get("Cuidado capilar")
        if vieja:
            pedir("PATCH", f"/rest/v1/seccion_producto?id=eq.{vieja}", PUBLICA, tok, {"activa": False})
    medio = {m["tipo"]: m["id"] for m in leer("medio_pago", "select=id,tipo")}

    azar = random.Random(29)
    ini, fin = dt.date(2026, 11, 1), HOY - dt.timedelta(days=1)
    jornadas, bold, fila, fila_b = [], [], 2, 2
    d = ini
    while d <= fin:
        for nombre, pid in PUNTOS.items():
            detalle, total = [], 0
            for codigo, nom, precio in azar.sample(PRODUCTOS, azar.randint(4, 7)):
                cant = azar.randint(1, 6)
                desc = precio * cant // 10 if azar.random() < 0.15 else 0
                detalle.append({"producto_id": prod[codigo], "texto_producto": nom, "cantidad": cant, "precio_lista": precio,
                                "valor": precio * cant - desc, "descuento": desc, "fila_origen": fila})
                total += precio * cant - desc
                fila += 1
            tarjeta = total * azar.randint(38, 52) // 100 // 100 * 100
            transf = total * azar.randint(15, 25) // 100 // 100 * 100
            efectivo = total - tarjeta - transf
            gasto = azar.choice([0, 0, 0, 8_000, 15_000, 22_000])
            descuadre = azar.choice([0] * 8 + [-5_000, -12_000, -45_000, 3_000])
            caja = [{"tipo": "gasto", "concepto": "Aseo y cafetería", "monto": gasto, "fila_origen": fila}] if gasto else []
            fila += 1
            jornadas.append({"punto_id": pid, "fecha": d.isoformat(), "turnos": [], "caja": caja,
                             "reporte": {"fila_origen": fila, "efectivo_contado": efectivo - gasto + descuadre,
                                         "venta_teorica": total, "descuadre": descuadre},
                             "pagos": [{"medio_pago_id": medio["efectivo"], "monto": efectivo, "fila_origen": fila + 1},
                                       {"medio_pago_id": medio["tarjeta"], "monto": tarjeta, "detalle_medio": "debito", "fila_origen": fila + 2},
                                       {"medio_pago_id": medio["transferencia"], "monto": transf, "fila_origen": fila + 3}],
                             "venta": {"total": total, "fila_origen": fila + 4, "detalle": detalle}})
            fila += 5
            # La liquidación de Bold: el pago con tarjeta del día en varias transacciones.
            resto, partes = tarjeta, azar.randint(3, 7)
            for k in range(partes):
                bruto = resto if k == partes - 1 else max(10_000, resto // (partes - k) // 100 * 100)
                resto -= bruto
                if bruto <= 0:
                    continue
                rf, ri, rc = round(bruto * 0.015), round(bruto * 0.0029), round(bruto * 0.00414)
                bold.append({"fila_origen": fila_b, "fuente": "bold", "tipo": "cobro", "fecha": d.isoformat(),
                             "hora": f"{azar.randint(9, 20):02d}:00", "punto_id": pid, "franquicia": azar.choice(["VISA", "MASTERCARD"]),
                             "tipo_tarjeta": azar.choice(["debito", "credito"]), "bruto": bruto,
                             "comision": round(bruto * 0.0299) + 300, "retenciones": rf + ri + rc,
                             "retefuente": rf, "reteiva": ri, "reteica": rc, "prestamo": 0})
                fila_b += 1
        d += dt.timedelta(days=1)

    for fuente, nombre, cuerpo in (("excel_dia", "demo caja noviembre.xlsx", {"jornadas": jornadas}),
                                   ("bold", "demo bold noviembre.xlsx", {"movimientos": bold})):
        if leer("archivo_importado", f"select=id&estado=eq.cargado&nombre=eq.{nombre.replace(' ', '%20')}"):
            print(nombre, "ya estaba")
            continue
        carga = {"fuente": fuente, "nombre": nombre, "desde": ini.isoformat(), "hasta": fin.isoformat(),
                 "hash": hashlib.sha256(f"demo-caja-{fuente}-{ini}-{VERSION}".encode()).hexdigest(), "errores": [], **cuerpo}
        estado, r = pedir("POST", "/rest/v1/rpc/importar_archivo", PUBLICA, tok, {"p": carga})
        print(nombre, "cargado" if estado < 300 else "ya estaba" if (r or {}).get("code") == "23505" else (estado, r))
    print("Caja de la demo lista:", len(jornadas), "días-punto,", len(bold), "cobros de Bold.")


if __name__ == "__main__":
    main()
