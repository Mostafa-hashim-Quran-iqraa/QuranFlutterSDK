import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:quran_lib/quran_lib.dart';
import 'package:quran_lib/src/presentation/widgets/quran_quarter_toast.dart';

QuarterIndexItem _quarter(int number, int page) => QuarterIndexItem(
    number: number, surahId: 2, surahNameAr: '', aya: 1, page: page, firstAyaText: '');

void main() {
  late ValueNotifier<int> page;
  setUp(() => page = ValueNotifier(1));
  tearDown(() => page.dispose());

  Future<void> pump(WidgetTester tester, {bool enabled = true, String locale = 'ar'}) =>
      tester.pumpWidget(Localizations(
        locale: Locale(locale),
        delegates: const [DefaultWidgetsLocalizations.delegate],
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: QuranQuarterToast(
            enabled: enabled,
            page: page,
            background: Colors.black,
            foreground: Colors.white,
            load: () => SynchronousFuture([
              _quarter(1, 1),
              _quarter(5, 11),
              _quarter(6, 14),
              _quarter(7, 17),
              _quarter(8, 19),
              _quarter(9, 30),
              _quarter(10, 30),
            ]),
            child: const SizedBox.expand(),
          ),
        ),
      ));

  double opacity(WidgetTester tester) =>
      tester.widget<AnimatedOpacity>(find.byType(AnimatedOpacity)).opacity;

  Future<void> turnTo(WidgetTester tester, int to) async {
    page.value = to;
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
  }

  testWidgets('names the quarter that starts on the page, then goes', (tester) async {
    await pump(tester);
    for (final (to, name) in [
      (11, 'الحزب 2'),
      (14, 'ربع الحزب 2'),
      (17, 'نصف الحزب 2'),
      (19, 'ثلاثة أرباع الحزب 2'),
      (30, 'الحزب 3\nربع الحزب 3'),
    ]) {
      await turnTo(tester, to);
      expect(find.text(name), findsOneWidget);
      expect(opacity(tester), 1);
    }
    await tester.pump(const Duration(seconds: 2));
    expect(opacity(tester), 0);
  });

  testWidgets('goes at once when the page is turned', (tester) async {
    await pump(tester);
    await turnTo(tester, 11);
    page.value = 12;
    await tester.pump();
    expect(opacity(tester), 0);
    await tester.pump(const Duration(seconds: 1));
    expect(opacity(tester), 0);
  });

  testWidgets('shows nothing for a page passed quickly, or the first one', (tester) async {
    await pump(tester);
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(Text), findsNothing);
    page.value = 11;
    await tester.pump(const Duration(milliseconds: 100));
    page.value = 12;
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(Text), findsNothing);
  });

  testWidgets('shows nothing when off', (tester) async {
    await pump(tester, enabled: false);
    await turnTo(tester, 11);
    expect(find.byType(Text), findsNothing);
  });

  testWidgets('is in English in an English app', (tester) async {
    await pump(tester, locale: 'en');
    await turnTo(tester, 17);
    expect(find.text('Half of hizb 2'), findsOneWidget);
  });
}
