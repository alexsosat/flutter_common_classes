import '../errors/failure.dart';

/// The origin of displayed data, not a connectivity indicator.
enum CacheDataSource { cache, network }

/// Immutable states for loading data while retaining an offline copy.
sealed class CacheLoaderState<T extends Object> {
  const CacheLoaderState();

  Object? get _value;

  @override
  bool operator ==(Object other) =>
      other is CacheLoaderState<T> &&
      other.runtimeType == runtimeType &&
      other._value == _value;

  @override
  int get hashCode => Object.hash(runtimeType, _value);
}

/// No cached data is available and fetching has not started.
final class CacheInitial<T extends Object> extends CacheLoaderState<T> {
  const CacheInitial();

  @override
  Object? get _value => null;
}

/// Fetching without existing data to display.
final class CacheLoading<T extends Object> extends CacheLoaderState<T> {
  const CacheLoading();

  @override
  Object? get _value => null;
}

/// Usable data, including empty collections, retained throughout refreshes.
final class CacheReady<T extends Object> extends CacheLoaderState<T> {
  const CacheReady({
    required this.data,
    required this.source,
    this.isRefreshing = false,
    this.refreshFailure,
  });

  final T data;
  final CacheDataSource source;
  final bool isRefreshing;

  /// A failed refresh never removes [data]. Cleared by the next refresh.
  final Failure? refreshFailure;

  @override
  Object get _value => (data, source, isRefreshing, refreshFailure);
}

/// Fetching failed and there is no existing data to display.
final class CacheFailure<T extends Object> extends CacheLoaderState<T> {
  const CacheFailure(this.failure);

  final Failure failure;

  @override
  Object get _value => failure;
}
