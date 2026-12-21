// Control táctil reutilizable con botones "-" y "+" para ajustar cantidades o pasajes cómodamente en móvil.
import 'package:flutter/material.dart';
import '../config/app_theme.dart';

/// Selector numérico compacto ideal para ajustar unidades en el cotizador.
class QuantityStepper extends StatelessWidget {
  final int value;
  final int min;
  final ValueChanged<int> onChanged;
  final bool compact;

  const QuantityStepper({
    super.key,
    required this.value,
    required this.onChanged,
    this.min = 1,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final btnSize = compact ? 30.0 : 34.0;
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _stepBtn(
            icon: Icons.remove_rounded,
            size: btnSize,
            onTap: value > min ? () => onChanged(value - 1) : null,
          ),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: compact ? 10 : 12),
            child: Text(
              value.toString(),
              style: TextStyle(
                color: AppColors.textPrimary,
                fontSize: compact ? 13.5 : 14.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          _stepBtn(
            icon: Icons.add_rounded,
            size: btnSize,
            onTap: () => onChanged(value + 1),
          ),
        ],
      ),
    );
  }

  Widget _stepBtn({required IconData icon, required double size, VoidCallback? onTap}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: SizedBox(
        width: size,
        height: size,
        child: Icon(
          icon,
          size: 18,
          color: onTap != null ? AppColors.primary : AppColors.textMuted,
        ),
      ),
    );
  }
}
