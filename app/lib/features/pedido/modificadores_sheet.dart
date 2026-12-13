import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../core/money.dart';
import '../../data/models.dart';
import '../../widgets/common.dart';

/// Resultado de la hoja de opciones: modificadores elegidos, cantidad y nota para cocina.
class ModifierChoice {
  const ModifierChoice({required this.modifiers, required this.qty, required this.note});

  final List<SelectedModifier> modifiers;
  final int qty;
  final String note;
}

/// Hoja de opciones de un producto: modificadores, cantidad y nota.
///
/// Se abre al tocar un producto con grupos obligatorios o al mantenerlo presionado.
Future<ModifierChoice?> showModifiersSheet(
  BuildContext context, {
  required Product product,
  required List<ModifierGroup> groups,
}) {
  return showModalBottomSheet<ModifierChoice>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    builder: (_) => _ModifiersSheet(product: product, groups: groups),
  );
}

class _ModifiersSheet extends StatefulWidget {
  const _ModifiersSheet({required this.product, required this.groups});

  final Product product;
  final List<ModifierGroup> groups;

  @override
  State<_ModifiersSheet> createState() => _ModifiersSheetState();
}

class _ModifiersSheetState extends State<_ModifiersSheet> {
  late final Map<String, Set<String>> _selected = {
    for (final g in widget.groups) g.id: {for (final m in g.activeModifiers) if (m.isDefault) m.id},
  };
  final _note = TextEditingController();
  int _qty = 1;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  bool _groupValid(ModifierGroup g) {
    final n = _selected[g.id]!.length;
    return n >= g.minSelect && n <= g.maxSelect;
  }

  void _toggle(ModifierGroup g, Modifier m) {
    final set = _selected[g.id]!;
    setState(() {
      if (set.contains(m.id)) {
        set.remove(m.id);
      } else if (g.maxSelect == 1) {
        set
          ..clear()
          ..add(m.id);
      } else if (set.length < g.maxSelect) {
        set.add(m.id);
      }
    });
  }

  int get _extraCents {
    var total = 0;
    for (final g in widget.groups) {
      for (final m in g.activeModifiers) {
        if (_selected[g.id]!.contains(m.id)) total += m.priceDeltaCents;
      }
    }
    return total;
  }

  @override
  Widget build(BuildContext context) {
    final valid = widget.groups.every(_groupValid);
    final unit = widget.product.priceCents + _extraCents;
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.8,
      maxChildSize: 0.95,
      builder: (context, scroll) => Column(
        children: [
          Expanded(
            child: ListView(
              controller: scroll,
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(widget.product.name, style: PText.headlineLg()),
                          Text('${formatMoney(widget.product.priceCents)} c/u', style: PText.bodyMd(color: PColors.gris)),
                        ],
                      ),
                    ),
                    _QtyStepper(
                      qty: _qty,
                      onMinus: _qty > 1 ? () => setState(() => _qty--) : null,
                      onPlus: () => setState(() => _qty++),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                for (final g in widget.groups) ...[
                  Row(children: [
                    Expanded(child: Text(g.name.toUpperCase(), style: PText.sectionHeader(color: PColors.morado))),
                    Text(g.minSelect > 0 ? 'Obligatorio · ${g.ruleLabel.toLowerCase()}' : g.ruleLabel,
                        style: PText.label(
                            color: g.minSelect > 0 && !_groupValid(g) ? PColors.rojoPressed : PColors.gris,
                            weight: FontWeight.w700)),
                  ]),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final m in g.activeModifiers)
                        _OptionChip(
                          label: m.priceDeltaCents == 0
                              ? m.name
                              : '${m.name} ${formatMoney(m.priceDeltaCents, showSign: true)}',
                          selected: _selected[g.id]!.contains(m.id),
                          onTap: () => _toggle(g, m),
                        ),
                    ],
                  ),
                  const SizedBox(height: 20),
                ],
                TextField(
                  controller: _note,
                  maxLength: 80,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    labelText: 'Nota para cocina (opcional)',
                    hintText: 'Ej. salsa aparte',
                    counterText: '',
                  ),
                ),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: PButton(
                label: 'Agregar $_qty al pedido · ${formatMoney(unit * _qty)}',
                onPressed: !valid
                    ? null
                    : () => Navigator.pop(
                          context,
                          ModifierChoice(
                            qty: _qty,
                            note: _note.text.trim(),
                            modifiers: [
                              for (final g in widget.groups)
                                for (final m in g.activeModifiers)
                                  if (_selected[g.id]!.contains(m.id))
                                    SelectedModifier(
                                        modifierId: m.id, name: m.name, priceDeltaCents: m.priceDeltaCents),
                            ],
                          ),
                        ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _QtyStepper extends StatelessWidget {
  const _QtyStepper({required this.qty, required this.onMinus, required this.onPlus});

  final int qty;
  final VoidCallback? onMinus;
  final VoidCallback onPlus;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: PColors.crema,
        borderRadius: PRadius.cardBr,
        border: Border.all(color: PColors.borde),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _StepButton(icon: Icons.remove, tooltip: 'Uno menos', onTap: onMinus),
          SizedBox(width: 36, child: Text('$qty', textAlign: TextAlign.center, style: PText.priceLg())),
          _StepButton(icon: Icons.add, tooltip: 'Uno más', onTap: onPlus, filled: true),
        ],
      ),
    );
  }
}

class _StepButton extends StatelessWidget {
  const _StepButton({required this.icon, required this.tooltip, required this.onTap, this.filled = false});

  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: filled ? PColors.morado : PColors.blanco,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onTap,
          child: SizedBox(
            width: 44,
            height: 44,
            child: Icon(icon, color: filled ? PColors.blanco : (onTap == null ? PColors.gris : PColors.tinta)),
          ),
        ),
      ),
    );
  }
}

class _OptionChip extends StatelessWidget {
  const _OptionChip({required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? PColors.moradoSuave : PColors.blanco,
      shape: StadiumBorder(side: BorderSide(color: selected ? PColors.morado : PColors.borde)),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Container(
          height: 44,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          alignment: Alignment.center,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (selected) ...[const Icon(Icons.check, size: 18, color: PColors.morado), const SizedBox(width: 6)],
              Text(label,
                  style: PText.bodyMd(
                      color: selected ? PColors.morado : PColors.tinta,
                      weight: selected ? FontWeight.w700 : FontWeight.w600)),
            ],
          ),
        ),
      ),
    );
  }
}
