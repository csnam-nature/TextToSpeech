import 'package:material_ui/material_ui.dart';

import 'app_state.dart';
import 'ui/home_page.dart';

class ReadAloudApp extends StatelessWidget {
  const ReadAloudApp({super.key, required this.app});

  final AppState app;

  static ThemeData _theme(Brightness b) => ThemeData(
    colorScheme: ColorScheme.fromSeed(seedColor: Colors.teal, brightness: b),
  );

  @override
  Widget build(BuildContext context) {
    final s = app.settings;
    return ListenableBuilder(
      listenable: s,
      builder: (context, _) => MaterialApp(
        title: '문장 읽어 주기',
        theme: _theme(Brightness.light),
        darkTheme: _theme(Brightness.dark),
        themeMode: switch (s.theme) {
          'light' => ThemeMode.light,
          'dark' => ThemeMode.dark,
          _ => ThemeMode.system,
        },
        // 앱 안 글자 크기: 휴대폰 글자 크기 설정에 한 번 더 곱함.
        builder: (context, child) {
          final mq = MediaQuery.of(context);
          final scaler = s.textSize == 1.0
              ? mq.textScaler
              : TimesTextScaler(mq.textScaler, s.textSize);
          return MediaQuery(
            data: mq.copyWith(textScaler: scaler),
            child: child!,
          );
        },
        home: HomePage(app: app),
      ),
    );
  }
}

/// 휴대폰의 글자 크기 설정([base])에 [factor]를 곱합니다.
class TimesTextScaler extends TextScaler {
  const TimesTextScaler(this.base, this.factor);

  final TextScaler base;
  final double factor;

  @override
  double scale(double fontSize) => base.scale(fontSize) * factor;

  // ignore: deprecated_member_use
  @override
  double get textScaleFactor => base.scale(14) / 14 * factor;

  @override
  bool operator ==(Object other) =>
      other is TimesTextScaler && other.base == base && other.factor == factor;

  @override
  int get hashCode => Object.hash(base, factor);
}
