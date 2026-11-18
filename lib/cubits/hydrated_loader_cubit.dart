import 'dart:async';

import 'package:fpdart/fpdart.dart';
import 'package:hydrated_bloc/hydrated_bloc.dart';

import '../cubit_states/cache_loader_state.dart';
import '../errors/failure.dart';

/// Restores successful data immediately and refreshes it without hiding it.
///
/// Supply a stable, unique [cacheKey], a fetch callback, and JSON converters.
/// Include account or query identifiers in the key when their caches differ.
/// Initialize [HydratedBloc.storage] first, or supply [Storage] explicitly.
/// Construction only restores data; [refresh] starts a request.
class HydratedLoaderCubit<T extends Object>
    extends HydratedCubit<CacheLoaderState<T>> {
  HydratedLoaderCubit({
    required this.cacheKey,
    required Future<Either<Failure, T>> Function() fetch,
    required Map<String, dynamic> Function(T data) encode,
    required T Function(Map<String, dynamic> json) decode,
    Storage? storage,
  }) : _fetch = fetch,
       _encode = encode,
       _decode = decode,
       super(CacheInitial<T>(), storage: storage);

  final String cacheKey;
  final Future<Either<Failure, T>> Function() _fetch;
  final Map<String, dynamic> Function(T data) _encode;
  final T Function(Map<String, dynamic> json) _decode;
  Future<Either<Failure, T>>? _pending;

  @override
  String get storagePrefix => cacheKey;

  @override
  CacheLoaderState<T> fromJson(Map<String, dynamic> json) => CacheReady<T>(
    data: _decode(Map<String, dynamic>.from(json['data'] as Map)),
    source: CacheDataSource.cache,
  );

  @override
  Map<String, dynamic>? toJson(CacheLoaderState<T> state) =>
      state is CacheReady<T> &&
          !state.isRefreshing &&
          state.refreshFailure == null
      ? {'data': _encode(state.data)}
      : null;

  /// Fetches fresh data. Overlapping calls share the same request and future.
  ///
  /// Failures are returned and emitted without discarding available data.
  /// Completion after disposal returns its result without emitting or saving.
  /// Calling this after disposal throws a [StateError].
  Future<Either<Failure, T>> refresh() {
    if (isClosed) throw StateError('Cannot refresh a closed cache loader.');
    if (_pending case final pending?) return pending;

    // Register before emitting so even a reentrant call shares this request.
    final completer = Completer<Either<Failure, T>>();
    _pending = completer.future;
    unawaited(
      _load().then(
        (result) {
          _pending = null;
          completer.complete(result);
        },
        onError: (Object error, StackTrace stackTrace) {
          _pending = null;
          completer.completeError(error, stackTrace);
        },
      ),
    );
    return completer.future;
  }

  Future<Either<Failure, T>> _load() async {
    final previous = state;
    final available = previous is CacheReady<T> ? previous : null;
    emit(
      available == null
          ? CacheLoading<T>()
          : CacheReady<T>(
              data: available.data,
              source: available.source,
              isRefreshing: true,
            ),
    );

    Either<Failure, T> result;
    try {
      result = await _fetch();
    } catch (error) {
      result = Left(AppFailure.unexpected(error.toString()));
    }

    if (!isClosed) {
      result.fold(
        (failure) => emit(
          available == null
              ? CacheFailure<T>(failure)
              : CacheReady<T>(
                  data: available.data,
                  source: available.source,
                  refreshFailure: failure,
                ),
        ),
        (data) =>
            emit(CacheReady<T>(data: data, source: CacheDataSource.network)),
      );
    }
    return result;
  }
}
