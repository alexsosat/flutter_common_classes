---
name: fod-architecture-setup
description: >-
  Set up a Flutter app with EnvironmentConfig, app-owned GetIt registrations, secure storage, and logging.
  Use when configuring startup, flavor-specific repositories, or HydratedBloc storage for cached pages.
---

# Architecture Setup & Application Initialization (`flutter_common_classes`)

This skill describes how to initialize a Flutter application using the `flutter_common_classes` package, configure environments/flavors, set up dependency injection, and integrate core infrastructure services.

---

## 1. Environment & Flavor Configuration

`flutter_common_classes` uses `EnvironmentConfig` and an `AppFlavor` interface to manage configuration variables per build target. Each app declares its own flavor enum implementing `AppFlavor`.

### Step 1: Define Environment Configurations
Declare an app-specific `Flavor` enum implementing `AppFlavor` using Dart enhanced enums, then initialize `EnvironmentConfig` with it:

```dart
import 'package:flutter_common_classes/flutter_common_classes.dart';

enum Flavor implements AppFlavor {
  mock(variables: {}),
  test(variables: {'apiUrl': 'https://test.api'}),
  production(variables: {'apiUrl': 'https://api'});

  const Flavor({required this.variables});

  @override
  final Map<String, dynamic> variables;
}

void setupEnvironment(Flavor flavor) {
  EnvironmentConfig.init(flavor: flavor);
}
```

Pass `mockFlavorName` or `productionFlavorName` to `EnvironmentConfig.init` when your app uses different names. Read the selected flavor through `EnvironmentConfig.current`.

## 2. App-owned Dependency Injection

Add `get_it` to the consuming app and register services and repositories after initializing the flavor. The repository types and factories belong to the app.

```dart
import 'package:flutter_common_classes/flutter_common_classes.dart';
import 'package:get_it/get_it.dart';

void registerDependencies({
  required UserRepository Function() createMockRepository,
  required UserRepository Function(NetworkInfo) createRemoteRepository,
}) {
  final sl = GetIt.instance;
  sl.registerLazySingleton<NetworkInfo>(NetworkInfoImpl.new);
  sl.registerLazySingleton<UserRepository>(
    () => EnvironmentConfig.isMockFlavor
        ? createMockRepository()
        : createRemoteRepository(sl<NetworkInfo>()),
  );
}
```

## 3. Core Services

### Logging

```dart
final logger = getLogger('Startup');
logger.i('Application initialized successfully');
```

### Secure storage

`SecureStorageService.initializeStorage` returns a `FlutterSecureStorage` instance. Choose `SecurityAccessLevel.none` for basic encrypted storage, `device` for device authentication, or `biometric` to request biometric protection. The platform determines the authentication behavior. The initializer requires `storageName` and currently selects its Android namespace and iOS account by access level.

```dart
Future<String?> readAndDeleteToken() async {
  final storage = SecureStorageService.initializeStorage(
    storageName: 'auth',
    unlockOption: SecurityAccessLevel.device,
  );
  const key = 'auth_token';
  final token = await storage.read(key: key);
  await storage.delete(key: key);
  return token;
}
```

### Network access

Use `await GetIt.I<NetworkInfo>().isConnected` to check internet access before a remote operation.

## 4. Startup for Cached Pages

Add `hydrated_bloc` and `path_provider` as direct app dependencies. Initialize global storage before constructing a hydrated cubit that uses it. The example uses web storage on web and the application support directory on native platforms.

```dart
import 'package:flutter/foundation.dart';
import 'package:hydrated_bloc/hydrated_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Initialize EnvironmentConfig and register app dependencies here.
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
