<!--
This README describes the package. If you publish this package to pub.dev,
this README's contents appear on the landing page for your package.

For information about how to write a good package README, see the guide for
[writing package pages](https://dart.dev/tools/pub/writing-package-pages).

For general information about developing packages, see the Dart guide for
[creating packages](https://dart.dev/guides/libraries/create-packages)
and the Flutter guide for
[developing packages and plugins](https://flutter.dev/to/develop-packages).
-->

TODO: Put a short description of the package here that helps potential users
know whether this package might be useful for them.

## Features

TODO: List what your package can do. Maybe include images, gifs, or videos.

## Getting started

TODO: List prerequisites and provide or point to information on how to
start using the package.

## Usage

### Offline data with `HydratedLoaderCubit`

`HydratedLoaderCubit<T>` is an independent, callback-configured
`HydratedCubit<CacheLoaderState<T>>`. It restores saved data synchronously;
`refresh()` fetches fresh data while keeping existing data visible. Concurrent
refreshes share one request. Only successful results, including empty values,
are persisted. It does not use `LoaderCubit`, `StateMixin`, or `PageLoaderWidget`.

`CacheLoaderWidget<C, T>` creates and closes the cubit, fetches once after mounting,
and handles loading, retry, pull-to-refresh, refresh progress, and refresh-error
snackbars. Rebuilds do not create a new cubit or start another request. Change
the widget key when changing cache identity or fetch dependencies. There is no
automatic reconnect monitoring.

In the consuming app, add `hydrated_bloc` and `path_provider` as direct
dependencies. Initialize storage before constructing any hydrated cubits:

```dart
import 'package:flutter/foundation.dart';
import 'package:hydrated_bloc/hydrated_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  HydratedBloc.storage = await HydratedStorage.build(
    storageDirectory: kIsWeb
        ? HydratedStorageDirectory.web
        : HydratedStorageDirectory(
            (await getApplicationSupportDirectory()).path,
          ),
  );
  runApp(const MyApp());
}
```

Configure the cubit with callbacks and extend the page loader, overriding its hooks:

```dart
class NamesPage
    extends CacheLoaderWidget<HydratedLoaderCubit<List<String>>, List<String>> {
  const NamesPage({super.key, required this.fetchNames});

  final Future<Either<Failure, List<String>>> Function() fetchNames;

  @override
  HydratedLoaderCubit<List<String>> get mainCubit => HydratedLoaderCubit(
    cacheKey: 'names',
    fetch: fetchNames,
    encode: (names) => {'names': names},
    decode: (json) => List<String>.from(json['names'] as List),
  );

  @override
  bool isEmpty(List<String> data) => data.isEmpty;

  @override
  Widget pageScaffold(BuildContext context, Widget child) => Scaffold(
    appBar: AppBar(title: const Text('Names')),
    body: child,
  );

  @override
  Widget view(BuildContext context, List<String> names) => ListView(
    children: names.map((name) => ListTile(title: Text(name))).toList(),
  );
}
```

Use JSON-compatible values in `encode`, converting nested models explicitly.
Use a stable, unique `cacheKey`; include account or query identifiers when their
caches differ. An optional `storage` argument overrides global storage. Existing
`{'data': ...}` cache entries remain compatible when the key and data encoding
are preserved. Malformed cache falls back to `CacheInitial` and is replaced by
the next successful fetch. Inherited `clear()` deletes the persisted entry
without changing current in-memory data.

The immutable states are `CacheInitial`, `CacheLoading`, `CacheReady`, and
`CacheFailure`. `CacheReady` always contains non-null data, its `source` (`cache`
or `network`), `isRefreshing`, and an optional `refreshFailure`. Source describes
where the displayed data came from, not current internet connectivity. A failed
refresh retains data; failure without data produces `CacheFailure`. Thrown
exceptions become `AppFailure.unexpected`, and `refresh()` returns the original
`Either` outcome. Calling `refresh()` after closing the cubit throws `StateError`.
A pending request may finish after disposal, but cannot emit or save its result.

Like `PageLoaderWidget`, the cache loader exposes `mainCubit`, `view`,
`pageScaffold`, `loadingStyle`, `errorWidget`, `emptyWidget`, and optional extra
`cubits`. It remains independent of `LoaderCubit` and `StateMixin`.
`mainCubit` is called once per provider mount, and its concrete type `C` is
provided to the layout and content. Both can use `context.read<C>()`.

Override `loadingStyle` with `NormalLoadingStyle`, `SkeletonizerLoadingStyle`,
or `NoneLoadingStyle`. Skeleton loading uses the overridden view with mock data
when no explicit loading child is supplied. An optional `initialWidget` override
can replace the loading presentation before the automatic request starts.
Override `isEmpty(data)` to select `emptyWidget`; by default every successful
value reaches `view`. The default error view includes a refresh button, and
custom `errorWidget` implementations can retry with `context.read<C>().refresh()`.

`pageScaffold` defaults to `Scaffold(body: content)` and runs beneath all bloc
providers. Return scrollable content to enable pull-to-refresh; default physics
support short content while preserving platform scrolling. Explicit scroll
physics take precedence. Custom empty/error widgets should also be scrollable
if they need pull-to-refresh.

Migration from the previous hydrated API: replace subclass overrides and the
initial `StateMixin` argument with `cacheKey`, `fetch`, `encode`, and `decode`
callbacks; replace `getInfo()` with `refresh()`. Use `CacheLoaderWidget` or build
against `CacheLoaderState` instead of the existing page/state builders. The
non-cached loader APIs remain unchanged.

### Environment / flavor configuration

`EnvironmentConfig` doesn't ship a fixed set of flavors. Instead, each app
declares its own flavor enum implementing `AppFlavor`, using Dart's enhanced
enums to attach a `variables` map per value:

```dart
enum Flavor implements AppFlavor {
  mock(variables: {}),
  test(variables: {'apiUrl': 'https://test.api'}),
  production(variables: {'apiUrl': 'https://api'});

  const Flavor({required this.variables});

  @override
  final Map<String, dynamic> variables;
}
```

An app can declare as many or as few flavors as it needs, with any names,
without changing this package.

Initialize it in `main()`:

```dart
void main() {
  EnvironmentConfig.init(flavor: Flavor.mock);
  runApp(const MyApp());
}
```

`DependencyInjection.injectPublicRepositories()` /
`injectPrivateRepositories()` automatically route to mock vs. remote
repositories based on the current flavor's name matching `"mock"` — no
manual wiring needed. If your app names its mock or production flavors
something else, pass `mockFlavorName` / `productionFlavorName` to `init`:

```dart
EnvironmentConfig.init(
  flavor: Flavor.demo,
  mockFlavorName: 'demo',
);
```

## Additional information

TODO: Tell users more about the package: where to find more information, how to
contribute to the package, how to file issues, what response they can expect
from the package authors, and more.
