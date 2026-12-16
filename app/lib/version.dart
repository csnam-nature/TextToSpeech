/// 앱 버전. pubspec.yaml의 version과 같아야 합니다(시험이 확인함).
///
/// 사내에 새 설치 파일을 나눠 줄 때마다 두 곳의 뒤 숫자(+7)를 1씩 올려 주세요.
/// 숫자가 커야 휴대폰이 "업데이트"로 받아들입니다.
const appVersion = '0.7.0+7';

/// 화면에 보일 버전: 0.7.0 (7)
String get appVersionLabel {
  final p = appVersion.split('+');
  return p.length == 2 ? '${p[0]} (${p[1]})' : appVersion;
}
