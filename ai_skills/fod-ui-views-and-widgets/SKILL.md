---
name: fod-ui-views-and-widgets
description: >-
  Guide for building responsive Flutter screens and UI widgets using PageLoaderWidget, CubitWidgetStateBuilder, CubitSkeletonizerStateBuilder, CacheLoaderWidget, FailureView, showFailureDialog, and package extensions.
  Use when implementing Flutter UI components, cached pages, loading screens, and error views with flutter_common_classes.
---

# UI Views & Widgets Guidelines (`flutter_common_classes`)

This skill explains how to build responsive, declarative user interfaces using `flutter_common_classes` views and widgets.

---

## 1. Full-Page Loading Architecture: `PageLoaderWidget`

`PageLoaderWidget<T extends LoaderCubit<B>, B>` provides a standardized structure for entire screens that load async data. It handles pull-to-refresh, loading states, empty states, error states, and dependency injection via `BlocProvider`.

### Example Implementation

```dart
import 'package:material_ui/material_ui.dart';
import 'package:flutter_common_classes/flutter_common_classes.dart';
import 'package:get_it/get_it.dart';

class CategoryListPage extends PageLoaderWidget<CategoryListCubit, List<CategoryEntity>> {
  const CategoryListPage({super.key});

  @override
  CategoryListCubit get mainCubit => GetIt.I.get<CategoryListCubit>();

  // Optional: Use Skeletonizer loading effect instead of default spinner
  @override
  LoadingStyle get loadingStyle => SkeletonizerLoadingStyle(
    mockData: [
      CategoryEntity(id: "1", name: "Mock Category 1"),
      CategoryEntity(id: "2", name: "Mock Category 2"),
    ],
  );

  // Optional: Provide custom Scaffold structure (AppBar, FloatingActionButton)
  @override
  Widget? pageScaffold(BuildContext context, Widget child) {
    return Scaffold(
      appBar: AppBar(title: const Text("Categorías")),
      floatingActionButton: FloatingActionButton(
        onPressed: () => print("Add Category"),
        child: const Icon(Icons.add),
      ),
      body: child, // child contains the reactive view loader
    );
  }

  // Required: Render the UI when state is WidgetStatus.success
  @override
  Widget view(BuildContext context, List<CategoryEntity> data) {
    return ListView.builder(
      itemCount: data.length,
      itemBuilder: (context, index) {
        final category = data[index];
        return ListTile(
          title: Text(category.name),
          onTap: () => print("Selected ${category.name}"),
        );
      },
    );
  }
}
```

---

## 2. In-Widget State Builders

### A. `CubitWidgetStateBuilder<T, B>`
Use `CubitWidgetStateBuilder` inside custom widget subtrees to render different states of a `Cubit` emitting `StateMixin<B>`:

```dart
import 'package:material_ui/material_ui.dart';
import 'package:flutter_common_classes/flutter_common_classes.dart';

class AccountSummaryWidget extends StatelessWidget {
  const AccountSummaryWidget({super.key});

  @override
  Widget build(BuildContext context) {
    return CubitWidgetStateBuilder<AccountSummaryCubit, AccountSummaryEntity>(
      onLoading: const Center(child: CircularProgressIndicator.adaptive()),
      onSuccess: (data) => Text("Balance: \$${data.totalBalance}"),
      onEmpty: const Text("No hay datos disponibles"),
      onFailure: (failure) => Text(failure.message),
    );
  }
}
```

### B. `CubitSkeletonizerStateBuilder<T, B>`
Import the skeletonizer builder directly to show a skeleton loader for a widget block.

```dart
import 'package:flutter_common_classes/widgets/cubit_skeletonizer_state_builder.dart';

CubitSkeletonizerStateBuilder<UserCubit, UserEntity>(
  onLoading: SkeletonizerLoader(
    mock: UserEntity.mock(),
    widget: (mockData) => UserCardWidget(user: mockData),
  ),
  onSuccess: (user) => UserCardWidget(user: user),
);
```

