import 'package:flutter_common_classes/cubit_states/state_mixin.dart';
import 'package:flutter_common_classes/cubits/loader_cubit.dart';
import 'package:flutter_common_classes/errors/failure.dart';
import 'package:flutter_common_classes/extensions/cubit_extension.dart';
import 'package:flutter_common_classes/localization/l10n.dart';
import 'package:multiple_result/multiple_result.dart';

abstract class ValueLoaderCubit<T, J> extends LoaderCubit<T> {
  ValueLoaderCubit() : super(StateMixin.initial());

  J? value;

  /// Fetch the information from a use case
  @override
  Future<Result<T, Failure>> getInfo() async {
    try {
      if (value == null) {
        invalidatePendingRequests();
        safeEmit(StateMixin.initial());

        return Error(
          AppFailure(
            title: FlutterCommonLocalizations.current.valueNotSetFailureTitle,
            message:
                FlutterCommonLocalizations.current.valueNotSetFailureMessage,
          ),
        );
      }

      return await super.getInfo();
    } catch (e) {
      final failure = AppFailure.unexpected(e.toString());
      safeEmit(StateMixin.failure(failure));

      return Error(failure);
    }
  }

  void setValue(J value) {
    this.value = value;
  }

  /// Sets the value and refreshes the information
  void setValueAndRefresh(J value) {
    setValue(value);
    getInfo();
  }
}
