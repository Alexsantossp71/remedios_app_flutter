import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../data/medicine_data.dart';
import '../models/medicine.dart';
import '../models/treatment.dart';
import '../models/treatment_draft.dart';
import '../services/dose_schedule_presets.dart';
import '../services/prescription_reader_service.dart';

/// Conferência do que o OCR leu na receita, antes de salvar qualquer coisa.
///
/// Preencher não é salvar: cada medicamento vem com nome e dosagem editáveis,
/// horários em chips (um toque marca, outro desmarca) e uma caixa para
/// excluir o que o parser inventou. O catálogo da ANVISA dá o veredicto de
/// reconhecimento — ✓ no catálogo segue marcado; itens não encontrados
/// começam desmarcados e avisados, porque virar tratamento é decisão do
/// usuário. "Continuar" devolve um [PrescriptionReviewOutcome] — os rascunhos
/// por medicamento e o médico que assinou (quando o usuário confirmar
/// registrá-lo); o formulário de tratamento continua sendo a última palavra.
class PrescriptionReviewScreen extends StatefulWidget {
  const PrescriptionReviewScreen({
    super.key,
    required this.result,
    this.catalogFuture,
    this.nowProvider,
  });

  final PrescriptionReadResult result;

  /// Sobrescrita para testes: sem ela, o catálogo real (25 mil itens) é lido
  /// do asset via [MedicineData.load].
  final Future<List<Medicine>>? catalogFuture;

  /// Relógio injetável (padrão: DateTime.now). Medicamento sem horários
  /// lidos da receita ancora a 1ª dose no agora — início do tratamento —
  /// e não num 08:00 retroativo fixo (avaliação de 25/12/2026).
  final DateTime Function()? nowProvider;

  @override
  State<PrescriptionReviewScreen> createState() =>
      _PrescriptionReviewScreenState();
}

/// O que a conferência devolve ao chamador: os rascunhos de tratamento por
/// medicamento selecionado e o médico que receitou (nome + CRM conferidos
/// pelo usuário) — nulo quando não havia médico na leitura ou o usuário
/// optou por não registrá-lo.
class PrescriptionReviewOutcome {
  const PrescriptionReviewOutcome({required this.drafts, this.medico});

  final List<TreatmentDraft> drafts;

  /// Médico confirmado para registro: vai para o catálogo e para o registro
  /// de "quem receitou" de cada tratamento salvo nesta receita.
  final PrescriptionDoctor? medico;
}

/// Os campos do médico lido, editáveis na conferência.
class _EditableDoctor {
  _EditableDoctor(PrescriptionDoctor original)
    : name = TextEditingController(text: original.nome),
      crm = TextEditingController(text: original.crm),
      uf = TextEditingController(text: original.uf),
      include = true;

  final TextEditingController name;
  final TextEditingController crm;
  final TextEditingController uf;

  /// Marcado por padrão: se a leitura identificou quem assinou, registrar
  /// é o caminho fácil — desmarcar é a exceção, um toque.
  bool include;

  void dispose() {
    name.dispose();
    crm.dispose();
    uf.dispose();
  }

  PrescriptionDoctor toDoctor() => PrescriptionDoctor(
    nome: name.text.trim(),
    crm: crm.text.trim().replaceAll(RegExp(r'\D'), ''),
    uf: uf.text.trim().toUpperCase(),
  );
}

class _EditableMed {
  _EditableMed(this.original, {DoseTime? firstDoseDefault})
    : name = TextEditingController(text: original.nome),
      dosage = TextEditingController(text: original.dosagem),
      presentation = original.apresentacao,
      times = original.suggestedDoseTimes.isEmpty
          ? <DoseTime>[firstDoseDefault ?? const DoseTime(hour: 8, minute: 0)]
          : original.suggestedDoseTimes.toList(),
      frequency =
          original.vezesPorSemana != null || original.diasDaSemana.isNotEmpty
          ? TreatmentFrequency.weekly
          : original.diasAlternados
          ? TreatmentFrequency.everyOtherDay
          : null;

  final PrescriptionMedication original;
  final TextEditingController name;
  final TextEditingController dosage;

