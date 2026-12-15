/// 읽는 글(숫자·사전을 바꾼 글)의 글자 위치를 원문 위치로 옮기는 표.
///
/// 원문과 읽는 글에서 같은 글자를 순서대로 최대한 많이 짝지은 뒤(LCS),
/// 짝이 없는 부분은 원문의 같은 틈으로 보냅니다. 예를 들어
/// `15,000원` → `만 오천 원`이면 `만 오천 `은 원문 `15,000`으로 옮겨집니다.
class OffsetMap {
  OffsetMap._(this._starts, this._ends, this.originalLength);

  /// [original]과 [reading]을 비교해 표를 만듭니다.
  factory OffsetMap.build(String original, String reading) {
    final a = original;
    final b = reading;
    final n = a.length;
    final m = b.length;
    // dp[i][j]: a[i..], b[j..]의 공통 글자 수.
    final dp = List.generate(n + 1, (_) => List<int>.filled(m + 1, 0));
    for (var i = n - 1; i >= 0; i--) {
      for (var j = m - 1; j >= 0; j--) {
        dp[i][j] = a.codeUnitAt(i) == b.codeUnitAt(j)
            ? dp[i + 1][j + 1] + 1
            : (dp[i + 1][j] >= dp[i][j + 1] ? dp[i + 1][j] : dp[i][j + 1]);
      }
    }
    final pairs = <(int, int)>[];
    var i = 0, j = 0;
    while (i < n && j < m) {
      if (a.codeUnitAt(i) == b.codeUnitAt(j) &&
          dp[i][j] == dp[i + 1][j + 1] + 1) {
        pairs.add((i, j));
        i++;
        j++;
      } else if (dp[i + 1][j] >= dp[i][j + 1]) {
        i++;
      } else {
        j++;
      }
    }
    final starts = List<int>.filled(m, 0);
    final ends = List<int>.filled(m, 0);
    var prevA = -1, prevB = -1;
    void gap(int nextA, int nextB) {
      // b의 (prevB, nextB) 사이 글자들은 a의 (prevA, nextA) 사이로.
      for (var k = prevB + 1; k < nextB; k++) {
        starts[k] = prevA + 1;
        ends[k] = nextA;
      }
    }

    for (final (pa, pb) in pairs) {
      gap(pa, pb);
      starts[pb] = pa;
      ends[pb] = pa + 1;
      prevA = pa;
      prevB = pb;
    }
    gap(n, m);
    return OffsetMap._(starts, ends, n);
  }

  final List<int> _starts;
  final List<int> _ends;

  /// 원문 길이.
  final int originalLength;

  /// 읽는 글의 [start, end) 범위를 원문 범위로 옮깁니다.
  (int, int) map(int start, int end) {
    final m = _starts.length;
    if (m == 0) return (0, 0);
    final s = start.clamp(0, m - 1);
    final e = end.clamp(s + 1, m);
    var lo = originalLength, hi = 0;
    for (var k = s; k < e; k++) {
      if (_starts[k] < lo) lo = _starts[k];
      if (_ends[k] > hi) hi = _ends[k];
    }
    if (hi < lo) hi = lo;
    return (lo, hi);
  }
}
