// Pruebas end-to-end en el teléfono (F8.3).
//
//   cd app && flutter test integration_test -d <id-del-teléfono>
//
// Cada prueba usa una base SQLite limpia (archivo propio, ver helpers.dart) y maneja la UI real.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:piolinpos/core/dates.dart';
import 'package:piolinpos/core/ids.dart';
import 'package:piolinpos/core/money.dart';
import 'package:piolinpos/data/models.dart';
import 'package:piolinpos/data/pos_store.dart';
import 'package:piolinpos/services/report_export.dart';

import 'helpers.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('turno con fondo → cuenta LOCAL con modificadores → segunda ronda', (t) async {
    final store = await openCleanStore();
    final cat = await seedCatalogo(store);
    await pumpApp(t, store);

    // Sin turno, "Nuevo pedido" lleva a abrir el turno.
    await tapText(t, 'Nuevo pedido');
    await enter(t, fieldWithLabel('Fondo inicial'), '500');
    await tap(t, filled('Abrir turno'));
    await waitUntil(t, () => store.hasOpenShift, what: 'turno abierto');
    expect(store.openShift!.openingCashCents, 50000);

    // Cuenta nueva: taco con hoja de opciones (tortilla obligatoria + extra + 2 piezas + nota).
    await pumpFor(t, const Duration(milliseconds: 600));
    await tapText(t, 'Nuevo pedido');
    await tapText(t, 'Taco pastor');
    await waitFor(t, find.text('Tortilla'));
    expect(await filledEnabled(t, 'Agregar 1 por \$18.00'), isFalse, reason: 'tortilla obligatoria sin elegir');
    await tapText(t, 'Harina +\$3.00');
    await tapText(t, 'Queso +\$10.00');
    await tap(t, find.byTooltip('Uno más'));
    await enter(t, fieldWithLabel('Nota para cocina (opcional)'), 'Salsa aparte');
    await tap(t, filled('Agregar 2 por \$62.00'));
    expect(store.cartCount, 2);

    await tapText(t, 'Bebidas');
    await tapText(t, 'Refresco 600 ml');
    expect(store.cartSubtotalCents, 8700);

    await tapText(t, 'Revisar pedido');
    await tapText(t, 'Cambiar');
    await enter(t, fieldWithHint('Nombre del cliente'), 'Mesa 3');
    await tap(t, filled('Guardar'));
    await tap(t, filled('Mandar a cocina'));
    await waitUntil(t, () => store.openOrders.length == 1, what: 'cuenta creada');

    final order = store.openOrders.single;
    expect(order.folio, 'A-001');
    expect(order.customer, 'Mesa 3');
    expect(order.channel, OrderChannel.local);
    expect(order.destination, OrderDestination.local);
    expect(order.subtotalCents, 8700);
    await waitFor(t, find.text('Mesa 3'));

    // Segunda ronda desde la tarjeta de la cuenta.
    await tap(t, filled('Agregar'));
    await waitFor(t, find.text('Agregar a A-001'));
    await tapText(t, 'Bebidas');
    await tapText(t, 'Refresco 600 ml');
    await tapText(t, 'Refresco 600 ml');
    await tapText(t, 'Revisar pedido');
    await tap(t, filled('Agregar ronda a A-001'));
    await waitUntil(t, () => order.rounds.length == 2, what: 'segunda ronda');
    await waitFor(t, find.text('2 rondas'));
    expect(store.openOrders.length, 1);
    expect(order.subtotalCents, 13700);

    // Lo guardado en SQLite coincide (modificadores, nota, rondas con impresión pendiente).
    final saved = (await store.repo.loadOrders('id = ?', [order.id])).single;
    expect(saved.rounds.length, 2);
    expect(saved.rounds.every((r) => r.printStatus == PrintStatus.pendiente), isTrue);
    final taco = saved.lines.firstWhere((l) => l.productId == cat.taco.id);
    expect(taco.qty, 2);
    expect(taco.modifiers.map((m) => m.name).toSet(), {'Harina', 'Queso'});
    expect(taco.note, 'Salsa aparte');
    expect(saved.subtotalCents, 13700);
  });

  testWidgets('cuenta WhatsApp, juntar cuentas, quitar producto y cancelar con motivo', (t) async {
    final store = await openCleanStore();
    final cat = await seedCatalogo(store);
    await store.openNewShift(0);
    await pumpApp(t, store);

    // Cuenta por WhatsApp para llevar, desde la UI.
    await tapText(t, 'Nuevo pedido');
    await tapText(t, 'Bebidas');
    await tapText(t, 'Refresco 600 ml');
    await tapText(t, 'Revisar pedido');
    await tapText(t, 'Para llevar');
    await tapText(t, 'WhatsApp');
    await tapText(t, 'Cambiar');
    await enter(t, fieldWithHint('Nombre del cliente'), 'Luis');
    await tap(t, filled('Guardar'));
    await tap(t, filled('Mandar a cocina'));
    await waitUntil(t, () => store.openOrders.length == 1, what: 'cuenta WhatsApp');
    final a = store.openOrders.single;
    expect(a.channel, OrderChannel.whatsapp);
    expect(a.destination, OrderDestination.llevar);
    await waitFor(t, find.text('WhatsApp'));

    final b = await quickOrder(store, {cat.taco: 2}, customer: 'Luis mesa');
    expect(b.folio, 'A-002');
    await pumpFor(t, const Duration(milliseconds: 500));

    // Juntar B en A desde el detalle de A.
    await tapText(t, 'Luis');
    await waitFor(t, find.text('Cuenta A-001'));
    await tap(t, filled('Juntar cuenta'));
    await tap(t, find.text('Luis mesa').last);
    await waitUntil(t, () => b.status == OrderStatus.fusionada, what: 'cuentas juntadas');
    expect(a.itemCount, 3);
    expect(store.openOrders.map((o) => o.id), [a.id]);

    // Quitar el refresco: el motivo es obligatorio.
    await tap(t, find.byTooltip('Quitar'));
    await waitFor(t, find.text('Quitar 1× Refresco 600 ml'));
    expect(await filledEnabled(t, 'Quitar'), isFalse, reason: 'sin motivo no se puede quitar');
    await tapText(t, 'Ya no lo quiso');
    await tap(t, filled('Quitar'));
    await waitUntil(t, () => a.lines.every((l) => l.productId != cat.refresco.id), what: 'producto quitado');
    expect(a.subtotalCents, 3600);
    final voided = await store.repo.db.query('order_items', where: "order_id = ? AND status = 'VOIDED'", whereArgs: [a.id]);
    expect(voided.single['void_reason'], 'Ya no lo quiso');
    final audit = await store.repo.db.query('audit_log', where: "entity_id = ? AND action = 'VOID_ITEM'", whereArgs: [a.id]);
    expect(audit, hasLength(1));

    // Cancelar la cuenta con motivo.
    await tapText(t, 'Cancelar cuenta');
    await waitFor(t, find.text('Cancelar A-001'));
    expect(await filledEnabled(t, 'Cancelar cuenta'), isFalse, reason: 'sin motivo no se cancela');
    await tapText(t, 'Cliente se retiró');
    await tap(t, filled('Cancelar cuenta'));
    await waitUntil(t, () => a.status == OrderStatus.cancelada, what: 'cuenta cancelada');
    final row = (await store.repo.db.query('orders', where: 'id = ?', whereArgs: [a.id])).single;
    expect(row['status'], 'CANCELLED');
    expect(row['cancel_reason'], 'Cliente se retiró');
    await waitFor(t, find.text('1 cuenta cancelada en este turno'));
    expect(store.openOrders, isEmpty);
  });

  testWidgets('descuento % exige motivo, promoción vigente y pago mixto con referencia', (t) async {
    final store = await openCleanStore();
    final cat = await seedCatalogo(store);
    await store.openNewShift(0);
    final now = DateTime.now();
    await store.savePromotion(Promotion(
      id: newId(),
      name: 'Refrescos 20%',
      type: PromotionType.percentOff,
      percentBp: 2000,
      startsOn: businessDate(now.subtract(const Duration(days: 1))),
      endsOn: businessDate(now.add(const Duration(days: 1))),
      products: {cat.refresco.id: 1},
    ));
    await store.savePromotion(Promotion(
      id: newId(),
      name: 'Promo vencida',
      type: PromotionType.percentOff,
      percentBp: 5000,
      endsOn: businessDate(now.subtract(const Duration(days: 2))),
      products: {cat.taco.id: 1},
    ));
    final order = await quickOrder(store, {cat.taco: 2, cat.refresco: 2}, customer: 'Marta');
    expect(order.subtotalCents, 8600);
    final expected = store.quote(order, discountBp: 1000);
    expect(expected.promoDiscountCents, 1000);
    await pumpApp(t, store);

    await tap(t, filled('Cobrar'));
    await waitFor(t, find.text('Cobrar A-001'));
    expect(find.text('Refrescos 20%'), findsOneWidget);
    expect(find.text('Promo vencida'), findsNothing);

    await tapText(t, '10%');
    expect(find.text('Indica el motivo'), findsOneWidget);
    final payLabel = 'Cobrar ${formatMoney(expected.totalCents)}';
    expect(await filledEnabled(t, payLabel), isFalse);

    await tapText(t, 'Mixto');
    await enter(t, fieldWithHint('0.00'), '30');
    await enter(t, fieldWithHint('Referencia o últimos dígitos (opcional)'), '4321');
    await tapText(t, 'Exacto');
    expect(await filledEnabled(t, payLabel), isFalse, reason: 'aún falta el motivo del descuento');
    await tapText(t, 'Cliente frecuente');
    expect(await filledEnabled(t, payLabel), isTrue);
    await tap(t, filled(payLabel));
    await waitUntil(t, () => order.status == OrderStatus.cobrada, what: 'cuenta cobrada');

    expect(order.totalCents, expected.totalCents);
    final row = (await store.repo.db.query('orders', where: 'id = ?', whereArgs: [order.id])).single;
    expect(row['discount_bp'], 1000);
    expect(row['discount_reason'], 'Cliente frecuente');
    expect(row['total_cents'], expected.totalCents);
    final payments = await store.repo.db.query('payments', where: 'order_id = ?', whereArgs: [order.id]);
    final transfer = payments.singleWhere((p) => p['method'] == 'TRANSFER');
    final cash = payments.singleWhere((p) => p['method'] == 'CASH');
    expect(transfer['amount_cents'], 3000);
    expect(transfer['reference'], '4321');
    expect(cash['amount_cents'], expected.totalCents - 3000);
    final promos = await store.repo.db.query('order_promotions', where: 'order_id = ?', whereArgs: [order.id]);
    expect(promos.single['promotion_name'], 'Refrescos 20%');
    expect(promos.single['discount_cents'], 1000);
    expect(store.shiftSummary!.transferSalesCents, 3000);
  });

  testWidgets('folio diario consecutivo y producto con insumo agotado aparece "Agotado"', (t) async {
    final store = await openCleanStore();
    final cat = await seedCatalogo(store);
    await store.openNewShift(0);

    final o1 = await quickOrder(store, {cat.refresco: 1});
    final o2 = await quickOrder(store, {cat.refresco: 1});
    final o3 = await quickOrder(store, {cat.refresco: 1});
    expect([o1.folio, o2.folio, o3.folio], ['A-001', 'A-002', 'A-003']);
    await store.cancelOrder(o2, 'Pedido duplicado');
    await store.mergeOrders(target: o1, source: o3);
    final o4 = await quickOrder(store, {cat.refresco: 1});
    expect(o4.folio, 'A-004', reason: 'cancelar o juntar no reutiliza folios');
    // Nuevo turno el mismo día operativo: el folio sigue.
    await store.closeCurrentShift(countedCashCents: store.shiftSummary!.expectedCashCents);
    await store.openNewShift(0);
    final o5 = await quickOrder(store, {cat.refresco: 1});
    expect(o5.folio, 'A-005');

    // Coca: 2 piezas en inventario; al vender 2 se agota.
    final coca = InventoryItem(id: newId(), name: 'Coca 600 inv', categoryId: 'inv-bebidas', unit: InventoryUnit.pza);
    await store.saveInventoryItem(coca, initialStockMilli: 2000);
    final cocaP = Product(id: newId(), name: 'Coca 600 ml', priceCents: 2200, categoryId: 'bebidas', inventoryItemId: coca.id);
    await store.saveProduct(cocaP);
    // Sprite: el conteo físico la deja en 0.
    final sprite = InventoryItem(id: newId(), name: 'Sprite 600 inv', categoryId: 'inv-bebidas', unit: InventoryUnit.pza);
    await store.saveInventoryItem(sprite, initialStockMilli: 5000);
    final spriteP = Product(id: newId(), name: 'Sprite 600 ml', priceCents: 2200, categoryId: 'bebidas', inventoryItemId: sprite.id);
    await store.saveProduct(spriteP);

    final venta = await quickOrder(store, {cocaP: 2});
    await payCash(store, venta);
    expect(store.inventoryItemById(coca.id)!.stockMilli, 0);
    expect(cocaP.available, isFalse);
    await store.applyStockCount({store.inventoryItemById(sprite.id)!: 0});
    expect(spriteP.available, isFalse, reason: 'conteo físico en 0 debe agotar el producto ligado');

    // Persistido en SQLite.
    final reloaded = await store.repo.loadProducts();
    expect(reloaded.firstWhere((p) => p.id == cocaP.id).available, isFalse);
    expect(reloaded.firstWhere((p) => p.id == spriteP.id).available, isFalse);

    // En el menú se ven "Agotado" y no se pueden agregar.
    await pumpApp(t, store);
    await goTab(t, Icons.restaurant_menu);
    await tapText(t, 'Bebidas');
    final cocaTile = find.ancestor(of: find.text('Coca 600 ml'), matching: find.byType(Stack)).first;
    final spriteTile = find.ancestor(of: find.text('Sprite 600 ml'), matching: find.byType(Stack)).first;
    expect(find.descendant(of: cocaTile, matching: find.text('Agotado')), findsOneWidget);
    expect(find.descendant(of: spriteTile, matching: find.text('Agotado')), findsOneWidget);
    await tapText(t, 'Coca 600 ml');
    expect(store.cartIsEmpty, isTrue);
  });

  testWidgets('compra de insumo, gasto de caja, entrada/retiro y corte con diferencia', (t) async {
    final store = await openCleanStore();
    final cat = await seedCatalogo(store);
    await store.openNewShift(100000);
    final pastor = InventoryItem(id: newId(), name: 'Pastor', categoryId: 'inv-carnes', unit: InventoryUnit.kg);
    await store.saveInventoryItem(pastor);
    final venta = await quickOrder(store, {cat.refresco: 4});
    await payCash(store, venta); // +$100 en efectivo
    await pumpApp(t, store);

    // Compra de 5 kg de pastor por $400 pagada de la caja.
    await goTab(t, Icons.inventory_2);
    await tapText(t, 'Compra');
    await tapText(t, 'No inventariado (texto libre)');
    await t.scrollUntilVisible(find.text('Pastor (kg)'), 200, scrollable: find.byType(Scrollable).last);
    await tap(t, find.text('Pastor (kg)').last);
    await enter(t, fieldWithHint('Cantidad'), '5');
    await enter(t, fieldWithHint('Costo total'), '400');
    await tapText(t, 'Pagado con dinero de la caja');
    await tap(t, filled('Guardar compra de \$400.00'));
    await waitUntil(t, () => store.inventoryItemById(pastor.id)!.stockMilli == 5000, what: 'compra en inventario');
    final compra = store.shiftExpenses.single;
    expect(compra.amountCents, 40000);
    expect(compra.paidFromRegister, isTrue);
    final movs = await store.repo.loadMovements(pastor.id);
    expect(movs.single.type, MovementType.purchase);

    // Gasto imprevisto de $50 pagado de la caja.
    await tapText(t, 'Gasto');
    await enter(t, fieldWithHint('Ej. Hielo, gas, refacción…'), 'Hielo');
    await enter(t, fieldWithHint('0.00'), '50');
    await tap(t, filled('Guardar gasto'));
    await waitUntil(t, () => store.shiftExpenses.length == 2, what: 'gasto registrado');

    // Turno: entrada de $200 y retiro de $300.
    await goTab(t, Icons.receipt_long);
    await tapText(t, 'Ventas del turno');
    await waitFor(t, find.text('Debe haber en caja'));
    await tap(t, filled('Entrada'));
    await enter(t, fieldWithHint('0.00'), '200');
    await tap(t, filled('Aceptar'));
    await tapText(t, 'Más cambio');
    await tap(t, filled('Guardar'));
    await waitUntil(t, () => store.shiftMovements.length == 1, what: 'entrada');
    await tap(t, filled('Retiro'));
    await enter(t, fieldWithHint('0.00'), '300');
    await tap(t, filled('Aceptar'));
    await tapText(t, 'Depósito al banco');
    await tap(t, filled('Guardar'));
    await waitUntil(t, () => store.shiftMovements.length == 2, what: 'retiro');

    // 1000 + 100 − 400 − 50 + 200 − 300 = 550
    expect(store.shiftSummary!.expectedCashCents, 55000);
    expect(find.text(formatMoney(55000)), findsWidgets);

    // Corte: se cuentan $540 → diferencia −$10 con nota.
    await tap(t, filled('Hacer corte y cerrar turno'));
    await enter(t, fieldWithHint('0.00'), '540');
    await tap(t, filled('Aceptar'));
    await waitFor(t, find.textContaining('Diferencia: -\$10.00'));
    await tap(t, filled('Cerrar turno'));
    await enter(t, fieldWithHint('Explica la diferencia (opcional)'), 'Faltaron 10 pesos');
    await tap(t, filled('Guardar'));
    await waitUntil(t, () => !store.hasOpenShift, what: 'turno cerrado');

    final shift = (await store.repo.db.query('shifts')).single;
    expect(shift['status'], 'CLOSED');
    expect(shift['expected_cash_cents'], 55000);
    expect(shift['counted_cash_cents'], 54000);
    expect(shift['difference_cents'], -1000);
    expect(shift['notes'], 'Faltaron 10 pesos');
    await waitFor(t, find.text('-\$10.00'));
  });

  testWidgets('reportes y exportación PDF/CSV sin errores', (t) async {
    final store = await openCleanStore();
    final cat = await seedCatalogo(store);
    await store.openNewShift(0);
    final o1 = await quickOrder(store, {cat.refresco: 2}, customer: 'Peña Ñandú');
    await payCash(store, o1);
    final o2 = await quickOrder(store, {cat.refresco: 1});
    await payCash(store, o2);
    await store.recordExpense(
        categoryId: 'exp-gas', amountCents: 3000, method: PaymentMethod.efectivo, paidFromRegister: true, description: 'Gas');
    await pumpApp(t, store);

    await goTab(t, Icons.bar_chart);
    await waitUntil(t, () => store.reports != null && !store.loadingReports, what: 'reportes cargados');
    await pumpFor(t, const Duration(seconds: 1));
    expect(t.takeException(), isNull);
    final r = store.reports!;
    expect(r.monthSalesCents, 7500);
    expect(r.monthOrders, 2);
    expect(r.monthExpensesCents, 3000);
    expect(r.dishes.first.name, 'Refresco 600 ml');
    expect(r.dishes.first.qty, 3);

    // Cierre del periodo actual (base de prueba) y exportación.
    final period = periodOf(DateTime.now());
    final closure = (await store.repo.closeMonth(period))!;
    final pdf = await ReportExport.closurePdf(closure, businessName: store.businessName);
    final csv = await ReportExport.periodCsv(store, period);
    addTearDown(() async {
      for (final f in [pdf, csv]) {
        if (await f.exists()) await f.delete();
      }
    });
    final pdfBytes = await pdf.readAsBytes();
    expect(String.fromCharCodes(pdfBytes.take(5)), '%PDF-');
    expect(pdfBytes.length, greaterThan(1000));
    final csvText = await csv.readAsString();
    expect(csvText, contains('fecha,folio,cliente'));
    expect(csvText, contains('A-001'));
    expect(csvText, contains('Peña Ñandú'));
    expect(csvText.trim().split('\n'), hasLength(3));

    // La pantalla muestra el cierre sin errores.
    await store.loadReports();
    await pumpFor(t, const Duration(seconds: 1));
    expect(t.takeException(), isNull);
    expect(File(pdf.path).existsSync(), isTrue);
  });
}
