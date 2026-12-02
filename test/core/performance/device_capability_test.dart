import 'package:flutter_test/flutter_test.dart';
import 'package:zenogram/core/performance/device_capability.dart';
import 'package:zenogram/core/settings/app_settings.dart';

void main() {
  group('DeviceCapabilityProfile.tierFor', () {
    test('reduced effects always yield the low tier', () {
      for (final desktop in [false, true]) {
        expect(
          DeviceCapabilityProfile.tierFor(
            effectsLevel: EffectsLevel.reduced,
            disableAnimations: false,
            shortestSide: 800,
            desktop: desktop,
          ),
          DeviceCapabilityTier.low,
        );
      }
    });

    test('full effects yield standard on mobile and high on desktop', () {
      expect(
        DeviceCapabilityProfile.tierFor(
          effectsLevel: EffectsLevel.full,
          disableAnimations: false,
          shortestSide: 800,
          desktop: false,
        ),
        DeviceCapabilityTier.standard,
      );
      expect(
        DeviceCapabilityProfile.tierFor(
          effectsLevel: EffectsLevel.full,
          disableAnimations: false,
          shortestSide: 800,
          desktop: true,
        ),
        DeviceCapabilityTier.high,
      );
    });

    test('auto degrades on disabled animations or narrow screens', () {
      expect(
        DeviceCapabilityProfile.tierFor(
          effectsLevel: EffectsLevel.auto,
          disableAnimations: true,
          shortestSide: 800,
          desktop: false,
        ),
        DeviceCapabilityTier.low,
      );
      expect(
        DeviceCapabilityProfile.tierFor(
          effectsLevel: EffectsLevel.auto,
          disableAnimations: false,
          shortestSide: 360,
          desktop: false,
        ),
        DeviceCapabilityTier.low,
      );
      expect(
        DeviceCapabilityProfile.tierFor(
          effectsLevel: EffectsLevel.auto,
          disableAnimations: false,
          shortestSide: 800,
          desktop: false,
        ),
        DeviceCapabilityTier.standard,
      );
      expect(
        DeviceCapabilityProfile.tierFor(
          effectsLevel: EffectsLevel.auto,
          disableAnimations: false,
          shortestSide: 800,
          desktop: true,
        ),
        DeviceCapabilityTier.high,
      );
    });
  });

  group('DeviceCapabilityProfile.forTier', () {
    test('low tier reduces glass and motion with serial transfers', () {
      final profile = DeviceCapabilityProfile.forTier(DeviceCapabilityTier.low);

      expect(profile.reduceGlass, isTrue);
      expect(profile.reduceMotion, isTrue);
      expect(profile.preferStaticSurfaces, isTrue);
      expect(profile.maxParallelTransfers, 1);
    });

    test('higher tiers allow parallel transfers', () {
      expect(
        DeviceCapabilityProfile.forTier(
          DeviceCapabilityTier.standard,
        ).maxParallelTransfers,
        2,
      );
      expect(
        DeviceCapabilityProfile.forTier(
          DeviceCapabilityTier.high,
        ).maxParallelTransfers,
        3,
      );
    });
  });
}
