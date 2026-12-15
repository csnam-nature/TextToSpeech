// 글을 읽는 대로 바꿔 보여 주는 명령입니다(웹·앱과 같은 규칙).
//
//   dart run bin/ko_read.dart "충전 요금은 15,000원입니다."
//   dart run bin/ko_read.dart --file 글.txt
//   dart run bin/ko_read.dart --dict "QR=큐 알" "QR 결제"
//   dart run bin/ko_read.dart --no-caps "QR 결제"
//
// 문장을 주지 않으면 키보드로 한 줄씩 받습니다(끝내려면 Ctrl+C).
import 'dart:convert';
import 'dart:io';

import 'package:ko_text/ko_text.dart';

void main(List<String> args) {
  final texts = <String>[];
  final dict = <String>[defaultReadingDict];
  var caps = true;
  for (var i = 0; i < args.length; i++) {
    final a = args[i];
    if (a == '--dict' && i + 1 < args.length) {
      dict.add(args[++i]);
    } else if (a == '--no-caps') {
      caps = false;
    } else if (a == '--file' && i + 1 < args.length) {
      texts.addAll(File(args[++i])
          .readAsLinesSync(encoding: utf8)
          .where((l) => l.trim().isNotEmpty));
    } else if (a == '-h' || a == '--help') {
      stdout.writeln('사용법: dart run bin/ko_read.dart [--dict "단어=읽는 법"] [--no-caps] [--file 파일] "문장" ...');
      return;
    } else {
      texts.add(a);
    }
  }
  String show(String t) => unmarkPauses(
      normalize(markPauses(t), dict: dict.join('\n'), spellCaps: caps));

  if (texts.isNotEmpty) {
    for (final t in texts) {
      stdout.writeln('원문:  $t');
      stdout.writeln('읽기:  ${show(t)}');
      stdout.writeln();
    }
    return;
  }
  stdout.writeln('문장을 입력하고 Enter를 누르세요. 끝내려면 Ctrl+C.');
  while (true) {
    final line = stdin.readLineSync();
    if (line == null) break;
    if (line.trim().isEmpty) continue;
    stdout.writeln('읽기:  ${show(line)}');
  }
}
