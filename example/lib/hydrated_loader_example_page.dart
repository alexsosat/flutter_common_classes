import 'package:flutter/material.dart';
import 'package:flutter_common_classes/flutter_common_classes.dart';
import 'package:hydrated_bloc/hydrated_bloc.dart';

/// Cache loading and refresh presentation are inherited from the loader.
class HydratedLoaderExamplePage
    extends CacheLoaderWidget<HydratedPostsCubit, List<ExamplePost>> {
  const HydratedLoaderExamplePage({super.key, this.storage});

  final Storage? storage;

  @override
  HydratedPostsCubit get mainCubit => HydratedPostsCubit(storage: storage);

  @override
  bool isEmpty(List<ExamplePost> data) => data.isEmpty;

  @override
  Widget pageScaffold(BuildContext context, Widget child) => Scaffold(
        appBar: AppBar(title: const Text('Hydrated loader example')),
        body: SafeArea(
          child: Column(
            children: [
              const Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                  'Posts load automatically. Reopen this page to see saved posts '
                  'immediately while they refresh. Enable simulated offline mode '
                  'and pull down on the list to see saved posts survive a failed '
                  'refresh. Switch changes apply to the next request.',
                ),
              ),
              const _OfflineSwitch(),
              Expanded(child: child),
            ],
          ),
        ),
      );

  @override
  Widget view(BuildContext context, List<ExamplePost> data) =>
      ListView.separated(
        itemCount: data.length,
        separatorBuilder: (context, index) => const Divider(height: 1),
        itemBuilder: (context, index) => ListTile(
          title: Text(data[index].title),
          subtitle: Text(data[index].body),
        ),
      );
}

/// This convenience subclass configures callbacks and exposes demo settings.
class HydratedPostsCubit extends HydratedLoaderCubit<List<ExamplePost>> {
  HydratedPostsCubit({Storage? storage}) : this._(_PostRequests(), storage);

  HydratedPostsCubit._(this._requests, Storage? storage)
      : super(
          cacheKey: 'HydratedPostsExample',
          storage: storage,
          fetch: _requests.fetch,
          encode: (posts) =>
              {'posts': posts.map((post) => post.toJson()).toList()},
          decode: (json) => (json['posts'] as List)
              .map((post) => ExamplePost.fromJson(
                    Map<String, dynamic>.from(post as Map),
                  ))
              .toList(),
        );

  final _PostRequests _requests;

  bool get simulateOffline => _requests.simulateOffline;
  set simulateOffline(bool value) => _requests.simulateOffline = value;
}

/// Only the simulation switch has local UI state; loading stays in the loader.
class _OfflineSwitch extends StatefulWidget {
  const _OfflineSwitch();

  @override
  State<_OfflineSwitch> createState() => _OfflineSwitchState();
}

class _OfflineSwitchState extends State<_OfflineSwitch> {
  @override
  Widget build(BuildContext context) {
    final cubit = context.read<HydratedPostsCubit>();
    return SwitchListTile(
      title: const Text('Simulate offline'),
      subtitle: const Text('Requests fail while this is enabled.'),
      value: cubit.simulateOffline,
      onChanged: (value) => setState(() => cubit.simulateOffline = value),
    );
  }
}

class _PostRequests {
  bool simulateOffline = false;

  Future<Either<Failure, List<ExamplePost>>> fetch() async {
    final offline = simulateOffline;
    await Future<void>.delayed(const Duration(milliseconds: 800));
    if (offline) {
      return Left(AppFailure(
        title: 'Offline',
        message:
            'Simulated request failed. Turn off offline mode to try again.',
      ));
    }
    return const Right([
      ExamplePost(
        title: 'Welcome to offline reading',
        body: 'These posts are saved on your device after a successful load.',
      ),
      ExamplePost(
        title: 'Restart and return',
        body: 'Close the app and reopen this page to see the saved posts.',
      ),
      ExamplePost(
        title: 'Refresh while offline',
        body: 'A failed refresh keeps the last successful posts visible.',
      ),
    ]);
  }
}

class ExamplePost {
  const ExamplePost({required this.title, required this.body});

  factory ExamplePost.fromJson(Map<String, dynamic> json) => ExamplePost(
        title: json['title'] as String,
        body: json['body'] as String,
      );

  final String title;
  final String body;

  Map<String, dynamic> toJson() => {'title': title, 'body': body};
}
