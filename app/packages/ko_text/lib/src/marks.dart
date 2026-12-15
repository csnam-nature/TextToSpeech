/// 쉼 표시: 글 속의 [쉼]·[긴 쉼]을 엔진이 알아보는 기호로 바꿉니다.
///
/// 웹(web/index.html)의 marks()·unmark()·strip()과 같은 기호(U+E000, U+E001)를
/// 씁니다. 정규화를 거친 뒤 엔진마다 다르게 바꿉니다(기기 음성은 띄어쓰기로,
/// Azure는 break 태그로, Gemini는 쉼표·말줄임표로).
library;

/// [쉼] 자리 기호.
const String pauseMark = '';

/// [긴 쉼] 자리 기호.
const String longPauseMark = '';

/// [쉼]·[긴 쉼]을 기호로.
String markPauses(String t) => t
    .replaceAll(RegExp(r'\[\s*긴\s*쉼\s*\]'), longPauseMark)
    .replaceAll(RegExp(r'\[\s*쉼\s*\]'), pauseMark);

/// 기호를 다시 [쉼]·[긴 쉼]으로(읽는 대로 보기 화면용).
String unmarkPauses(String t) => t
    .replaceAll(pauseMark, '[쉼]')
    .replaceAll(longPauseMark, '[긴 쉼]');

/// 기호를 지웁니다(기기 음성용).
String stripPauses(String t) => t
    .replaceAll(RegExp('[$pauseMark$longPauseMark]'), ' ')
    .replaceAll(RegExp(r' {2,}'), ' ');
