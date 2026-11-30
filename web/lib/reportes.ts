// Reportes de administración (docs/MAPA.md, 0016). Las sumas las hace la base (funciones con
// los permisos de quien consulta): la pantalla recibe pocas filas.
import { base, mensaje } from "./supabase";

export type VentaProducto = { mes: string; punto_id: string; producto_id: string | null; producto: string;
  cantidad: number; valor: number; descuento: number; regalos: number };
export type Comision = { mes: string; punto_id: string | null; fuente: "bold" | "redeban"; transacciones: number; vendido: number;
  comision: number; retefuente: number; reteiva: number; reteica: number; retenciones: number; neto: number; sin_desglose: number };
export type CuadreDia = { fecha: string; punto_id: string; estado: string; venta_teorica: number | null; efectivo_contado: number | null;
  descuadre: number | null; efectivo: number; tarjeta: number; transferencia: number; otros_pagos: number;
  gastos: number; consignaciones: number; base: number };

async function rpc<T>(nombre: string, desde: string, hasta: string): Promise<T[]> {
  const { data, error } = await base().rpc(nombre, { p_desde: desde, p_hasta: hasta });
  if (error) throw new Error(mensaje(error));
  return (data ?? []) as T[];
}

export const ventaProducto = (desde: string, hasta: string) => rpc<VentaProducto>("reporte_venta_producto", desde, hasta);
export const comisiones = (desde: string, hasta: string) => rpc<Comision>("reporte_comisiones", desde, hasta);
export const cuadre = (desde: string, hasta: string) => rpc<CuadreDia>("reporte_cuadre", desde, hasta);
