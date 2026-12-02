import 'package:flutter/foundation.dart';

enum ProxyKind { socks5, http, mtproto }

/// A configured Telegram proxy.
@immutable
class ProxyEntry {
  const ProxyEntry({
    required this.id,
    required this.server,
    required this.port,
    required this.kind,
    required this.isEnabled,
    required this.username,
    required this.lastUsedDate,
  });

  final int id;
  final String server;
  final int port;
  final ProxyKind kind;
  final bool isEnabled;
  final String username;
  final int lastUsedDate;

  String get kindLabel {
    return switch (kind) {
      ProxyKind.socks5 => 'SOCKS5',
      ProxyKind.http => 'HTTP',
      ProxyKind.mtproto => 'MTProto',
    };
  }

  String get address => '$server:$port';
}

/// Parses a TDLib `getProxies` response into entries.
List<ProxyEntry> parseProxies(Map<String, dynamic>? response) {
  final list = response?['proxies'];
  if (list is! List || list.isEmpty) {
    return const [];
  }
  final entries = <ProxyEntry>[];
  for (final raw in list.whereType<Map<String, dynamic>>()) {
    final id = raw['id'] as int?;
    final server = (raw['server'] as String?)?.trim() ?? '';
    final port = raw['port'] as int?;
    if (id == null || server.isEmpty || port == null) {
      continue;
    }
    final type = raw['type'] as Map<String, dynamic>?;
    final kind = _kindFromName(type?['@type'] as String?);
    if (kind == null) {
      continue;
    }
    entries.add(
      ProxyEntry(
        id: id,
        server: server,
        port: port,
        kind: kind,
        isEnabled: raw['is_enabled'] as bool? ?? false,
        username: (type?['username'] as String?)?.trim() ?? '',
        lastUsedDate: raw['last_used_date'] as int? ?? 0,
      ),
    );
  }
  return entries;
}

ProxyKind? _kindFromName(String? name) {
  return switch (name) {
    'proxyTypeSocks5' => ProxyKind.socks5,
    'proxyTypeHttp' => ProxyKind.http,
    'proxyTypeMtproto' => ProxyKind.mtproto,
    _ => null,
  };
}

/// Parses a `pingProxy` response into milliseconds.
///
/// Returns null for errors and malformed payloads.
int? parsePingMs(Map<String, dynamic>? response) {
  final seconds = response?['seconds'];
  if (seconds is! num || seconds < 0) {
    return null;
  }
  return (seconds * 1000).round();
}

/// Human label for a ping result.
String formatPing(int? milliseconds) {
  if (milliseconds == null) {
    return 'unreachable';
  }
  return '$milliseconds ms';
}
