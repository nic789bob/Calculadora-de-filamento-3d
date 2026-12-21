// Etiqueta visual (chip) reutilizable para mostrar estados de pago (Pagado, Abono, Pendiente) y modalidad.
import 'package:flutter/material.dart';
import '../config/app_theme.dart';

/// Insignia de estado con color semántico e ícono opcional.
class StatusBadge extends StatelessWidget {
  final String label;
  final Color color;
  final IconData? icon;

  const StatusBadge({
    super.key,
    required this.label,
    required this.color,
    this.icon,
  });

  factory StatusBadge.payment(String estado) {
    final lower = estado.toLowerCase();
    if (lower.contains('pagado')) {
      return const StatusBadge(
        label: 'Pagado',
        color: AppColors.secondary,
        icon: Icons.check_circle_rounded,
      );
    }
    if (lower.contains('abono')) {
      return const StatusBadge(
        label: 'Abono Parcial',
        color: AppColors.warning,
        icon: Icons.timelapse_rounded,
      );
    }
    return const StatusBadge(
      label: 'Pendiente',
      color: AppColors.danger,
      icon: Icons.schedule_rounded,
    );
  }

  factory StatusBadge.saleMode(String mode) {
    if (mode == 'Mayoreo') {
      return const StatusBadge(
        label: 'Mayoreo',
        color: AppColors.warning,
        icon: Icons.inventory_2_rounded,
      );
    }
    if (mode == 'Personalizado') {
      return const StatusBadge(
        label: 'Personalizado',
        color: AppColors.accent,
        icon: Icons.auto_awesome_rounded,
      );
    }
    return const StatusBadge(
      label: 'Detal',
      color: AppColors.primary,
      icon: Icons.shopping_bag_rounded,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: color),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