  /// Nasce com o que o parser achou e pode ganhar apresentação do catálogo.
  String presentation;
  final List<DoseTime> times;
  bool selected = true;

  /// Melhor entrada do catálogo para o nome atual — cache da conferência.
  /// Nula = fora do catálogo ANVISA (ou catálogo não carregado).
  Medicine? catalogHit;

  /// Frequência lida da receita ("dia sim, dia não", "1x por semana");
  /// nula = nada dito.
  TreatmentFrequency? frequency;

  void dispose() {
    name.dispose();
    dosage.dispose();
  }

  bool get hasName => name.text.trim().isNotEmpty;

  TreatmentDraft toDraft(DateTime today) {
    final isWeekly = frequency == TreatmentFrequency.weekly;
    return TreatmentDraft(
      name: name.text.trim(),
      dosage: dosage.text.trim(),
      presentation: presentation,
      instructions: original.observacao.trim(),
      doseTimes: List.unmodifiable(times),
      endDate: original.duracaoDias == null
          ? null
          : today.add(Duration(days: original.duracaoDias!)),
      frequency: frequency,
      weekdays: isWeekly ? original.diasDaSemana : const [],
    );
  }
}

class _PrescriptionReviewScreenState extends State<PrescriptionReviewScreen> {
  late final List<_EditableMed> _meds;

  /// Médico lido da receita, quando houver — editável e com opção de não
  /// registrar (o usuário decide; nada é salvo sem conferência).
  _EditableDoctor? _doctor;

  /// Catálogo carregado uma vez; vazio/nulo = sem veredicto (fail-open:
  /// tudo marcado, sem badge — nunca desmarcar por falta de dados).
  List<Medicine>? _catalog;

  @override
  void initState() {
    super.initState();
    // Âncora da 1ª dose quando a receita não trouxer horários: o agora
    // (início do tratamento), não um 08:00 fixo.
    final now = widget.nowProvider?.call() ?? DateTime.now();
    final firstDoseDefault = DoseTime(hour: now.hour, minute: now.minute);
    _meds = widget.result.medicamentos
        .map((med) => _EditableMed(med, firstDoseDefault: firstDoseDefault))
        .toList();
    if (widget.result.medico?.hasAnything ?? false) {
      _doctor = _EditableDoctor(widget.result.medico!);
    }
    _loadCatalog();
  }

  Future<void> _loadCatalog() async {
    List<Medicine> catalog;
    try {
      catalog = await (widget.catalogFuture ?? MedicineData.load());
    } catch (_) {
      return; // catálogo indisponível: sem veredicto, nada muda.
    }
    if (!mounted) return;
    setState(() {
      _catalog = catalog;
      if (catalog.isEmpty) return;
      for (final med in _meds) {
        med.catalogHit = MedicineData.bestMatch(catalog, med.name.text);
        // Fora do catálogo começa desmarcado: o caminho fácil é o que a
        // ANVISA reconhece; o resto vira tratamento por decisão explícita.
        if (med.catalogHit == null) med.selected = false;
      }
    });
  }

  /// Nome editado → veredicto novo (badge e sugestão acompanham o texto).
  void _refreshCatalogHit(_EditableMed med) {
    final catalog = _catalog;
    if (catalog == null || catalog.isEmpty) return;
    med.catalogHit = MedicineData.bestMatch(catalog, med.name.text);
  }

  @override
  void dispose() {
    for (final med in _meds) {
      med.dispose();
    }
    _doctor?.dispose();
    super.dispose();
  }

  /// Médico confirmado para registro — nulo quando não havia médico, o
  /// usuário desmarcou ou apagou tudo que foi lido.
  PrescriptionDoctor? get _confirmedDoctor {
    final doctor = _doctor;
    if (doctor == null || !doctor.include) return null;
    final confirmed = doctor.toDoctor();
    return confirmed.hasAnything ? confirmed : null;
  }

  bool _hasTime(_EditableMed med, DoseTime time) => med.times.any(
    (item) => item.minutesSinceMidnight == time.minutesSinceMidnight,
  );

