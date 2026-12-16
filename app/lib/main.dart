import 'package:audio_service/audio_service.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import 'app.dart';

import 'package:http/http.dart' as http;

import 'app_state.dart';
import 'engines/audio_out.dart';
import 'engines/cloud_engine.dart';
import 'engines/engine_switch.dart';
import 'engines/flutter_tts_engine.dart';
import 'playback/background.dart';
import 'reader/reader_controller.dart';
import 'settings/app_settings.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  late final ReaderController reader;
  void log(String m) => reader.log(m);
  final settings = await AppSettings.load();
  final client = http.Client();
  final device = FlutterTtsEngine(onLog: log);
  final engine = EngineSwitch({
    EngineKind.device.name: device,
    EngineKind.azure.name: AzureEngine(
      JustAudioOut(),
      client: client,
      onLog: log,
    ),
    EngineKind.gemini.name: GeminiEngine(
      JustAudioOut(),
      client: client,
      onLog: log,
    ),
  }, initial: settings.engine.name);
  reader = ReaderController(engine);

  try {
    await engine.init();
  } catch (e) {
    reader.log('음성 준비 실패: $e');
  }
  final app = AppState(
    settings: settings,
    reader: reader,
    android: !kIsWeb && defaultTargetPlatform == TargetPlatform.android,
    platform: kIsWeb ? '웹' : defaultTargetPlatform.name,
  );
  await app.loadVoices();
  // 웹은 목소리 목록이 늦게 채워지는 경우가 있어 한 번 더 물어봄.
  if (kIsWeb && app.voices.isEmpty && settings.engine == EngineKind.device) {
    Future<void>.delayed(const Duration(milliseconds: 800), app.loadVoices);
  }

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

  runApp(ReadAloudApp(app: app));
}
