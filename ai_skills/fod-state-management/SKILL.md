---
name: fod-state-management
description: >-
  Guide for implementing Cubit state management using StateMixin, LoaderCubit, AutoLoaderCubit, ValueLoaderCubit, HydratedLoaderCubit, CacheLoaderState, and safeEmit.
  Use when building feature Cubits for manual, automatic, parameterized, or cache-backed fetching with flutter_common_classes.
---

# State Management Guidelines (`flutter_common_classes`)

This skill explains how to build robust, reactive state management components using `flutter_common_classes`.

---

## 1. `StateMixin<T>` & `WidgetStatus`

`StateMixin<T>` standardizes UI states into five explicit statuses (`WidgetStatus`):

| `WidgetStatus` | Description |
| :--- | :--- |
| `initial` | Initial default state before data fetching begins. |
| `loading` | Active data fetch or background processing in progress. |
| `success` | Data successfully loaded and is non-empty. |
| `empty` | Data operation completed, but result contains empty collection (`List`, `Map`, `Set`, `String`). |
| `failure` | Operation failed; contains a `Failure` object with error message and title. |

### Factory Constructors
- `StateMixin.initial()`
- `StateMixin.loading()`
- `StateMixin.success(data)` *(Automatically sets status to `WidgetStatus.empty` if data is an empty Iterable/Map/String)*
- `StateMixin.empty()`
- `StateMixin.failure(failure)`

---

## 2. Recommended Cubit Base Classes

> [!NOTE]
> `AutoLoaderCubit` replaces deprecated `GetInfoCubit`.
> `ValueLoaderCubit` replaces deprecated `GetInfoByValueCubit`.

### A. Automatic Fetching: `AutoLoaderCubit<T>`

Use `AutoLoaderCubit<T>` when data should be fetched immediately upon Cubit instantiation (e.g. page load).

```dart
import 'package:flutter_common_classes/flutter_common_classes.dart';
import 'package:get_it/get_it.dart';

class AccountListCubit extends AutoLoaderCubit<List<AccountEntity>> {
  @override
  Future<Result<List<AccountEntity>, Failure>> callUseCase() {
    final getAccountsUseCase = GetIt.I.get<GetAccountsUseCase>();
    return getAccountsUseCase.call(params: const NoParams());
  }
}
```

### B. Parameterized Fetching: `ValueLoaderCubit<T, J>`

Use `ValueLoaderCubit<T, J>` when data retrieval depends on a parameter or identifier `J` (e.g., loading items for a selected category ID).

```dart
import 'package:flutter_common_classes/flutter_common_classes.dart';
import 'package:get_it/get_it.dart';

class CategoryDetailCubit extends ValueLoaderCubit<CategoryEntity, String> {
  @override
  Future<Result<CategoryEntity, Failure>> callUseCase() {
    final getCategoryById = GetIt.I.get<GetCategoryByIdUseCase>();
    return getCategoryById.call(params: GetCategoryByIdParams(categoryId: value!));
  }
}
```

**Usage in UI / Controller**:
```dart
// Set category ID and automatically trigger getInfo()
context.read<CategoryDetailCubit>().setValueAndRefresh("category_123");
```

### C. Custom / Manual Fetching: `LoaderCubit<T>`

Use `LoaderCubit<T>` directly when you need manual control over initial state or loading triggers:

```dart
import 'package:flutter_common_classes/flutter_common_classes.dart';

class ProfileCubit extends LoaderCubit<UserProfile> {
  ProfileCubit(this.getProfile) : super(StateMixin.initial());

  final GetProfileUseCase getProfile;

  @override
  Future<Result<UserProfile, Failure>> callUseCase() =>
      getProfile.call(params: const NoParams());
}
```

### D. Cache-backed Fetching with `HydratedLoaderCubit<T>`

Initialize `HydratedBloc.storage` as described in the [architecture guide](../fod-architecture-setup/SKILL.md), or pass a `storage` override. Supply fetch and JSON conversion callbacks to construct the cubit directly.

```dart
import 'package:flutter_common_classes/flutter_common_classes.dart';

HydratedLoaderCubit<List<String>> createNamesLoader({
  required String accountId,
  required Future<Result<List<String>, Failure>> Function() fetchNames,
}) => HydratedLoaderCubit<List<String>>(
  cacheKey: 'names:$accountId',
  fetch: fetchNames,
  encode: (names) => {'names': names},
  decode: (json) => List<String>.from(json['names'] as List),
);
```

The cubit restores saved data during construction. Call `refresh()` to fetch, or let `CacheLoaderWidget` start the first refresh after mounting. Overlapping refreshes share one request and future. Use a stable key that distinguishes accounts or queries, and encode data as JSON-compatible values.

`CacheLoaderState<T>` has four variants. `CacheInitial` indicates there is no restored data and fetching has yet to start. `CacheLoading` and `CacheFailure` represent requests with no data to display. `CacheReady` holds data, its source, refresh progress, and an optional refresh failure. Its source identifies where the displayed data came from. A failed refresh keeps the previous data visible. Successful results, including empty collections, are persisted.

---

## 3. Safe State Emissions with `safeEmit`

`flutter_common_classes` provides a `safeEmit` extension method on `Cubit` to prevent `StateError` crashes when emitting state after a Cubit is closed:

```dart
Future<void> performAction() async {
  safeEmit(StateMixin.loading());

  final result = await useCase.call(params: params);

  result.when(
    (data) => safeEmit(StateMixin.success(data)),
    (failure) => safeEmit(StateMixin.failure(failure)),
  );
}
```
