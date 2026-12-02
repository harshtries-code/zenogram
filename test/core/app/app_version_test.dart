import 'package:flutter_test/flutter_test.dart';
import 'package:zenogram/core/app/app_version.dart';

void main() {
  test('app version is a plain release triple', () {
    expect(
      RegExp(r'^\d+\.\d+\.\d+$').hasMatch(kZenogramVersion),
      isTrue,
      reason: 'Keep kZenogramVersion in sync with pubspec.yaml.',
    );
  });
}
