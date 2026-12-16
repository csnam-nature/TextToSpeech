import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../engines/gemini_client.dart';
import '../settings/app_settings.dart';
import 'key_help.dart';

/// Azure·Gemini 키와 설정을 넣는 칸. 키는 휴대폰 보안 저장소에만 저장됩니다.
class CloudFields extends StatefulWidget {
  const CloudFields({super.key, required this.app});

  final AppState app;

  @override
  State<CloudFields> createState() => _CloudFieldsState();
}

class _CloudFieldsState extends State<CloudFields> {
  late final TextEditingController _azRegion;
  late final TextEditingController _azKey;
  late final TextEditingController _gmKey;
  late final TextEditingController _gmCustom;
  bool _showKey = false;

  AppSettings get s => widget.app.settings;

  @override
  void initState() {
    super.initState();
    _azRegion = TextEditingController(text: s.azRegion);
    _azKey = TextEditingController(text: s.azKey);
    _gmKey = TextEditingController(text: s.gmKey);
    _gmCustom = TextEditingController(text: s.gmCustom);
  }

  @override
  void dispose() {
    _azRegion.dispose();
    _azKey.dispose();
    _gmKey.dispose();
    _gmCustom.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final app = widget.app;
    final azure = s.engine == EngineKind.azure;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 12),
        if (azure) ...[
          TextField(
            key: const Key('azRegion'),
            controller: _azRegion,
            decoration: const InputDecoration(
              labelText: '지역',
              helperText: 'Azure 포털의 "키 및 엔드포인트"에 있는 위치(예: koreacentral)',
              border: OutlineInputBorder(),
              isDense: true,
            ),
            autocorrect: false,
            onChanged: (v) => s.azRegion = v,
          ),
          const SizedBox(height: 12),
          _keyField(const Key('azKey'), 'Azure 키', _azKey, (v) => s.azKey = v),
          _helpButton(),
        ] else ...[
          _keyField(
            const Key('gmKey'),
            'Gemini API 키',
            _gmKey,
            (v) => s.gmKey = v,
          ),
          _helpButton(),
          const SizedBox(height: 4),
          _menu<String>(
            key: const Key('gmModel'),
            label: '모델',
            value: s.gmModel,
            items: {for (final m in GeminiClient.models) m.id: m.label},
            onChanged: (v) => s.gmModel = v,
          ),
          const SizedBox(height: 12),
          _menu<String>(
            key: const Key('gmStyle'),
            label: '말투',
            value: s.gmStyle,
            items: {for (final st in GeminiClient.styles) st.id: st.label},
            onChanged: (v) => s.gmStyle = v,
          ),
          if (s.gmStyle == 'custom') ...[
            const SizedBox(height: 12),
            TextField(
              key: const Key('gmCustom'),
              controller: _gmCustom,
              minLines: 2,
              maxLines: 4,
              decoration: const InputDecoration(
                labelText: '말투 직접 입력',
                hintText: '예: 차분하고 또박또박, 천천히 읽어 주세요.',
                border: OutlineInputBorder(),
              ),
              onChanged: (v) => s.gmCustom = v,
            ),
          ],
        ],
        const SizedBox(height: 8),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 4,
          children: [
            FilledButton.tonalIcon(
              key: const Key('connect'),
              onPressed: app.connecting ? null : app.connect,
              icon: app.connecting
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.wifi_tethering),
              label: Text(app.connecting ? '확인 중…' : '연결 확인'),
            ),
            TextButton(
              key: const Key('clearKey'),
              onPressed: () {
                if (azure) {
                  _azKey.clear();
                  s.azKey = '';
                } else {
                  _gmKey.clear();
                  s.gmKey = '';
                }
              },
              child: const Text('키 지우기'),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          '키는 이 휴대폰의 보안 저장소에만 저장되고, 음성을 받을 때만 '
          '${azure ? 'Azure' : 'Google'}로 보내져요.',
          style: Theme.of(context).textTheme.bodySmall
              ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
      ],
    );
  }

  Widget _helpButton() => Align(
    alignment: AlignmentDirectional.centerStart,
    child: TextButton.icon(
      key: const Key('keyHelp'),
      onPressed: () => showKeyHelp(context, s.engine),
      icon: const Icon(Icons.help_outline),
      label: const Text('키 만드는 법'),
    ),
  );

  Widget _keyField(
    Key key,
    String label,
    TextEditingController c,
    ValueChanged<String> onChanged,
  ) => TextField(
    key: key,
    controller: c,
    obscureText: !_showKey,
    autocorrect: false,
    enableSuggestions: false,
    decoration: InputDecoration(
      labelText: label,
      border: const OutlineInputBorder(),
      isDense: true,
      suffixIcon: IconButton(
        tooltip: _showKey ? '키 가리기' : '키 보기',
        icon: Icon(_showKey ? Icons.visibility_off : Icons.visibility),
        onPressed: () => setState(() => _showKey = !_showKey),
      ),
    ),
    onChanged: onChanged,
  );

  Widget _menu<T>({
    required Key key,
    required String label,
    required T value,
    required Map<T, String> items,
    required ValueChanged<T> onChanged,
  }) => InputDecorator(
    decoration: InputDecoration(
      labelText: label,
      border: const OutlineInputBorder(),
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
    ),
    child: DropdownButtonHideUnderline(
      child: DropdownButton<T>(
        key: key,
        isExpanded: true,
        value: value,
        items: [
          for (final e in items.entries)
            DropdownMenuItem<T>(
              value: e.key,
              child: Text(e.value, overflow: TextOverflow.ellipsis),
            ),
        ],
        onChanged: (v) {
          if (v != null) onChanged(v);
        },
      ),
    ),
  );
}
