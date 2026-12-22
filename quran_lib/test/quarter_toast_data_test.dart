import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:quran_lib/quran_lib.dart';

/// The real files, as in full_mushaf_test.dart. In a file of its own: the SDK
/// keeps its images from the first test that shows a page, and a later one
/// would wait for them for ever.
const _root = String.fromEnvironment('QURAN_DATA');

void main() {
  setUpAll(() {
    if (_root.isNotEmpty) QuranLib.setStorageRoot(_root);
  });

  testWidgets('turning to a page where a quarter starts names it', (tester) async {
    await tester.runAsync(QuranLib.repository.getQuranPages);
    final quarters = (await tester.runAsync(QuranLib.search.getQuarters))!;
    final page = quarters[5].page;
    final navigator = QuranPageNavigator();
    addTearDown(navigator.dispose);
    await tester.pumpWidget(MaterialApp(
      home: Material(
        child: QuranPageCanvasModeScreen(
          pageToOpen: page - 1,
          navigator: navigator,
          showQuarterToast: true,
        ),
      ),
    ));
    Future<void> waitFor(Finder finder) async {
      for (var i = 0; i < 100 && finder.evaluate().isEmpty; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(finder, findsOneWidget);
    }

    await waitFor(find.byType(PageView));
    expect(find.text('Quarter of hizb 2'), findsNothing);
    navigator.goToPage(page);
    await waitFor(find.text('Quarter of hizb 2'));
    await tester.pump(const Duration(seconds: 3));
  }, skip: _root.isEmpty);
}
