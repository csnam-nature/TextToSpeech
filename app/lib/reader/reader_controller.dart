import 'dart:async';

import 'package:flutter/foundation.dart';

import 'package:ko_text/ko_text.dart';

import '../engines/speech_engine.dart';

enum ReaderState { idle, playing, paused }

/// 문장을 차례대로 읽고, 지금 읽는 문장·단어를 알려 줍니다.
///
/// 일시정지는 모든 플랫폼에서 같은 방식으로 합니다: 멈추고, 마지막으로 알림 받은
/// 단어 위치를 기억했다가 그 단어부터 다시 읽습니다. 단어 알림이 없는 기기에서는
/// 그 문장 처음부터 다시 읽습니다.
class ReaderController extends ChangeNotifier {
  ReaderController(this.engine, {DateTime Function()? clock})
    : _now = clock ?? DateTime.now;

  final SpeechEngine engine;
  final DateTime Function() _now;

  /// 읽을 문장(숫자 읽기·쉼 표시를 거친 글). 엔진에 보내는 글입니다.
  List<Sentence> _sentences = const [];
  List<Sentence> get sentences => _sentences;

  /// 고치기 전 원문 문장. [sentences]와 같은 순서·개수입니다.
  List<Sentence> _original = const [];
  List<Sentence> get originalSentences => _original;

  /// [sentences]에서 쉼 기호를 지우기 전 글. Azure·Gemini에 보냅니다.
  List<String> _marked = const [];

  String _source = '';
  bool _normalizeOn = true;
  bool get normalizeOn => _normalizeOn;
  String _dict = defaultReadingDict;
  String get dict => _dict;

  int _index = 0;
  int get index => _index;

  int _end = 1;

  /// 지금 읽는 묶음의 끝(포함하지 않음). Gemini는 문장 몇 개를 한 번에 읽어서
  /// [index]부터 이 앞까지가 함께 읽히는 문장입니다. 그 밖의 엔진은 [index] + 1.
  int get indexEnd =>
      _state == ReaderState.idle || _end <= _index ? _index + 1 : _end;

  /// 읽다가 멈춘 이유(키가 틀림, 인터넷 끊김 등). 다시 읽기 시작하면 지워집니다.
  String? errorText;

  int? _wordStart;
  int? _wordEnd;

  /// 지금 문장 안에서 읽는 단어 범위(읽는 글 기준). 알림이 없으면 null.
  (int, int)? get word =>
      _wordStart == null ? null : (_wordStart!, _wordEnd ?? _wordStart!);

  final Map<int, OffsetMap> _maps = {};

  /// [word]를 원문 문장 위치로 옮긴 범위. 화면은 원문을 보여 주므로 이 값을 씁니다.
  (int, int)? get originalWord {
    final w = word;
    if (w == null || _index >= _original.length) return null;
    final map = _maps.putIfAbsent(
      _index,
      () => OffsetMap.build(_original[_index].text, _sentences[_index].text),
    );
    final r = map.map(w.$1, w.$2);
    return r.$2 > r.$1 ? r : null;
  }

  /// 문장 사이에 쉬는 시간.
  Duration gap = Duration.zero;

  ReaderState _state = ReaderState.idle;
  ReaderState get state => _state;

  /// 이번 읽기에서 받은 단어 위치 알림 수.
  int wordEvents = 0;

  /// 마지막으로 끝까지 읽었을 때의 요약.
  String? lastRun;

  final List<String> logs = [];

  int _gen = 0;
  int _resumeOffset = 0;
  bool _finished = false;
  int _chunkBase = 0;
  DateTime? _runStarted;
  int _runWordEvents = 0;

  void log(String message) {
    final t = _now();
    String two(int n) => n.toString().padLeft(2, '0');
    logs.add('${two(t.hour)}:${two(t.minute)}:${two(t.second)} $message');
    if (logs.length > 300) logs.removeRange(0, logs.length - 300);
    notifyListeners();
  }

  Future<void> setText(String text) async {
    await stop();
    _source = text;
    _rebuild();
    _index = 0;
    errorText = null;
    _finished = false;
    lastRun = null;
    notifyListeners();
  }

