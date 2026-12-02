import 'package:flutter_test/flutter_test.dart';
import 'package:zenogram/features/groups/application/join_requests_controller.dart';
import 'package:zenogram/features/groups/data/group_info_repository.dart';
import 'package:zenogram/features/groups/domain/join_request.dart';

void main() {
  group('parseJoinRequests', () {
    test('parses rows and totals', () {
      final parsed = parseJoinRequests({
        '@type': 'chatJoinRequests',
        'total_count': 2,
        'requests': [
          {'user_id': 7, 'date': 100, 'bio': 'Hi!'},
          {'user_id': 8, 'date': 200, 'bio': ''},
          {'date': 300},
        ],
      });
      expect(parsed.totalCount, 2);
      expect(parsed.rows.length, 2);
      expect(parsed.rows.first.userId, 7);
      expect(parsed.rows.first.bio, 'Hi!');
    });

    test('tolerates missing data', () {
      expect(parseJoinRequests(null).rows, isEmpty);
      expect(parseJoinRequests({}).totalCount, 0);
    });
  });

  group('JoinRequestsController', () {
    test('loads, searches, and processes requests', () async {
      final repository = _FakeGroupInfoRepository();
      final controller = JoinRequestsController(
        repository: repository,
        chatId: 10,
      );
      await controller.refresh();
      expect(controller.requests.length, 2);

      controller.setQuery('ada');
      await Future<void>.delayed(Duration.zero);
      expect(repository.queries.last, 'ada');

      final processed = await controller.process(
        controller.requests.first,
        true,
      );
      expect(processed, isTrue);
      expect(repository.processed.single.userId, 7);
      expect(repository.processed.single.approve, isTrue);
      expect(controller.requests.map((entry) => entry.userId), [8]);

      controller.dispose();
    });

    test('reports failures', () async {
      final repository = _FakeGroupInfoRepository()..failNext = true;
      final controller = JoinRequestsController(
        repository: repository,
        chatId: 10,
      );
      await controller.refresh();

      final processed = await controller.process(
        controller.requests.first,
        false,
      );
      expect(processed, isFalse);
      expect(controller.lastError, contains('denied'));

      controller.dispose();
    });
  });
}

class _FakeGroupInfoRepository implements GroupInfoRepository {
  final queries = <String>[];
  final processed = <({int userId, bool approve})>[];
  bool failNext = false;

  @override
  Future<List<JoinRequestEntry>> joinRequests({
    required int chatId,
    String query = '',
  }) async {
    queries.add(query);
    return const [
      JoinRequestEntry(
        userId: 7,
        displayName: 'Ada',
        dateSeconds: 100,
        bio: 'Hi!',
      ),
      JoinRequestEntry(
        userId: 8,
        displayName: 'Bob',
        dateSeconds: 200,
        bio: '',
      ),
    ];
  }

  @override
  Future<void> processJoinRequest({
    required int chatId,
    required int userId,
    required bool approve,
  }) async {
    if (failNext) {
      failNext = false;
      throw StateError('process denied');
    }
    processed.add((userId: userId, approve: approve));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
