import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../settings/app_settings.dart';

/// 키 만드는 법 도움말. 단계가 다섯 개 안팎이라 별도 화면 대신 팝업으로 보여 줍니다.
/// 내용은 저장소 첫 화면 README의 "키 만들기"와 같습니다.
class KeyHelp {
  const KeyHelp({
    required this.title,
    required this.url,
    required this.steps,
    required this.notes,
  });

  final String title;

  /// 키를 만드는 곳. 눌러서 복사하고 브라우저에 붙여 넣습니다.
  final String url;
  final List<String> steps;
  final List<String> notes;

  static const azure = KeyHelp(
    title: 'Azure 키 만드는 법',
    url: 'https://portal.azure.com',
    steps: [
      'Azure 포털에 Microsoft 계정으로 로그인해요. 처음이면 Azure 가입이 '
          '필요하고, 가입할 때 본인 확인용 카드 정보를 물을 수 있어요.',
      '리소스 만들기에서 "Speech"(음성 서비스)를 찾아 만들어요.',
      '지역은 Korea Central, 가격 책정 계층은 Free F0을 골라요. '
          'F0은 한 달 50만 자까지 무료예요.',
      '만든 리소스의 "키 및 엔드포인트"에서 키 1과 위치/지역'
          '(예: koreacentral)을 복사해요.',
      '이 화면의 지역과 Azure 키 칸에 넣고 연결 확인을 눌러요. '
          '한국어 목소리 목록을 불러오면 끝이에요.',
    ],
    notes: [
      '키를 받아서 쓰신다면 받은 키와 지역만 넣으면 돼요.',
      '키가 남에게 알려졌다면 "키 및 엔드포인트"에서 키 다시 생성을 누르세요. '
          '이전 키는 바로 못 쓰게 돼요.',
    ],
  );

  static const gemini = KeyHelp(
    title: 'Gemini 키 만드는 법',
    url: 'https://aistudio.google.com/apikey',
    steps: [
      'Google AI Studio의 API 키 화면에 Google 계정으로 로그인해요.',
      'Create API key(API 키 만들기)를 눌러요. 프로젝트를 고르라고 하면 '
          '있는 프로젝트를 고르거나 새로 만들어요.',
      '만든 키 옆 Add restrictions에서 Restrict to Gemini API only를 고르면 '
          '이 키로 다른 서비스를 못 써서 더 안전해요.',
      '키를 복사해 이 화면의 Gemini API 키 칸에 붙여 넣고 연결 확인을 눌러요. '
          '"연결됐어요"가 나오면 끝이에요.',
    ],
    notes: [
      '키를 받아서 쓰신다면 받은 키만 넣으면 돼요.',
      '무료 사용량은 모델마다 달라요. 키가 남에게 알려졌다면 AI Studio에서 '
          '그 키를 지우고 새로 만드세요.',
    ],
  );

  static KeyHelp of(EngineKind kind) =>
      kind == EngineKind.azure ? azure : gemini;
}

/// 키 만드는 법 팝업을 엽니다.
Future<void> showKeyHelp(BuildContext context, EngineKind kind) {
  final help = KeyHelp.of(kind);
  return showDialog<void>(
    context: context,
    builder: (ctx) => _KeyHelpDialog(help: help),
  );
}

class _KeyHelpDialog extends StatelessWidget {
  const _KeyHelpDialog({required this.help});

  final KeyHelp help;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final small = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return AlertDialog(
      key: const Key('keyHelpDialog'),
      title: Text(help.title),
      scrollable: true,
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('키를 만드는 곳', style: small),
          const SizedBox(height: 4),
          Row(
            children: [
              Expanded(
                child: SelectableText(
                  help.url,
                  key: const Key('keyHelpUrl'),
                  style: TextStyle(color: theme.colorScheme.primary),
                ),
              ),
              IconButton(
                key: const Key('copyKeyHelpUrl'),
                tooltip: '주소 복사',
                icon: const Icon(Icons.copy),
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: help.url));
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('주소를 복사했어요. 브라우저 주소창에 붙여 넣으세요.'),
                    ),
                  );
                },
              ),
            ],
          ),
          const SizedBox(height: 12),
          for (var i = 0; i < help.steps.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 24,
                    child: Text(
                      '${i + 1}.',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                  Expanded(child: Text(help.steps[i])),
                ],
              ),
            ),
          const SizedBox(height: 4),
          for (final n in help.notes)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(n, style: small),
            ),
          Text('키는 이 휴대폰의 보안 저장소에만 저장돼요.', style: small),
        ],
      ),
      actions: [
        TextButton(
          key: const Key('closeKeyHelp'),
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('닫기'),
        ),
      ],
    );
  }
}
