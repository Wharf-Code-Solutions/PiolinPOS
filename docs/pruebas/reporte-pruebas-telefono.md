# PiolinPOS — Reporte de pruebas en el teléfono (F8.3)

Fecha: 2026-12-13 · Versión probada: 1.0.0 (versionCode 1 → 2 → 3, builds locales) · Flutter 3.47.9

## Equipo

| Dato | Valor |
|---|---|
| Teléfono | OPPO CPH2387 (device `OP5355`) |
| Android | 12 (API 31), build `CPH2387_11_A.51` |
| Pantalla | 720 × 1612, 320 dpi |
| Conexión | USB, `adb` (id `FEGYLB7HYS4PQ4ZD`) |
| Firma | Llave de **debug** (no existe `app/android/key.properties`; no se generó la llave de release) |

## Resumen

| Prueba | Resultado |
|---|---|
| `flutter analyze` / `flutter test` | ✔ sin problemas · 23 pruebas al inicio, 26 al final |
| `integration_test` en el teléfono (6 flujos end-to-end) | ✔ 6/6 (después de corregir 2 bugs) |
| `integration_test` en modo avión con instalación nueva | ✘ 0/6 por fuentes sin internet (F0.6, ver hallazgo 1); no es una falla funcional |
| Modo avión con el build instalado: pedido, cobro y corte | ✔ |
| Reinicio (`adb reboot`) con cuentas abiertas | ✔ las cuentas siguen ahí |
| Actualización `adb install -r` con versionCode mayor | ✔ conserva datos (1→2 y 2→3) |
| `logcat` | ✔ sin excepciones de la app al final; se encontró y corrigió una falla del escáner en release |
| Respaldo y restauración en Drive | ⛔ **bloqueado**: el cliente OAuth no está registrado (F4.5, depende de la llave de F7.3) |

## 1. Análisis y pruebas unitarias

Al inicio `flutter analyze` no tuvo observaciones y `flutter test` pasó 23/23. Al final pasan 26/26:
se agregaron 3 pruebas de regresión (ver "Bugs corregidos").

## 2. Pruebas end-to-end (`app/integration_test/`)

```bash
cd app && flutter test integration_test -d <id-del-teléfono>
```

- `app_test.dart`: los 6 flujos; `helpers.dart`: base limpia, espera, toques y datos de prueba.
- **Base limpia por prueba**: cada prueba abre un archivo SQLite propio (`it_<µs>.db`) con el esquema
  y las migraciones publicadas, y lo borra al terminar. No toca `piolinpos.db` ni el esquema.
- Se maneja la UI real (`PiolinApp`) y se verifica tanto la pantalla como lo guardado en SQLite.

| # | Flujo | Qué comprueba |
|---|---|---|
| 1 | Turno → cuenta LOCAL → modificadores → 2.ª ronda | Sin turno, "Nuevo pedido" lleva a abrir turno; fondo $500; la tortilla obligatoria bloquea "Agregar"; Harina +$3, Queso +$10, 2 piezas y nota; folio A-001; ronda 2 en la misma cuenta; modificadores, nota y "impresión pendiente" guardados |
| 2 | WhatsApp, juntar, quitar, cancelar | Canal WhatsApp y "Para llevar"; juntar A-002 en A-001; "Quitar" y "Cancelar cuenta" no se habilitan sin motivo; `VOIDED` + `audit_log`; `cancel_reason` guardado |
| 3 | Descuento, promoción, pago mixto | 10 % muestra "Indica el motivo" y bloquea el cobro; aplica la promoción vigente y **no** la vencida; mixto $30 transferencia con referencia `4321` + efectivo |
| 4 | Folio y "Agotado" | A-001…A-005 consecutivos aunque haya cancelación, unión y un turno nuevo el mismo día; producto ligado a insumo agotado por venta **o por conteo físico** se ve "Agotado" y no se agrega |
| 5 | Compra, gasto, caja y corte | Compra de 5 kg por $400 pagada de la caja (entra al inventario); gasto "Hielo" $50; entrada $200 y retiro $300; esperado $550; contado $540 → diferencia −$10 con nota |
| 6 | Reportes y exportación | Ventas, cuentas, gastos y top de productos; PDF (`%PDF-`) y CSV (encabezado, folio, acentos y ñ) generados sin errores |