  /// 숫자 읽기 켜기·끄기와 읽기 사전을 바꿉니다. 읽던 문장 번호는 그대로 둡니다.
  Future<void> setReading({bool? normalizeOn, String? dict}) async {
    await stop();
    if (normalizeOn != null) _normalizeOn = normalizeOn;
    if (dict != null) _dict = dict;
    _rebuild();
    if (_index >= _sentences.length) _index = 0;
    log('숫자 읽기 ${_normalizeOn ? '켬' : '끔'}, 사전 ${parseDict(_dict).length}줄');
  }

  void _rebuild() {
    _maps.clear();
    _original = splitSentences(_source);
    _marked = [
      for (final s in _original)
        readingText(s.text, normalizeOn: _normalizeOn, dict: _dict),
    ];
    _sentences = [
      for (var i = 0; i < _original.length; i++)
        Sentence(
          stripPauses(_marked[i]),
          paragraphEnd: _original[i].paragraphEnd,
        ),
    ];
  }

  /// [i]부터 함께 읽을 문장 묶음의 끝. 웹의 netEnd()와 같은 규칙:
  /// 같은 문단의 문장을 [SpeechEngine.groupChars]자 안에서 묶습니다.
  int groupEnd(int i) {
    final max = engine.groupChars;
    if (max <= 0) return i + 1;
    var j = i, len = 0;
    while (j < _original.length) {
      final n = _original[j].text.length;
      if (j > i && len + n > max) break;
      len += n;
      j++;
      if (_original[j - 1].paragraphEnd) break;
    }
    return j;
  }

  /// 묶음 안 문장 사이에 넣는 쉼. 웹의 gapMark()와 같음.
  String get _gapMark {
    final g = gap.inMilliseconds / 1000;
    return g >= 0.7 ? longPauseMark : (g >= 0.3 ? pauseMark : ' ');
  }

  /// Azure·Gemini에 보낼 글: [i]부터 [j] 앞까지, 쉼 기호를 살려서.
  String chunkText(int i, int j) =>
      [for (var k = i; k < j; k++) _marked[k].trim()].join(_gapMark).trim();

  Future<void> play([int? from]) async {
    if (_sentences.isEmpty) return;
    if (from == null && _state == ReaderState.paused) return resume();
    if (from == null && _state == ReaderState.playing) return;
    await _halt();
    if (from != null) {
      _index = from.clamp(0, _sentences.length - 1);
    } else if (_finished || _index >= _sentences.length) {
      _index = 0;
    }
    _finished = false;
    _resumeOffset = 0;
    _runStarted ??= _now();
    _run();
  }

  Future<void> pause({String reason = '일시정지 버튼'}) async {
    if (_state != ReaderState.playing) return;
    _gen++;
    _state = ReaderState.paused;
    _resumeOffset = _wordStart ?? _chunkBase;
    log(
      '일시정지 ($reason), 문장 ${_index + 1}'
      '${_resumeOffset > 0 ? ' $_resumeOffset번째 글자' : ' 처음'}부터 이어 읽기 예정',
    );
    await engine.stop();
  }

  Future<void> resume({String reason = '재생 버튼'}) async {
    if (_state != ReaderState.paused) return;
    log('이어 읽기 ($reason)');
    _run(offset: _resumeOffset);
  }

  Future<void> stop() async {
    if (_state == ReaderState.idle) return;
    await _halt();
    _state = ReaderState.idle;
    _wordStart = _wordEnd = null;
    _runStarted = null;
    errorText = null;
    log('정지');
  }

  Future<void> next() => _jump(indexEnd);
  Future<void> previous() => _jump(_index - 1);

  Future<void> _jump(int to) async {
    if (_sentences.isEmpty) return;
    final target = to.clamp(0, _sentences.length - 1);
    if (_state == ReaderState.playing) {
      await play(target);
    } else {
      _index = target;
      _finished = false;
      _resumeOffset = 0;
      _wordStart = _wordEnd = null;
      notifyListeners();
    }
  }

  Future<void> _halt() async {
    _gen++;
    if (_state != ReaderState.idle) await engine.stop();
  }

