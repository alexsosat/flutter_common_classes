# Flutter common classes examples

Run the example app from this directory:

```sh
flutter pub get
flutter run
```

## Hydrated loader

Open **Hydrated loader example** on the home page.

1. Opening the page automatically fetches three sample posts.
2. Enable **Simulate offline** and pull down on the list. A snackbar reports the
   failed request while the saved posts remain visible.
3. Leave and reopen the page, or restart the app. Saved posts appear immediately
   while a background refresh fetches the latest result.
4. Turn off **Simulate offline** and pull down again to refresh successfully.
   The switch starts off whenever the page is recreated and is not persisted.

Requests take 800 ms and use sample data, so no server or network connection is
required. Changing the switch affects the next request, including when a request
is already running.

`HydratedLoaderExamplePage` extends
`CacheLoaderWidget<HydratedPostsCubit, List<ExamplePost>>`, following the same
`mainCubit`, `view`, and `pageScaffold` override pattern as `PageLoaderWidget`.
The example cubit configures fetching and JSON conversion through callbacks.
The inherited loader owns the cubit, starts fetching, and handles progress,
retry, pull-to-refresh, failures, and disposal. The separate simulation switch
owns only its local control state. Neither the cubit nor the widget depends on
`LoaderCubit` or `StateMixin`.

`lib/main.dart` initializes `HydratedBloc.storage` before constructing the app.
Native platforms use the application support directory; web uses hydrated web
storage. The stable `HydratedPostsExample` cache key and existing JSON format
preserve previously saved posts. The example demonstrates fetching on page open
and manual refresh, without connectivity monitoring or automatic reconnects.

## Secure storage

The **Secure storage example** button opens the existing examples for unsecured,
device-protected, and biometric storage.
