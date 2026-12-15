import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'reader_controller.dart';
import 'speech_engine.dart';

/// 2단계 시험 화면: 목소리 목록, 문장 강조, 일시정지·이어 읽기, 잠금 화면 재생 기록.
class ProbePage extends StatefulWidget {
  const ProbePage({super.key, required this.reader, required this.initialText});

  final ReaderController reader;
  final String initialText;

  @override
  State<ProbePage> createState() => _ProbePageState();
}

class _ProbePageState extends State<ProbePage> with WidgetsBindingObserver {
  ReaderController get reader => widget.reader;

  late final TextEditingController _text =
      TextEditingController(text: widget.initialText);
  final List<GlobalKey> _keys = [];
  List<VoiceInfo> _voices = const [];
  VoiceInfo? _voice;
  bool _voicesLoaded = false;
  double _speed = 1.0;
  bool _editing = false;
  int _shownIndex = -1;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    reader.addListener(_onReader);
    _loadVoices();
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
      reader.log('화면으로 돌아옴: ${_stateText(reader.state)}, 문장 ${reader.index + 1}');
      _shownIndex = -1;
      _scrollToCurrent();
    }
  }

  Future<void> _loadVoices() async {
    List<VoiceInfo> list = const [];
    try {
      list = await reader.engine.koreanVoices();
      // 웹은 목록이 늦게 채워지는 경우가 있어 한 번 더 물어봄.
      if (list.isEmpty) {
        await Future<void>.delayed(const Duration(milliseconds: 800));
        list = await reader.engine.koreanVoices();
      }
    } catch (e) {
      reader.log('목소리 목록 오류: $e');
    }
    if (!mounted) return;
    final f = list.where((v) => v.gender == 'F').length;
    final m = list.where((v) => v.gender == 'M').length;
    reader.log('한국어 목소리 ${list.length}개 (여성 $f, 남성 $m, 모름 ${list.length - f - m})');
    setState(() {
      _voices = list;
      _voicesLoaded = true;
    });
  }

  void _onReader() {
    if (!mounted) return;
    setState(() {});
    if (reader.index != _shownIndex) _scrollToCurrent();
  }

  void _scrollToCurrent() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final i = reader.index;
      if (i < 0 || i >= _keys.length) return;
      final ctx = _keys[i].currentContext;
      if (ctx == null) return;
      _shownIndex = i;
      Scrollable.ensureVisible(ctx,
          alignment: 0.3, duration: const Duration(milliseconds: 250));
    });
  }

  Future<void> _applyText() async {
    await reader.setText(_text.text);
    setState(() => _editing = false);
  }

  static String _stateText(ReaderState s) => switch (s) {
        ReaderState.idle => '멈춤',
        ReaderState.playing => '읽는 중',
        ReaderState.paused => '일시정지',
      };

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    while (_keys.length < reader.sentences.length) {
      _keys.add(GlobalKey());
    }
    return Scaffold(
      appBar: AppBar(
        title: const Text('읽기 시험 (2단계)'),
        actions: [
          IconButton(
            tooltip: _editing ? '문장 보기' : '글 고치기',
            icon: Icon(_editing ? Icons.check : Icons.edit),
            onPressed: () async {
              if (_editing) {
                await _applyText();
              } else {
                await reader.stop();
                setState(() => _editing = true);
              }
            },
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            _statusBar(scheme),
            _settings(),
            const Divider(height: 1),
            Expanded(child: _editing ? _editor() : _sentenceList(scheme)),
            const Divider(height: 1),
            _logPanel(),
            _controls(),
          ],
        ),
      ),
    );
  }

  Widget _statusBar(ColorScheme scheme) {
    final n = reader.sentences.length;
    final pos = n == 0 ? '0/0' : '${reader.index + 1}/$n';
    return Container(
      width: double.infinity,
      color: scheme.surfaceContainerHighest,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${reader.engine.description} · ${_stateText(reader.state)} · 문장 $pos · 단어 알림 ${reader.wordEvents}회',
            key: const Key('status'),
          ),
          if (reader.lastRun != null)
            Text(reader.lastRun!,
                style: TextStyle(color: scheme.primary, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }

  Widget _settings() {
    final f = _voices.where((v) => v.gender == 'F').length;
    final m = _voices.where((v) => v.gender == 'M').length;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!_voicesLoaded)
            const Text('목소리 목록을 읽는 중…')
          else if (_voices.isEmpty)
            const Text('한국어 목소리 목록을 받지 못했어요. 기본 목소리로 읽어요.')
          else ...[
            Text('한국어 목소리 ${_voices.length}개 (여성 $f, 남성 $m)'),
            DropdownButton<VoiceInfo?>(
              isExpanded: true,
              value: _voice,
              hint: const Text('기본 목소리'),
              items: [
                const DropdownMenuItem<VoiceInfo?>(
                    value: null, child: Text('기본 목소리')),
                for (final v in _voices)
                  DropdownMenuItem<VoiceInfo?>(
                    value: v,
                    child: Text(v.label, overflow: TextOverflow.ellipsis),
                  ),
              ],
              onChanged: (v) async {
                setState(() => _voice = v);
                await reader.engine.setVoice(v);
                reader.log('목소리: ${v?.label ?? '기본'}');
              },
            ),
          ],
          Row(
            children: [
              Text('속도 ${_speed.toStringAsFixed(1)}배'),
              Expanded(
                child: Slider(
                  value: _speed,
                  min: 0.5,
                  max: 2.0,
                  divisions: 15,
                  onChanged: (v) => setState(() => _speed = v),
                  onChangeEnd: (v) => reader.engine.setSpeed(v),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _editor() {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          Expanded(
            child: TextField(
              controller: _text,
              maxLines: null,
              expands: true,
              textAlignVertical: TextAlignVertical.top,
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                hintText: '읽을 글을 붙여 넣으세요',
              ),
            ),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerRight,
            child: Text('${_text.text.length}자'),
          ),
        ],
      ),
    );
  }

  Widget _sentenceList(ColorScheme scheme) {
    final sentences = reader.sentences;
    if (sentences.isEmpty) {
      return const Center(child: Text('읽을 글이 없어요. 오른쪽 위 연필을 눌러 넣어 주세요.'));
    }
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < sentences.length; i++)
            _sentenceTile(i, scheme),
        ],
      ),
    );
  }

  Widget _sentenceTile(int i, ColorScheme scheme) {
    final s = reader.sentences[i];
    final current = i == reader.index && reader.state != ReaderState.idle;
    final text = s.text;
    final base = const TextStyle(fontSize: 18, height: 1.5);
    InlineSpan span = TextSpan(text: text.trimRight());
    final w = reader.word;
    if (current && w != null && w.$1 < text.length) {
      final a = w.$1;
      final b = w.$2 <= a ? a : (w.$2 > text.length ? text.length : w.$2);
      span = TextSpan(children: [
        TextSpan(text: text.substring(0, a)),
        TextSpan(
          text: text.substring(a, b),
          style: TextStyle(
            backgroundColor: scheme.tertiaryContainer,
            fontWeight: FontWeight.bold,
            decoration: TextDecoration.underline,
          ),
        ),
        TextSpan(text: text.substring(b).trimRight()),
      ]);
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
              style: base.copyWith(
                  color: current ? scheme.onPrimaryContainer : null),
            ),
          ),
        ),
      ),
    );
  }

  Widget _logPanel() {
    return ExpansionTile(
      title: Text('기록 ${reader.logs.length}줄'),
      dense: true,
      trailing: IconButton(
        tooltip: '기록 복사',
        icon: const Icon(Icons.copy),
        onPressed: () async {
          await Clipboard.setData(ClipboardData(text: reader.logs.join('\n')));
          if (!mounted) return;
          ScaffoldMessenger.of(context)
              .showSnackBar(const SnackBar(content: Text('기록을 복사했어요')));
        },
      ),
      children: [
        SizedBox(
          height: 160,
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            children: [
              for (final line in reader.logs.reversed)
                Text(line, style: const TextStyle(fontSize: 12)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _controls() {
    final playing = reader.state == ReaderState.playing;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          IconButton(
            tooltip: '이전 문장',
            iconSize: 32,
            icon: const Icon(Icons.skip_previous),
            onPressed: _editing ? null : reader.previous,
          ),
          IconButton.filled(
            key: const Key('play'),
            tooltip: playing ? '일시정지' : '읽기',
            iconSize: 40,
            icon: Icon(playing ? Icons.pause : Icons.play_arrow),
            onPressed: _editing
                ? null
                : () => playing ? reader.pause() : reader.play(),
          ),
          IconButton(
            key: const Key('stop'),
            tooltip: '정지',
            iconSize: 32,
            icon: const Icon(Icons.stop),
            onPressed: _editing ? null : reader.stop,
          ),
          IconButton(
            tooltip: '다음 문장',
            iconSize: 32,
            icon: const Icon(Icons.skip_next),
            onPressed: _editing ? null : reader.next,
          ),
        ],
      ),
    );
  }
}