  void _toggleTime(_EditableMed med, DoseTime time) {
    setState(() {
      if (_hasTime(med, time)) {
        if (med.times.length > 1) {
          med.times.removeWhere(
            (item) => item.minutesSinceMidnight == time.minutesSinceMidnight,
          );
        }
        return;
      }
      med.times.add(time);
      med.times.sort(
        (first, second) =>
            first.minutesSinceMidnight.compareTo(second.minutesSinceMidnight),
      );
    });
  }

  Future<void> _addTime(_EditableMed med) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 8, minute: 0),
    );
    if (picked == null) return;
    _toggleTime(med, DoseTime(hour: picked.hour, minute: picked.minute));
  }

  TimeOfDay _firstDoseTime(_EditableMed med) => med.times.isEmpty
      ? TimeOfDay.now()
      : TimeOfDay(hour: med.times.first.hour, minute: med.times.first.minute);

  /// "A cada Xh" na conferência, igual ao formulário: pergunta a 1ª toma e
  /// gera o dia inteiro de uma vez. A convenção médica ancora na primeira
  /// dose (1ª às 22:00 → 22:00, 06:00 e 14:00), não no relógio. A frequência
  /// (dia sim, dia não) é outro eixo e não é mexida aqui.
  Future<void> _applyInterval(_EditableMed med, int intervalHours) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _firstDoseTime(med),
      helpText: 'Horário da primeira dose',
    );
    if (picked == null) return;
    setState(() {
      med.times
        ..clear()
        ..addAll(
          DoseSchedulePresets.everyIntervalHours(
            firstDose: DoseTime(hour: picked.hour, minute: picked.minute),
            intervalHours: intervalHours,
          ),
        );
    });
  }

  /// "3x ao dia" sem intervalo: distribui as tomas igualmente, ancoradas na
  /// 1ª dose — o par do "a cada Xh" para o que a receita diz em vezes.
  Future<void> _applyTimesPerDay(_EditableMed med, int timesPerDay) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _firstDoseTime(med),
      helpText: 'Horário da primeira dose',
    );
    if (picked == null) return;
    setState(() {
      med.times
        ..clear()
        ..addAll(
          DoseSchedulePresets.everyTimesPerDay(
            firstDose: DoseTime(hour: picked.hour, minute: picked.minute),
            timesPerDay: timesPerDay,
          ),
        );
    });
  }

  /// Chips geradores: os de rotina do formulário (8/12/24h) mais o intervalo
  /// que a receita trouxe, quando não está entre eles. É o atalho que
  /// faltava para posologias do tipo "de 6 em 6 horas": um toque substitui a
  /// montagem manual de cada horário.
  List<int> _intervalChips(_EditableMed med) {
    final intervals = <int>[8, 12, 24];
    final prescriptionInterval = med.original.intervaloHoras;
    if (prescriptionInterval != null &&
        !intervals.contains(prescriptionInterval)) {
      intervals.add(prescriptionInterval);
      intervals.sort();
    }
    return intervals;
  }

  List<TreatmentDraft> _buildDrafts() {
    final today = DateTime.now();
    return [
      for (final med in _meds)
        if (med.selected && med.hasName) med.toDraft(today),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final unknownCount = _catalog != null && _catalog!.isNotEmpty
        ? _meds.where((med) => med.catalogHit == null).length
        : 0;
    return Scaffold(
      appBar: AppBar(title: const Text('Conferir receita')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          Text(
            '${_meds.length} medicamentos lidos da receita. '
            'Confira o nome, a dosagem e os horários antes de continuar.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          if (unknownCount > 0) ...[
            const SizedBox(height: 4),
            Text(
              '$unknownCount item(ns) não estão no catálogo da ANVISA e '
              'começam desmarcados — confira o nome e marque os que forem '
              'medicamentos.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
          const SizedBox(height: 12),
          if (_doctor != null) _doctorCard(_doctor!, theme),
          for (final med in _meds) _medCard(med, theme),
          ExpansionTile(
            title: const Text('Texto lido da receita'),
            childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: SelectableText(
                  widget.result.rawText.trim().isEmpty
                      ? '(nenhum texto reconhecido)'
                      : widget.result.rawText.trim(),
                  style: theme.textTheme.bodySmall,
                ),
              ),
            ],
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: FilledButton.icon(
            onPressed: () => Navigator.of(context).pop(
              PrescriptionReviewOutcome(
                drafts: _buildDrafts(),
                medico: _confirmedDoctor,
              ),
            ),
            icon: const Icon(Icons.check),
            label: Text('Continuar com ${_buildDrafts().length} tratamento(s)'),
          ),
        ),
      ),
    );
  }

  /// Card do médico lido da receita: checkbox para registrar (marcado por
  /// padrão) + nome/CRM/UF editáveis. A conferência é a última palavra —
  /// nada entra no catálogo nem no registro do tratamento sem o usuário.
  Widget _doctorCard(_EditableDoctor doctor, ThemeData theme) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Checkbox(
                  value: doctor.include,
                  onChanged: (value) =>
                      setState(() => doctor.include = value ?? false),
                ),
                Expanded(
                  child: Text(
                    'Registrar quem receitou',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
            TextFormField(
              controller: doctor.name,
              decoration: const InputDecoration(
                labelText: 'Médico que receitou',
              ),
              textCapitalization: TextCapitalization.words,
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  flex: 3,
                  child: TextFormField(
                    controller: doctor.crm,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: const InputDecoration(
                      labelText: 'CRM (opcional)',
                      hintText: '123456',
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 2,
                  child: TextFormField(
                    controller: doctor.uf,
                    textCapitalization: TextCapitalization.characters,
                    maxLength: 2,
                    decoration: const InputDecoration(
                      labelText: 'UF',
                      hintText: 'SP',
                      counterText: '',
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'Vai para o catálogo de médicos e para o registro '
              '"quem receitou e em que dia" de cada tratamento salvo aqui.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Casamento do nome lido com o catálogo ANVISA: corrige grafia de OCR e
  /// completa apresentação/dosagem vazias com um toque. Nunca aplica sozinho —
  /// a conferência existe para o usuário decidir.
  Widget _buildCatalogSuggestion(_EditableMed med) {
    final suggestion = med.catalogHit;
    if (suggestion == null || !_hasSomethingToGain(med, suggestion)) {
      return const SizedBox.shrink();
    }
    final details = [
      if (suggestion.presentation.isNotEmpty) suggestion.presentation,
    ].join(' · ');
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Material(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: () => setState(() => _applyCatalogSuggestion(med, suggestion)),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              children: [
                Icon(
                  Icons.inventory_2_outlined,
                  size: 18,
                  color: Theme.of(context).colorScheme.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Catálogo: ${suggestion.name}'
                    '${details.isEmpty ? '' : ' · $details'}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
                Icon(
                  Icons.touch_app_outlined,
                  size: 16,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Só há o que ganhar se o catálogo corrige a grafia OU completa campo
  /// vazio — sugerir o que já está certo é ruído na conferência.
  bool _hasSomethingToGain(_EditableMed med, Medicine suggestion) {
    if (!_sameFold(med.name.text, suggestion.name)) return true;
    final catalogDosage = suggestion.dosage.isNotEmpty
        ? suggestion.dosage
        : suggestion.listedDosage;
    if (med.dosage.text.trim().isEmpty && catalogDosage.isNotEmpty) return true;
    if (med.presentation.isEmpty && suggestion.presentation.isNotEmpty) {
      return true;
    }
    return false;
  }

  void _applyCatalogSuggestion(_EditableMed med, Medicine suggestion) {
    if (!_sameFold(med.name.text, suggestion.name)) {
      med.name.text = suggestion.name;
    }
    final catalogDosage = suggestion.dosage.isNotEmpty
        ? suggestion.dosage
        : suggestion.listedDosage;
    if (med.dosage.text.trim().isEmpty && catalogDosage.isNotEmpty) {
      med.dosage.text = catalogDosage;
    }
    if (med.presentation.isEmpty && suggestion.presentation.isNotEmpty) {
      med.presentation = suggestion.presentation;
    }
  }

  static bool _sameFold(String first, String second) =>
      normalizeMedicineText(first) == normalizeMedicineText(second);

  /// Veredicto do catálogo logo abaixo do nome: é a resposta direta à
  /// pergunta "isto é um remédio?" — reconhecido segue marcado, desconhecido
  /// começa desmarcado com aviso. Sem catálogo carregado, sem veredicto.
  Widget _buildCatalogStatus(_EditableMed med, ThemeData theme) {
    final catalog = _catalog;
    if (catalog == null || catalog.isEmpty || !med.hasName) {
      return const SizedBox.shrink();
    }
    final known = med.catalogHit != null;
    final color = known ? theme.colorScheme.primary : Colors.amber.shade800;
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        children: [
          Icon(
            known ? Icons.verified : Icons.help_outline,
            size: 16,
            color: color,
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              known
                  ? 'No catálogo da ANVISA'
                  : 'Não encontrei no catálogo da ANVISA — confira o nome',
              style: theme.textTheme.bodySmall?.copyWith(color: color),
            ),
          ),
        ],
      ),
    );
  }

  Widget _medCard(_EditableMed med, ThemeData theme) {
    final original = med.original;
    final badges = <String>[
      if (original.vezesPorSemana != null || original.diasDaSemana.isNotEmpty)
        original.vezesPorSemana != null
            ? '${original.vezesPorSemana}x por semana'
            : 'semanal'
      else if (original.intervaloHoras != null)
        'a cada ${original.intervaloHoras}h'
      else if (original.vezesAoDia != null)
        '${original.vezesAoDia}x ao dia',
      if (original.usoContinuo)
        'uso contínuo'
      else if (original.duracaoDias != null)
        'por ${original.duracaoDias} dias',
      if (original.apresentacao.isNotEmpty) original.apresentacao,
    ];

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Checkbox(
                  value: med.selected,
                  onChanged: (value) =>
                      setState(() => med.selected = value ?? false),
                ),
                Expanded(
                  child: Text(
                    'Lido da receita'
                    '${badges.isEmpty ? '' : ' · ${badges.join(' · ')}'}',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            TextFormField(
              controller: med.name,
              decoration: const InputDecoration(labelText: 'Medicamento'),
              textCapitalization: TextCapitalization.characters,
              onChanged: (_) => setState(() => _refreshCatalogHit(med)),
            ),
            _buildCatalogStatus(med, theme),
            _buildCatalogSuggestion(med),
            const SizedBox(height: 8),
            TextFormField(
              controller: med.dosage,
              decoration: const InputDecoration(
                labelText: 'Dosagem (opcional)',
              ),
            ),
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Horários',
                style: theme.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.centerLeft,
              child: Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  for (final intervalHours in _intervalChips(med))
                    ActionChip(
                      avatar: const Icon(Icons.autorenew, size: 18),
                      tooltip:
                          'Gera o dia inteiro a partir da 1ª dose (troca os '
                          'horários atuais)',
                      label: Text(
                        'A cada ${intervalHours}h'
                        '${intervalHours == med.original.intervaloHoras ? ' (receita)' : ''}',
                      ),
                      onPressed: () => _applyInterval(med, intervalHours),
                    ),
                  if (med.original.intervaloHoras == null &&
                      (med.original.vezesAoDia ?? 0) > 1)
                    ActionChip(
                      avatar: const Icon(Icons.autorenew, size: 18),
                      tooltip:
                          'Distribui as tomas igualmente a partir da 1ª dose',
                      label: Text(
                        'Distribuir ${med.original.vezesAoDia}x ao dia',
                      ),
                      onPressed: () =>
                          _applyTimesPerDay(med, med.original.vezesAoDia!),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 4),
            Align(
              alignment: Alignment.centerLeft,
              child: Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  for (final preset in DoseSchedulePresets.routinePresets)
                    ActionChip(
                      avatar: Icon(
                        _hasTime(med, preset.time) ? Icons.check : Icons.add,
                        size: 18,
                      ),
                      label: Text(preset.label),
                      onPressed: () => _toggleTime(med, preset.time),
                    ),
                  for (final time in med.times)
                    Chip(
                      label: Text(
                        '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}',
                      ),
                      onDeleted: med.times.length > 1
                          ? () => _toggleTime(med, time)
                          : null,
                    ),
                  ActionChip(
                    avatar: const Icon(Icons.schedule, size: 18),
                    label: const Text('Adicionar'),
                    onPressed: () => _addTime(med),
                  ),
                ],
              ),
            ),
            if (original.observacao.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                original.observacao,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
