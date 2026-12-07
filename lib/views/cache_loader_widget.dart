import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:skeletonizer/skeletonizer.dart';

import '../cubit_states/cache_loader_state.dart';
import '../cubits/hydrated_loader_cubit.dart';
import '../errors/failure.dart';
import '../helpers/loading_style.dart';
import '../localization/l10n.dart';

/// A cache-backed page with override hooks matching PageLoaderWidget.
///
/// Override [mainCubit] and [view], and optionally [pageScaffold], [loadingStyle],
/// [errorWidget], or [emptyWidget]. The provider creates and closes one cubit per
/// mount. Change the widget key when changing cache identity or dependencies.
/// Return scrollable content from [view] to support pull-to-refresh.
abstract class CacheLoaderWidget<
  C extends HydratedLoaderCubit<T>,
  T extends Object
>
    extends StatelessWidget {
  const CacheLoaderWidget({super.key});

  /// Called once by the owning provider, not on every page rebuild.
  C get mainCubit;

  LoadingStyle get loadingStyle => NormalLoadingStyle();

  /// Empty values remain cached. Override to choose the empty presentation.
  bool isEmpty(T data) => false;

  /// Null displays the loading style until the automatic request starts.
  Widget? get initialWidget => null;

  /// Additional blocs made available to both the layout and content.
  List<BlocProvider>? get cubits => null;

  Widget view(BuildContext context, T data);

  Widget emptyWidget(BuildContext context) =>
      _scrollableMessage(Text(FlutterCommonLocalizations.current.noData));

  Widget errorWidget(BuildContext context, Failure failure) =>
      _scrollableMessage(
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(failure.title, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            Text(failure.message, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () => context.read<C>().refresh(),
              child: Text(
                MaterialLocalizations.of(context).refreshIndicatorSemanticLabel,
              ),
            ),
          ],
        ),
      );

  /// Builds beneath the providers. Defaults to a Scaffold containing the loader.
  Widget? pageScaffold(BuildContext context, Widget child) => null;

  @override
  Widget build(BuildContext context) => MultiBlocProvider(
    providers: [
      BlocProvider<C>(create: (_) => mainCubit),
      ...?cubits,
    ],
    child: Builder(
      builder: (context) {
        final content = _CacheContent<C, T>(loader: this);
        return pageScaffold(context, content) ?? Scaffold(body: content);
      },
    ),
  );

  Widget _scrollableMessage(Widget child) => CustomScrollView(
    slivers: [
      SliverFillRemaining(
        hasScrollBody: false,
        child: Center(
          child: Padding(padding: const EdgeInsets.all(24), child: child),
        ),
      ),
    ],
  );
}

class _CacheContent<C extends HydratedLoaderCubit<T>, T extends Object>
    extends StatefulWidget {
  const _CacheContent({required this.loader});

  final CacheLoaderWidget<C, T> loader;

  @override
  State<_CacheContent<C, T>> createState() => _CacheContentState<C, T>();
}

class _CacheContentState<C extends HydratedLoaderCubit<T>, T extends Object>
    extends State<_CacheContent<C, T>> {
  late final C _cubit;

  @override
  void initState() {
    super.initState();
    _cubit = context.read<C>();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !_cubit.isClosed) unawaited(_cubit.refresh());
    });
  }

  Future<void> _refresh() async {
    await _cubit.refresh();
  }

  @override
  Widget build(BuildContext context) => BlocConsumer<C, CacheLoaderState<T>>(
    listenWhen: (previous, current) =>
        current is CacheReady<T> && current.refreshFailure != null,
    listener: (context, state) {
      final failure = (state as CacheReady<T>).refreshFailure!;
      ScaffoldMessenger.maybeOf(context)
        ?..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(failure.message)));
    },
    builder: (context, state) => Stack(
      fit: StackFit.expand,
      children: [
        RefreshIndicator.adaptive(
          onRefresh: _refresh,
          child: ScrollConfiguration(
            behavior: ScrollConfiguration.of(context).copyWith(
              physics: AlwaysScrollableScrollPhysics(
                parent: ScrollConfiguration.of(
                  context,
                ).getScrollPhysics(context),
              ),
            ),
            child: _content(context, state),
          ),
        ),
        if (state is CacheReady<T> && state.isRefreshing)
          const Align(
            alignment: Alignment.topCenter,
            child: LinearProgressIndicator(),
          ),
      ],
    ),
  );

  Widget _content(BuildContext context, CacheLoaderState<T> state) {
    final loader = widget.loader;
    return switch (state) {
      CacheInitial<T>() => loader.initialWidget ?? _loading(context),
      CacheLoading<T>() => _loading(context),
      CacheReady<T>(:final data) =>
        loader.isEmpty(data)
            ? loader.emptyWidget(context)
            : loader.view(context, data),
      CacheFailure<T>(:final failure) => loader.errorWidget(context, failure),
    };
  }

  Widget _loading(BuildContext context) {
    final style = widget.loader.loadingStyle;
    if (style is SkeletonizerLoadingStyle<T>) {
      return Skeletonizer(
        effect: style.effect.getEffect(),
        child: style.child ?? widget.loader.view(context, style.mockData),
      );
    }
    return style.render();
  }
}
