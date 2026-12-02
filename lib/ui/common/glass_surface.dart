import 'dart:ui';

import 'package:flutter/material.dart';

/// A frosted-glass surface with a capability-aware fallback.
///
/// When [blurEnabled] is false (low-end devices or reduced effects),
/// the expensive backdrop blur is skipped and [child] renders directly,
/// so callers must supply an opaque background color in that case.
class GlassSurface extends StatelessWidget {
  const GlassSurface({
    super.key,
    required this.blurEnabled,
    required this.sigma,
    required this.borderRadius,
    required this.child,
  });

  final bool blurEnabled;
  final double sigma;
  final BorderRadius borderRadius;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final content = blurEnabled
        ? BackdropFilter(
            filter: ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
            child: child,
          )
        : child;
    return ClipRRect(borderRadius: borderRadius, child: content);
  }
}
