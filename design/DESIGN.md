# El Piolín POS: sistema de diseño

Actualizado: 2026-12-13. Fuente de verdad en código: `app/lib/app/theme.dart` y `app/lib/widgets/common.dart`.

## Para quién y para qué

Una taquería y tienda de abarrotes en Veracruz. Un solo celular en el mostrador lo usan la dueña
y el personal, con prisa, con las manos ocupadas, con vapor de la plancha o sol de la tarde.
La app tiene que servir para tres cosas: **tomar el pedido, cobrar y cuadrar la caja**.

## Principios

1. **El dinero que importa se rotula.** El total por cobrar y el total de cada cuenta van en una
   etiqueta amarilla con números angostos y gruesos, como el precio en cartulina de una tienda.
   Es el único adorno de la app: no se usa para nada más.
2. **Rojo solo para actuar.** Nuevo pedido, Cobrar, Mandar a cocina, Hacer corte. Nunca decorativo.
3. **Listas, no tarjetas por todo.** Las listas largas (insumos, cobradas, líneas del pedido) van
   en una sola superficie con separadores. Las tarjetas se reservan para objetos con acciones
   (una cuenta abierta) o grupos de datos (el resumen del turno).
4. **Se dice lo que es, en español llano.** Frases normales: "Debe haber en caja", "Queda poco",
   "Sin existencia", "¿Con cuánto paga?". Sin mayúsculas sostenidas, sin etiquetas encima de
   cada título, sin metadatos unidos con "·", sin flechas "→" en los botones.
5. **Un botón dice lo que hace** y el aviso repite el verbo: *Cobrar $75.00* → "A-003 cobrada".

## Color

| Token | Hex | Uso |
|---|---|---|
| `morado` (lona) | `#4B2A9B` | Barra superior, selección, folios |
| `rojo` (etiqueta) | `#D42B23` | Acciones principales |
| `amarillo` (canario) | `#F6D21E` | Etiqueta de precio y estado del turno |
| `tinta` | `#1E1530` | Texto |
| `gris` | `#625B70` | Texto secundario |
| `fondo` | `#F1EFF4` | Lienzo (gris lila frío, derivado del morado) |
| `blanco` | `#FFFFFF` | Superficies |
| `borde` | `#DDD8E4` | Bordes y separadores |

Los colores de marca (morado, rojo, amarillo, naranja) vienen de la lona y las etiquetas del local.
Los neutros son fríos a propósito: nada de crema ni beige.

## Tipografía

Una sola familia en dos anchos, empaquetada en `app/assets/google_fonts/` (licencia OFL; la app
nunca descarga fuentes y funciona sin internet desde el primer arranque):

- **Archivo Narrow 700**: títulos de pantalla, encabezados de sección, folios, precios y cifras.
  Cifras tabulares.
- **Archivo 400–800**: todo lo demás (texto, botones, etiquetas).

Escala: título de barra 26 · título 24 · encabezado de sección 18 · cuerpo 16/14 · etiqueta 12.5.
Precios: 36 (total), 27 (cuenta), 18 (línea).

## Forma

- Radio 6 en botones, campos y botones segmentados (una etiqueta recortada).
- Radio 4 en etiquetas de estado (`StatusPill`) y en la etiqueta de precio.
- Radio 10 en tarjetas y diálogos, 16 en hojas inferiores.
- Píldora completa solo en los filtros de categoría.
- Sin sombras salvo el botón flotante.

## Componentes

- **Barra superior**: morada; en las pestañas lleva el logo, el nombre de la pantalla y el estado
  del turno ("Turno abierto" / "Sin turno"). En pantallas internas: flecha de regreso y título.
- **Barra inferior**: Cuentas, Menú, Inventario, Reportes. La pestaña activa lleva un fondo
  morado suave detrás del ícono.
- **Cuenta abierta**: folio en morado a la izquierda; cliente, productos y etiquetas
  (En local / Para llevar, WhatsApp, rondas); abajo la etiqueta del total, *Agregar* y *Cobrar*.
- **Fila de insumo**: nombre; debajo, en rojo/naranja, "Sin existencia" o "Queda poco
  (mínimo N)" solo cuando hay que surtir; a la derecha la existencia en números angostos.
- **Avisos (SnackBar)**: flotantes, 2.5 s. Se muestran en el Scaffold del shell, que es también
  el dueño del botón "Nuevo pedido": así el aviso lo empuja hacia arriba en lugar de taparlo.

## Vocabulario

| Antes | Ahora |
|---|---|
| En salón / Comer en local | En local / Para comer aquí |
| En negocio | En persona |
| Confirmar Pedido · Paso 2 | Revisar pedido |
| Revisar y enviar a cocina → | Revisar pedido |
| Cobro y Liquidación | Cobrar A-003 |
| TOTAL A COBRAR / COBRAR Y REGISTRAR PAGO | Total / Cobrar $75.00 |
| EFECTIVO ESPERADO EN CAJA | Debe haber en caja |
| VENDIDO EN EL TURNO | Ventas del turno |
| Control de Almacén | (se quitó) |
| Suficiente / Poco stock | (nada) / Queda poco / Sin existencia |
| Stock bajo | Por surtir |
| Catálogo y Disponibilidad, Modificación rápida en caliente | Menú y precios: "Cambia un precio tocándolo" |
| Disponible en terminal / Agotado hoy (No vendible) | A la venta / Agotado: no aparece para vender |
