import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/money.dart';
import '../../data/models.dart';
import '../../data/pos_store.dart';
import '../../widgets/common.dart';
import '../../widgets/dialogs.dart';
import '../../widgets/piolin_app_bar.dart';

/// Confirmar pedido — datos, canal y destino (paso 2 de 2).
class ConfirmarPedidoScreen extends StatefulWidget {
  const ConfirmarPedidoScreen({super.key});

  @override
  State<ConfirmarPedidoScreen> createState() => _ConfirmarPedidoScreenState();
}

class _ConfirmarPedidoScreenState extends State<ConfirmarPedidoScreen> {
  OrderDestination _destination = OrderDestination.local;
  OrderChannel _channel = OrderChannel.local;
  bool _sending = false;

  Future<void> _editCustomer() async {
    final store = StoreScope.read(context);
    final result = await showDialog<String>(
      context: context,
      builder: (_) => WithTextController(text: store.customerName, builder: (ctx, controller) => AlertDialog(
        title: Text('Nombre del cliente', style: PText.headlineMd()),
        content: TextField(
          controller: controller,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(hintText: 'Nombre del cliente'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: PColors.morado),
            onPressed: () => Navigator.pop(ctx, controller.text),
            child: const Text('Guardar'),
          ),
        ],
      )),
    );
    if (result != null) store.setCustomerName(result);
  }

  Future<void> _send() async {
    setState(() => _sending = true);
    final store = StoreScope.read(context);
    final adding = store.cartTargetOrder != null;
    Order? order;
    final ok = await runGuarded(context, () async {
      // La ronda se guarda antes de imprimir; la impresora está en espera.
      order = await store.submitOrder(destination: _destination, channel: _channel);
    });
    if (!mounted) return;
    setState(() => _sending = false);
    if (!ok || order == null) return;
    showInfoSnack(
      context,
      adding ? 'Ronda agregada a ${order!.folio}' : 'Cuenta ${order!.folio} creada',
      icon: Icons.check_circle,
    );
    context.go(Routes.cuentas);
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    // El carrito avisa por separado (cartRevision): p. ej. al cambiar el nombre del cliente.
    return ListenableBuilder(listenable: store.cartRevision, builder: (context, _) => _build(context, store));
  }

  Widget _build(BuildContext context, PosStore store) {
    final lines = store.cartLines;
    final customer = store.customerName.trim().isEmpty ? 'Mostrador' : store.customerName.trim();
    final target = store.cartTargetOrder;

    return Scaffold(
      appBar: PiolinAppBar(
        title: target == null ? 'Revisar pedido' : 'Agregar a ${target.folio}',
        subtitle: target == null ? null : 'Se agrega como ronda nueva',
        showBack: true,
        showSync: false,
        onBack: () => context.go(Routes.menu),
      ),
      body: lines.isEmpty && !_sending
          ? _EmptyCart(onBack: () => context.go(Routes.menu))
          : ListView(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
              children: [
                PCard(
                  padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
                  child: Row(children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('Cliente', style: PText.bodyMd(color: PColors.gris)),
                        Text(customer, style: PText.headlineMd()),
                      ]),
                    ),
                    TextButton.icon(
                      onPressed: _editCustomer,
                      icon: const Icon(Icons.edit, size: 18),
                      label: const Text('Cambiar'),
                    ),
                  ]),
                ),
                if (target == null) ...[
                  const SizedBox(height: 16),
                  const _Label('¿Dónde se lo come?'),
                  SegmentedButton<OrderDestination>(
                    showSelectedIcon: false,
                    segments: [
                      for (final d in OrderDestination.values)
                        ButtonSegment(value: d, label: Text(d.pill), icon: Icon(d.icon)),
                    ],
                    selected: {_destination},
                    onSelectionChanged: (sel) => setState(() => _destination = sel.first),
                  ),
                  const SizedBox(height: 16),
                  const _Label('¿Cómo llegó el pedido?'),
                  SegmentedButton<OrderChannel>(
                    showSelectedIcon: false,
                    segments: [
                      for (final c in OrderChannel.values) ButtonSegment(value: c, label: Text(c.label), icon: Icon(c.icon)),
                    ],
                    selected: {_channel},
                    onSelectionChanged: (sel) => setState(() => _channel = sel.first),
                  ),
                ],
                const SizedBox(height: 20),
                Row(children: [
                  Expanded(child: SectionHeader(store.cartCount == 1 ? '1 producto' : '${store.cartCount} productos')),
                  TextButton(onPressed: () => context.go(Routes.menu), child: const Text('Agregar más')),
                ]),
                const SizedBox(height: 4),
                PListSurface(children: [for (final l in lines) _SummaryLine(line: l)]),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Text('Total', style: PText.headlineLg()),
                    const Spacer(),
                    PriceTag(formatMoney(store.cartSubtotalCents), large: true),
                  ],
                ),
                const SizedBox(height: 16),
                PButton(
                  label: _sending ? 'Guardando…' : (target == null ? 'Mandar a cocina' : 'Agregar ronda a ${target.folio}'),
                  icon: Icons.receipt_long,
                  height: 60,
                  onPressed: _sending ? null : _send,
                ),
              ],
            ),
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(left: 4, bottom: 6),
        child: Text(text, style: PText.bodyMd(color: PColors.gris, weight: FontWeight.w600)),
      );
}

class _SummaryLine extends StatelessWidget {
  const _SummaryLine({required this.line});

  final CartLine line;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 34,
            child: Text('${line.qty}×', style: PText.bodyLg(color: PColors.morado, weight: FontWeight.w800)),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(line.product.name, style: PText.bodyLg(weight: FontWeight.w600)),
                if (line.modifiers.isNotEmpty) Text(line.modifiersLabel, style: PText.bodyMd(color: PColors.morado)),
                if (line.note.isNotEmpty) Text('Nota: ${line.note}', style: PText.bodyMd(color: PColors.gris)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(formatMoney(line.subtotalCents), style: PText.priceSm()),
        ],
      ),
    );
  }
}

class _EmptyCart extends StatelessWidget {
  const _EmptyCart({required this.onBack});

  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.shopping_basket, size: 48, color: PColors.gris),
            const SizedBox(height: 8),
            Text('El pedido está vacío', style: PText.headlineMd()),
            const SizedBox(height: 16),
            PButton(label: 'Agregar productos', variant: PButtonVariant.secondary, expand: false, onPressed: onBack),
          ],
        ),
      ),
    );
  }
}
