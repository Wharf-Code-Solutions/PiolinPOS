// Rendimiento en un catálogo grande (equipo de gama baja). Se corre en modo profile con
// test_driver/perf_driver.dart; los resultados quedan en build/*.timeline_summary.json.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:piolinpos/core/ids.dart';
import 'package:piolinpos/data/models.dart';
import 'package:piolinpos/data/pos_store.dart';

import 'helpers.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('catálogo grande: desplazar inventario y armar un pedido', (t) async {
    final store = await openCleanStore();
    // 300 insumos más los 58 de la migración 2.
    for (var i = 0; i < 300; i++) {
      final item = InventoryItem(
        id: newId(),
        name: 'Insumo de prueba ${i.toString().padLeft(3, '0')}',
        categoryId: 'inv-abarrotes',
        unit: InventoryUnit.pza,
        minStockMilli: i.isEven ? 5000 : 0,
      );
      if (i < 299) {
        await store.repo.saveInventoryItem(item, initialStockMilli: (i % 7) * 1000);
      } else {
        await store.saveInventoryItem(item, initialStockMilli: 3000); // recarga el inventario
      }
    }
    // 80 productos en Tacos.
    for (var i = 0; i < 80; i++) {
      await store.saveProduct(
          Product(id: newId(), name: 'Taco ${i.toString().padLeft(2, '0')}', priceCents: 1800 + i * 10, categoryId: 'tacos'));
    }
    await store.openNewShift(0);
    for (var i = 0; i < 6; i++) {
      await quickOrder(store, {store.products[i]: 2}, customer: 'Mesa $i');
    }
    await pumpApp(t, store);

    // Visitar Inventario deja viva esa pestaña (y su lista) en memoria.
    await goTab(t, Icons.inventory_2);
    await t.pumpAndSettle();
    await binding.traceAction(() async {
      final list = find.byType(Scrollable).first;
      for (var i = 0; i < 8; i++) {
        await t.fling(list, const Offset(0, -700), 2500);
        await t.pumpAndSettle();
      }
      for (var i = 0; i < 4; i++) {
        await t.fling(list, const Offset(0, 900), 3000);
        await t.pumpAndSettle();
      }
    }, reportKey: 'inventario_desplazar');

    // Armar un pedido: 30 toques en productos con Cuentas e Inventario vivos.
    await goTab(t, Icons.restaurant_menu);
    await t.pumpAndSettle();
    final tiles = ['Taco 00', 'Taco 01', 'Taco 02', 'Taco 03', 'Taco 04', 'Taco 05'];
    await binding.traceAction(() async {
      for (var i = 0; i < 30; i++) {
        await t.tap(find.text(tiles[i % tiles.length]));
        await t.pumpAndSettle();
      }
    }, reportKey: 'menu_agregar');
    expect(store.cartCount, 30);
  });
}
