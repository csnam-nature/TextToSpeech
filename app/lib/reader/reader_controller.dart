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

  String _source = '';
  bool _normalizeOn = true;
  bool get normalizeOn => _normalizeOn;
  String _dict = defaultReadingDict;
  String get dict => _dict;

  int _index = 0;
  int get index => _index;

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
        () => OffsetMap.build(
            _original[_index].text, _sentences[_index].text));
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
    _sentences = [
      for (final s in _original)
        Sentence(
            stripPauses(
                readingText(s.text, normalizeOn: _normalizeOn, dict: _dict)),
            paragraphEnd: s.paragraphEnd),
    ];
  }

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
    log('일시정지 ($reason), 문장 ${_index + 1}'
        '${_resumeOffset > 0 ? ' $_resumeOffset번째 글자' : ' 처음'}부터 이어 읽기 예정');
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
    log('정지');
  }

  Future<void> next() => _jump(_index + 1);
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
    notifyListeners();
    var off = offset;
    while (gen == _gen && _index < _sentences.length) {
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
      final end = await engine.speak(chunk, onWord: (s, e) {
        if (gen != _gen) return;
        wordEvents++;
        _runWordEvents++;
        _wordStart = (base + s).clamp(0, full.length);
        _wordEnd = (base + e).clamp(_wordStart!, full.length);
        notifyListeners();
      });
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
          // 우리가 멈추지 않았는데 끝남: 다른 앱·시스템이 끊은 경우.
          _state = ReaderState.paused;
          _resumeOffset = _wordStart ?? _chunkBase;
          log('문장 ${_index + 1}에서 시스템이 읽기를 멈춤');
          return;
        case SpeakEnd.error:
          _state = ReaderState.idle;
          log('문장 ${_index + 1}에서 오류로 멈춤');
          return;
      }
    }
    if (gen != _gen) return;
    _state = ReaderState.idle;
    _wordStart = _wordEnd = null;
    final started = _runStarted;
    if (started != null) {
      final d = _now().difference(started);
      lastRun = '끝까지 읽음: ${_sentences.length}문장, '
          '${d.inMinutes}분 ${d.inSeconds % 60}초, 단어 알림 $_runWordEvents회';
      log(lastRun!);
    }
    _runStarted = null;
    _runWordEvents = 0;
    _index = _sentences.length - 1;
    _finished = true;
    notifyListeners();
  }
}
