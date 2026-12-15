import 'package:audio_service/audio_service.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import 'probe/background.dart';
import 'probe/flutter_tts_engine.dart';
import 'probe/probe_page.dart';
import 'probe/reader_controller.dart';
import 'probe/sample_text.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  late final ReaderController reader;
  final engine = FlutterTtsEngine(onLog: (m) => reader.log(m));
  reader = ReaderController(engine);

  try {
    await engine.init();
  } catch (e) {
    reader.log('음성 준비 실패: $e');
  }
  await reader.setText(sampleText);

  if (!kIsWeb) {
    try {
      await wireAudioSession(reader);
    } catch (e) {
      reader.log('오디오 세션 연결 실패: $e');
    }
  }
  try {
    await AudioService.init(
      builder: () => ReaderAudioHandler(reader),
      config: const AudioServiceConfig(
        androidNotificationChannelId: 'kr.naturetec.read_aloud.reading',
        androidNotificationChannelName: '읽기',
        // 일시정지 중 이어폰 버튼으로 다시 읽을 때 안드로이드 12 이상의 제한을 피함.
        androidStopForegroundOnPause: false,
      ),
    );
    reader.log('잠금 화면 연결 준비됨');
  } catch (e) {
    reader.log('잠금 화면 연결 실패: $e');
  }

  runApp(ReadAloudApp(reader: reader));
}

class ReadAloudApp extends StatelessWidget {
  const ReadAloudApp({super.key, required this.reader, this.initialText = sampleText});

  final ReaderController reader;
  final String initialText;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '문장 읽어 주기',
      theme: ThemeData(colorScheme: ColorScheme.fromSeed(seedColor: Colors.teal)),
      darkTheme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
            seedColor: Colors.teal, brightness: Brightness.dark),
      ),
      home: ProbePage(reader: reader, initialText: initialText),
    );
  }
}
