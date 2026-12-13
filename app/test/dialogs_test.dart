import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:piolinpos/widgets/dialogs.dart';

/// Regresión: los diálogos liberaban su TextEditingController mientras la animación de
/// salida aún lo usaba ("A TextEditingController was used after being disposed").
void main() {
  Future<BuildContext> host(WidgetTester t) async {
    late BuildContext ctx;
    await t.pumpWidget(MaterialApp(home: Scaffold(body: Builder(builder: (c) {
      ctx = c;
      return const SizedBox();
    }))));
    return ctx;
  }

  testWidgets('askText regresa el texto y cierra sin errores', (t) async {
    final ctx = await host(t);
    final result = askText(ctx, title: 'Motivo', suggestions: const ['Cortesía']);
    await t.pumpAndSettle();
    await t.tap(find.text('Cortesía'));
    await t.pump();
    await t.tap(find.widgetWithText(FilledButton, 'Guardar'));
    await t.pumpAndSettle();
    expect(await result, 'Cortesía');
    expect(t.takeException(), isNull);
  });

  testWidgets('askMoney regresa centavos y cierra sin errores', (t) async {
    final ctx = await host(t);
    final result = askMoney(ctx, title: 'Monto');
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), '12.5');
    await t.tap(find.widgetWithText(FilledButton, 'Aceptar'));
    await t.pumpAndSettle();
    expect(await result, 1250);
    expect(t.takeException(), isNull);
  });
}
