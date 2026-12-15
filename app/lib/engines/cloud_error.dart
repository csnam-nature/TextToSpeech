import 'dart:convert';

/// Azure·Gemini 요청이 실패한 이유. [kind]로 안내 글을 고릅니다.
///
/// kind: auth(키), denied(권한), limit(한도), bad(요청 거절), model(모델 없음),
/// empty(음성 없음), voice(목소리 이름), network(연결), http(그 밖의 응답 코드),
/// nokey(키를 넣지 않음).
class CloudError implements Exception {
  const CloudError(this.kind, {this.status = 0, this.detail = ''});

  final String kind;
  final int status;
  final String detail;

  @override
  String toString() =>
      'CloudError($kind, $status${detail.isEmpty ? '' : ', $detail'})';
}

/// 응답 본문을 JSON으로. 깨진 글이면 null.
Object? jsonOf(List<int> bytes) {
  try {
    return jsonDecode(utf8.decode(bytes, allowMalformed: true));
  } catch (_) {
    return null;
  }
}

List<dynamic> jsonList(List<int> bytes) {
  final j = jsonOf(bytes);
  return j is List ? j : const [];
}
