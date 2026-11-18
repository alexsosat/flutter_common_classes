import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_common_classes/flutter_common_classes.dart';
import 'package:flutter_common_classes/localization/l10n.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:hydrated_bloc/hydrated_bloc.dart';
import 'package:path_provider/path_provider.dart';

import 'hydrated_loader_example_page.dart';
import 'secure_storage_example_page.dart';

/// Example of an app-specific flavor enum implementing [AppFlavor].
/// Each consuming app defines its own set of values like this one.
enum Flavor implements AppFlavor {
  mock(variables: {}),
  production(variables: {'apiUrl': 'https://api.example.com'});

  const Flavor({required this.variables});

  @override
  final Map<String, dynamic> variables;
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  EnvironmentConfig.init(flavor: Flavor.mock);
  HydratedBloc.storage = await HydratedStorage.build(
    storageDirectory: kIsWeb
        ? HydratedStorageDirectory.web
        : HydratedStorageDirectory(
            (await getApplicationSupportDirectory()).path,
          ),
  );
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Material App',
      home: TestPage(),
      localizationsDelegates: [
        FlutterCommonLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [
        Locale('es'),
        Locale('en'),
      ],
      locale: const Locale('es'),
    );
  }
}

class TestPage extends StatelessWidget {
  const TestPage({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text("Test page")),
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: FilledButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const HydratedLoaderExamplePage(),
                  ),
                ),
                child: const Text('Hydrated loader example'),
              ),
            ),
            Expanded(
              child: FailureView(
                AppFailure.unexpected("Unexpected error 1"),
                onRetry: () => print("Retry"),
              ),
            ),
          ],
        ),
        floatingActionButton: FloatingActionButton.extended(
          label: const Text("Secure storage example"),
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => const SecureStorageExamplePage(),
            ),
          ),
        ),
      );
}

class ListPage extends PageLoaderWidget<PostsCubit, List<Post>> {
  const ListPage({super.key});

  @override
  PostsCubit get mainCubit => PostsCubit();

  @override
  LoadingStyle get loadingStyle => SkeletonizerLoadingStyle(
        mockData: List.generate(
          10,
          (index) => Post(
              title: "Title $index",
              body: " dad wad aw da da da ada da d ad a da daw daw"),
        ),
      );

  @override
  Widget view(BuildContext context, List<Post> data) {
    return ListView.builder(
      itemCount: data.length,
      itemBuilder: (context, index) {
        final post = data[index];
        return ListTile(
          title: Text(post.title),
          subtitle: Text(post.body),
        );
      },
    );
  }
}

class PostsCubit extends AutoLoaderCubit<List<Post>> {
  PostsCubit();

  @override
  Future<Either<Failure, List<Post>>> callUseCase() async {
    await Future.delayed(const Duration(seconds: 2));

    throw AppFailure.unexpected("Unexpected error 1");

    return Right(
        /*[
      Post(title: "Title 1", body: "Body 1"),
      Post(title: "Title 2", body: "Body 2"),
    ]*/
        []);
  }
}

class Post {
  final String title;
  final String body;

  Post({required this.title, required this.body});
}
