import 'package:flutter/foundation.dart';
import 'package:zenogram/features/devices/domain/connected_website.dart';
import 'package:zenogram/features/devices/domain/linked_device.dart';

@immutable
class LinkedDevicesSnapshot {
  const LinkedDevicesSnapshot({
    required this.devices,
    required this.websites,
    required this.inactiveSessionTtlDays,
  });

  final List<LinkedDevice> devices;
  final List<ConnectedWebsite> websites;
  final int inactiveSessionTtlDays;
}
