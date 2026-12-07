import 'dart:async';

import 'package:flutter_common_classes/flutter_common_classes.dart';
import 'package:flutter_common_classes/localization/l10n.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/fixtures.dart';
import '../helpers/memory_storage.dart';

typedef _Result = Result<List<String>, Failure>;

class _TestPage
    extends CacheLoaderWidget<HydratedLoaderCubit<List<String>>, List<String>> {
  const _TestPage({
    required this.create,
    this.emptyPredicate,
    this.style,
    this.emptyBuilder,
    this.errorBuilder,
    this.layout,
    this.contentBuilder,
    this.additionalCubits,
  });

  final HydratedLoaderCubit<List<String>> Function() create;
  final bool Function(List<String>)? emptyPredicate;
  final LoadingStyle? style;
  final WidgetBuilder? emptyBuilder;
  final Widget Function(BuildContext, Failure, VoidCallback)? errorBuilder;
  final void Function(BuildContext)? layout;
  final Widget Function(BuildContext, List<String>)? contentBuilder;
  final List<BlocProvider>? additionalCubits;

  @override
  HydratedLoaderCubit<List<String>> get mainCubit => create();

  @override
  LoadingStyle get loadingStyle => style ?? super.loadingStyle;

  @override
  bool isEmpty(List<String> data) =>
      emptyPredicate?.call(data) ?? super.isEmpty(data);

  @override
  List<BlocProvider>? get cubits => additionalCubits;

  @override
  Widget emptyWidget(BuildContext context) =>
      emptyBuilder?.call(context) ?? super.emptyWidget(context);

  @override
  Widget errorWidget(BuildContext context, Failure failure) =>
      errorBuilder?.call(
        context,
        failure,
        () => context.read<HydratedLoaderCubit<List<String>>>().refresh(),
      ) ??
      super.errorWidget(context, failure);

  @override
  Widget? pageScaffold(BuildContext context, Widget child) {
    layout?.call(context);
    return super.pageScaffold(context, child);
  }

  @override
  Widget view(BuildContext context, List<String> items) =>
      contentBuilder?.call(context, items) ??
      ListView.builder(
        itemCount: items.length,
        itemBuilder: (context, index) => ListTile(title: Text(items[index])),
      );
}

class _AuxiliaryCubit extends Cubit<int> {
  _AuxiliaryCubit() : super(0);

  void increment() => emit(state + 1);
}

