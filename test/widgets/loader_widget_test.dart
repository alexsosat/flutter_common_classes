import "package:material_ui/material_ui.dart";
import "package:flutter_common_classes/flutter_common_classes.dart";
import "package:flutter_test/flutter_test.dart";
import "package:mocktail/mocktail.dart";

import "../helpers/fake_cubits.dart";
import "../helpers/mocks.dart";

class _Page extends LoaderWidget<TestAutoLoaderCubit<String>, String> {
  const _Page(this.useCase);

  final MockUseCaseAsync<String, NoParams> useCase;

  @override
  TestAutoLoaderCubit<String> get mainCubit => TestAutoLoaderCubit(useCase);

  @override
  Widget emptyWidget(BuildContext context) => const SizedBox();

  @override
  Widget view(BuildContext context, String data) => Text(data);
}

void main() {
  testWidgets("mounting a loader starts one request", (tester) async {
    registerCommonFallbackValues();
    final useCase = MockUseCaseAsync<String, NoParams>();
    when(() => useCase.call(params: any(named: "params")))
        .thenAnswer((_) async => const Success("loaded"));
    await tester.pumpWidget(
      MaterialApp(locale: const Locale("en"), home: _Page(useCase)),
    );
    await tester.pump();
    await tester.pumpAndSettle();
    expect(find.text("loaded"), findsOneWidget);
    verify(() => useCase.call(params: any(named: "params"))).called(1);
  });
}
