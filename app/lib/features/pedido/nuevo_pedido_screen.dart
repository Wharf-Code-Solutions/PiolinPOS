import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/money.dart';
import '../../data/models.dart';
import '../../data/pos_store.dart';
import '../../widgets/barcode_scanner.dart';
import '../../widgets/common.dart';
import '../../widgets/piolin_app_bar.dart';
import 'modificadores_sheet.dart';

/// Nuevo pedido (paso 1 de 2): un toque agrega, mantener presionado abre opciones.
class NuevoPedidoScreen extends StatefulWidget {
  const NuevoPedidoScreen({super.key});

  @override
  State<NuevoPedidoScreen> createState() => _NuevoPedidoScreenState();
}

class _NuevoPedidoScreenState extends State<NuevoPedidoScreen> {
  String? _categoryId;
  final TextEditingController _search = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _scan() async {
    final store = StoreScope.read(context);
    final code = await scanBarcode(context, title: 'Vender por código');
    if (code == null || !mounted) return;
    final product = store.productByBarcode(code);
    if (product == null) {
      showInfoSnack(context, 'Ningún producto tiene el código $code', icon: Icons.qr_code);
      return;
    }
    if (!product.available) {
      showInfoSnack(context, '${product.name} está agotado', icon: Icons.block);
      return;
    }
    await addProduct(context, product);
  }

