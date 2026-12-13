import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../app/router.dart';
import '../app/theme.dart';
import '../data/pos_store.dart';
import '../features/cuentas/cuentas_screen.dart';

/// Contenedor de las 4 pestañas: Cuentas, Menú, Inventario, Reportes.
///
/// Los avisos (SnackBar) se muestran en este Scaffold. Por eso el botón "Nuevo pedido" vive
/// aquí y no en CuentasScreen: así el aviso lo empuja hacia arriba en lugar de taparlo
/// (antes quedaba cubierto unos segundos tras abrir el turno).
class ShellScaffold extends StatelessWidget {
  const ShellScaffold({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  static const _tabs = [
    (Icons.receipt_long, 'Cuentas'),
    (Icons.restaurant_menu, 'Menú'),
    (Icons.inventory_2, 'Inventario'),
    (Icons.bar_chart, 'Reportes'),
  ];

  @override
  Widget build(BuildContext context) {
    final hasShift = StoreScope.of(context).hasOpenShift;
    return Scaffold(
      body: navigationShell,
      floatingActionButton: navigationShell.currentIndex == 0 ? const NuevoPedidoFab() : null,
      // El aviso de turno cerrado va con la barra inferior para que el botón flote encima de ambos.
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (!hasShift) const _NoShiftBanner(),
          _BottomNav(
            currentIndex: navigationShell.currentIndex,
            onTap: (i) => navigationShell.goBranch(i, initialLocation: i == navigationShell.currentIndex),
          ),
        ],
      ),
    );
  }
}

class _NoShiftBanner extends StatelessWidget {
  const _NoShiftBanner();

  @override
  Widget build(BuildContext context) {
    return Material(
      color: PColors.offlineBg,
      child: InkWell(
        onTap: () => context.push(Routes.turno),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(16, 4, 8, 4),
          decoration: const BoxDecoration(border: Border(top: BorderSide(color: PColors.amarillo, width: 2))),
          child: Row(
            children: [
              Expanded(
                child: Text('El turno está cerrado. Ábrelo para tomar pedidos.',
                    style: PText.bodyMd(weight: FontWeight.w600)),
              ),
              TextButton(
                onPressed: () => context.push(Routes.turno),
                child: Text('Abrir turno', style: PText.bodyMd(color: PColors.morado, weight: FontWeight.w700)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BottomNav extends StatelessWidget {
  const _BottomNav({required this.currentIndex, required this.onTap});

  final int currentIndex;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: PColors.blanco,
        border: Border(top: BorderSide(color: PColors.borde)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 62,
          child: Row(
            children: [
              for (var i = 0; i < ShellScaffold._tabs.length; i++)
                Expanded(
                  child: _NavItem(
                    icon: ShellScaffold._tabs[i].$1,
                    label: ShellScaffold._tabs[i].$2,
                    active: i == currentIndex,
                    onTap: () => onTap(i),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({required this.icon, required this.label, required this.active, required this.onTap});

  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = active ? PColors.morado : PColors.gris;
    return InkWell(
      onTap: onTap,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 56,
            height: 30,
            decoration: BoxDecoration(
              color: active ? PColors.moradoSuave : Colors.transparent,
              borderRadius: BorderRadius.circular(15),
            ),
            child: Icon(icon, color: color, size: 22),
          ),
          const SizedBox(height: 2),
          Text(label, style: PText.label(color: color, weight: active ? FontWeight.w700 : FontWeight.w500)),
        ],
      ),
    );
  }
}
