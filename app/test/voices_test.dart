import 'package:flutter_test/flutter_test.dart';
import 'package:read_aloud/engines/speech_engine.dart';
import 'package:read_aloud/settings/voices.dart';

VoiceInfo v(String name, {bool net = false}) => VoiceInfo({
  'name': name,
  'locale': 'ko-KR',
  if (net) 'network_required': '1',
});

void main() {
  final ismLocal = v('ko-kr-x-ism-local');
  final ismNet = v('ko-kr-x-ism-network', net: true);
  final kodLocal = v('ko-kr-x-kod-local');
  final unknown = v('ko-KR-language');

  test('고른 성별 목소리를 먼저, 좋은 것부터', () {
    final c = VoiceChoice.of([
      ismLocal,
      ismNet,
      kodLocal,
      unknown,
    ], gender: 'F');
    expect(c.own, [ismNet, ismLocal]);
    expect(c.rest, [kodLocal, unknown]);
    expect(c.voice, ismNet);
    expect(c.isSubstitute, isFalse);
    expect(c.pitchShift, 1.0);
    expect(c.note, contains('인터넷'));
  });

  test('저장된 목소리를 고름', () {
    final c = VoiceChoice.of(
      [ismLocal, ismNet, kodLocal],
      gender: 'M',
      wanted: 'ko-kr-x-kod-local',
    );
    expect(c.voice, kodLocal);
    expect(c.note, isNull);
  });

  test('남성 목소리가 없으면 여성 목소리를 낮춰 대신 읽음', () {
    final c = VoiceChoice.of([ismLocal], gender: 'M', android: true);
    expect(c.voice, ismLocal);
    expect(c.isSubstitute, isTrue);
    expect(c.pitchShift, 0.72);
    expect(c.warn, isTrue);
    expect(c.note, contains('남성 한국어 목소리가 없어요'));
    expect(c.note, contains('텍스트 음성 변환'));
    expect(VoiceChoice.countLabel([ismLocal], 'M'), '대체 목소리');
    expect(VoiceChoice.countLabel([ismLocal], 'F'), '1개 목소리');
  });

  test('성별 모르는 목소리: 같은 성별 목소리가 있으면 대체가 아님', () {
    final c = VoiceChoice.of(
      [ismLocal, unknown],
      gender: 'F',
      wanted: 'ko-KR-language',
    );
    expect(c.voice, unknown);
    expect(c.isSubstitute, isFalse);
    final m = VoiceChoice.of([unknown], gender: 'F');
    expect(m.isSubstitute, isTrue);
    expect(m.pitchShift, 1.25);
  });

  test('목소리가 하나도 없으면 기기 기본 목소리', () {
    final c = VoiceChoice.of(const [], gender: 'F', android: true);
    expect(c.voice, isNull);
    expect(c.warn, isTrue);
    expect(c.note, contains('기본 한국어 목소리'));
    expect(VoiceChoice.countLabel(const [], 'F'), '없음');
  });
}