  Future<void> _run({int offset = 0}) async {
    final gen = ++_gen;
    _state = ReaderState.playing;
    errorText = null;
    notifyListeners();
    var off = offset;
    while (gen == _gen && _index < _sentences.length) {
      if (engine.keepsPauseMarks) {
        // Azure·Gemini: 쉼 기호를 살린 글을 묶음 단위로 보내고, 다음 묶음을 미리 받아 둠.
        final end = groupEnd(_index);
        final text = chunkText(_index, end);
        _end = end;
        _chunkBase = 0;
        _wordStart = _wordEnd = null;
        if (text.trim().isEmpty) {
          _index = end;
          continue;
        }
        notifyListeners();
        engine.prepareNext(
          _sentences.length > end ? chunkText(end, groupEnd(end)) : null,
        );
        final sw = Stopwatch()..start();
        final result = await engine.speak(text);
        if (gen != _gen) return;
        final secs = (sw.elapsedMilliseconds / 1000).toStringAsFixed(1);
        final which = end - _index > 1
            ? '문장 ${_index + 1}~$end'
            : '문장 ${_index + 1}';
        if (result == SpeakEnd.completed) {
          log('$which/${_sentences.length} 읽음 ($secs초)');
          _index = end;
          if (gap > Duration.zero && _index < _sentences.length) {
            _end = _index + 1;
            notifyListeners();
            await Future<void>.delayed(gap);
            if (gen != _gen) return;
          }
          continue;
        }
        _stopped(result, which);
        return;
      }
      _end = _index + 1;
      final full = _sentences[_index].text;
      if (off >= full.length) off = 0;
      final chunk = full.substring(off);
      final base = off;
      _chunkBase = base;
      _wordStart = _wordEnd = null;
      if (chunk.trim().isEmpty) {
        _index++;
        off = 0;
        continue;
      }
      notifyListeners();
      final sw = Stopwatch()..start();
      final end = await engine.speak(
        chunk,
        onWord: (s, e) {
          if (gen != _gen) return;
          wordEvents++;
          _runWordEvents++;
          _wordStart = (base + s).clamp(0, full.length);
          _wordEnd = (base + e).clamp(_wordStart!, full.length);
          notifyListeners();
        },
      );
      if (gen != _gen) return;
      final secs = (sw.elapsedMilliseconds / 1000).toStringAsFixed(1);
      switch (end) {
        case SpeakEnd.completed:
          log('문장 ${_index + 1}/${_sentences.length} 읽음 ($secs초)');
          _index++;
          off = 0;
          if (gap > Duration.zero && _index < _sentences.length) {
            // 쉬는 동안 일시정지하면 다음 문장 처음부터 이어 읽습니다.
            _wordStart = _wordEnd = null;
            _chunkBase = 0;
            notifyListeners();
            await Future<void>.delayed(gap);
            if (gen != _gen) return;
          }
        case SpeakEnd.cancelled:
        case SpeakEnd.error:
          _stopped(end, '문장 ${_index + 1}');
          return;
      }
    }
    if (gen != _gen) return;
    _state = ReaderState.idle;
    _wordStart = _wordEnd = null;
    final started = _runStarted;
    if (started != null) {
      final d = _now().difference(started);
      lastRun =
          '끝까지 읽음: ${_sentences.length}문장, '
          '${d.inMinutes}분 ${d.inSeconds % 60}초, 단어 알림 $_runWordEvents회';
      log(lastRun!);
    }
    _runStarted = null;
    _runWordEvents = 0;
    _index = _sentences.length - 1;
    _finished = true;
    notifyListeners();
  }

  /// 우리가 멈추지 않았는데 끝남: 다른 앱·시스템이 끊었거나(취소) 오류.
  /// 둘 다 쉬는 상태로 두고, 다시 읽기를 누르면 그 자리부터 이어 읽습니다.
  void _stopped(SpeakEnd end, String which) {
    _state = ReaderState.paused;
    _resumeOffset = _wordStart ?? _chunkBase;
    if (end == SpeakEnd.error) {
      errorText = engine.lastError ?? '읽다가 멈췄어요. 다시 읽기를 눌러 주세요.';
      log('$which에서 오류로 멈춤: $errorText');
    } else {
      log('$which에서 시스템이 읽기를 멈춤');
    }
    notifyListeners();
  }
}