---

## 3. Cached Pages with `CacheLoaderWidget`

Use `PageLoaderWidget` for a `LoaderCubit` that emits `StateMixin`. Use `CacheLoaderWidget` with a `HydratedLoaderCubit` when the page should display saved data immediately and keep it visible during refresh.

The page creates and closes one cubit per mount and starts the first refresh after mounting. Change the widget key when the cache identity or fetch dependencies change. Provide a scrollable view to enable pull-to-refresh, including for custom empty or error content if it should support the gesture. With cached data, refresh progress appears above the content and refresh errors appear in a snackbar when a `ScaffoldMessenger` is available.

```dart
import 'package:flutter_common_classes/flutter_common_classes.dart';
import 'package:material_ui/material_ui.dart';

class NamesPage
    extends CacheLoaderWidget<HydratedLoaderCubit<List<String>>, List<String>> {
  const NamesPage({
    super.key,
    required this.accountId,
    required this.fetchNames,
  });

  final String accountId;
  final Future<Result<List<String>, Failure>> Function() fetchNames;

  @override
  HydratedLoaderCubit<List<String>> get mainCubit =>
      HydratedLoaderCubit<List<String>>(
        cacheKey: 'names:$accountId',
        fetch: fetchNames,
        encode: (names) => {'names': names},
        decode: (json) => List<String>.from(json['names'] as List),
      );

  @override
  bool isEmpty(List<String> data) => data.isEmpty;

  @override
  Widget view(BuildContext context, List<String> data) => ListView.builder(
    itemCount: data.length,
    itemBuilder: (context, index) => ListTile(title: Text(data[index])),
  );
}
```

Initialize storage before mounting the page. Override `loadingStyle` with `NormalLoadingStyle`, `SkeletonizerLoadingStyle`, or `NoneLoadingStyle`. The default cache error view includes a retry button. From a custom cache error view, retry with `context.read<HydratedLoaderCubit<List<String>>>().refresh()` for this example.

---

## 4. Error Display: `FailureView` & `FailureDialog`

### `FailureView`
Displays error titles, messages, and animated Lottie graphics based on HTTP exception type (`no_internet.json`, `server_error.json`, `unauthorized.json`, `bad_request.json`):

```dart
FailureView(failure);
```

Use the loader's refresh action for retries. `PageLoaderWidget` uses pull-to-refresh to call `getInfo()`.

### `showFailureDialog`

For dialogs, add `confirm_alert` as a direct dependency when importing its localization delegate. Register it with the package's localization delegate on the `material_ui` app, then call `showFailureDialog` from a context below that app.

```dart
import 'package:confirm_alert/localization/l10n.dart';
import 'package:flutter_common_classes/flutter_common_classes.dart';
import 'package:flutter_common_classes/localization/l10n.dart';
import 'package:material_ui/material_ui.dart';

Widget buildFailureApp(Failure failure) => MaterialApp(
  localizationsDelegates: const [
    FlutterCommonLocalizations.delegate,
    ConfirmAlertLocalizations.delegate,
    ...GlobalMaterialLocalizations.delegates,
  ],
  supportedLocales: const [Locale('en'), Locale('es')],
  home: Scaffold(
    body: Builder(
      builder: (context) => FilledButton(
        onPressed: () => showFailureDialog(context: context, failure: failure),
        child: const Text('Show error'),
      ),
    ),
  ),
);
```

---

## 5. Built-in Extensions & Utilities

- **Theme Extensions**:
  ```dart
  context.colorScheme.primary
  context.textTheme.titleMedium
  ```
- **Keyboard Utility**:
  ```dart
  hideKeyboard(context);
  ```
- **String Extensions**:
  ```dart
  "hello world".toCapitalized() // "Hello world"
  "hello world".toTitleCase() // "Hello World"
  ```