Resultado final: **6/6 en verde** (≈3 min), sin excepciones ni advertencias.

> ⚠ `flutter test integration_test` **desinstala la app al terminar** (lo hace flutter_tools).
> Antes de empezar la app no estaba instalada, pero una de las corridas borró un build de debug que yo
> había instalado con datos de prueba. No hay que correr esta suite en el celular del negocio.

## 3. Resiliencia con el build instalado (release, `adb`)

Se usó `flutter build apk --release` (firmado con la llave de debug) e `adb install -r`.

**Modo avión** (`adb shell cmd connectivity airplane-mode enable`, instalación nueva):
la app arranca sin internet; se creó el producto "Taco prueba" ($25), se abrió turno con $500, se
crearon A-001, A-002 y A-003, se cobró A-003 ($75 con $100, cambio $25) y se hizo el corte
(esperado $575, contado $570, diferencia −$5 con nota). Después se abrió un turno nuevo y las dos
cuentas abiertas pasaron a él. ✔ (capturas 01–05)

**Reinicio**: con A-001 y A-002 abiertas, `adb reboot` → `adb wait-for-device` → (el teléfono tiene
bloqueo con PIN; el equipo lo desbloqueó) → `adb shell monkey -p com.wharfcode.piolinpos 1`.
El turno sigue abierto y las dos cuentas están ahí. La siguiente cuenta fue **A-004** (el folio
continúa después del reinicio). ✔ (captura 06)

**Actualización**: `flutter build apk --release --build-number=2` → `adb install -r`. Se conservan
turno, cuentas y producto; "Acerca de" muestra "Versión 1.0.0 (2)". Se repitió con versionCode 3. ✔
(capturas 07, 10, 11)

**logcat** (filtrado por el PID de la app): al final, con red, **0 excepciones**. Durante las pruebas
aparecieron los errores de fuentes sin internet (hallazgo 1) y la falla del escáner (bug 3, corregido).
El resto es ruido del sistema OPPO (`OplusStatistics`, `OpenGLRenderer fbc…`).

**Respaldo y restauración en Drive**: ⛔ bloqueado; no se probó. No existe la llave de release (F7.3),
así que no está registrado el cliente OAuth (F4.5).

## 4. Rendimiento en gama baja (2026-12-13)

El teléfono de pruebas es gama baja: MediaTek Helio G35 (MT6765), 4 GB de RAM.

- Arranque en frío: ~3 s hasta la primera pantalla. Memoria: 63 MB (PSS).
- Prueba de rendimiento en modo profile con un catálogo grande (358 insumos, 80 productos, 6 cuentas):

  ```bash
  cd app && flutter drive --profile --no-dds --driver=test_driver/perf_driver.dart \
    --target=integration_test/perf_test.dart -d <id>
  ```
  Los resúmenes quedan en `app/build/*.timeline_summary.json`.

| Escenario | Medida | Antes | Después |
|---|---|---|---|
| Tocar 30 productos al armar un pedido | Construcción promedio / peor cuadro | 70 ms / **469 ms** | 5.5 ms / **24 ms** |
| | Cuadros tarde (construcción) | 25 de 122 | 16 de 116 |
| Desplazar el inventario | Construcción promedio / peor cuadro | 16.5 ms / 125 ms | 11–12 ms / 39–45 ms |
| | Cuadros tarde (construcción) | 46 de 133 (35 %) | 13–20 de 63–77 (~25 %) |

Cambios:
- **Carrito con aviso propio** (`PosStore.cartRevision`). Agregar o quitar productos ya no redibuja
  toda la app (incluidas las pestañas ocultas, como la lista completa del inventario); solo se
  redibujan la tarjeta del producto tocado (`ListenableSelector`), la barra del carrito y la pantalla
  "Revisar pedido". Los cambios de datos (enviar, cobrar, catálogo) siguen avisando a toda la app.
