import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:piolinpos/app/app.dart';
import 'package:piolinpos/core/ids.dart';
import 'package:piolinpos/data/models.dart';
import 'package:piolinpos/data/pos_store.dart';
import 'package:sqflite/sqflite.dart';

/// Base limpia por prueba: un archivo SQLite propio en el directorio de bases de la app
/// (no toca `piolinpos.db`). Se borra al terminar la prueba.
Future<PosStore> openCleanStore() async {
  final dir = await getDatabasesPath();
  final path = p.join(dir, 'it_${DateTime.now().microsecondsSinceEpoch}.db');
  await deleteDatabase(path);
  final store = await PosStore.open(path: path);
  addTearDown(() async {
    await store.close();
    await deleteDatabase(path);
  });
  return store;
}

Future<void> pumpApp(WidgetTester t, PosStore store) async {
  await t.pumpWidget(PiolinApp(store: store));
  await pumpFor(t, const Duration(milliseconds: 500));
}

/// Avanza frames durante [d] (las operaciones de SQLite son asíncronas reales en el teléfono).
Future<void> pumpFor(WidgetTester t, Duration d) async {
  final end = DateTime.now().add(d);
  while (DateTime.now().isBefore(end)) {
    await t.pump(const Duration(milliseconds: 50));
  }
}

bool _found(Finder f) {
  try {
    return f.evaluate().isNotEmpty;
  } on StateError {
    return false; // .first/.last sin coincidencias
  }
}

/// Textos visibles (para diagnosticar una prueba fallida).
String visibleTexts() => find
    .byType(Text)
    .evaluate()
    .map((e) => (e.widget as Text).data ?? (e.widget as Text).textSpan?.toPlainText() ?? '')
    .where((s) => s.trim().isNotEmpty)
    .join(' | ');

/// Espera a que [finder] encuentre algo. Si no aparece, intenta desplazar la lista principal
/// (las listas perezosas no construyen lo que está fuera de pantalla).
Future<void> waitFor(WidgetTester t, Finder finder, {Duration timeout = const Duration(seconds: 10)}) async {
  final end = DateTime.now().add(timeout);
  var scrolled = false;
  while (DateTime.now().isBefore(end)) {
    await t.pump(const Duration(milliseconds: 100));
    if (_found(finder)) return;
    if (!scrolled && DateTime.now().isAfter(end.subtract(timeout ~/ 2))) {
      scrolled = true;
      await _scrollTo(t, finder);
    }
  }
  if (_found(finder)) return;
  throw TestFailure('No apareció: ${finder.describeMatch(Plurality.zero)}\nEn pantalla: ${visibleTexts()}');
}

Future<void> _scrollTo(WidgetTester t, Finder finder) async {
  final scrollables = find.byWidgetPredicate((w) =>
      w is Scrollable && w.axisDirection == AxisDirection.down && w.physics is! NeverScrollableScrollPhysics);
  for (final s in [scrollables.last, scrollables.first]) {
    for (final delta in [250.0, -250.0]) {
      if (!_found(s)) continue;
      try {
        await t.scrollUntilVisible(finder, delta, scrollable: s, maxScrolls: 30);
        return;
      } catch (_) {
        // probar en la otra dirección o con otra lista
      }
    }
  }
}

/// Los avisos (SnackBar) tapan el botón flotante y los botones al pie durante 4 s; el usuario
/// espera o los desliza. Aquí se quitan al instante para no tocar el aviso por error.
Future<void> clearSnackBars(WidgetTester t) async {
  if (!_found(find.byType(SnackBar))) return;
  for (final state in t.stateList<ScaffoldMessengerState>(find.byType(ScaffoldMessenger))) {
    state.clearSnackBars();
    state.removeCurrentSnackBar();
  }
  await t.pump(const Duration(milliseconds: 100));
}

Future<void> waitUntil(WidgetTester t, bool Function() until, {String what = 'condición', Duration timeout = const Duration(seconds: 10)}) async {
  final end = DateTime.now().add(timeout);
  while (DateTime.now().isBefore(end)) {
    await t.pump(const Duration(milliseconds: 100));
    if (until()) return;
  }
  throw TestFailure('No se cumplió: $what\nEn pantalla: ${visibleTexts()}');
}

