// ignore_for_file: prefer-match-file-name

import "package:multiple_result/multiple_result.dart";

import "../../errors/failure.dart";

/// Usecase abstract class
abstract class BaseUseCase<SuccessType, Params> {
  /// Failure object when the use case fails
  Failure? failure;
}

/// Usecase abstract class for async operations
abstract class UseCaseAsync<SuccessType, Params>
    extends BaseUseCase<SuccessType, Params> {
  /// Usecase abstract class
  UseCaseAsync();

  /// Caller for future methods
  Future<Result<SuccessType, Failure>> call({required Params params});
}

/// Usecase abstract class for sync operations
abstract class UseCase<SuccessType, Params>
    extends BaseUseCase<SuccessType, Params> {
  /// Caller for future methods
  Result<SuccessType, Failure> call({required Params params});
}
