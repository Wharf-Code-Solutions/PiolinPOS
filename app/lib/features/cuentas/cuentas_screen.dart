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

    return Scaffold(
      appBar: const PiolinAppBar(title: 'El Piolín', subtitle: 'Cuentas', pill: ShiftOpenPill()),
      floatingActionButton: FloatingActionButton.extended(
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
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
        children: [
          _ShiftSummary(
            hasShift: store.hasOpenShift,
            openCount: open.length,
            paidCents: store.todayPaidCents,
            paidCount: paid.length,
            pendingPrints: open.fold(0, (a, o) => a + o.pendingPrintRounds),
          ),
          const SizedBox(height: 20),
          SectionHeader(
            'Cuentas abiertas (${open.length})',
            trailing: Text('Toca para ver detalle', style: PText.label()),
          ),
          const SizedBox(height: 12),
          if (open.isEmpty)
            const EmptyState(
              icon: Icons.receipt_long,
              title: 'Sin cuentas abiertas',
              message: 'Crea un pedido con el botón rojo',
            )
          else
            for (final o in open) ...[
              _OpenOrderCard(order: o),
              const SizedBox(height: 12),
            ],
          if (paid.isNotEmpty) ...[
            const SizedBox(height: 12),
            SectionHeader('Cobradas en el turno (${paid.length})', color: PColors.gris),
            const SizedBox(height: 12),
            for (final o in paid) ...[
              _PaidOrderTile(order: o),
              const SizedBox(height: 8),
            ],
          ],
          if (store.cancelledOrders.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text('${store.cancelledOrders.length} cuenta(s) cancelada(s) en el turno',
                style: PText.label(color: PColors.gris)),
          ],
        ],
      ),
    );
  }
}

class _ShiftSummary extends StatelessWidget {
  const _ShiftSummary({
    required this.hasShift,
    required this.openCount,
    required this.paidCents,
    required this.paidCount,
    required this.pendingPrints,
  });

  final bool hasShift;
  final int openCount;
  final int paidCents;
  final int paidCount;
  final int pendingPrints;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: PColors.morado,
      borderRadius: PRadius.cardBr,
      child: InkWell(
        borderRadius: PRadius.cardBr,
        onTap: () => context.push(Routes.turno),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(hasShift ? 'VENDIDO EN EL TURNO' : 'TURNO CERRADO',
                        style: PText.label(color: PColors.moradoSuave)),
                    const SizedBox(height: 4),
                    Text(formatMoney(paidCents), style: PText.priceLg(color: PColors.amarillo)),
                    Text(hasShift ? '$paidCount cuentas cobradas · ver corte' : 'Toca para abrir el turno',
                        style: PText.bodyMd(color: PColors.moradoSuave)),
                    if (pendingPrints > 0) ...[
                      const SizedBox(height: 8),
                      StatusPill(
                        '$pendingPrints comanda${pendingPrints == 1 ? '' : 's'} sin imprimir',
                        icon: Icons.print,
                        background: PColors.offlineBg,
                      ),
                    ],
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(color: PColors.moradoProfundo, borderRadius: PRadius.cardBr),
                child: Column(
                  children: [
                    Text('$openCount', style: PText.priceLg(color: PColors.blanco)),
                    Text('abiertas', style: PText.label(color: PColors.moradoSuave)),
                  ],
                ),
              ),
            ],
          ),
        ),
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
    final minutes = DateTime.now().difference(order.createdAt).inMinutes;
    final summary = order.lines.map((l) => '${l.qty}× ${l.name}').join(' · ');
    return PCard(
      padding: const EdgeInsets.all(12),
      onTap: () => context.push(Routes.cuenta(order.id)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              StatusPill(order.folio, background: PColors.moradoSuave, foreground: PColors.morado),
              const SizedBox(width: 8),
              StatusPill(
                order.destination.pill,
                icon: order.destination.icon,
                background: order.destination == OrderDestination.local ? PColors.amarillo : PColors.beige,
              ),
              if (order.channel == OrderChannel.whatsapp) ...[
                const SizedBox(width: 6),
                const StatusPill('WhatsApp', icon: Icons.chat, background: Color(0xFFDDF5E4), foreground: PColors.verde),
              ],
            ],
          ),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(
              child: Text(order.customer,
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: PText.bodyLg(weight: FontWeight.w700)),
            ),
            const SizedBox(width: 8),
            _ElapsedPill(minutes: minutes, createdAt: order.createdAt),
          ]),
          const SizedBox(height: 2),
          Text(summary, maxLines: 2, overflow: TextOverflow.ellipsis, style: PText.bodyMd(color: PColors.gris)),
          if (order.rounds.length > 1)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text('${order.rounds.length} rondas', style: PText.label(color: PColors.morado)),
            ),
          const SizedBox(height: 8),
          Row(
            children: [
              Text('${order.itemCount} prod.', style: PText.label()),
              if (order.pendingPrintRounds > 0) ...[
                const SizedBox(width: 8),
                const Icon(Icons.print_disabled, size: 14, color: Color(0xFF8A4300)),
                const SizedBox(width: 4),
                Text('Sin imprimir', style: PText.label(color: const Color(0xFF8A4300), weight: FontWeight.w700)),
              ],
              const Spacer(),
              Text(formatMoney(order.subtotalCents), style: PText.priceLg()),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: PButton(
                  label: 'Agregar',
                  icon: Icons.add,
                  height: 48,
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
                  height: 48,
                  onPressed: () => context.push(Routes.cobrar(order.id)),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Tiempo desde que se abrió la cuenta: verde < 10 min, amarillo < 20 min, naranja después.
class _ElapsedPill extends StatelessWidget {
  const _ElapsedPill({required this.minutes, required this.createdAt});

  final int minutes;
  final DateTime createdAt;

  @override
  Widget build(BuildContext context) {
    final (Color bg, Color fg) = minutes < 10
        ? (const Color(0xFFDCF1E3), const Color(0xFF1D6B3C))
        : minutes < 20
            ? (PColors.offlineBg, const Color(0xFF6F5D00))
            : (const Color(0xFFFDE2CC), const Color(0xFF8A4300));
    return StatusPill(minutes < 60 ? '$minutes min' : formatTime(createdAt),
        icon: Icons.schedule, background: bg, foreground: fg);
  }
}

class _PaidOrderTile extends StatelessWidget {
  const _PaidOrderTile({required this.order});

  final Order order;

  @override
  Widget build(BuildContext context) {
    return PCard(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      onTap: () => context.push(Routes.cuenta(order.id)),
      child: Row(
        children: [
          const Icon(Icons.check_circle, color: PColors.verde, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text('${order.folio} · ${order.customer}',
                style: PText.bodyMd(weight: FontWeight.w600), overflow: TextOverflow.ellipsis),
          ),
          Icon(order.isMixedPayment ? Icons.call_split : (order.paymentMethod?.icon ?? Icons.payments),
              size: 16, color: PColors.gris),
          const SizedBox(width: 8),
          Text(formatMoney(order.totalCents), style: PText.priceSm(color: PColors.verde)),
        ],
      ),
    );
  }
}
