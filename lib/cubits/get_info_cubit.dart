import "../flutter_common_classes.dart";

/// Base cubit for getting information from a use case
@Deprecated("Use AutoLoaderCubit instead")
abstract class GetInfoCubit<T> extends Cubit<StateMixin<T>> {
  /// Base cubit for getting information from a use case
  GetInfoCubit() : super(StateMixin.loading()) {
    getInfo();
  }

  /// Fetch the information from a use case
  Future<Result<T, Failure>> getInfo() async {
    try {
      safeEmit(StateMixin.loading());
      final response = await callUseCase();

      response.when(
        (data) => safeEmit(StateMixin.success(data)),
        (failure) => safeEmit(StateMixin.failure(failure)),
      );

      return response;
    } catch (e) {
      final failure = AppFailure.unexpected(e.toString());
      safeEmit(StateMixin.failure(failure));

      return Error(failure);
    }
  }

  /// Use case to call
  Future<Result<T, Failure>> callUseCase();
}
