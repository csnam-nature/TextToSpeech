import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../reader/reader_controller.dart';
import '../reader/sample_text.dart';
import 'dictionary_page.dart';
import 'log_page.dart';
import 'preview_sheet.dart';
import 'settings_panel.dart';

/// 이 너비부터 설정을 서랍으로 엽니다(그보다 좁으면 따로 열리는 화면).
const double drawerWidth = 600;

/// 이 너비부터 글과 설정을 나란히 놓습니다.
const double twoPaneWidth = 840;

/// 넓은 화면에서 글 칸의 최대 너비.
const double readingMaxWidth = 760;

/// 읽기 화면. 멈춰 있을 때는 글을 고치고, 읽는 동안에는 문장을 강조해 보여 줍니다.
class HomePage extends StatefulWidget {
  const HomePage({super.key, required this.app});

  final AppState app;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with WidgetsBindingObserver {
  AppState get app => widget.app;
  ReaderController get reader => app.reader;

  late final TextEditingController _text = TextEditingController(
    text: app.settings.text,
  );
  final List<GlobalKey> _keys = [];
  int _shownIndex = -1;
  ReaderState _lastState = ReaderState.idle;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    reader.addListener(_onReader);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    reader.removeListener(_onReader);
    _text.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      reader.log('화면으로 돌아옴: 문장 ${reader.index + 1}');
      _shownIndex = -1;
      _scrollToCurrent();
    }
  }

  void _onReader() {
    if (!mounted) return;
    setState(() {});
    if (reader.state != _lastState) {
      _lastState = reader.state;
      _shownIndex = -1;
    }
    if (reader.index != _shownIndex) _scrollToCurrent();
  }

  void _scrollToCurrent() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final i = reader.index;
      if (i < 0 || i >= _keys.length) return;
      final ctx = _keys[i].currentContext;
      if (ctx == null) return;
      _shownIndex = i;
      Scrollable.ensureVisible(
        ctx,
        alignment: 0.3,
        duration: const Duration(milliseconds: 250),
      );
    });
  }

  void _setText(String t) {
    _text.text = t;
    app.settings.text = t;
  }

  Future<void> _menu(String v) async {
    switch (v) {
      case 'sample':
        _setText(sampleText);
      case 'numbers':
        _setText(numberSampleText);
      case 'long':
        _setText(longSampleText);
      case 'log':
        await Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => LogPage(reader: reader, header: app.reportHeader),
          ),
        );
    }
  }

  void _openSettings(BuildContext context, double width) {
    if (width >= drawerWidth) {
      Scaffold.of(context).openEndDrawer();
    } else {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => Scaffold(
            appBar: AppBar(title: const Text('설정')),
            body: SettingsPanel(app: app),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final w = box.maxWidth;
        final twoPane = w >= twoPaneWidth;
        final drawer = !twoPane && w >= drawerWidth;
        return Scaffold(
          appBar: AppBar(
            title: const Text('문장 읽어 주기'),
            actions: [
              IconButton(
                key: const Key('preview'),
                tooltip: '읽는 대로 보기',
                icon: const Icon(Icons.compare_arrows),
                onPressed: () => showModalBottomSheet<void>(
                  context: context,
                  isScrollControlled: true,
                  showDragHandle: true,
                  builder: (_) => PreviewSheet(app: app),
                ),
              ),
              IconButton(
                key: const Key('dictionary'),
                tooltip: '읽기 사전',
                icon: const Icon(Icons.menu_book_outlined),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => DictionaryPage(settings: app.settings),
                  ),
                ),
              ),
              if (!twoPane)
                Builder(
                  builder: (c) => IconButton(
                    key: const Key('settings'),
                    tooltip: '설정',
                    icon: const Icon(Icons.tune),
                    onPressed: () => _openSettings(c, w),
                  ),
                ),
              PopupMenuButton<String>(
                key: const Key('more'),
                onSelected: _menu,
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'sample', child: Text('예시 글 넣기')),
                  PopupMenuItem(value: 'numbers', child: Text('숫자 시험 글 넣기')),
                  PopupMenuItem(
                    value: 'long',
                    child: Text('긴 시험 글(2,000자) 넣기'),
                  ),
                  PopupMenuItem(value: 'log', child: Text('기록 보기')),
                ],
              ),
            ],
          ),
          endDrawer: drawer
              ? Drawer(
                  key: const Key('settingsDrawer'),
                  width: 380,
                  child: SafeArea(child: SettingsPanel(app: app)),
                )
              : null,
          body: SafeArea(
            child: twoPane
                ? Row(
                    children: [
                      Expanded(child: _readingArea(context)),
                      const VerticalDivider(width: 1),
                      SizedBox(
                        key: const Key('settingsPane'),
                        width: 380,
                        child: SettingsPanel(app: app),
                      ),
                    ],
                  )
                : _readingArea(context),
          ),
        );
      },
    );
  }

  Widget _readingArea(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final editing = reader.state == ReaderState.idle;
    // 넓은 화면에서 한 줄이 너무 길면 읽기 힘들어서 글 칸 너비를 줄임.
    final body = editing ? _editor(context) : _sentenceList(scheme);
    return Column(
      children: [
        Expanded(
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              key: const Key('readingColumn'),
              constraints: const BoxConstraints(maxWidth: readingMaxWidth),
              child: body,
            ),
          ),
        ),
        const Divider(height: 1),
        _statusLine(context),
        _controls(editing),
      ],
    );
  }

  Widget _editor(BuildContext context) {
    final n = reader.sentences.length;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Column(
        children: [
          Expanded(
            child: TextField(
              key: const Key('text'),
              controller: _text,
              maxLines: null,
              expands: true,
              textAlignVertical: TextAlignVertical.top,
              style: const TextStyle(fontSize: 17, height: 1.5),
              onChanged: (v) => app.settings.text = v,
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                hintText: '읽을 글을 붙여 넣으세요',
              ),
            ),
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              TextButton(
                key: const Key('sample'),
                onPressed: () => _setText(sampleText),
                child: const Text('예시'),
              ),
              TextButton(
                key: const Key('clear'),
                onPressed: () => _setText(''),
                child: const Text('지우기'),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '${_thousands(_text.text.length)}자 · $n문장',
                  key: const Key('count'),
                  textAlign: TextAlign.end,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _sentenceList(ColorScheme scheme) {
    final sentences = reader.originalSentences;
    while (_keys.length < sentences.length) {
      _keys.add(GlobalKey());
    }
    return SingleChildScrollView(
      key: const Key('sentences'),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < sentences.length; i++) _sentenceTile(i, scheme),
        ],
      ),
    );
  }

  Widget _sentenceTile(int i, ColorScheme scheme) {
    final s = reader.originalSentences[i];
    // Gemini는 문장 몇 개를 한 번에 읽으므로 그 묶음을 함께 표시.
    final current = i >= reader.index && i < reader.indexEnd;
    final done = i < reader.index;
    final text = s.text.trimRight();
    InlineSpan span = TextSpan(text: text);
    final w = current ? reader.originalWord : null;
    if (w != null && w.$1 < text.length) {
      final a = w.$1;
      final b = w.$2.clamp(a, text.length);
      span = TextSpan(
        children: [
          TextSpan(text: text.substring(0, a)),
          TextSpan(
            text: text.substring(a, b),
            style: TextStyle(
              backgroundColor: scheme.tertiaryContainer,
              color: scheme.onTertiaryContainer,
              fontWeight: FontWeight.bold,
            ),
          ),
          TextSpan(text: text.substring(b)),
        ],
      );
    }
    return Padding(
      key: _keys[i],
      padding: EdgeInsets.only(bottom: s.paragraphEnd ? 14 : 2),
      child: Material(
        color: current ? scheme.primaryContainer : Colors.transparent,
        borderRadius: BorderRadius.circular(6),
        child: InkWell(
          borderRadius: BorderRadius.circular(6),
          onTap: () => reader.play(i),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
            child: Text.rich(
              span,
              key: Key('sentence-$i'),
              style: TextStyle(
                fontSize: 18,
                height: 1.5,
                color: current
                    ? scheme.onPrimaryContainer
                    : (done ? scheme.onSurfaceVariant : null),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _statusLine(BuildContext context) {
    final theme = Theme.of(context);
    final error = reader.errorText;
    if (error != null && reader.state == ReaderState.paused) {
      return Container(
        key: const Key('readError'),
        width: double.infinity,
        margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: theme.colorScheme.errorContainer,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          '$error 고친 뒤 이어 읽기를 누르면 문장 '
          '${reader.index + 1}부터 다시 읽어요.',
          style: TextStyle(color: theme.colorScheme.onErrorContainer),
        ),
      );
    }
    final n = reader.sentences.length;
    final from = reader.index + 1, to = reader.indexEnd;
    final which = to > from ? '문장 $from~$to' : '문장 $from';
    return ValueListenableBuilder<bool>(
      valueListenable: app.fetching,
      builder: (context, fetching, _) {
        final text = switch (reader.state) {
          ReaderState.idle => n == 0 ? '읽을 글을 넣어 주세요' : '읽기를 누르면 처음부터 읽어요',
          ReaderState.playing =>
            fetching
                ? '$which / $n 음성 받는 중…'
                : '$which / $n 읽는 중 · 문장을 누르면 거기부터 읽어요',
          ReaderState.paused => '$which / $n에서 쉬는 중',
        };
        return Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
            text,
            key: const Key('status'),
            style: theme.textTheme.bodySmall,
          ),
        );
      },
    );
  }

  Widget _controls(bool editing) {
    final playing = reader.state == ReaderState.playing;
    final paused = reader.state == ReaderState.paused;
    final empty = reader.sentences.isEmpty;
    // 글자를 크게 해도 버튼 줄이 넘치지 않도록 좁으면 통째로 줄임.
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              key: const Key('prev'),
              tooltip: '이전 문장',
              iconSize: 30,
              icon: const Icon(Icons.skip_previous),
              onPressed: editing ? null : reader.previous,
            ),
            const SizedBox(width: 8),
            FilledButton.icon(
              key: const Key('play'),
              style: FilledButton.styleFrom(
                minimumSize: const Size(150, 52),
                textStyle: const TextStyle(fontSize: 17),
              ),
              icon: Icon(playing ? Icons.pause : Icons.play_arrow),
              label: Text(playing ? '일시정지' : (paused ? '이어 읽기' : '읽기')),
              onPressed: empty
                  ? null
                  : () => playing ? reader.pause() : reader.play(),
            ),
            const SizedBox(width: 8),
            IconButton(
              key: const Key('stop'),
              tooltip: '정지',
              iconSize: 30,
              icon: const Icon(Icons.stop),
              onPressed: editing ? null : reader.stop,
            ),
            IconButton(
              key: const Key('next'),
              tooltip: '다음 문장',
              iconSize: 30,
              icon: const Icon(Icons.skip_next),
              onPressed: editing ? null : reader.next,
            ),
          ],
        ),
      ),
    );
  }
}

String _thousands(int n) {
  final s = n.toString();
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
    b.write(s[i]);
  }
  return b.toString();
}
