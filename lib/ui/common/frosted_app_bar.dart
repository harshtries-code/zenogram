import 'package:flutter/material.dart';
import 'package:zenogram/core/theme/app_theme.dart';
import 'package:zenogram/core/theme/theme_controller.dart';
import 'package:zenogram/ui/common/glass_surface.dart';

/// A frosted-glass app bar matching the app's glass surfaces.
///
/// Wraps a regular [AppBar] in the shared blur surface with the standard
/// 0.72-alpha tint; on reduced-effects devices it renders the solid color
/// with no blur pass. Pass [tint] for immersive dark screens (media and
/// story viewers) instead of the default theme bar color.
class FrostedAppBar extends StatelessWidget implements PreferredSizeWidget {
  const FrostedAppBar({
    super.key,
    this.title,
    this.actions,
    this.leading,
    this.automaticallyImplyLeading = true,
    this.centerTitle,
    this.bottom,
    this.foregroundColor,
    this.titleSpacing,
    this.tint,
  });

  final Widget? title;
  final List<Widget>? actions;
  final Widget? leading;
  final bool automaticallyImplyLeading;
  final bool? centerTitle;
  final PreferredSizeWidget? bottom;
  final Color? foregroundColor;
  final double? titleSpacing;
  final Color? tint;

  @override
  Size get preferredSize =>
      Size.fromHeight(kToolbarHeight + (bottom?.preferredSize.height ?? 0));

  @override
  Widget build(BuildContext context) {
    final ext = Theme.of(context).extension<ZThemeExtension>()!;
    final reduceGlass = ZenogramThemeController.instance
        .capabilityProfile(context)
        .reduceGlass;
    final base = tint ?? ext.appBarBg;
    return GlassSurface(
      blurEnabled: !reduceGlass,
      sigma: 20,
      borderRadius: BorderRadius.zero,
      child: AppBar(
        backgroundColor: reduceGlass ? base : base.withValues(alpha: 0.72),
        foregroundColor: foregroundColor,
        title: title,
        actions: actions,
        leading: leading,
        automaticallyImplyLeading: automaticallyImplyLeading,
        centerTitle: centerTitle,
        bottom: bottom,
        titleSpacing: titleSpacing,
      ),
    );
  }
}