/// Toca el primer widget que coincide, desplazándolo a la vista si hace falta.
Future<void> tap(WidgetTester t, Finder finder, {Duration after = const Duration(milliseconds: 400)}) async {
  await waitFor(t, finder);
  await clearSnackBars(t);
  await t.ensureVisible(finder.first);
  await t.pump(const Duration(milliseconds: 300));
  await t.tap(finder.first, warnIfMissed: false);
  await pumpFor(t, after);
}

Future<void> tapText(WidgetTester t, String text) => tap(t, find.text(text));

/// Botón de diálogo (FilledButton) con ese texto; evita confundirlo con otro texto igual detrás.
Finder filled(String text) => find.widgetWithText(FilledButton, text);

Future<void> enter(WidgetTester t, Finder field, String text) async {
  await waitFor(t, field);
  await t.ensureVisible(field.first);
  await t.enterText(field.first, text);
  await pumpFor(t, const Duration(milliseconds: 300));
}

Finder fieldWithHint(String hint) =>
    find.byWidgetPredicate((w) => w is TextField && w.decoration?.hintText == hint);

Finder fieldWithLabel(String label) =>
    find.byWidgetPredicate((w) => w is TextField && w.decoration?.labelText == label);

Future<bool> filledEnabled(WidgetTester t, String text) async {
  final f = find.ancestor(of: find.text(text), matching: find.byType(FilledButton));
  await waitFor(t, f);
  return t.widget<FilledButton>(f.first).onPressed != null;
}

/// Pestaña de la barra inferior (por su ícono: receipt_long, restaurant_menu, inventory_2, bar_chart).
Future<void> goTab(WidgetTester t, IconData icon) async {
  await waitFor(t, find.byIcon(icon));
  await t.tap(find.byIcon(icon).last, warnIfMissed: false);
  await pumpFor(t, const Duration(milliseconds: 800));
}

// ---------------- Datos de prueba ----------------

class Catalogo {
  Catalogo(this.taco, this.refresco, this.tortilla, this.extras);

  final Product taco;
  final Product refresco;
  final ModifierGroup tortilla;
  final ModifierGroup extras;

  Modifier mod(ModifierGroup g, String name) => g.modifiers.firstWhere((m) => m.name == name);
}

/// Taco pastor $18 con tortilla obligatoria (Maíz / Harina +$3) y extras opcionales
/// (Queso +$10 / Cebolla, hasta 2); Refresco 600 ml $25.
Future<Catalogo> seedCatalogo(PosStore store) async {
  final tortillaId = newId();
  final tortilla = ModifierGroup(id: tortillaId, name: 'Tortilla', minSelect: 1, maxSelect: 1, modifiers: [
    Modifier(id: newId(), groupId: tortillaId, name: 'Maíz'),
    Modifier(id: newId(), groupId: tortillaId, name: 'Harina', priceDeltaCents: 300, sortOrder: 1),
  ]);
  final extrasId = newId();
  final extras = ModifierGroup(id: extrasId, name: 'Extras', minSelect: 0, maxSelect: 2, modifiers: [
    Modifier(id: newId(), groupId: extrasId, name: 'Queso', priceDeltaCents: 1000),
    Modifier(id: newId(), groupId: extrasId, name: 'Cebolla', sortOrder: 1),
  ]);
  await store.saveModifierGroup(tortilla);
  await store.saveModifierGroup(extras);
  final taco = Product(
    id: newId(),
    name: 'Taco pastor',
    priceCents: 1800,
    categoryId: 'tacos',
    modifierGroupIds: [tortillaId, extrasId],
  );
  final refresco = Product(id: newId(), name: 'Refresco 600 ml', priceCents: 2500, categoryId: 'bebidas');
  await store.saveProduct(taco);
  await store.saveProduct(refresco);
  return Catalogo(taco, refresco, tortilla, extras);
}

/// Crea una cuenta directamente en el store (para preparar escenarios).
Future<Order> quickOrder(
  PosStore store,
  Map<Product, int> items, {
  String customer = '',
  OrderChannel channel = OrderChannel.local,
  OrderDestination destination = OrderDestination.local,
}) async {
  for (final e in items.entries) {
    store.addToCartMany(e.key, qty: e.value);
  }
  store.setCustomerName(customer);
  return store.submitOrder(destination: destination, channel: channel);
}

Future<void> payCash(PosStore store, Order order) async {
  final total = store.quote(order).totalCents;
  await store.payOrder(order, payments: [
    Payment(
      id: newId(),
      method: PaymentMethod.efectivo,
      amountCents: total,
      receivedCents: total,
      changeCents: 0,
      createdAt: DateTime.now(),
    ),
  ]);
}
