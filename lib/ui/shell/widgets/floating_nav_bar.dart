import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:zenogram/core/navigation/app_destination.dart';
import 'package:zenogram/core/theme/app_theme.dart';
import 'package:zenogram/core/theme/theme_controller.dart';
import 'package:zenogram/ui/common/glass_surface.dart';

class FloatingNavBar extends StatelessWidget {
  const FloatingNavBar({
    super.key,
    required this.currentDestination,
    required this.onTap,
  });

  final AppDestination currentDestination;
  final ValueChanged<int> onTap;

  static const _items = AppDestination.values;

  @override
  Widget build(BuildContext context) {
    final ext = Theme.of(context).extension<ZThemeExtension>()!;
    final media = MediaQuery.of(context);
    final bottomInset = media.padding.bottom;
    final width = media.size.width;
    final horizontalPadding = width >= 720 ? width * 0.22 : 24.0;
    final profile = ZenogramThemeController.instance.capabilityProfile(context);

    return Padding(
      padding: EdgeInsets.only(
        left: horizontalPadding,
        right: horizontalPadding,
        bottom: bottomInset + 10,
      ),
      child: GlassSurface(
        blurEnabled: !profile.reduceGlass,
        sigma: 22,
        borderRadius: BorderRadius.circular(32),
        child: Container(
          height: 58,
          decoration: BoxDecoration(
            color: profile.reduceGlass ? ext.sectionBg : ext.navGlassColor,
            borderRadius: BorderRadius.circular(32),
            border: Border.all(
              color: ext.isDark
                  ? Colors.white.withValues(alpha: 0.08)
                  : Colors.white.withValues(alpha: 0.6),
            ),
            boxShadow: [
              BoxShadow(
                color: ext.shadowColor.withValues(
                  alpha: ext.isDark ? 0.34 : 0.12,
                ),
                blurRadius: 24,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final itemWidth = constraints.maxWidth / _items.length;
              final currentIndex = _items.indexOf(currentDestination);
              return Stack(
                children: [
                  AnimatedPositioned(
                    duration: profile.reduceMotion
                        ? Duration.zero
                        : const Duration(milliseconds: 220),
                    curve: Curves.easeOutCubic,
                    left: (currentIndex * itemWidth) + 8,
                    top: 6,
                    child: Container(
                      width: itemWidth - 16,
                      height: 46,
                      decoration: BoxDecoration(
                        color: ext.navPillColor,
                        borderRadius: BorderRadius.circular(24),
                      ),
                    ),
                  ),
                  Row(
                    children: List.generate(
                      _items.length,
                      (index) => _NavItem(
                        destination: _items[index],
                        width: itemWidth,
                        isActive: index == currentIndex,
                        accentColor: ext.accentPrimary,
                        inactiveColor: ext.textSecondary,
                        reduceMotion: profile.reduceMotion,
                        onTap: () => onTap(index),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.destination,
    required this.width,
    required this.isActive,
    required this.accentColor,
    required this.inactiveColor,
    required this.reduceMotion,
    required this.onTap,
  });

  final AppDestination destination;
  final double width;
  final bool isActive;
  final Color accentColor;
  final Color inactiveColor;
  final bool reduceMotion;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = isActive ? accentColor : inactiveColor;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(24),
      child: SizedBox(
        width: width,
        height: 58,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedSwitcher(
              duration: reduceMotion
                  ? Duration.zero
                  : const Duration(milliseconds: 160),
              transitionBuilder: (child, animation) {
                return FadeTransition(
                  opacity: animation,
                  child: ScaleTransition(
                    scale: Tween<double>(
                      begin: 0.85,
                      end: 1.0,
                    ).animate(animation),
                    child: child,
                  ),
                );
              },
              child: Icon(
                isActive ? destination.activeIcon : destination.inactiveIcon,
                key: ValueKey<bool>(isActive),
                size: 20,
                color: color,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              destination.label,
              style: GoogleFonts.inter(
                fontSize: 9,
                fontWeight: isActive ? FontWeight.w700 : FontWeight.w600,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
