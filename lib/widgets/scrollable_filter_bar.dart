import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

class FilterChipOption {
  final String label;
  final IconData? icon;
  final Color? accentColor;
  final bool isAction;
  final VoidCallback? onActionTap;

  const FilterChipOption({
    required this.label,
    this.icon,
    this.accentColor,
    this.isAction = false,
    this.onActionTap,
  });
}

class ScrollableFilterBar extends StatelessWidget {
  final List<FilterChipOption> options;
  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final EdgeInsetsGeometry padding;
  final double spacing;

  const ScrollableFilterBar({
    super.key,
    required this.options,
    required this.selectedIndex,
    required this.onSelected,
    this.padding = const EdgeInsets.symmetric(horizontal: 16),
    this.spacing = 8,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 44,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        padding: padding,
        itemCount: options.length,
        separatorBuilder: (_, _) => SizedBox(width: spacing),
        itemBuilder: (context, index) {
          final opt = options[index];
          final isSelected = !opt.isAction && selectedIndex == index;
          final Color baseColor = opt.accentColor ?? const Color(0xFF0F766E);

          final Color bgColor = opt.isAction
              ? baseColor.withValues(alpha: 0.12)
              : isSelected
                  ? const Color(0xFF0F172A)
                  : Colors.white;

          final Color borderColor = opt.isAction
              ? baseColor.withValues(alpha: 0.35)
              : isSelected
                  ? const Color(0xFF0F172A)
                  : const Color(0xFFE2E8F0);

          final Color fgColor = opt.isAction
              ? baseColor
              : isSelected
                  ? Colors.white
                  : const Color(0xFF334155);

          return Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () {
                HapticFeedback.selectionClick();
                if (opt.isAction) {
                  opt.onActionTap?.call();
                } else {
                  onSelected(index);
                }
              },
              borderRadius: BorderRadius.circular(14),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 170),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: bgColor,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: borderColor, width: 1.2),
                  boxShadow: isSelected
                      ? [
                          BoxShadow(
                            color: const Color(0xFF0F172A)
                                .withValues(alpha: 0.14),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ]
                      : null,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (isSelected && !opt.isAction) ...[
                      const Icon(
                        Icons.check_rounded,
                        size: 16,
                        color: Color(0xFF2DD4BF),
                      ),
                      const SizedBox(width: 6),
                    ] else if (opt.icon != null) ...[
                      Icon(
                        opt.icon,
                        size: 17,
                        color: fgColor,
                      ),
                      const SizedBox(width: 6),
                    ],
                    Text(
                      opt.label,
                      maxLines: 1,
                      softWrap: false,
                      style: TextStyle(
                        color: fgColor,
                        fontSize: 13,
                        fontWeight: isSelected || opt.isAction
                            ? FontWeight.bold
                            : FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}