import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:read_aloud/settings/app_settings.dart';
import 'package:read_aloud/version.dart';

import 'widget_test.dart' show pumpApp;

void main() {
  test('앱 버전이 pubspec.yaml과 같음', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    final m = RegExp(r'^version:\s*(\S+)', multiLine: true).firstMatch(pubspec);
    expect(m!.group(1), appVersion);
    expect(appVersionLabel, '0.7.1 (8)');
  });

  test('서명 키 파일은 저장소에 넣지 않음', () {
    final ignore = File('android/.gitignore').readAsStringSync();
    expect(ignore, contains('key.properties'));
    expect(ignore, contains('**/*.jks'));
    final gradle = File('android/app/build.gradle.kts').readAsStringSync();
    expect(gradle, isNot(contains('storePassword = "')));
  });

  testWidgets('기록 복사: 버전·엔진·설정이 앞에 붙고 키는 들어가지 않음', (tester) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String;
        }
        return null;
      },
    );
    final (_, app) = await pumpApp(tester, width: 360, height: 740);
    app.settings
      ..engine = EngineKind.azure
      ..azKey = 'my-secret-azure-key';
    await tester.pumpAndSettle();
    expect(app.reportHeader, contains('문장 읽어 주기 0.7.1 (8)'));
    expect(app.reportHeader, contains('Azure (koreacentral)'));

    await tester.tap(find.byKey(const Key('settings')));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const Key('version')),
      200,
      scrollable: find
          .descendant(
            of: find.byType(ListView).last,
            matching: find.byType(Scrollable),
          )
          .first,
    );
    expect(find.text('문장 읽어 주기 버전 0.7.1 (8)'), findsOneWidget);
    await tester.tap(find.byKey(const Key('openLog')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('logHeader')), findsOneWidget);
    await tester.tap(find.byKey(const Key('copyLog')));
    await tester.pumpAndSettle();
    expect(copied, startsWith('문장 읽어 주기 0.7.1 (8)'));
    expect(copied, contains('--- 기록 ---'));
    expect(copied, isNot(contains('my-secret-azure-key')));
  });
}
