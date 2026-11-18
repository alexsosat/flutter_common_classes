import 'dart:async';
import 'dart:io';

import 'package:flutter_common_classes/flutter_common_classes.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hydrated_bloc/hydrated_bloc.dart';

import '../helpers/fixtures.dart';
import '../helpers/memory_storage.dart';

HydratedLoaderCubit<List<String>> _itemsCubit(
  Storage? storage, {
  String key = 'ItemsCubit',
  Future<Either<Failure, List<String>>> Function()? fetch,
}) => HydratedLoaderCubit<List<String>>(
  cacheKey: key,
  storage: storage,
  fetch: fetch ?? () async => const Right(['fresh']),
  encode: (items) => {'items': items},
  decode: (json) => List<String>.from(json['items'] as List),
);

Map<String, dynamic> _saved(List<String> items) => {
  'data': {'items': items},
};

void main() {
  late MemoryStorage storage;

  setUp(() => storage = MemoryStorage());

  test('restores data synchronously without fetching or subclassing', () async {
    var calls = 0;
    final first = _itemsCubit(storage);
    expect(first.state, const CacheInitial<List<String>>());
    expect(
      await first.refresh(),
      const Right<Failure, List<String>>(['fresh']),
    );
    await first.close();
    expect(storage.read('ItemsCubit'), _saved(['fresh']));

    final restored = _itemsCubit(
      storage,
      fetch: () async {
        calls++;
        return const Right(['updated']);
      },
    );
    addTearDown(restored.close);
    final state = restored.state as CacheReady<List<String>>;
    expect(state.data, ['fresh']);
    expect(state.source, CacheDataSource.cache);
    expect(state.isRefreshing, isFalse);
    expect(state.refreshFailure, isNull);
    expect(calls, 0);
  });

  test('uses global storage when none is supplied', () async {
    HydratedBloc.storage = storage;
    addTearDown(() => HydratedBloc.storage = null);
    final cubit = _itemsCubit(null);
    addTearDown(cubit.close);
    await cubit.refresh();
    expect(storage.read('ItemsCubit'), _saved(['fresh']));
  });

  test(
    'refresh exposes progress, replaces cache, and preserves origin',
    () async {
      await storage.write('ItemsCubit', _saved(['cached']));
      final pending = Completer<Either<Failure, List<String>>>();
      final cubit = _itemsCubit(storage, fetch: () => pending.future);
      addTearDown(cubit.close);
      final states = <CacheLoaderState<List<String>>>[];
      final subscription = cubit.stream.listen(states.add);
      addTearDown(subscription.cancel);

      final request = cubit.refresh();
      final refreshing = cubit.state as CacheReady<List<String>>;
      expect(refreshing.data, ['cached']);
      expect(refreshing.source, CacheDataSource.cache);
      expect(refreshing.isRefreshing, isTrue);
      expect(storage.read('ItemsCubit'), _saved(['cached']));

      pending.complete(const Right(['updated']));
      expect(await request, const Right<Failure, List<String>>(['updated']));
      await cubit.close();
      expect(states, hasLength(2));
      final updated = cubit.state as CacheReady<List<String>>;
      expect(updated.data, ['updated']);
      expect(updated.source, CacheDataSource.network);
      expect(updated.isRefreshing, isFalse);
      expect(updated.refreshFailure, isNull);
      expect(storage.read('ItemsCubit'), _saved(['updated']));
    },
  );

  for (final cached in [false, true]) {
    for (final throws in [false, true]) {
      test(
        'handles ${throws ? 'exceptions' : 'Lefts'}, cache=$cached',
        () async {
          if (cached) await storage.write('ItemsCubit', _saved(['cached']));
          final failure = sampleAppFailure();
          final cubit = _itemsCubit(
            storage,
            fetch: () async {
              if (throws) throw Exception('offline');
              return Left(failure);
            },
          );
          addTearDown(cubit.close);
          final states = <CacheLoaderState<List<String>>>[];
          final subscription = cubit.stream.listen(states.add);
          addTearDown(subscription.cancel);
          final response = await cubit.refresh();
          await cubit.close();
          final error = response.getLeft().toNullable()!;
          if (throws) {
            expect(error, isA<AppFailure>());
            expect(error.message, 'Exception: offline');
          } else {
            expect(error, same(failure));
          }
          expect(states, hasLength(2));
          if (cached) {
            final state = cubit.state as CacheReady<List<String>>;
            expect(state.data, ['cached']);
            expect(state.isRefreshing, isFalse);
            expect(state.refreshFailure, same(error));
            expect(storage.read('ItemsCubit'), _saved(['cached']));
          } else {
            expect(states.first, isA<CacheLoading<List<String>>>());
            expect(
              (cubit.state as CacheFailure<List<String>>).failure,
              same(error),
            );
            expect(storage.read('ItemsCubit'), isNull);
          }
        },
      );
    }

    test('coalesces overlapping calls with cache=$cached', () async {
      if (cached) await storage.write('ItemsCubit', _saved(['cached']));
      final pending = Completer<Either<Failure, List<String>>>();
      var calls = 0;
      final cubit = _itemsCubit(
        storage,
        fetch: () {
          calls++;
          return pending.future;
        },
      );
      addTearDown(cubit.close);
      final first = cubit.refresh();
      final second = cubit.refresh();
      expect(second, same(first));
      expect(calls, 1);
      pending.complete(const Right(['updated']));
      expect(await first, const Right<Failure, List<String>>(['updated']));
      expect(await second, await first);
    });

    test('retry clears errors and succeeds with cache=$cached', () async {
      if (cached) await storage.write('ItemsCubit', _saved(['cached']));
      final pending = Completer<Either<Failure, List<String>>>();
      var calls = 0;
      final cubit = _itemsCubit(
        storage,
        fetch: () async {
          if (++calls == 1) return Left(sampleAppFailure());
          return pending.future;
        },
      );
      addTearDown(cubit.close);
      expect((await cubit.refresh()).isLeft(), isTrue);
      final retry = cubit.refresh();
      if (cached) {
        final refreshing = cubit.state as CacheReady<List<String>>;
        expect(refreshing.refreshFailure, isNull);
        expect(refreshing.isRefreshing, isTrue);
      } else {
        expect(cubit.state, isA<CacheLoading<List<String>>>());
      }
      pending.complete(const Right(['recovered']));
      expect((await retry).isRight(), isTrue);
      expect((cubit.state as CacheReady<List<String>>).data, ['recovered']);
      expect(storage.read('ItemsCubit'), _saved(['recovered']));
    });

    for (final fails in [false, true]) {
      test('completion after close: cache=$cached, fails=$fails', () async {
        if (cached) await storage.write('ItemsCubit', _saved(['cached']));
        final pending = Completer<Either<Failure, List<String>>>();
        final cubit = _itemsCubit(storage, fetch: () => pending.future);
        final request = cubit.refresh();
        await cubit.close();
        final stateAtClose = cubit.state;
        final savedAtClose = storage.read('ItemsCubit');
        if (fails) {
          pending.completeError(Exception('offline'));
        } else {
          pending.complete(const Right(['updated']));
        }
        expect((await request).isLeft(), fails);
        expect(cubit.state, same(stateAtClose));
        expect(storage.read('ItemsCubit'), savedAtClose);
        expect(cubit.refresh, throwsStateError);
      });
    }
  }

  test(
    'synchronous fetch exceptions become failures and allow retry',
    () async {
      var calls = 0;
      final cubit = _itemsCubit(
        storage,
        fetch: () {
          if (++calls == 1) throw StateError('request failed');
          return Future.value(const Right(['recovered']));
        },
      );
      addTearDown(cubit.close);
      expect((await cubit.refresh()).isLeft(), isTrue);
      expect((await cubit.refresh()).isRight(), isTrue);
    },
  );

  test('empty data is cached and retained after a failed refresh', () async {
    final cubit = _itemsCubit(storage, fetch: () async => const Right([]));
    await cubit.refresh();
    await cubit.close();
    final restored = _itemsCubit(
      storage,
      fetch: () async => Left(sampleAppFailure()),
    );
    addTearDown(restored.close);
    expect((restored.state as CacheReady<List<String>>).data, isEmpty);
    await restored.refresh();
    final state = restored.state as CacheReady<List<String>>;
    expect(state.data, isEmpty);
    expect(state.refreshFailure, isNotNull);
    expect(storage.read('ItemsCubit'), _saved([]));
  });

  for (final invalid in <dynamic>[
    'not a map',
    <String, dynamic>{},
    {'data': 'not a map'},
    {
      'data': {'items': 123},
    },
  ]) {
    test('recovers from malformed cache: $invalid', () async {
      await storage.write('ItemsCubit', invalid);
      final cubit = _itemsCubit(storage);
      addTearDown(cubit.close);
      expect(cubit.state, isA<CacheInitial<List<String>>>());
      await cubit.refresh();
      expect(storage.read('ItemsCubit'), _saved(['fresh']));
    });
  }

  test(
    'cache keys isolate instances and clear deletes only persisted data',
    () async {
      final first = _itemsCubit(storage, key: 'ItemsCubit:first');
      final second = _itemsCubit(storage, key: 'ItemsCubit:second');
      addTearDown(first.close);
      addTearDown(second.close);
      await first.refresh();
      expect(second.state, isA<CacheInitial<List<String>>>());
      expect(storage.read('ItemsCubit:second'), isNull);
      final restored = _itemsCubit(storage, key: 'ItemsCubit:first');
      addTearDown(restored.close);
      expect((restored.state as CacheReady<List<String>>).data, ['fresh']);
      await restored.clear();
      expect(storage.read('ItemsCubit:first'), isNull);
      expect((restored.state as CacheReady<List<String>>).data, ['fresh']);
    },
  );

  test('restores data after closing and reopening disk storage', () async {
    final directory = await Directory.systemTemp.createTemp('hydrated_loader_');
    addTearDown(() => directory.delete(recursive: true));
    final disk = await HydratedStorage.build(
      storageDirectory: HydratedStorageDirectory(directory.path),
    );
    final cubit = _itemsCubit(disk);
    await cubit.refresh();
    await cubit.close();
    await disk.close();
    final reopened = await HydratedStorage.build(
      storageDirectory: HydratedStorageDirectory(directory.path),
    );
    addTearDown(reopened.close);
    final restored = _itemsCubit(reopened);
    addTearDown(restored.close);
    final state = restored.state as CacheReady<List<String>>;
    expect(state.data, ['fresh']);
    expect(state.source, CacheDataSource.cache);
  });
}
