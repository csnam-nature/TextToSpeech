import 'package:ko_text/ko_text.dart';
import 'package:material_ui/material_ui.dart';

import '../settings/app_settings.dart';
import 'settings_panel.dart' show dictEntries;

/// 읽기 사전: 글자를 다른 말로 바꿔 읽게 합니다. 바꾸는 즉시 저장됩니다.
class DictionaryPage extends StatefulWidget {
  const DictionaryPage({super.key, required this.settings});

  final AppSettings settings;

  @override
  State<DictionaryPage> createState() => _DictionaryPageState();
}

class _DictionaryPageState extends State<DictionaryPage> {
  AppSettings get s => widget.settings;
  bool _raw = false;
  late final TextEditingController _rawText = TextEditingController(
    text: s.dict,
  );

  @override
  void dispose() {
    _rawText.dispose();
    super.dispose();
  }

  void _save(List<(String, String)> entries) {
    setState(() => s.dict = entries.map((e) => '${e.$1}=${e.$2}').join('\n'));
  }

  Future<void> _edit([int? index]) async {
    final list = dictEntries(s.dict);
    final old = index == null ? null : list[index];
    final r = await showDialog<(String, String)>(
      context: context,
      builder: (_) => _EntryDialog(word: old?.$1, reading: old?.$2),
    );
    if (r == null) return;
    if (index == null) {
      list.add(r);
    } else {
      list[index] = r;
    }
    _save(list);
  }

  @override
  Widget build(BuildContext context) {
    final list = dictEntries(s.dict);
    final small = Theme.of(context).textTheme.bodySmall;
    return Scaffold(
      appBar: AppBar(
        title: const Text('읽기 사전'),
        actions: [
          IconButton(
            key: const Key('dictRawToggle'),
            tooltip: _raw ? '목록으로 보기' : '글로 한꺼번에 고치기',
            icon: Icon(_raw ? Icons.list : Icons.edit_note),
            onPressed: () => setState(() {
              _raw = !_raw;
              _rawText.text = s.dict;
            }),
          ),
          PopupMenuButton<String>(
            key: const Key('dictMore'),
            onSelected: (_) {
              setState(() {
                s.dict = defaultReadingDict;
                _rawText.text = s.dict;
              });
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'reset', child: Text('처음 사전으로 되돌리기')),
            ],
          ),
        ],
      ),
      floatingActionButton: _raw
          ? null
          : FloatingActionButton.extended(
              key: const Key('addEntry'),
              onPressed: () => _edit(),
              icon: const Icon(Icons.add),
              label: const Text('낱말 추가'),
            ),
      body: _raw ? _rawEditor(small) : _list(list, small),
    );
  }

  Widget _list(List<(String, String)> list, TextStyle? small) {
    return ListView(
      padding: const EdgeInsets.only(bottom: 88),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Text(
            '왼쪽 글자를 만나면 오른쪽 말로 바꿔 읽어요. 영어·숫자 낱말은 '
            '앞뒤가 다른 영어·숫자와 붙어 있지 않을 때만 바꿔요. 화면에는 원래 글자가 그대로 보여요.',
            style: small,
          ),
        ),
        if (list.isEmpty)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: Text('아직 낱말이 없어요. 아래 낱말 추가를 눌러 넣어 주세요.')),
          ),
        for (var i = 0; i < list.length; i++)
          ListTile(
            key: Key('entry-$i'),
            title: Text(list[i].$1),
            subtitle: Text('→ ${list[i].$2.isEmpty ? '(읽지 않음)' : list[i].$2}'),
            onTap: () => _edit(i),
            trailing: IconButton(
              key: Key('delete-$i'),
              tooltip: '지우기',
              icon: const Icon(Icons.delete_outline),
              onPressed: () {
                final l = dictEntries(s.dict)..removeAt(i);
                _save(l);
              },
            ),
          ),
      ],
    );
  }

  Widget _rawEditor(TextStyle? small) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '한 줄에 하나씩 글자=읽는 말 로 적어요. 다른 사람에게 사전을 보낼 때 '
            '이 글을 통째로 복사해 붙여 넣으면 돼요.',
            style: small,
          ),
          const SizedBox(height: 8),
          Expanded(
            child: TextField(
              key: const Key('dictRaw'),
              controller: _rawText,
              maxLines: null,
              expands: true,
              textAlignVertical: TextAlignVertical.top,
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                hintText: 'OCPP=오씨피피',
              ),
            ),
          ),
          const SizedBox(height: 8),
          FilledButton(
            key: const Key('saveDictRaw'),
            onPressed: () {
              setState(() {
                s.dict = _rawText.text;
                _raw = false;
              });
            },
            child: const Text('저장'),
          ),
        ],
      ),
    );
  }
}

class _EntryDialog extends StatefulWidget {
  const _EntryDialog({this.word, this.reading});
  final String? word;
  final String? reading;

  @override
  State<_EntryDialog> createState() => _EntryDialogState();
}

class _EntryDialogState extends State<_EntryDialog> {
  late final _word = TextEditingController(text: widget.word);
  late final _reading = TextEditingController(text: widget.reading);
  String? _error;

  @override
  void dispose() {
    _word.dispose();
    _reading.dispose();
    super.dispose();
  }

  void _ok() {
    final w = _word.text.trim();
    final r = _reading.text.trim();
    if (w.isEmpty) {
      setState(() => _error = '바꿀 글자를 적어 주세요.');
      return;
    }
    if (w.contains('=') || w.contains('\n') || r.contains('\n')) {
      setState(() => _error = '= 기호와 줄 바꿈은 넣을 수 없어요.');
      return;
    }
    Navigator.of(context).pop((w, r));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.word == null ? '낱말 추가' : '낱말 고치기'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            key: const Key('entryWord'),
            controller: _word,
            autofocus: true,
            decoration: const InputDecoration(labelText: '글자', hintText: 'EV'),
          ),
          TextField(
            key: const Key('entryReading'),
            controller: _reading,
            decoration: const InputDecoration(
              labelText: '읽는 말',
              hintText: '이브이',
            ),
            onSubmitted: (_) => _ok(),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('취소'),
        ),
        FilledButton(
          key: const Key('saveEntry'),
          onPressed: _ok,
          child: const Text('저장'),
        ),
      ],
    );
  }
}
