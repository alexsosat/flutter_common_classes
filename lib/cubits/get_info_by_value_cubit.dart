import "../flutter_common_classes.dart";
import "../localization/l10n.dart";

/// Base cubit for getting information from a use case
@Deprecated("Use ValueLoaderCubit instead")
abstract class GetInfoByValueCubit<T, J> extends Cubit<StateMixin<T>> {
  /// Base cubit for getting information from a use case
  GetInfoByValueCubit() : super(StateMixin.initial());

  /// The value to use as an identifier for the retrieval of the information
  J? value;

  int _latestRequest = 0;

  /// Fetch the information from a use case
  Future<Result<T, Failure>> getInfo() async {
    final request = ++_latestRequest;
    try {
      safeEmit(StateMixin.loading());

      if (value == null) {
        safeEmit(StateMixin.initial());

        return Error(
          AppFailure(
            title: FlutterCommonLocalizations.current.valueNotSetFailureTitle,
            message:
                FlutterCommonLocalizations.current.valueNotSetFailureMessage,
          ),
        );
      }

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

  /// Sets the value and refreshes the information
  void setValueAndRefresh(J value) {
    this.value = value;
    getInfo();
  }
}
