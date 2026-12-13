import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/dates.dart';
import '../../data/models.dart';
import '../../data/pos_store.dart';
import '../../widgets/barcode_scanner.dart';
import '../../widgets/common.dart';
import '../../widgets/dialogs.dart';
import '../../widgets/piolin_app_bar.dart';
import 'compra_sheet.dart';
import 'gasto_imprevisto_sheet.dart';

/// Inventario — control de almacén (R2, R8, R10).
class InventarioScreen extends StatefulWidget {
  const InventarioScreen({super.key});

  @override
  State<InventarioScreen> createState() => _InventarioScreenState();
}

class _InventarioScreenState extends State<InventarioScreen> {
  String? _categoryId; // null = todas
  String _query = '';
  bool _onlyToRestock = false;

  Future<void> _scan() async {
    final store = StoreScope.read(context);
    final code = await scanBarcode(context, title: 'Buscar insumo');
    if (code == null || !mounted) return;
    final item = store.inventoryItemByBarcode(code);
    if (item != null) {
      showItemSheet(context, item);
      return;
    }
    final create = await confirmDialog(
      context,
      title: 'Código no registrado',
      message: 'Ningún insumo tiene el código $code. ¿Quieres darlo de alta?',
      confirmLabel: 'Dar de alta',
    );
    if (create && mounted) context.push('${Routes.nuevoInsumo}?barcode=$code');
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final q = _query.toLowerCase();
    final toRestock = store.activeInventory.where(needsRestock).length;
    final items =
        store.activeInventory
            .where((i) => _categoryId == null || i.categoryId == _categoryId)
            .where((i) => !_onlyToRestock || needsRestock(i))
            .where(
              (i) =>
                  q.isEmpty ||
                  i.name.toLowerCase().contains(q) ||
                  (store.supplierById(i.supplierId)?.name.toLowerCase().contains(q) ?? false),
            )
            .toList();

    return Scaffold(
      appBar: const PiolinAppBar(title: 'Inventario', pill: ShiftOpenPill()),
      // Lista perezosa: solo se construyen las filas visibles (el inventario puede tener cientos).
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 12),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: TextField(
                    onChanged: (v) => setState(() => _query = v),
                    textInputAction: TextInputAction.search,
                    decoration: InputDecoration(
                      hintText: 'Buscar insumo o proveedor',
                      prefixIcon: const Icon(Icons.search, color: PColors.gris),
                      suffixIcon: IconButton(
                        tooltip: 'Buscar por código de barras',
                        icon: const Icon(Icons.qr_code_scanner, color: PColors.morado),
                        onPressed: _scan,
                      ),
                      fillColor: PColors.blanco,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                ChipRow(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  children: [
                    CategoryChip(
                      label: 'Todos',
                      selected: _categoryId == null && !_onlyToRestock,
                      onTap:
                          () => setState(() {
                            _categoryId = null;
                            _onlyToRestock = false;
                          }),
                    ),
                    CategoryChip(
                      label: 'Por surtir ($toRestock)',
                      icon: Icons.error_outline,
                      selected: _onlyToRestock,
                      onTap: () => setState(() => _onlyToRestock = !_onlyToRestock),
                    ),
                    for (final c in store.inventoryCategories)
                      CategoryChip(
                        label: c.name,
                        selected: _categoryId == c.id,
                        onTap: () => setState(() => _categoryId = _categoryId == c.id ? null : c.id),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: _ActionButton(
                          icon: Icons.local_shipping_outlined,
                          label: 'Compra',
                          onTap: () => showCompraSheet(context),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _ActionButton(
                          icon: Icons.receipt_outlined,
                          label: 'Gasto',
                          onTap: () => showGastoImprevistoSheet(context),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _ActionButton(
                          icon: Icons.fact_check_outlined,
                          label: 'Conteo',
                          onTap: () => context.push(Routes.conteo),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(child: _MoreButton()),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: Text(
                    items.length == 1 ? '1 insumo' : '${items.length} insumos',
                    style: PText.bodyMd(color: PColors.gris, weight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
          if (items.isNotEmpty)
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              sliver: DecoratedSliver(
                decoration: BoxDecoration(
                  color: PColors.blanco,
                  borderRadius: PRadius.cardBr,
                  border: Border.all(color: PColors.borde),
                ),
                sliver: SliverList.separated(
                  itemCount: items.length,
                  separatorBuilder: (_, __) => const Divider(height: 1, indent: 16),
                  itemBuilder:
                      (_, i) => _InventoryRow(
                        item: items[i],
                        supplierName: store.supplierById(items[i].supplierId)?.name,
                        onTap: () => showItemSheet(context, items[i]),
                      ),
                ),
              ),
            )
          else
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child:
                    store.activeInventory.isEmpty
                        ? EmptyState(
                          icon: Icons.inventory_2,
                          title: 'Aún no hay insumos',
                          message: 'Da de alta refrescos, carnes y pan para llevar su existencia.',
                          action: PButton(
                            label: 'Nuevo insumo',
                            expand: false,
                            variant: PButtonVariant.secondary,
                            onPressed: () => context.push(Routes.nuevoInsumo),
                          ),
                        )
                        : Padding(
                          padding: const EdgeInsets.all(16),
                          child: Text(
                            'Ningún insumo coincide con la búsqueda.',
                            textAlign: TextAlign.center,
                            style: PText.bodyMd(color: PColors.gris),
                          ),
                        ),
              ),
            ),
          const SliverToBoxAdapter(child: SizedBox(height: 24)),
        ],
      ),
    );
  }
}

/// Sin existencia o en el mínimo: hay que surtir.
bool needsRestock(InventoryItem i) => i.stockMilli <= 0 || i.isLow;

class _ActionButton extends StatelessWidget {
  const _ActionButton({required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: PColors.blanco,
      shape: RoundedRectangleBorder(borderRadius: PRadius.controlBr, side: const BorderSide(color: PColors.borde)),
      child: InkWell(
        customBorder: RoundedRectangleBorder(borderRadius: PRadius.controlBr),
        onTap: onTap,
        child: SizedBox(
          height: 60,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: PColors.morado, size: 22),
              const SizedBox(height: 4),
              Text(label, style: PText.label(color: PColors.tinta, weight: FontWeight.w700)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Acciones menos frecuentes: alta de insumo, proveedores e historial de gastos.
class _MoreButton extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<String>(
      tooltip: 'Más acciones',
      position: PopupMenuPosition.under,
      onSelected: (route) => context.push(route),
      itemBuilder:
          (_) => const [
            PopupMenuItem(value: Routes.nuevoInsumo, child: Text('Nuevo insumo')),
            PopupMenuItem(value: Routes.proveedores, child: Text('Proveedores')),
            PopupMenuItem(value: Routes.gastos, child: Text('Gastos y compras')),
          ],
      child: IgnorePointer(child: _ActionButton(icon: Icons.more_horiz, label: 'Más', onTap: () {})),
    );
  }
}

/// Hoja de un insumo: ajuste rápido, merma, compra, edición e historial.
Future<void> showItemSheet(BuildContext context, InventoryItem item) {
  return showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    builder: (ctx) => _ItemSheet(itemId: item.id, parentContext: context),
  );
}

class _ItemSheet extends StatefulWidget {
  const _ItemSheet({required this.itemId, required this.parentContext});

  final String itemId;
  final BuildContext parentContext;

  @override
  State<_ItemSheet> createState() => _ItemSheetState();
}

class _ItemSheetState extends State<_ItemSheet> {
  late Future<List<InventoryMovement>> _movements = _load();

  Future<List<InventoryMovement>> _load() => StoreScope.read(context).repo.loadMovements(widget.itemId);

  Future<void> _adjust(
    InventoryItem item,
    int delta, {
    MovementType type = MovementType.adjustment,
    String? note,
  }) async {
    await runGuarded(context, () => StoreScope.read(context).adjustStock(item, delta, type: type, note: note));
    if (mounted) setState(() => _movements = _load());
  }

  Future<void> _waste(InventoryItem item) async {
    final qty = await askText(
      context,
      title: 'Registrar merma',
      hint: 'Cantidad en ${item.unit.label}',
      confirmLabel: 'Siguiente',
      maxLength: 10,
    );
    if (qty == null || !mounted) return;
    final milli = parseQtyMilli(qty);
    if (milli == null || milli <= 0) return;
    final reason = await askText(
      context,
      title: 'Motivo de la merma',
      suggestions: const ['Caducado', 'Se echó a perder', 'Roto / derramado'],
    );
    if (reason == null || !mounted) return;
    await _adjust(item, -milli, type: MovementType.waste, note: reason);
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final item = store.inventoryItemById(widget.itemId);
    if (item == null) return const SizedBox(height: 120);
    final step = item.unit == InventoryUnit.pza ? 1000 : 500;
    final supplier = store.supplierById(item.supplierId);
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.7,
      maxChildSize: 0.95,
      builder:
          (context, scroll) => ListView(
            controller: scroll,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            children: [
              Text(item.name, style: PText.headlineMd()),
              if (supplier != null) Text('Proveedor: ${supplier.name}', style: PText.bodyMd(color: PColors.gris)),
              if (item.location.isNotEmpty)
                Text('Ubicación: ${item.location}', style: PText.bodyMd(color: PColors.gris)),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  RoundIconButton(
                    icon: Icons.remove,
                    size: 56,
                    onPressed: () => _adjust(item, -step, note: 'Ajuste manual'),
                  ),
                  SizedBox(
                    width: 140,
                    child: Column(
                      children: [
                        Text(
                          formatQty(item.stockMilli),
                          style: PText.priceXl(color: item.isLow ? PColors.rojo : PColors.tinta),
                        ),
                        Text(item.unit.label, style: PText.label()),
                      ],
                    ),
                  ),
                  RoundIconButton(
                    icon: Icons.add,
                    size: 56,
                    filled: true,
                    onPressed: () => _adjust(item, step, note: 'Ajuste manual'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Center(
                child: Text(
                  'Mínimo para pedir: ${formatQty(item.minStockMilli)} ${item.unit.short}',
                  style: PText.bodyMd(color: PColors.gris),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: PButton(
                      label: 'Compra',
                      icon: Icons.local_shipping,
                      variant: PButtonVariant.secondary,
                      onPressed: () {
                        Navigator.pop(context);
                        showCompraSheet(widget.parentContext, item: item);
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: PButton(
                      label: 'Merma',
                      icon: Icons.delete_sweep,
                      variant: PButtonVariant.ghost,
                      onPressed: () => _waste(item),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              PButton(
                label: 'Editar insumo',
                icon: Icons.edit,
                variant: PButtonVariant.soft,
                onPressed: () {
                  Navigator.pop(context);
                  widget.parentContext.push(Routes.insumo(item.id));
                },
              ),
              const SizedBox(height: 16),
              const SectionHeader('Últimos movimientos', color: PColors.gris),
              FutureBuilder<List<InventoryMovement>>(
                future: _movements,
                builder: (context, snap) {
                  final list = snap.data ?? const <InventoryMovement>[];
                  if (snap.connectionState != ConnectionState.done) {
                    return const Padding(
                      padding: EdgeInsets.all(16),
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }
                  if (list.isEmpty) return Text('Sin movimientos', style: PText.bodyMd(color: PColors.gris));
                  return Column(
                    children: [
                      for (final m in list)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          dense: true,
                          title: Text(m.type.label),
                          subtitle: Text(
                            [if (m.note != null && m.note!.isNotEmpty) m.note!, formatDateTime(m.createdAt)].join('\n'),
                          ),
                          trailing: Text(
                            '${m.qtyMilli > 0 ? '+' : ''}${formatQty(m.qtyMilli)} ${item.unit.short}',
                            style: PText.bodyLg(
                              weight: FontWeight.w700,
                              color: m.qtyMilli > 0 ? PColors.verde : PColors.rojo,
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ],
          ),
    );
  }
}

class _InventoryRow extends StatelessWidget {
  const _InventoryRow({required this.item, required this.supplierName, required this.onTap});

  final InventoryItem item;
  final String? supplierName;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final empty = item.stockMilli <= 0;
    final low = !empty && item.isLow;
    final (String? status, Color statusColor) =
        empty
            ? ('Sin existencia', PColors.rojo)
            : low
            ? ('Queda poco (mínimo ${formatQty(item.minStockMilli)})', const Color(0xFFB0430A))
            : (null, PColors.gris);
    final detail = status ?? supplierName ?? (item.location.isEmpty ? null : item.location);
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: PText.bodyLg(weight: FontWeight.w600),
                    ),
                    if (detail != null)
                      Text(
                        detail,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: PText.bodyMd(
                          color: statusColor,
                          weight: status == null ? FontWeight.w400 : FontWeight.w600,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Text(
                formatQty(item.stockMilli),
                style: PText.priceSm(color: empty || low ? statusColor : PColors.tinta).copyWith(fontSize: 22),
              ),
              const SizedBox(width: 4),
              SizedBox(width: 28, child: Text(item.unit.short, style: PText.bodyMd(color: PColors.gris))),
            ],
          ),
        ),
      ),
    );
  }
}