- **Lista de inventario perezosa** (`SliverList` dentro de `DecoratedSliver`): solo se construyen
  las filas visibles.

Nota sobre el tiempo de dibujo: al tocar productos, el dibujo por cuadro subió de 12.9 a 17.5 ms. Se
comprobó que es el ahorro de energía del teléfono: con la interfaz casi ociosa la CPU baja de
frecuencia. Con una carga artificial que mantiene la CPU despierta, el mismo escenario da 11.6 ms de
dibujo, 3.7 ms de construcción y **0 cuadros tarde**.

Pendiente: el APK pesa 79 MB porque incluye tres arquitecturas (x86_64 sobra en celulares); compilar
por arquitectura (`--split-per-abi`) lo bajaría a ~25 MB. No se aplicó.

## Bugs corregidos

| # | Bug | Corrección | Prueba que lo cubre |
|---|---|---|---|
| 1 | Los diálogos (`askText`, `askMoney`, cliente al confirmar pedido, descuento "Otro", captura manual de código) liberaban su `TextEditingController` justo después de `await showDialog`, mientras la animación de salida aún lo usaba: "A TextEditingController was used after being disposed" y errores en cascada en debug | Nuevo `WithTextController` (`widgets/dialogs.dart`) que crea el controlador y lo libera cuando el diálogo se desmonta; se usa en los 5 diálogos | `test/dialogs_test.dart` (falla sin la corrección) + flujos 1, 2 y 5 |
| 2 | Un producto ligado a un insumo **no** se marcaba "Agotado" cuando el insumo llegaba a 0 por conteo físico o merma (solo al cobrar). Además, la escritura en SQLite no se esperaba (`repo.saveProduct` sin `await`) | `_autoMarkSoldOut` es `async`, espera el guardado, quita el producto del carrito y también se llama en `adjustStock` y `applyStockCount` | `test/store_test.dart` "conteo físico o merma que agota el insumo…" (falla sin la corrección) + flujo 4 |
| 3 | **Escáner de códigos roto en release**: R8 eliminaba el constructor de los registradores de ML Kit (`Could not instantiate …CommonComponentRegistrar`) y `mobile_scanner` lanzaba `NullPointerException`: "No se pudo abrir la cámara". En debug no pasa | `app/android/app/proguard-rules.pro` conserva esos constructores (Flutter agrega el archivo solo). Verificado en el teléfono: la cámara abre y desaparecen las advertencias | `scripts/build_release.sh` falla si R8 vuelve a quitar `BarcodeRegistrar()` (revisa `mapping/release/seeds.txt`). `flutter test` no puede cubrirlo porque R8 solo actúa en release |

## Hallazgos sin corregir

1. ✔ **Resuelto el 2026-12-13.** **Fuentes sin internet (F0.6)**. Si la app se abre por primera vez sin internet, `google_fonts` no
   descarga Domine ni Hanken Grotesk: muestra la fuente del sistema y registra excepciones
   (`Failed host lookup: 'fonts.gstatic.com'`). No hay fallas funcionales y, una vez descargadas,
   quedan guardadas. Por eso la suite `integration_test` no corre en modo avión (siempre reinstala).
   Solución: con el rediseño la app usa Archivo y Archivo Narrow, empaquetadas en
   `app/assets/google_fonts/` (9 TTF verificados por SHA-256 y licencias OFL registradas en
   `LicenseRegistry`) con `GoogleFonts.config.allowRuntimeFetching = false`. Verificado en el
   teléfono en modo avión: 0 errores de fuentes (captura 12).
