import 'package:flutter_test/flutter_test.dart';
import 'package:zenogram/features/proxy/domain/proxy_entry.dart';

void main() {
  group('parseProxies', () {
    test('parses all proxy kinds', () {
      final entries = parseProxies({
        'proxies': [
          {
            'id': 1,
            'server': 'socks.example.com',
            'port': 1080,
            'last_used_date': 100,
            'is_enabled': true,
            'type': {
              '@type': 'proxyTypeSocks5',
              'username': 'user',
              'password': 'pw',
            },
          },
          {
            'id': 2,
            'server': 'http.example.com',
            'port': 8080,
            'last_used_date': 0,
            'is_enabled': false,
            'type': {
              '@type': 'proxyTypeHttp',
              'username': '',
              'password': '',
              'http_only': true,
            },
          },
          {
            'id': 3,
            'server': 'mt.example.com',
            'port': 443,
            'is_enabled': false,
            'type': {'@type': 'proxyTypeMtproto', 'secret': 'secret'},
          },
        ],
      });

      expect(entries.length, 3);
      expect(entries[0].kind, ProxyKind.socks5);
      expect(entries[0].kindLabel, 'SOCKS5');
      expect(entries[0].address, 'socks.example.com:1080');
      expect(entries[0].isEnabled, isTrue);
      expect(entries[0].username, 'user');
      expect(entries[1].kind, ProxyKind.http);
      expect(entries[2].kind, ProxyKind.mtproto);
    });

    test('skips malformed entries', () {
      final entries = parseProxies({
        'proxies': [
          {'id': 1, 'server': '', 'port': 1, 'type': {}},
          {'id': 2, 'server': 'x.io', 'port': 1},
          {
            'id': 3,
            'server': 'x.io',
            'port': 1,
            'type': {'@type': 'proxyTypeFuture'},
          },
          'not-a-map',
          {
            'id': 4,
            'server': 'ok.io',
            'port': 1080,
            'type': {'@type': 'proxyTypeSocks5'},
          },
        ],
      });

      expect(entries.length, 1);
      expect(entries.single.server, 'ok.io');
    });

    test('returns empty for missing data', () {
      expect(parseProxies(null), isEmpty);
      expect(parseProxies({}), isEmpty);
      expect(parseProxies({'proxies': []}), isEmpty);
    });
  });

  group('parsePingMs', () {
    test('converts seconds to milliseconds', () {
      expect(parsePingMs({'@type': 'seconds', 'seconds': 0.123}), 123);
      expect(parsePingMs({'seconds': 1}), 1000);
    });

    test('rejects errors and malformed payloads', () {
      expect(parsePingMs(null), isNull);
      expect(parsePingMs({'@type': 'error'}), isNull);
      expect(parsePingMs({'seconds': -1}), isNull);
      expect(parsePingMs({'seconds': 'fast'}), isNull);
    });
  });

  group('formatPing', () {
    test('labels results', () {
      expect(formatPing(123), '123 ms');
      expect(formatPing(null), 'unreachable');
    });
  });
}
