import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:zenogram/core/theme/app_theme.dart';
import 'package:zenogram/core/theme/theme_controller.dart';
import 'package:zenogram/ui/common/glass_surface.dart';

/// The shared frosted bottom-sheet shape.
const _sheetRadius = BorderRadius.vertical(top: Radius.circular(28));

/// Shows a frosted-glass bottom sheet matching the app's glass bars.
///
/// Content blurs the page behind it; on reduced-effects devices the
/// same sheet renders with a solid background and no blur pass.
Future<T?> showGlassSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool isScrollControlled = false,
  bool showDragHandle = true,
}) {
  final ext = Theme.of(context).extension<ZThemeExtension>()!;
  final reduceGlass = ZenogramThemeController.instance
      .capabilityProfile(context)
      .reduceGlass;
  return showModalBottomSheet<T>(
    context: context,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.4),
    shape: const RoundedRectangleBorder(borderRadius: _sheetRadius),
    isScrollControlled: isScrollControlled,
    showDragHandle: showDragHandle,
    builder: (sheetContext) => GlassSurface(
      blurEnabled: !reduceGlass,
      sigma: 24,
      borderRadius: _sheetRadius,
      child: Container(
        decoration: BoxDecoration(
          color: reduceGlass
              ? ext.sectionBg
              : ext.sectionBg.withValues(alpha: 0.82),
          borderRadius: _sheetRadius,
        ),
        child: builder(sheetContext),
      ),
    ),
  );
}

/// Shows a dialog over a frosted page backdrop.
///
/// The dialog surface itself stays translucent through the app theme;
/// on reduced-effects devices this is a plain dialog.
Future<T?> showGlassDialog<T>({
  required BuildContext context,
  required WidgetBuilder builder,
}) {
  final reduceGlass = ZenogramThemeController.instance
      .capabilityProfile(context)
      .reduceGlass;
  if (reduceGlass) {
    return showDialog<T>(context: context, builder: builder);
  }
  return showDialog<T>(
    context: context,
    barrierColor: Colors.black.withValues(alpha: 0.4),
    builder: (dialogContext) => Stack(
      alignment: Alignment.center,
      children: [
        Positioned.fill(
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
            child: const SizedBox.expand(),
          ),
        ),
        builder(dialogContext),
      ],
    ),
  );
}
