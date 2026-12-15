import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../reader/reader_controller.dart';

/// 읽기 기록. 읽기가 멈추거나 이상할 때 원인을 볼 수 있게 남겨 둡니다.
class LogPage extends StatelessWidget {
  const LogPage({super.key, required this.reader});

  final ReaderController reader;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('기록'),
        actions: [
          IconButton(
            tooltip: '기록 복사',
            icon: const Icon(Icons.copy),
            onPressed: () async {
              await Clipboard.setData(
                ClipboardData(text: reader.logs.join('\n')),
              );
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