  void _clearSearch() {
    _search.clear();
    setState(() => _query = '');
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final categories = store.menuCategories;
    final categoryId = categories.any((c) => c.id == _categoryId)
        ? _categoryId!
        : (categories.isEmpty ? '' : categories.first.id);
    final searching = _query.trim().isNotEmpty;
    final products = searching ? _filter(store.activeProducts, _query) : store.productsIn(categoryId);
    final target = store.cartTargetOrder;

    return Scaffold(
      appBar: PiolinAppBar(
        title: target == null ? 'Nuevo pedido' : 'Agregar a ${target.folio}',
        subtitle: target == null ? 'Mantén presionado para ver opciones' : 'Ronda nueva para ${target.customer}',
        showSync: false,
        showLogo: false,
        showBack: true,
        onBack: () => context.go(Routes.cuentas),
      ),
      body: Column(
        children: [
          if (target != null)
            Material(
              color: PColors.amarillo,
              child: ListTile(
                dense: true,
                leading: const Icon(Icons.playlist_add, color: PColors.tinta),
                title: Text('Agregando a ${target.folio} (${target.customer})',
                    style: PText.bodyMd(weight: FontWeight.w700)),
                trailing: TextButton(
                  onPressed: () {
                    store.stopAddingTo();
                    store.clearCart();
                  },
                  child: const Text('Cuenta nueva'),
                ),
              ),
            ),
          Container(
            color: PColors.morado,
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            child: Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 48,
                    child: TextField(
                      controller: _search,
                      onChanged: (v) => setState(() => _query = v),
                      textInputAction: TextInputAction.search,
                      style: PText.bodyLg(),
                      decoration: InputDecoration(
                        hintText: 'Buscar producto',
                        fillColor: PColors.blanco,
                        contentPadding: EdgeInsets.zero,
                        prefixIcon: const Icon(Icons.search, color: PColors.gris),
                        suffixIcon: searching
                            ? IconButton(
                                tooltip: 'Limpiar búsqueda',
                                icon: const Icon(Icons.close, color: PColors.gris),
                                onPressed: _clearSearch,
                              )
                            : null,
                        enabledBorder: OutlineInputBorder(borderRadius: PRadius.cardBr, borderSide: BorderSide.none),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Material(
                  color: PColors.amarillo,
                  borderRadius: PRadius.cardBr,
                  child: InkWell(
                    borderRadius: PRadius.cardBr,
                    onTap: _scan,
                    child: const SizedBox(
                      width: 48,
                      height: 48,
                      child: Tooltip(
                        message: 'Vender por código de barras',
                        child: Icon(Icons.qr_code_scanner, color: PColors.tinta),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (!searching) ...[
            const SizedBox(height: 10),
            ChipRow(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              children: [
                for (final c in categories)
                  CategoryChip(
                    label: c.name,
                    selected: c.id == categoryId,
                    onTap: () => setState(() => _categoryId = c.id),
                  ),
              ],
            ),
          ],
          Expanded(
            child: products.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        searching
                            ? 'Nada coincide con "${_query.trim()}"'
                            : store.activeProducts.isEmpty
                                ? 'Aún no hay productos. Agrégalos en Ajustes › Menú y precios.'
                                : 'Esta categoría no tiene productos.',
                        textAlign: TextAlign.center,
                        style: PText.bodyMd(color: PColors.gris),
                      ),
                    ),
                  )
                : GridView.builder(
                    padding: const EdgeInsets.fromLTRB(12, 10, 12, 16),
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 3,
                      mainAxisSpacing: 8,
                      crossAxisSpacing: 8,
                      mainAxisExtent: 100,
                    ),
                    itemCount: products.length,
                    itemBuilder: (_, i) => _ProductTile(product: products[i]),
                  ),
          ),
          // Solo la barra escucha el carrito; el resto de la pantalla no se redibuja en cada toque.
          ListenableBuilder(
            listenable: store.cartRevision,
            builder: (context, _) => _CartBar(
              count: store.cartCount,
              customer: store.customerName,
              subtotalCents: store.cartSubtotalCents,
              onContinue: store.cartIsEmpty
                  ? null
                  : () {
                      if (!store.hasOpenShift) {
                        showInfoSnack(context, 'Abre el turno para mandar pedidos', icon: Icons.lock_clock);
                        return;
                      }
                      context.go(Routes.confirmar);
                    },
            ),
          ),
        ],
      ),
    );
  }
}

/// Búsqueda por nombre sin distinguir mayúsculas ni acentos; todas las palabras deben aparecer.
List<Product> _filter(List<Product> products, String query) {
  final words = _fold(query).split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
  return products.where((p) {
    final name = _fold(p.name);
    return words.every(name.contains);
  }).toList();
}

String _fold(String s) {
  const from = 'áéíóúüñ';
  const to = 'aeiouun';
  final lower = s.toLowerCase();
  final buf = StringBuffer();
  for (final ch in lower.split('')) {
    final i = from.indexOf(ch);
    buf.write(i >= 0 ? to[i] : ch);
  }
  return buf.toString();
}

/// Agrega un producto al carrito.
///
/// Sin grupos obligatorios pendientes se agrega directo (con los modificadores por defecto);
/// si falta elegir algo, o [forceSheet] es true (mantener presionado), abre la hoja de opciones.
Future<void> addProduct(BuildContext context, Product product, {bool forceSheet = false}) async {
  final store = StoreScope.read(context);
  final groups = store.groupsFor(product);
  final defaults = <SelectedModifier>[
    for (final g in groups)
      for (final m in g.activeModifiers)
        if (m.isDefault) SelectedModifier(modifierId: m.id, name: m.name, priceDeltaCents: m.priceDeltaCents),
  ];
  final needsChoice = groups.any((g) {
    final n = g.activeModifiers.where((m) => m.isDefault).length;
    return n < g.minSelect || n > g.maxSelect;
  });
  if (!forceSheet && !needsChoice) {
    HapticFeedback.selectionClick();
    store.addToCart(product, modifiers: defaults);
    return;
  }
  final choice = await showModifiersSheet(context, product: product, groups: groups);
  if (choice != null) {
    HapticFeedback.selectionClick();
    store.addToCartMany(product, modifiers: choice.modifiers, qty: choice.qty, note: choice.note);
  }
}

/// Cada tarjeta escucha solo su cantidad en el carrito: al tocar un producto se redibuja esa
/// tarjeta y la barra del carrito, no la cuadrícula completa.
class _ProductTile extends StatelessWidget {
  const _ProductTile({required this.product});

  final Product product;

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.read(context);
    return ListenableSelector<int>(
      listenable: store.cartRevision,
      selector: () => store.cartQtyFor(product.id),
      builder: (context, qty) => _ProductTileBody(product: product, qty: qty),
    );
  }
}

class _ProductTileBody extends StatelessWidget {
  const _ProductTileBody({required this.product, required this.qty});

  final Product product;
  final int qty;

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.read(context);
    final selected = qty > 0;
    final disabled = !product.available;
    final noPrice = product.priceCents == 0;

    return Opacity(
      opacity: disabled ? 0.5 : 1,
      child: Stack(
        children: [
          Positioned.fill(
            child: Material(
              color: PColors.blanco,
              shape: RoundedRectangleBorder(
                borderRadius: PRadius.cardBr,
                side: BorderSide(color: selected ? PColors.morado : PColors.borde, width: selected ? 2 : 1),
              ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: disabled ? null : () => addProduct(context, product),
                onLongPress: disabled ? null : () => addProduct(context, product, forceSheet: true),
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: EdgeInsets.only(right: selected ? 22 : 0),
                        child: Text(
                          product.name,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: PText.bodyMd(weight: FontWeight.w700).copyWith(fontSize: 13, height: 17 / 13),
                        ),
                      ),
                      const Spacer(),
                      if (disabled)
                        Text('Agotado', style: PText.label(color: PColors.rojo, weight: FontWeight.w700))
                      else
                        Text(
                          noPrice ? 'Sin precio' : formatMoney(product.priceCents),
                          style: noPrice
                              ? PText.label(color: const Color(0xFF8A4300), weight: FontWeight.w700)
                              : PText.priceSm(color: selected ? PColors.morado : PColors.tinta),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (selected) ...[
            Positioned(
              top: 6,
              right: 6,
              child: Container(
                constraints: const BoxConstraints(minWidth: 24),
                height: 24,
                padding: const EdgeInsets.symmetric(horizontal: 6),
                alignment: Alignment.center,
                decoration: BoxDecoration(color: PColors.rojo, borderRadius: PRadius.pill),
                child: Text('$qty', style: PText.label(color: PColors.blanco, weight: FontWeight.w800).copyWith(fontSize: 13)),
              ),
            ),
            Positioned(
              right: 4,
              bottom: 4,
              child: Tooltip(
                message: 'Quitar uno',
                child: Material(
                  color: PColors.fondo,
                  shape: const CircleBorder(side: BorderSide(color: PColors.borde)),
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: () => store.removeFromCart(product),
                    child: const SizedBox(width: 36, height: 36, child: Icon(Icons.remove, size: 18, color: PColors.tinta)),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _CartBar extends StatelessWidget {
  const _CartBar({
    required this.count,
    required this.customer,
    required this.subtotalCents,
    required this.onContinue,
  });

  final int count;
  final String customer;
  final int subtotalCents;
  final VoidCallback? onContinue;

  @override
  Widget build(BuildContext context) {
    final name = customer.trim();
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      decoration: const BoxDecoration(
        color: PColors.blanco,
        border: Border(top: BorderSide(color: PColors.borde)),
        boxShadow: [BoxShadow(color: Color(0x141E1530), blurRadius: 16, offset: Offset(0, -4))],
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Container(
                  constraints: const BoxConstraints(minWidth: 28),
                  height: 28,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: count > 0 ? PColors.morado : PColors.rellenoOscuro,
                    borderRadius: PRadius.pill,
                  ),
                  child: Text('$count',
                      style: PText.label(color: count > 0 ? PColors.blanco : PColors.gris, weight: FontWeight.w700)
                          .copyWith(fontSize: 13)),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${count == 1 ? 'producto' : 'productos'}${name.isEmpty ? '' : ' para $name'}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: PText.bodyMd(weight: FontWeight.w600),
                  ),
                ),
                Text(formatMoney(subtotalCents), style: PText.priceLg()),
              ],
            ),
            const SizedBox(height: 10),
            PButton(
              label: 'Revisar pedido',
              variant: PButtonVariant.secondary,
              height: 52,
              onPressed: onContinue,
            ),
          ],
        ),
      ),
    );
  }
}
