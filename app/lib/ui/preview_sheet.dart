import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import 'dictionary_page.dart';

/// 읽는 대로 보기: 원문과 실제로 읽는 글을 나란히 보여 줍니다.
class PreviewSheet extends StatefulWidget {
  const PreviewSheet({super.key, required this.app});
  final AppState app;

  @override
  State<PreviewSheet> createState() => _PreviewSheetState();
}

class _PreviewSheetState extends State<PreviewSheet> {
  bool _onlyChanged = true;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.app.reader,
      builder: (context, _) => _build(context),
    );
  }

  Widget _build(BuildContext context) {
    final r = widget.app.reader;
    final scheme = Theme.of(context).colorScheme;
    final rows = <(int, String, String)>[
      for (var i = 0; i < r.sentences.length; i++)
        (i, r.originalSentences[i].text.trim(), r.sentences[i].text.trim()),
    ];
    final changed = rows.where((e) => e.$2 != e.$3).length;
    final shown = _onlyChanged
        ? rows.where((e) => e.$2 != e.$3).toList()
        : rows;
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.85,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('읽는 대로 보기', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 4),
            Text(
              r.normalizeOn
                  ? '바뀐 문장 $changed개 / 전체 ${rows.length}개'
                  : '숫자 읽기가 꺼져 있어 원문 그대로 읽어요 (바뀐 문장 $changed개)',
              key: const Key('previewCount'),
            ),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('바뀐 문장만'),
                    Switch(
                      key: const Key('onlyChanged'),
                      value: _onlyChanged,
                      onChanged: (v) => setState(() => _onlyChanged = v),
                    ),
                  ],
                ),
                TextButton.icon(
                  key: const Key('previewDictionary'),
                  icon: const Icon(Icons.menu_book_outlined),
                  label: const Text('읽기 사전'),
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) =>
                          DictionaryPage(settings: widget.app.settings),
                    ),
                  ),
                ),
              ],
            ),
            const Divider(),
            Expanded(
              child: shown.isEmpty
                  ? const Center(child: Text('바뀌는 문장이 없어요.'))
                  : ListView.separated(
                      itemCount: shown.length,
                      separatorBuilder: (_, _) => const Divider(height: 16),
                      itemBuilder: (_, k) {
                        final (i, before, after) = shown[k];
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${i + 1}. $before',
                              style: TextStyle(color: scheme.onSurfaceVariant),
                            ),
                            if (before != after)
                              Text(
                                '→ $after',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                          ],
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
