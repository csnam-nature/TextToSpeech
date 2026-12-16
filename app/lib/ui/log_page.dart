import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../reader/reader_controller.dart';

/// 읽기 기록. 읽기가 멈추거나 이상할 때 원인을 볼 수 있게 남겨 둡니다.
class LogPage extends StatelessWidget {
  const LogPage({super.key, required this.reader, this.header = ''});

  final ReaderController reader;

  /// 복사할 때 맨 앞에 붙일 요약(버전·엔진·설정).
  final String header;

  /// 복사되는 글: 요약, 마지막 읽기 결과, 기록(오래된 것부터).
  String get copyText => [
    if (header.isNotEmpty) header,
    if (reader.lastRun != null) reader.lastRun!,
    '--- 기록 ---',
    ...reader.logs,
  ].join('\n');

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('기록'),
        actions: [
          IconButton(
            key: const Key('copyLog'),
            tooltip: '기록 복사',
            icon: const Icon(Icons.copy),
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: copyText));
              if (!context.mounted) return;
              ScaffoldMessenger.of(context)
                  .showSnackBar(const SnackBar(content: Text('기록을 복사했어요')));
            },
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: reader,
        builder: (context, _) => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                '문제가 있으면 위의 복사 단추를 누른 뒤, 무엇을 했는지와 함께 '
                '메신저나 메일에 붙여 넣어 보내 주세요. 키는 들어가지 않아요.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
            if (header.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(header, key: const Key('logHeader')),
              ),
            if (reader.lastRun != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  reader.lastRun!,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            for (final line in reader.logs.reversed)
              Text(line, style: const TextStyle(fontSize: 12)),
          ],
        ),
      ),
    );
  }
}
