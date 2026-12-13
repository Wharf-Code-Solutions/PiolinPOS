import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/money.dart';
import '../../data/models.dart';
import '../../data/pos_store.dart';
import '../../widgets/common.dart';
import '../../widgets/dialogs.dart';
import '../../widgets/piolin_app_bar.dart';

/// Menú y precios — catálogo, disponibilidad y accesos a categorías, modificadores y promociones.
class MenuPreciosScreen extends StatefulWidget {
  const MenuPreciosScreen({super.key});

  @override
  State<MenuPreciosScreen> createState() => _MenuPreciosScreenState();
}

class _MenuPreciosScreenState extends State<MenuPreciosScreen> {
  String? _categoryId;

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final categories = store.menuCategories;
    if (categories.isEmpty) {
      return Scaffold(
        appBar: const PiolinAppBar(title: 'Menú y precios', showBack: true, showSync: false),
        body: Padding(
          padding: const EdgeInsets.all(16),
          child: EmptyState(
            icon: Icons.category,
            title: 'Sin categorías activas',
            message: 'Crea o activa una categoría para agregar productos.',
            action: PButton(
              label: 'Categorías',
              expand: false,
              variant: PButtonVariant.secondary,
              onPressed: () => context.push(Routes.categorias),
            ),
          ),
        ),
      );
    }
    final category = categories.firstWhere((c) => c.id == _categoryId, orElse: () => categories.first);
    final products = store.productsIn(category.id);
    final available = products.where((p) => p.available).length;

    return Scaffold(
      appBar: const PiolinAppBar(
        title: 'Menú y precios',
        subtitle: 'Cambia un precio tocándolo',
        showBack: true,
        showSync: false,
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'fab-nuevo-producto',
        backgroundColor: PColors.rojo,
        foregroundColor: PColors.blanco,
        shape: RoundedRectangleBorder(borderRadius: PRadius.cardBr),
        onPressed: () => context.push(Routes.nuevoProducto),
        icon: const Icon(Icons.add),
        label: Text('Nuevo producto', style: PText.button()),
      ),
      body: ListView(
        padding: const EdgeInsets.only(top: 12, bottom: 96),
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Wrap(spacing: 8, runSpacing: 8, children: [
              ActionChip(
                avatar: const Icon(Icons.category, size: 18),
                label: const Text('Categorías'),
                onPressed: () => context.push(Routes.categorias),
              ),
              ActionChip(
                avatar: const Icon(Icons.tune, size: 18),
                label: const Text('Modificadores'),
                onPressed: () => context.push(Routes.modificadores),
              ),
              ActionChip(
                avatar: const Icon(Icons.local_offer, size: 18),
                label: Text('Promociones (${store.promotions.where((p) => p.active).length})'),
                onPressed: () => context.push(Routes.promociones),
              ),
            ]),
          ),
          const SizedBox(height: 16),
          ChipRow(children: [
            for (final c in categories)
              CategoryChip(
                label: '${c.name} (${store.productsIn(c.id).length})',
                icon: c.icon,
                selected: c.id == category.id,
                onTap: () => setState(() => _categoryId = c.id),
              ),
          ]),
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: PCard(
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(child: Text(category.name, style: PText.sectionHeader())),
                      Text(available == 1 ? '1 a la venta' : '$available a la venta', style: PText.bodyMd(color: PColors.gris)),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (products.isEmpty)
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text('Esta categoría no tiene productos.', style: PText.bodyMd(color: PColors.gris)),
                    ),
                  for (final p in products) _ProductPriceRow(key: ValueKey(p.id), product: p),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
            child: Text(
              '${store.priceChangesToday == 1 ? 'Hoy cambiaste 1 precio' : 'Hoy cambiaste ${store.priceChangesToday} precios'}. '
              '${store.unavailableCount == 1 ? '1 producto agotado' : '${store.unavailableCount} productos agotados'}.',
              style: PText.bodyMd(color: PColors.gris),
            ),
          ),
        ],
      ),
    );
  }
}

class _ProductPriceRow extends StatefulWidget {
  const _ProductPriceRow({super.key, required this.product});

  final Product product;

  @override
  State<_ProductPriceRow> createState() => _ProductPriceRowState();
}

class _ProductPriceRowState extends State<_ProductPriceRow> {
  late final TextEditingController _price = TextEditingController(text: centsToInput(widget.product.priceCents));
  final FocusNode _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _focus.addListener(() {
      if (!_focus.hasFocus) _commit();
    });
  }

  @override
  void dispose() {
    _price.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _commit() {
    if (!mounted) return;
    final cents = parseMoney(_price.text);
    final store = StoreScope.read(context);
    if (cents == null || cents <= 0) {
      _price.text = centsToInput(widget.product.priceCents);
      return;
    }
    if (cents != widget.product.priceCents) {
      final name = widget.product.name;
      runGuarded(context, () => store.updatePrice(widget.product, cents), success: '$name: nuevo precio ${formatMoney(cents)}');
    }
    _price.text = centsToInput(cents);
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final p = widget.product;
    final off = !p.available;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: off ? PColors.rellenoOscuro : PColors.relleno,
              borderRadius: PRadius.cardBr,
            ),
            child: Row(
              children: [
                Expanded(
                  child: InkWell(
                    onTap: () => context.push(Routes.producto(p.id)),
                    child: Opacity(
                    opacity: off ? 0.55 : 1,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                p.name,
                                overflow: TextOverflow.ellipsis,
                                style: PText.bodyLg(weight: FontWeight.w700).copyWith(
                                  fontSize: 18,
                                  decoration: off ? TextDecoration.lineThrough : null,
                                ),
                              ),
                            ),
                            if (p.favorite && !off) ...[
                              const SizedBox(width: 6),
                              const Icon(Icons.star_border, size: 20, color: PColors.amarilloTexto),
                            ],
                            if (off) ...[
                              const SizedBox(width: 8),
                              const StatusPill('Agotado', background: PColors.errorBg, foreground: PColors.rojo),
                            ],
                          ],
                        ),
                        if (p.description.isNotEmpty)
                          Text(p.description, style: PText.bodyMd(color: PColors.gris)),
                        Text('Toca para editar', style: PText.label(color: PColors.morado)),
                      ],
                    ),
                  ),
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  width: 104,
                  child: TextField(
                    controller: _price,
                    focusNode: _focus,
                    enabled: !off,
                    textAlign: TextAlign.right,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
                    onSubmitted: (_) => _focus.unfocus(),
                    style: PText.priceSm().copyWith(fontSize: 18),
                    decoration: InputDecoration(
                      isDense: true,
                      filled: true,
                      fillColor: PColors.blanco,
                      prefixText: '\$ ',
                      prefixStyle: PText.priceSm().copyWith(fontSize: 18),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                      enabledBorder: OutlineInputBorder(borderRadius: PRadius.cardBr, borderSide: BorderSide.none),
                      disabledBorder: OutlineInputBorder(borderRadius: PRadius.cardBr, borderSide: BorderSide.none),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Switch(
                  value: p.available,
                  onChanged: (v) => runGuarded(context, () => store.setAvailability(p, v)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Text(
            off ? 'Agotado: no aparece para vender' : 'A la venta',
            style: PText.label(color: off ? PColors.rojo : PColors.morado, weight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}

