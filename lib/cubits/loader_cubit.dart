import "../flutter_common_classes.dart";

/// Base cubit for getting information from a use case
abstract class LoaderCubit<T> extends Cubit<StateMixin<T>> {
  /// Base cubit for getting information from a use case
  LoaderCubit(super.initialState);

  int _latestRequest = 0;

  void invalidatePendingRequests() {
    _latestRequest++;
  }

  /// Fetch the information from a use case
  Future<Result<T, Failure>> getInfo() async {
    final request = ++_latestRequest;
    try {
      safeEmit(StateMixin.loading());
      final response = await callUseCase();

      if (request != _latestRequest) return response;
      response.when(
        (data) => safeEmit(StateMixin.success(data)),
        (failure) => safeEmit(StateMixin.failure(failure)),
      );

      return response;
    } catch (e) {
      final failure = AppFailure.unexpected(e.toString());
      if (request == _latestRequest) safeEmit(StateMixin.failure(failure));

      return Error(failure);
    }
  }

  /// Use case to call
  Future<Result<T, Failure>> callUseCase();
}
