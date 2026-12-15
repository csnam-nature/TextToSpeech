import 'package:material_ui/material_ui.dart';

import 'app_state.dart';
import 'ui/home_page.dart';

class ReadAloudApp extends StatelessWidget {
  const ReadAloudApp({super.key, required this.app});

  final AppState app;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '문장 읽어 주기',
      theme: ThemeData(colorScheme: ColorScheme.fromSeed(seedColor: Colors.teal)),
      darkTheme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
            seedColor: Colors.teal, brightness: Brightness.dark),
      ),
      home: HomePage(app: app),
    );
  }
}
