import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:zenogram/core/settings/app_settings.dart';

enum DeviceCapabilityTier { low, standard, high }

@immutable
class DeviceCapabilityProfile {
  const DeviceCapabilityProfile({
    required this.tier,
    required this.reduceGlass,
    required this.reduceMotion,
    required this.preferStaticSurfaces,
    required this.maxParallelTransfers,
  });

  final DeviceCapabilityTier tier;
  final bool reduceGlass;
  final bool reduceMotion;
  final bool preferStaticSurfaces;
  final int maxParallelTransfers;

  static DeviceCapabilityProfile fromContext(
    BuildContext context, {
    required EffectsLevel effectsLevel,
  }) {
    final media = MediaQuery.of(context);
    final shortestSide = media.size.shortestSide;
    final disableAnimations = media.disableAnimations;
    final lowWidth = shortestSide < 380;
    final desktop = !kIsWeb &&
        {
          TargetPlatform.windows,
          TargetPlatform.macOS,
          TargetPlatform.linux,
        }.contains(defaultTargetPlatform);

    final tier = switch (effectsLevel) {
      EffectsLevel.reduced => DeviceCapabilityTier.low,
      EffectsLevel.full => desktop
          ? DeviceCapabilityTier.high
          : DeviceCapabilityTier.standard,
      EffectsLevel.auto when disableAnimations || lowWidth =>
        DeviceCapabilityTier.low,
      EffectsLevel.auto when desktop => DeviceCapabilityTier.high,
      EffectsLevel.auto => DeviceCapabilityTier.standard,
    };

    return switch (tier) {
      DeviceCapabilityTier.low => const DeviceCapabilityProfile(
        tier: DeviceCapabilityTier.low,
        reduceGlass: true,
        reduceMotion: true,
        preferStaticSurfaces: true,
        maxParallelTransfers: 1,
      ),
      DeviceCapabilityTier.standard => const DeviceCapabilityProfile(
        tier: DeviceCapabilityTier.standard,
        reduceGlass: false,
        reduceMotion: false,
        preferStaticSurfaces: false,
        maxParallelTransfers: 2,
      ),
      DeviceCapabilityTier.high => const DeviceCapabilityProfile(
        tier: DeviceCapabilityTier.high,
        reduceGlass: false,
        reduceMotion: false,
        preferStaticSurfaces: false,
        maxParallelTransfers: 3,
      ),
    };
  }
}
