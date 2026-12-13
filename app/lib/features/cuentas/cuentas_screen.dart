import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/dates.dart';
import '../../core/money.dart';
import '../../data/models.dart';
import '../../data/pos_store.dart';
import '../../widgets/common.dart';
import '../../widgets/piolin_app_bar.dart';

/// Cuentas abiertas y cobradas del turno.
class CuentasScreen extends StatelessWidget {
  const CuentasScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final open = store.openOrders;
    final paid = store.paidOrders;
    final cancelled = store.cancelledOrders.length;

    return Scaffold(
      appBar: const PiolinAppBar(title: 'Cuentas', pill: ShiftOpenPill()),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 96),
        children: [
          _ShiftSummary(
            hasShift: store.hasOpenShift,
            paidCents: store.todayPaidCents,
            paidCount: paid.length,
            pendingPrints: open.fold(0, (a, o) => a + o.pendingPrintRounds),
          ),
          const SizedBox(height: 20),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: SectionHeader('Abiertas (${open.length})'),
          ),
          const SizedBox(height: 8),
          if (open.isEmpty)
            const EmptyState(
              icon: Icons.receipt_long,
              title: 'No hay cuentas abiertas',
              message: 'Toca "Nuevo pedido" para tomar la primera.',
            )
          else
            for (final o in open) ...[
              _OpenOrderCard(order: o),
              const SizedBox(height: 10),
            ],
          if (paid.isNotEmpty) ...[
            const SizedBox(height: 14),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: SectionHeader('Cobradas (${paid.length})', color: PColors.gris),
            ),
            const SizedBox(height: 8),
            PListSurface(children: [for (final o in paid) _PaidOrderRow(order: o)]),
          ],
          if (cancelled > 0)
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 12, 4, 0),
              child: Text(
                  cancelled == 1 ? '1 cuenta cancelada en este turno' : '$cancelled cuentas canceladas en este turno',
                  style: PText.bodyMd(color: PColors.gris)),
            ),
        ],
      ),
    );
  }
}

/// Botón "Nuevo pedido". Lo coloca ShellScaffold (ver ahí por qué).
class NuevoPedidoFab extends StatelessWidget {
  const NuevoPedidoFab({super.key});

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    return FloatingActionButton.extended(
      heroTag: 'fab-nuevo-pedido',
      backgroundColor: PColors.rojo,
      foregroundColor: PColors.blanco,
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: PRadius.cardBr),
      onPressed: () {
        if (!store.hasOpenShift) {
          context.push(Routes.turno);
          return;
        }
        if (store.cartTargetOrderId != null) store.clearCart();
        context.go(Routes.menu);
      },
      icon: const Icon(Icons.add),
      label: Text('Nuevo pedido', style: PText.button()),
    );
  }
}

/// Resumen del turno: una franja, no una tarjeta de héroe. Toca para ir a Turno y caja.
class _ShiftSummary extends StatelessWidget {
  const _ShiftSummary({
    required this.hasShift,
    required this.paidCents,
    required this.paidCount,
    required this.pendingPrints,
  });

  final bool hasShift;
  final int paidCents;
  final int paidCount;
  final int pendingPrints;

  @override
  Widget build(BuildContext context) {
    return PCard(
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
      onTap: () => context.push(Routes.turno),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(hasShift ? 'Ventas del turno' : 'Turno cerrado', style: PText.bodyMd(color: PColors.gris)),
                Text(formatMoney(paidCents), style: PText.priceLg()),
                if (hasShift)
                  Text(paidCount == 1 ? '1 cuenta cobrada' : '$paidCount cuentas cobradas',
                      style: PText.bodyMd(color: PColors.gris)),
                if (pendingPrints > 0)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      pendingPrints == 1 ? '1 comanda sin imprimir' : '$pendingPrints comandas sin imprimir',
                      style: PText.bodyMd(color: const Color(0xFF8A4300), weight: FontWeight.w600),
                    ),
                  ),
              ],
            ),
          ),
          Text(hasShift ? 'Ver corte' : 'Abrir turno', style: PText.bodyMd(color: PColors.morado, weight: FontWeight.w700)),
          const Icon(Icons.chevron_right, color: PColors.morado),
        ],
      ),
    );
  }
}

class _OpenOrderCard extends StatelessWidget {
  const _OpenOrderCard({required this.order});

  final Order order;

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.read(context);
    final summary = order.lines.map((l) => '${l.qty}× ${l.name}').join(', ');
    return PCard(
      padding: EdgeInsets.zero,
      onTap: () => context.push(Routes.cuenta(order.id)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 64,
                  child: Text(order.folio, style: PText.headlineMd(color: PColors.morado)),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: [
                        Expanded(
                          child: Text(order.customer,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: PText.bodyLg(weight: FontWeight.w700)),
                        ),
                        _Elapsed(createdAt: order.createdAt),
                      ]),
                      const SizedBox(height: 2),
                      Text(summary, maxLines: 2, overflow: TextOverflow.ellipsis, style: PText.bodyMd(color: PColors.gris)),
                      const SizedBox(height: 6),
                      Wrap(spacing: 6, runSpacing: 4, children: [
                        StatusPill(order.destination.pill, background: PColors.rellenoOscuro),
                        if (order.channel == OrderChannel.whatsapp)
                          const StatusPill('WhatsApp', background: Color(0xFFDDF2E4), foreground: PColors.verde),
                        if (order.rounds.length > 1)
                          StatusPill('${order.rounds.length} rondas', background: PColors.moradoSuave, foreground: PColors.morado),
                      ]),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
            child: Row(
              children: [
                PriceTag(formatMoney(order.subtotalCents)),
                const SizedBox(width: 8),
                Expanded(
                  child: PButton(
                    label: 'Agregar',
                    height: 44,
                    dense: true,
                    variant: PButtonVariant.ghost,
                    onPressed: () {
                      store.startAddingTo(order);
                      context.go(Routes.menu);
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: PButton(
                    label: 'Cobrar',
                    height: 44,
                    dense: true,
                    onPressed: () => context.push(Routes.cobrar(order.id)),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Tiempo desde que se abrió la cuenta: el color cambia a los 10 y 20 minutos.
class _Elapsed extends StatelessWidget {
  const _Elapsed({required this.createdAt});

  final DateTime createdAt;

  @override
  Widget build(BuildContext context) {
    final minutes = DateTime.now().difference(createdAt).inMinutes;
    final color = minutes < 10
        ? PColors.gris
        : minutes < 20
            ? const Color(0xFF8A6D00)
            : const Color(0xFFB0430A);
    return Text(minutes < 60 ? '$minutes min' : formatTime(createdAt),
        style: PText.bodyMd(color: color, weight: FontWeight.w600));
  }
}

class _PaidOrderRow extends StatelessWidget {
  const _PaidOrderRow({required this.order});

  final Order order;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => context.push(Routes.cuenta(order.id)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            SizedBox(width: 56, child: Text(order.folio, style: PText.bodyMd(color: PColors.gris, weight: FontWeight.w700))),
            Expanded(
              child: Text(order.customer, style: PText.bodyMd(weight: FontWeight.w600), overflow: TextOverflow.ellipsis),
            ),
            Icon(order.isMixedPayment ? Icons.call_split : (order.paymentMethod?.icon ?? Icons.payments),
                size: 16, color: PColors.gris),
            const SizedBox(width: 8),
            Text(formatMoney(order.totalCents), style: PText.priceSm(color: PColors.verde)),
          ],
        ),
      ),
    );
  }
}
