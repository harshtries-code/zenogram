import 'package:flutter/material.dart';
import 'package:zenogram/core/theme/app_theme.dart';
import 'package:zenogram/ui/common/zenogram_mark_painter.dart';

class ZenogramBrandMark extends StatelessWidget {
  const ZenogramBrandMark({super.key, this.size = 96, this.framed = false});

  final double size;
  final bool framed;

  @override
  Widget build(BuildContext context) {
    final ext = Theme.of(context).extension<ZThemeExtension>()!;
    final mark = ClipRRect(
      borderRadius: BorderRadius.circular(size * 0.22),
      child: CustomPaint(
        size: Size(size, size),
        painter: ZenogramMarkPainter(
          backgroundStart: ext.accentPrimary,
          backgroundEnd: ext.accentSecondary,
        ),
      ),
    );

    if (!framed) {
      return DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(size * 0.22),
          boxShadow: [
            BoxShadow(
              color: ext.shadowColor.withValues(
                alpha: ext.isDark ? 0.32 : 0.12,
              ),
              blurRadius: 24,
              offset: const Offset(0, 12),
            ),
          ],
        ),
        child: mark,
      );
    }

    return Container(
      width: size + 20,
      height: size + 20,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular((size + 20) * 0.24),
        color: ext.surfaceRaised,
        border: Border.all(
          color: ext.isDark
              ? Colors.white.withValues(alpha: 0.08)
              : Colors.white.withValues(alpha: 0.72),
        ),
        boxShadow: [
          BoxShadow(
            color: ext.shadowColor.withValues(alpha: ext.isDark ? 0.36 : 0.12),
            blurRadius: 30,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      padding: const EdgeInsets.all(10),
      child: mark,
    );
  }
}
