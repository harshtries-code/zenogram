import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Reports its child's layout size, including later size changes.
///
/// Used to keep scrolling content clear of variable-height overlay
/// chrome (the chat composer grows with multiline input and reply
/// banners). [onChange] fires post-frame so callers can `setState`
/// safely; repeat layouts with an unchanged size do not report.
class MeasuredSize extends SingleChildRenderObjectWidget {
  const MeasuredSize({super.key, required this.onChange, super.child});

  final ValueChanged<Size> onChange;

  @override
  RenderObject createRenderObject(BuildContext context) {
    return _MeasureRenderBox(onChange);
  }

  @override
  void updateRenderObject(
    BuildContext context,
    covariant _MeasureRenderBox renderObject,
  ) {
    renderObject.onChange = onChange;
  }
}

class _MeasureRenderBox extends RenderProxyBox {
  _MeasureRenderBox(this.onChange);

  ValueChanged<Size> onChange;
  Size? _reported;

  @override
  void performLayout() {
    super.performLayout();
    if (size == _reported) {
      return;
    }
    _reported = size;
    final measured = size;
    WidgetsBinding.instance.addPostFrameCallback((_) => onChange(measured));
  }
}