2. ✔ **Resuelto el 2026-12-13.** **El aviso (SnackBar) tapa "Nuevo pedido"** unos 4 s, por ejemplo justo después de abrir el turno:
   el aviso se dibuja en el Scaffold externo del shell y no sube el botón flotante del Scaffold
   interno. En pantallas completas también tapa los botones al pie (p. ej. "Cancelar cuenta").
   Un toque en ese momento cae en el aviso. Solución: el botón "Nuevo pedido" se movió al Scaffold
   del shell (el mismo donde aparece el aviso), así que Flutter lo sube cuando hay un aviso; el aviso
   de turno cerrado pasó junto a la barra inferior y los avisos duran 2.5 s (captura 15). Un primer
   intento (quitar el Scaffold del shell) duplicaba el aviso en las cuatro pestañas; lo detectó la
   suite end-to-end y se descartó.
3. **Android Auto Backup**. Al instalar un build de debug en el teléfono aparecieron datos viejos
   (un turno cerrado del 17/11/2026) que no se crearon en esta sesión. Todo indica que Android los
   restauró de su respaldo automático (`allowBackup` está activo por omisión). Hay que decidir si se
   desactiva o se limita con `dataExtractionRules`, para que no se mezcle con el respaldo en Drive.
4. Un producto "Agotado" **no vuelve a estar disponible solo** cuando se compra el insumo; se
   reactiva a mano en Menú y precios. Es el comportamiento actual: falta confirmar si así se quiere.
5. El PDF usa Helvetica (sin Unicode completo; `pdf` lo advierte). Los acentos y la ñ (Latin-1)
   funcionan, pero un carácter fuera de Latin-1 (p. ej. un emoji en el nombre de un producto) no se
   vería. No se revisó el PDF visualmente.
6. No se probó la **lectura real** de un código de barras (solo que la cámara abre) ni la captura
   manual de código.

## Pendiente

- Respaldo y restauración en Drive: requiere F7.3 (llave de release) → F4.5 (OAuth) y repetir esta prueba.
- Decidir los hallazgos 1–4.
- Repetir modo avión, reinicio y actualización con el APK firmado con la llave de release
  (`scripts/build_release.sh`) antes de entregar.

## Estado en que quedó el teléfono

App instalada: 1.0.0 (versionCode 3), release firmado con la llave de debug. Datos de prueba: producto
"Taco prueba", un turno cerrado (−$5), un turno abierto con las cuentas A-001, A-002 y A-004. Permiso
de cámara concedido. Modo avión desactivado.

## Capturas (`docs/pruebas/capturas/`)

| Archivo | Qué muestra |
|---|---|
| `01-primer-arranque-modo-avion.png` | Primer arranque sin internet (fuente del sistema) |
| `02-cobro-modo-avion.png` | Cobro de A-003 en modo avión |
| `03-corte-confirmacion-modo-avion.png` | Confirmación del corte: contado, esperado y diferencia |
| `04-turno-cerrado-modo-avion.png` | Turno cerrado con diferencia −$5 |
| `05-cuentas-abiertas-antes-de-reiniciar.png` | A-001 y A-002 abiertas antes de `adb reboot` |
| `06-despues-de-reiniciar.png` | Las mismas cuentas después del reinicio |
| `07-despues-de-actualizar-versionCode2.png` | Datos conservados tras `adb install -r` (versionCode 2) |
| `08-reportes.png`, `09-inventario.png` | Reportes e inventario en el build instalado |
| `10-acerca-de-version.png` | "Versión 1.0.0 (2)" |
| `11-cuentas-con-fuentes-tras-actualizar.png` | Con red: fuentes de la marca y cuentas intactas (versionCode 3) |
| `12-rediseno-cuentas-modo-avion.png` | Rediseño, en modo avión, con las fuentes empaquetadas (versionCode 7) |
| `13-rediseno-inventario.png` | Nueva distribución del inventario |
| `14-rediseno-reportes.png` | Reportes con el rediseño |
| `16-inventario-lista-perezosa.png` | Inventario con la lista perezosa (mismo aspecto) |
| `15-aviso-no-tapa-nuevo-pedido.png` | Tras abrir el turno, el aviso aparece encima de "Nuevo pedido" sin taparlo |
