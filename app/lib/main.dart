import 'package:material_ui/material_ui.dart';

import 'src/presentation/splash/splash_screen.dart';
import 'src/theme/app_colors.dart';

void main() {
  runApp(const QuranApp());
}

class QuranApp extends StatelessWidget {
  const QuranApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'QuranSDK',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      // Arabic by default, like the Android app (its saved language defaults
      // to "ar"). The Mushaf pager follows this right-to-left direction.
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: const SplashScreen(),
    );
  }
}
