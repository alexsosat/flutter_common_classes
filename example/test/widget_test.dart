import 'dart:convert';

import 'package:example/hydrated_loader_example_page.dart';
import 'package:example/main.dart';
import 'package:example/secure_storage_example_page.dart';
import 'package:flutter_common_classes/localization/l10n.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hydrated_bloc/hydrated_bloc.dart';
import 'package:material_ui/material_ui.dart';

class _MemoryStorage implements Storage {
  final _values = <String, dynamic>{};

  @override
  dynamic read(String key) => _values[key];

  @override
  Future<void> write(String key, dynamic value) async {
    _values[key] = jsonDecode(jsonEncode(value));
  }

  @override
  Future<void> delete(String key) async => _values.remove(key);

  @override
  Future<void> clear() async => _values.clear();

  @override
  Future<void> close() async {}
}

Future<void> _finishRequest(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 800));
  await tester.pumpAndSettle();
}

Future<void> _refreshPosts(WidgetTester tester) async {
  await tester.drag(find.byType(ListView), const Offset(0, 350));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
}

Finder get _postTiles => find.descendant(
      of: find.byType(ListView),
      matching: find.byType(ListTile),
    );

void main() {
  late _MemoryStorage storage;

  setUpAll(() async {
    await FlutterCommonLocalizations.load(const Locale('es'));
  });

  setUp(() {
    storage = _MemoryStorage();
    HydratedBloc.storage = storage;
  });

  tearDown(() => HydratedBloc.storage = null);

  testWidgets('home opens both storage examples', (tester) async {
    await tester.pumpWidget(const MyApp());
    // The existing home page has a repeating Lottie animation.
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Hydrated loader example'), findsOneWidget);
    expect(find.text('Secure storage example'), findsOneWidget);
    await tester.tap(find.text('Hydrated loader example'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(HydratedLoaderExamplePage), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text('Secure storage example'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(SecureStorageExamplePage), findsOneWidget);
  });

  testWidgets(
      'automatically loads and saves posts without page loading controls',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: HydratedLoaderExamplePage(storage: storage),
    ));
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(storage.read('HydratedPostsExample'), isNull);
    expect(find.text('Load posts'), findsNothing);
    await _finishRequest(tester);
    expect(_postTiles, findsNWidgets(3));
    expect(find.text('Welcome to offline reading'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(storage.read('HydratedPostsExample'), isNotNull);
  });

  testWidgets('recreating the page restores saved models and refreshes them',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: HydratedLoaderExamplePage(storage: storage),
    ));
    await _finishRequest(tester);
    await tester.tap(find.byType(SwitchListTile));
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(MaterialApp(
      home: HydratedLoaderExamplePage(storage: storage),
    ));
    expect(_postTiles, findsNWidgets(3));
    expect(find.text('Welcome to offline reading'), findsOneWidget);
    expect(tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value,
        isFalse);
    await tester.pump();
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    expect(_postTiles, findsNWidgets(3));
    await _finishRequest(tester);
    expect(find.byType(LinearProgressIndicator), findsNothing);
  });

  testWidgets('offline refresh keeps posts, reports failure, and can recover',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: HydratedLoaderExamplePage(storage: storage),
    ));
    await _finishRequest(tester);
    final saved = storage.read('HydratedPostsExample');
    await tester.tap(find.byType(SwitchListTile));
    await tester.pumpAndSettle();
    await _refreshPosts(tester);
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    expect(find.text('Welcome to offline reading'), findsOneWidget);
    await _finishRequest(tester);
    expect(_postTiles, findsNWidgets(3));
    expect(find.byType(SnackBar), findsOneWidget);
    expect(
        find.text(
            'Simulated request failed. Turn off offline mode to try again.'),
        findsOneWidget);
    expect(storage.read('HydratedPostsExample'), saved);
    expect(find.byType(LinearProgressIndicator), findsNothing);
    await tester.tap(find.byType(SwitchListTile));
    await tester.pumpAndSettle();
    await _refreshPosts(tester);
    await _finishRequest(tester);
    expect(_postTiles, findsNWidgets(3));
    expect(find.byType(LinearProgressIndicator), findsNothing);
  });

  testWidgets(
      'changing the simulation setting does not restart an initial fetch',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: HydratedLoaderExamplePage(storage: storage),
    ));
    await tester.tap(find.byType(SwitchListTile));
    await _finishRequest(tester);
    // The in-flight request captured the previous setting before the rebuild.
    expect(_postTiles, findsNWidgets(3));
    expect(tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value,
        isTrue);
  });

  testWidgets('leaving during automatic loading safely disposes the loader',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: HydratedLoaderExamplePage(storage: storage),
    ));
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 800));
    expect(tester.takeException(), isNull);
    expect(storage.read('HydratedPostsExample'), isNull);
  });
}
