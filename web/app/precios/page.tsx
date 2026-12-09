// Los precios ahora son una sección de la portada (pedido de Jacobo, 9 dic 2026). Esta dirección se
// queda para que los enlaces que ya se compartieron sigan llevando a los precios.
import { redirect } from "next/navigation";

export default function Precios() {
  redirect("/#precios");
}
