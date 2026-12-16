import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../engines/speech_engine.dart';
import '../settings/app_settings.dart';
import '../settings/voices.dart';
import 'cloud_fields.dart';
import 'dictionary_page.dart';
import 'log_page.dart';
import '../version.dart';

/// 설정 화면 내용. 휴대폰에서는 따로 열리는 화면, 태블릿에서는 옆 칸이나 서랍에 들어갑니다.
class SettingsPanel extends StatelessWidget {
  const SettingsPanel({super.key, required this.app});

  final AppState app;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) => _build(context),
    );
  }

  Widget _build(BuildContext context) {
    final s = app.settings;
    final theme = Theme.of(context);
    final choice = app.voiceChoice;
    final small = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final noPitch = s.engine == EngineKind.gemini;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        _title(context, '읽기 엔진'),
        SegmentedButton<EngineKind>(
          key: const Key('engine'),
          segments: const [
            ButtonSegment(value: EngineKind.device, label: Text('기기 음성')),
            ButtonSegment(value: EngineKind.azure, label: Text('Azure')),
            ButtonSegment(value: EngineKind.gemini, label: Text('Gemini')),
          ],
          selected: {s.engine},
          showSelectedIcon: false,
          onSelectionChanged: (v) => s.engine = v.first,
        ),
        if (app.isCloud)
          CloudFields(key: ValueKey(s.engine), app: app)
        else ...[
          const SizedBox(height: 4),
          Text('휴대폰에 있는 목소리로 읽어요. 인터넷 없이도 돼요.', style: small),
        ],
        if (app.connectNote != null) ...[
          const SizedBox(height: 8),
          _noteBox(context, app.connectNote!, const Key('connectNote')),
        ],
        if (app.engineNote != null) ...[
          const SizedBox(height: 8),
          _noteBox(context, app.engineNote!, const Key('engineNote')),
        ],
        const SizedBox(height: 20),
        _title(context, '목소리'),
        SegmentedButton<String>(
          key: const Key('gender'),
          segments: [
            ButtonSegment(
              value: 'F',
              label: Text('여성 · ${VoiceChoice.countLabel(app.voices, 'F')}'),
            ),
            ButtonSegment(
              value: 'M',
              label: Text('남성 · ${VoiceChoice.countLabel(app.voices, 'M')}'),
            ),
          ],
          selected: {s.gender},
          showSelectedIcon: false,
          onSelectionChanged: (v) => s.gender = v.first,
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(child: _voiceMenu(choice)),
            if (!app.isCloud)
              IconButton(
                key: const Key('reloadVoices'),
                tooltip: '목소리 다시 찾기',
                icon: const Icon(Icons.refresh),
                onPressed: app.loadVoices,
              ),
          ],
        ),
        if (choice.note != null) ...[
          const SizedBox(height: 8),
          _noteBox(
            context,
            Note(choice.note!, warn: choice.warn),
            const Key('voiceNote'),
          ),
        ],
        const SizedBox(height: 16),
        _slider(
          key: 'rate',
          label: '속도',
          value: s.rate,
          text: AppSettings.rateLabel(s.rate),
          min: AppSettings.minRate,
          max: AppSettings.maxRate,
          onChanged: (v) => s.rate = v,
        ),
        _slider(
          key: 'pitch',
          label: '음높이',
          value: s.pitch,
          text: noPitch ? 'Gemini는 조절 안 됨' : AppSettings.pitchLabel(s.pitch),
          min: AppSettings.minPitch,
          max: AppSettings.maxPitch,
          onChanged: noPitch ? null : (v) => s.pitch = v,
        ),
        _slider(
          key: 'gap',
          label: '문장 사이 쉼',
          value: s.gap,
          text: AppSettings.gapLabel(s.gap),
          min: 0,
          max: AppSettings.maxGap,
          onChanged: (v) => s.gap = v,
        ),
        Text('문장 안에서는 [쉼], [긴 쉼]이라고 적으면 쉬어요.', style: small),
        const SizedBox(height: 12),
        const Divider(),
        SwitchListTile(
          key: const Key('normalize'),
          contentPadding: EdgeInsets.zero,
          title: const Text('숫자·날짜·금액·단위를 자연스럽게 읽기'),
          subtitle: const Text('예: 15,000원 → 만 오천 원, 14:30 → 오후 두 시 삼십 분'),
          value: s.normalize,
          onChanged: (v) => s.normalize = v,
        ),
        ListTile(
          key: const Key('openDictionary'),
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.menu_book_outlined),
          title: const Text('읽기 사전'),
          subtitle: Text('${dictEntries(s.dict).length}개 낱말을 바꿔 읽어요'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => DictionaryPage(settings: s),
            ),
          ),
        ),
        const Divider(),
        const SizedBox(height: 8),
        _title(context, '화면'),
        Text('화면 색', style: small),
        const SizedBox(height: 4),
        _chips<String>(
          key: 'theme',
          values: AppSettings.themes,
          selected: s.theme,
          label: (v) => switch (v) {
            'light' => '밝게',
            'dark' => '어둡게',
            _ => '휴대폰 설정 따름',
          },
          onSelected: (v) => s.theme = v,
        ),
        const SizedBox(height: 12),
        Text('글자 크기', style: small),
        const SizedBox(height: 4),
        _chips<double>(
          key: 'textSize',
          values: AppSettings.textSizes,
          selected: s.textSize,
          label: AppSettings.textSizeLabel,
          onSelected: (v) => s.textSize = v,
        ),
        const SizedBox(height: 4),
        Text('휴대폰의 글자 크기 설정 위에 더 키워요.', style: small),
        const SizedBox(height: 8),
        const Divider(),
        ListTile(
          key: const Key('openLog'),
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.receipt_long_outlined),
          title: const Text('기록 보기'),
          subtitle: const Text('문제를 알릴 때 복사해서 보내 주세요'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) =>
                  LogPage(reader: app.reader, header: app.reportHeader),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          '문장 읽어 주기 버전 $appVersionLabel',
          key: const Key('version'),
          style: small,
        ),
      ],
    );
  }

  Widget _chips<T>({
    required String key,
    required List<T> values,
    required T selected,
    required String Function(T) label,
    required ValueChanged<T> onSelected,
  }) {
    return Wrap(
      key: Key(key),
      spacing: 8,
      runSpacing: 4,
      children: [
        for (final v in values)
          ChoiceChip(
            key: Key('$key-$v'),
            label: Text(label(v)),
            selected: v == selected,
            showCheckmark: false,
            onSelected: (_) => onSelected(v),
          ),
      ],
    );
  }

  Widget _noteBox(BuildContext context, Note note, Key key) {
    final c = Theme.of(context).colorScheme;
    return Container(
      key: key,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: note.warn ? c.errorContainer : c.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        note.text,
        style: TextStyle(
          color: note.warn ? c.onErrorContainer : c.onSurfaceVariant,
        ),
      ),
    );
  }

  Widget _title(BuildContext context, String t) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(t, style: Theme.of(context).textTheme.titleMedium),
  );

  Widget _voiceMenu(VoiceChoice choice) {
    if (app.voices.isEmpty) {
      return const InputDecorator(
        decoration: InputDecoration(
          border: OutlineInputBorder(),
          isDense: true,
        ),
        child: Text('기기 기본 목소리'),
      );
    }
    final word = choice.gender == 'M' ? '남성' : '여성';
    DropdownMenuItem<String> header(String t) => DropdownMenuItem<String>(
      enabled: false,
      value: '#$t',
      child: Text(t, style: const TextStyle(fontWeight: FontWeight.bold)),
    );
    DropdownMenuItem<String> item(VoiceInfo v) => DropdownMenuItem<String>(
      value: v.name,
      child: Text(v.label, overflow: TextOverflow.ellipsis),
    );
    Widget shown(VoiceInfo v) => Align(
      alignment: Alignment.centerLeft,
      child: Text(v.label, overflow: TextOverflow.ellipsis),
    );
    return InputDecorator(
      decoration: const InputDecoration(
        border: OutlineInputBorder(),
        isDense: true,
        contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          key: const Key('voice'),
          isExpanded: true,
          value: choice.voice?.name,
          items: [
            if (choice.own.isNotEmpty) header('$word 목소리'),
            for (final v in choice.own) item(v),
            if (choice.rest.isNotEmpty) header('다른 목소리'),
            for (final v in choice.rest) item(v),
          ],
          selectedItemBuilder: (_) => [
            if (choice.own.isNotEmpty) const SizedBox.shrink(),
            for (final v in choice.own) shown(v),
            if (choice.rest.isNotEmpty) const SizedBox.shrink(),
            for (final v in choice.rest) shown(v),
          ],
          onChanged: (name) {
            if (name == null || name.startsWith('#')) return;
            app.settings.setVoiceFor(app.settings.gender, name);
          },
        ),
      ),
    );
  }

  Widget _slider({
    required String key,
    required String label,
    required double value,
    required String text,
    required double min,
    required double max,
    required ValueChanged<double>? onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Text(label),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                text,
                key: Key('$key-value'),
                textAlign: TextAlign.end,
              ),
            ),
          ],
        ),
        Slider(
          key: Key(key),
          value: value.clamp(min, max),
          min: min,
          max: max,
          divisions: ((max - min) * 10).round(),
          label: text,
          onChanged: onChanged,
        ),
      ],
    );
  }
}

/// 사전 글에서 올바른 줄만 순서대로 꺼냅니다.
List<(String, String)> dictEntries(String text) {
  final out = <(String, String)>[];
  for (final line in text.split('\n')) {
    final i = line.indexOf('=');
    if (i < 1) continue;
    final k = line.substring(0, i).trim();
    if (k.isEmpty) continue;
    out.add((k, line.substring(i + 1).trim()));
  }
  return out;
}