void main() {
  late MemoryStorage storage;
  late HydratedLoaderCubit<List<String>> cubit;
  late Future<_Result> Function() fetch;
  var creates = 0;

  setUp(() {
    storage = MemoryStorage();
    creates = 0;
    fetch = () async => const Success(['fresh']);
  });

  Widget page({
    LoadingStyle? loadingStyle,
    WidgetBuilder? emptyBuilder,
    Widget Function(BuildContext, Failure, VoidCallback)? errorBuilder,
    void Function(BuildContext)? layout,
    List<BlocProvider>? additionalCubits,
    Widget Function(BuildContext, List<String>)? contentBuilder,
  }) => MaterialApp(
    home: _TestPage(
      create: () {
        creates++;
        return cubit = HydratedLoaderCubit<List<String>>(
          cacheKey: 'items',
          storage: storage,
          fetch: () => fetch(),
          encode: (items) => {'items': items},
          decode: (json) => List<String>.from(json['items'] as List),
        );
      },
      emptyPredicate: (items) => items.isEmpty,
      style: loadingStyle,
      emptyBuilder: emptyBuilder,
      errorBuilder: errorBuilder,
      layout: layout,
      additionalCubits: additionalCubits,
      contentBuilder: contentBuilder,
    ),
  );

  Future<void> pull(WidgetTester tester, Finder scrollable) async {
    await tester.drag(scrollable, const Offset(0, 350));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
  }

  testWidgets(
    'fetches once, reuses its provider on rebuild, and owns disposal',
    (tester) async {
      var calls = 0;
      final pending = Completer<_Result>();
      fetch = () {
        calls++;
        return pending.future;
      };
      HydratedLoaderCubit<List<String>>? provided;
      await tester.pumpWidget(
        page(
          layout: (context) {
            provided = context.read<HydratedLoaderCubit<List<String>>>();
          },
        ),
      );
      expect(provided, same(cubit));
      expect(calls, 1);
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      await tester.pumpWidget(page());
      expect(creates, 1);
      expect(calls, 1);
      pending.complete(const Success(['loaded']));
      await tester.pumpAndSettle();
      expect(find.text('loaded'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      expect(cubit.isClosed, isTrue);
    },
  );

  testWidgets('additional providers reach layout and view and are disposed', (
    tester,
  ) async {
    final auxiliary = _AuxiliaryCubit();
    await tester.pumpWidget(
      page(
        additionalCubits: [
          BlocProvider<_AuxiliaryCubit>(create: (_) => auxiliary),
        ],
        layout: (context) =>
            expect(context.read<_AuxiliaryCubit>(), same(auxiliary)),
        contentBuilder: (context, data) =>
            Text('Additional: ${context.watch<_AuxiliaryCubit>().state}'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Additional: 0'), findsOneWidget);
    auxiliary.increment();
    await tester.pumpAndSettle();
    expect(find.text('Additional: 1'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    expect(auxiliary.isClosed, isTrue);
    expect(cubit.isClosed, isTrue);
  });

  testWidgets(
    'shows cache immediately and progress until updated data arrives',
    (tester) async {
      await storage.write('items', {
        'data': {
          'items': ['cached'],
        },
      });
      final pending = Completer<_Result>();
      fetch = () => pending.future;
      await tester.pumpWidget(page());
      expect(find.text('cached'), findsOneWidget);
      await tester.pump();
      expect(find.text('cached'), findsOneWidget);
      expect(find.byType(LinearProgressIndicator), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      pending.complete(const Success(['updated']));
      await tester.pumpAndSettle();
      expect(find.text('updated'), findsOneWidget);
      expect(find.text('cached'), findsNothing);
      expect(find.byType(LinearProgressIndicator), findsNothing);
    },
  );

  testWidgets('failed refresh keeps data and reports each failure once', (
    tester,
  ) async {
    await storage.write('items', {
      'data': {
        'items': ['cached'],
      },
    });
    final failure = sampleAppFailure(message: 'Offline refresh');
    fetch = () async => Error(failure);
    await tester.pumpWidget(page());
    await tester.pumpAndSettle();
    expect(find.text('cached'), findsOneWidget);
    expect(find.text('Offline refresh'), findsOneWidget);
    expect(find.byType(SnackBar), findsOneWidget);
    final messenger = tester.state<ScaffoldMessengerState>(
      find.byType(ScaffoldMessenger),
    );
    messenger.removeCurrentSnackBar();
    await tester.pumpAndSettle();
    await tester.pumpWidget(page());
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsNothing);
    await cubit.refresh();
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsOneWidget);
    expect(find.text('cached'), findsOneWidget);
    expect(storage.read('items')['data']['items'], ['cached']);
  });

  testWidgets('cold failure has retry without a snackbar', (tester) async {
    fetch = () async => Error(sampleAppFailure(message: 'First load failed'));
    await tester.pumpWidget(page());
    await tester.pumpAndSettle();
    expect(find.text('First load failed'), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);
    fetch = () async => const Success(['recovered']);
    await tester.tap(find.byType(FilledButton));
    await tester.pumpAndSettle();
    expect(find.text('recovered'), findsOneWidget);
  });

  for (final kind in ['short list', 'empty', 'failure']) {
    testWidgets('pull-to-refresh works with $kind', (tester) async {
      var calls = 0;
      final pending = Completer<_Result>();
      fetch = () async {
        calls++;
        if (calls > 1) return pending.future;
        return switch (kind) {
          'empty' => const Success([]),
          'failure' => Error(sampleAppFailure()),
          _ => const Success(['short']),
        };
      };
      await tester.pumpWidget(page());
      await tester.pumpAndSettle();
      await pull(
        tester,
        find.byType(kind == 'short list' ? ListView : CustomScrollView),
      );
      expect(calls, 2);
      if (kind == 'short list') {
        expect(find.text('short'), findsOneWidget);
        expect(
          tester
              .state<ScrollableState>(find.byType(Scrollable))
              .position
              .outOfRange,
          isFalse,
        );
      }
      pending.complete(const Success(['refreshed']));
      await tester.pumpAndSettle();
      expect(find.text('refreshed'), findsOneWidget);
    });
  }

  testWidgets(
    'uses overridden loading style, error, retry, and empty widgets',
    (tester) async {
      final pending = Completer<_Result>();
      fetch = () => pending.future;
      await tester.pumpWidget(
        page(
          loadingStyle: NormalLoadingStyle(child: const Text('Custom loading')),
          errorBuilder: (_, failure, retry) => TextButton(
            onPressed: retry,
            child: Text('Retry: ${failure.message}'),
          ),
          emptyBuilder: (_) => const Text('Custom empty'),
        ),
      );
      expect(find.text('Custom loading'), findsOneWidget);
      pending.complete(Error(sampleAppFailure(message: 'Unavailable')));
      await tester.pumpAndSettle();
      expect(find.text('Retry: Unavailable'), findsOneWidget);
      fetch = () async => const Success([]);
      await tester.tap(find.byType(TextButton));
      await tester.pumpAndSettle();
      expect(find.text('Custom empty'), findsOneWidget);
      expect(storage.read('items')['data']['items'], isEmpty);
    },
  );

  testWidgets(
    'skeleton loading style renders the overridden view with mock data',
    (tester) async {
      final pending = Completer<_Result>();
      fetch = () => pending.future;
      await tester.pumpWidget(
        page(
          loadingStyle: SkeletonizerLoadingStyle<List<String>>(
            mockData: ['Skeleton item'],
          ),
        ),
      );
      await tester.pump();
      expect(find.text('Skeleton item'), findsOneWidget);
      pending.complete(const Success(['loaded']));
      await tester.pumpAndSettle();
      expect(find.text('Skeleton item'), findsNothing);
      expect(find.text('loaded'), findsOneWidget);
    },
  );

  testWidgets('restored empty data remains visible after refresh fails', (
    tester,
  ) async {
    await storage.write('items', {
      'data': {'items': <String>[]},
    });
    fetch = () async => Error(sampleAppFailure());
    await tester.pumpWidget(page());
    expect(
      find.text(FlutterCommonLocalizations.current.noData),
      findsOneWidget,
    );
    await tester.pumpAndSettle();
    expect(
      find.text(FlutterCommonLocalizations.current.noData),
      findsOneWidget,
    );
    expect(find.byType(SnackBar), findsOneWidget);
  });

  testWidgets(
    'without an empty predicate empty data reaches the content builder',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: _TestPage(
            create: () => HydratedLoaderCubit<List<String>>(
              cacheKey: 'items',
              storage: storage,
              fetch: () async => const Success([]),
              encode: (data) => {'items': data},
              decode: (json) => List<String>.from(json['items'] as List),
            ),
            contentBuilder: (_, data) => Text('Count: ${data.length}'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Count: 0'), findsOneWidget);
    },
  );

  testWidgets(
    'unmounting during a request closes the cubit and ignores completion',
    (tester) async {
      final pending = Completer<_Result>();
      fetch = () => pending.future;
      await tester.pumpWidget(page());
      await tester.pumpWidget(const SizedBox.shrink());
      expect(cubit.isClosed, isTrue);
      pending.complete(const Success(['too late']));
      await tester.pump();
      expect(storage.read('items'), isNull);
      expect(tester.takeException(), isNull);
    },
  );
}
