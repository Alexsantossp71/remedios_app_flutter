import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

import '../core/design/app_tokens.dart';
import '../data/medicine_data.dart';
import '../models/doctor.dart';
import '../models/doctor_draft.dart';
import '../models/medicine.dart';
import '../models/prescription_record.dart';
import '../models/treatment.dart';
import '../models/treatment_draft.dart';
import '../screens/barcode_scan_screen.dart';
import '../services/dose_schedule_presets.dart';
import '../services/prescription_reader_service.dart';
import 'doctor_inline_creator.dart';
import 'stepped_form_sheet.dart';

class TreatmentFormDialog extends StatefulWidget {
  const TreatmentFormDialog({
    super.key,
    this.initialTreatment,
    this.draft,
    this.prescriptionDoctor,
    this.doctorCatalog = const [],
    this.prescriptionHistory = const [],
    this.nowProvider,
  });

  final Treatment? initialTreatment;

  /// Relógio injetável (padrão: DateTime.now). O tratamento NOVO ancora a
  /// 1ª dose no momento em que começa — o "agora" de quem está cadastrando
  /// (avaliação de 25/12/2026: preenchido às 12h, a 1ª dose não pode nascer
  /// às 08h retroativas, muito menos às 00h). Testes fixam o valor para
  /// manter a suíte determinística.
  final DateTime Function()? nowProvider;

  /// Rascunho de leitura automática (receita por OCR): preenche o formulário
  /// de um tratamento NOVO — nunca usado quando [initialTreatment] existe.
  final TreatmentDraft? draft;

  /// Médico lido da receita pelo OCR: pré-preenche "Quem receitou" para o
  /// usuário conferir — preencher não é salvar.
  final PrescriptionDoctor? prescriptionDoctor;

  /// Catálogo de médicos para o seletor "Do catálogo" (o formulário não
  /// acessa provider — o chamador entrega a lista; médicos criados inline
  /// nesta sessão entram via [_extraDoctors]).
  final List<Doctor> doctorCatalog;

  /// Histórico de receitas anteriores do tratamento (só na edição):
  /// quem receitou e em que dia, para ficar à disposição do usuário.
  final List<PrescriptionRecord> prescriptionHistory;

  @override
  State<TreatmentFormDialog> createState() => _TreatmentFormDialogState();
}

class _TreatmentFormDialogState extends State<TreatmentFormDialog> {
  final _nameController = TextEditingController();
  final _dosageController = TextEditingController();
  final _presentationController = TextEditingController();
  final _instructionsController = TextEditingController();
  final _stockController = TextEditingController();
  final _thresholdController = TextEditingController();
  final _prescriberNameController = TextEditingController();
  final _prescriberCrmController = TextEditingController();
  final _prescriberUfController = TextEditingController();
  final List<DoseTime> _doseTimes = [];

  /// "Agora" do cadastro — relógio injetável do widget (ver [TreatmentFormDialog.nowProvider]).
  DateTime get _now => widget.nowProvider?.call() ?? DateTime.now();

  /// Âncora da 1ª dose de um tratamento novo: o momento de início (agora),
  /// nunca um horário fixo retroativo. "A cada Xh" parte daqui.
  DoseTime get _firstDoseDefault {
    final now = _now;
    return DoseTime(hour: now.hour, minute: now.minute);
  }

  late final Future<List<Medicine>> _medicineCatalogFuture;
  String _medicineQuery = '';
  TreatmentFrequency _frequency = TreatmentFrequency.daily;

  /// Dias escolhidos quando a frequência é semanal (DateTime.weekday:
  /// 1 = segunda … 7 = domingo). Sem dia, sem dose — a validação exige um.
  final Set<int> _weekdays = {};
  DateTime _startDate = DateTime.now();
  DateTime? _endDate;

  /// Data da receita ("em que dia") — nasce hoje e o usuário corrige se a
  /// receita for mais antiga. Só é gravada quando há alguém receitando.
  DateTime _prescribedOn = DateTime.now();

  /// Médico selecionado no seletor "Do catálogo" — preenche os campos, que
  /// seguem editáveis; a identidade final é o que o usuário digitar.
  Doctor? _selectedCatalogDoctor;

  /// Médicos criados inline nesta sessão do formulário (banner "Cadastrar
  /// médico") — entram no seletor sem depender do provider: o formulário
  /// não observa DoctorProvider, o chamador entrega o catálogo.
  final List<Doctor> _extraDoctors = [];

  /// Catálogo exibido no seletor: o entregue pelo chamador + quem nasceu
  /// inline aqui. O médico novo já entra selecionado via [_applyInlineDoctor].
  List<Doctor> get _mergedCatalog => [
    ...widget.doctorCatalog,
    ..._extraDoctors,
  ];

  /// Rascunho para o cadastro inline de médico: aproveita o que o usuário
  /// já digitou em "Quem receitou" — nada de redigitar nome e CRM.
  DoctorDraft? get _prescriberDraft {
    final name = _prescriberNameController.text.trim();
    if (name.isEmpty) return null;
    return DoctorDraft(
      name: name,
      crm: _prescriberCrmController.text.trim(),
      crmState: _prescriberUfController.text.trim().toUpperCase(),
    );
  }

  void _applyInlineDoctor(Doctor doctor) {
    setState(() {
      _extraDoctors.add(doctor);
      _selectedCatalogDoctor = doctor;
      _prescriberNameController.text = doctor.name;
      _prescriberCrmController.text = doctor.crm;
      _prescriberUfController.text = doctor.crmState;
    });
  }

  /// Rótulos curtos dos dias para os chips — mesma ordem de DateTime.weekday.
  static const List<String> _weekdayLabels = [
    'Seg',
    'Ter',
    'Qua',
    'Qui',
    'Sex',
    'Sáb',
    'Dom',
  ];

  bool get _isEditing => widget.initialTreatment != null;

  @override
  void initState() {
    super.initState();
    _medicineCatalogFuture = MedicineData.load();
    final treatment = widget.initialTreatment;
    if (treatment == null) {
      // Rascunho de leitura automática: preenche e deixa o usuário conferir.
      final draft = widget.draft;
      if (draft != null) {
        _nameController.text = draft.name;
        _dosageController.text = draft.dosage;
        _presentationController.text = draft.presentation;
        _instructionsController.text = draft.instructions;
        if (draft.doseTimes.isNotEmpty) {
          _doseTimes.addAll(draft.doseTimes);
        } else {
          _doseTimes.add(_firstDoseDefault);
        }
        _endDate = draft.endDate;
        // Frequência lida da receita ("dia sim, dia não" vira
        // "Dia sim, dia não"): pré-selecionada, nunca escondida do usuário.
        if (draft.frequency != null) _frequency = draft.frequency!;
        // "Aos sábados" na receita vem junto: os dias abrem marcados.
        if (draft.frequency == TreatmentFrequency.weekly) {
          _weekdays.addAll(draft.weekdays);
        }
        // Médico lido da receita também abre preenchido — conferência
        // primeiro: quem assinou só entra no registro se o usuário salvar.
        _prefillPrescriberFromDoctor(widget.prescriptionDoctor);
        return;
      }
      _doseTimes.add(_firstDoseDefault);
      _prefillPrescriberFromDoctor(widget.prescriptionDoctor);
      return;
    }
    _nameController.text = treatment.name;
    _dosageController.text = treatment.dosage;
    _presentationController.text = treatment.presentation;
    _instructionsController.text = treatment.instructions;
    if (treatment.stock != null) _stockController.text = '${treatment.stock}';
    if (treatment.refillThreshold != null) {
      _thresholdController.text = '${treatment.refillThreshold}';
    }
    _doseTimes.addAll(treatment.doseTimes);
    _frequency = treatment.frequency;
    _weekdays.addAll(treatment.weekdays);
    _startDate = treatment.startDate;
    _endDate = treatment.endDate;
    _prescriberNameController.text = treatment.prescriberName;
    _prescriberCrmController.text = treatment.prescriberCrm;
    _prescriberUfController.text = treatment.prescriberCrmState;
    if (treatment.prescribedOn != null) {
      _prescribedOn = treatment.prescribedOn!;
    }
  }

  /// Preenche "Quem receitou" com o médico lido da receita (OCR).
  void _prefillPrescriberFromDoctor(PrescriptionDoctor? doctor) {
    if (doctor == null || !doctor.hasAnything) return;
    if (doctor.hasName) _prescriberNameController.text = doctor.nome.trim();
    if (doctor.hasCrm) _prescriberCrmController.text = doctor.crm.trim();
    if (doctor.uf.trim().isNotEmpty) {
      _prescriberUfController.text = doctor.uf.trim();
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _dosageController.dispose();
    _presentationController.dispose();
    _instructionsController.dispose();
    _stockController.dispose();
    _thresholdController.dispose();
    _prescriberNameController.dispose();
    _prescriberCrmController.dispose();
    _prescriberUfController.dispose();
    super.dispose();
  }

  Future<void> _pickPrescribedOn() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _prescribedOn,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      helpText: 'Data da receita',
    );
    if (picked != null) setState(() => _prescribedOn = picked);
  }

  Future<void> _pickStartDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _startDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (picked != null) setState(() => _startDate = picked);
  }

  Future<void> _pickEndDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _endDate ?? _startDate,
      firstDate: _startDate,
      lastDate: DateTime(2100),
    );
    if (picked != null) setState(() => _endDate = picked);
  }

  Future<void> _addTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 8, minute: 0),
    );
    if (picked == null) return;
    _addDoseTime(DoseTime(hour: picked.hour, minute: picked.minute));
  }

  void _addDoseTime(DoseTime time) {
    if (_doseTimes.any(
      (item) => item.minutesSinceMidnight == time.minutesSinceMidnight,
    )) {
      return;
    }
    setState(() {
      _doseTimes.add(time);
      _doseTimes.sort(
        (first, second) =>
            first.minutesSinceMidnight.compareTo(second.minutesSinceMidnight),
      );
    });
  }

  bool _hasDoseTime(DoseTime time) => _doseTimes.any(
    (item) => item.minutesSinceMidnight == time.minutesSinceMidnight,
  );

  /// Um toque nos presets de rotina marca, outro desmarca — sem passar pelo
  /// time picker para o caso comum (café/almoço/janta/dormir).
  void _toggleDoseTime(DoseTime time) {
    if (_hasDoseTime(time)) {
      setState(
        () => _doseTimes.removeWhere(
          (item) => item.minutesSinceMidnight == time.minutesSinceMidnight,
        ),
      );
      return;
    }
    _addDoseTime(time);
  }

  /// "A cada Xh" é âncora na primeira dose (convenção médica), não no
  /// relógio: pergunta a 1ª toma e gera o dia inteiro de uma vez. Sem
  /// horários ainda, o seletor abre no agora (início do tratamento) —
  /// não num 08:00 retroativo.
  Future<void> _applyInterval(int intervalHours) async {
    final anchor = _doseTimes.isNotEmpty
        ? TimeOfDay(
            hour: _doseTimes.first.hour,
            minute: _doseTimes.first.minute,
          )
        : TimeOfDay(
            hour: _firstDoseDefault.hour,
            minute: _firstDoseDefault.minute,
          );
    final picked = await showTimePicker(
      context: context,
      initialTime: anchor,
      helpText: 'Horário da primeira dose',
    );
    if (picked == null) return;
    final firstDose = DoseTime(hour: picked.hour, minute: picked.minute);
    setState(() {
      _doseTimes
        ..clear()
        ..addAll(
          DoseSchedulePresets.everyIntervalHours(
            firstDose: firstDose,
            intervalHours: intervalHours,
          ),
        );
      _doseTimes.sort(
        (first, second) =>
            first.minutesSinceMidnight.compareTo(second.minutesSinceMidnight),
      );
    });
  }

  /// Lê o EAN com a câmera e preenche o que o catálogo local souber. O
  /// usuário sempre confere: preencher não é salvar.
  Future<void> _scanBarcode() async {
    final ean = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => const BarcodeScanScreen()),
    );
    if (ean == null || !mounted) return;
    final match = await MedicineData.findByEan(ean);
    if (!mounted) return;
    if (match == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Código $ean não está no catálogo local. Digite o nome do remédio.',
          ),
        ),
      );
      return;
    }
    setState(() {
      _nameController.text = match.name;
      final dosage = match.dosage.isNotEmpty
          ? match.dosage
          : match.listedDosage;
      if (dosage.isNotEmpty) _dosageController.text = dosage;
      if (match.presentation.isNotEmpty) {
        _presentationController.text = match.presentation;
      }
      _medicineQuery = '';
    });
  }

  void _selectMedicine(Medicine medicine) {
    setState(() {
      _nameController.text = medicine.name;
      _dosageController.text = medicine.dosage.isNotEmpty
          ? medicine.dosage
          : medicine.listedDosage;
      _presentationController.text = medicine.presentation;
      _medicineQuery = '';
    });
  }

  InputDecoration _medicineInputDecoration() {
    return InputDecoration(
      labelText: 'Buscar medicamento',
      hintText: 'Nome comercial ou princípio ativo',
      prefixIcon: const Icon(Icons.search),
      // Scanner de barras só existe onde existe câmera (APK).
      suffixIcon: kIsWeb
          ? null
          : IconButton(
              tooltip: 'Escanear código de barras',
              icon: const Icon(Icons.qr_code_scanner),
              onPressed: _scanBarcode,
            ),
    );
  }

  Widget _buildMedicineSearch() {
    return FutureBuilder<List<Medicine>>(
      future: _medicineCatalogFuture,
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return TextFormField(
            controller: _nameController,
            decoration: _medicineInputDecoration(),
            validator: _validateMedicineName,
          );
        }

        final medicines = snapshot.data!;
        final results = MedicineData.search(medicines, _medicineQuery);
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: _nameController,
              decoration: _medicineInputDecoration(),
              validator: _validateMedicineName,
              onChanged: (value) => setState(() => _medicineQuery = value),
            ),
            if (_medicineQuery.isNotEmpty && results.isNotEmpty) ...[
              const SizedBox(height: 6),
              DecoratedBox(
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surface,
                  border: Border.all(
                    color: Theme.of(context).colorScheme.outlineVariant,
                  ),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 220),
                  child: ListView.builder(
                    padding: EdgeInsets.zero,
                    primary: false,
                    shrinkWrap: true,
                    itemCount: results.length,
                    itemBuilder: (context, index) {
                      final medicine = results[index];
                      final details = [
                        if (medicine.activeIngredient.isNotEmpty)
                          medicine.activeIngredient,
                        if (medicine.presentation.isNotEmpty)
                          medicine.presentation,
                        if (medicine.requiresManualDetails)
                          'Confira e informe a apresentação',
                      ].join(' · ');
                      return ListTile(
                        dense: true,
                        title: Text(
                          medicine.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Text(
                          details,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        onTap: () => _selectMedicine(medicine),
                      );
                    },
                  ),
                ),
              ),
            ],
          ],
        );
      },
    );
  }

  String? _validateMedicineName(String? value) =>
      value == null || value.trim().isEmpty
      ? 'Informe o nome do remédio'
      : null;

  void _save() {
    // Os passos já validam cada trecho; aqui re-checa o essencial antes de
    // devolver o tratamento ao chamador.
    if (_validateMedicineName(_nameController.text) != null) return;
    if (_doseTimes.isEmpty) return;
    if (_frequency == TreatmentFrequency.weekly && _weekdays.isEmpty) return;
    if (_validNumber(_stockController.text) != null ||
        _validNumber(_thresholdController.text) != null) {
      return;
    }
    if (_validatePrescriberFragments() != null) return;

    int? parseOptionalInt(String value) =>
        value.trim().isEmpty ? null : int.tryParse(value.trim());

    final existing = widget.initialTreatment;
    final prescriberName = _prescriberNameController.text.trim();
    final hasPrescriber = prescriberName.isNotEmpty;
    final treatment = Treatment(
      id: existing?.id ?? const Uuid().v4(),
      name: _nameController.text.trim(),
      dosage: _dosageController.text.trim(),
      presentation: _presentationController.text.trim(),
      instructions: _instructionsController.text.trim(),
      startDate: _startDate,
      endDate: _endDate,
      frequency: _frequency,
      doseTimes: List.unmodifiable(_doseTimes),
      weekdays: _frequency == TreatmentFrequency.weekly
          ? List.unmodifiable(_weekdays.toList()..sort())
          : const [],
      stock: parseOptionalInt(_stockController.text),
      refillThreshold: parseOptionalInt(_thresholdController.text),
      isArchived: existing?.isArchived ?? false,
      // Quem receitou: só entra quando há nome — CRM e UF acompanham o
      // que foi digitado, e a data da receita fica à disposição.
      prescriberDoctorId: hasPrescriber ? existing?.prescriberDoctorId : null,
      prescriberName: prescriberName,
      prescriberCrm: hasPrescriber ? _prescriberCrmController.text.trim() : '',
      prescriberCrmState: hasPrescriber
          ? _prescriberUfController.text.trim().toUpperCase()
          : '',
      prescribedOn: hasPrescriber ? _prescribedOn : null,
    );
    Navigator.of(context).pop(treatment);
  }

  @override
  Widget build(BuildContext context) {
    return SteppedFormShell(
      title: _isEditing ? 'Editar tratamento' : 'Novo tratamento',
      intro:
          'Três passos rápidos: o remédio, os horários e por quanto tempo. '
          'No fim, registre quem receitou — opcional para remédios de venda '
          'livre.',
      saveLabel: 'Salvar',
      steps: [
        // ── Passo 1: o medicamento ─────────────────────────────────────────
        FormStep(
          title: 'Medicamento',
          validate: () =>
              _validateMedicineName(_nameController.text) ??
              (_frequency == TreatmentFrequency.weekly && _weekdays.isEmpty
                  ? 'Escolha pelo menos um dia da semana.'
                  : null),
          children: [
            _buildMedicineSearch(),
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _dosageController,
                    decoration: const InputDecoration(labelText: 'Dosagem'),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: TextFormField(
                    controller: _presentationController,
                    decoration: const InputDecoration(
                      labelText: 'Apresentação',
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            DropdownButtonFormField<TreatmentFrequency>(
              initialValue: _frequency,
              decoration: const InputDecoration(labelText: 'Frequência'),
              items: const [
                DropdownMenuItem(
                  value: TreatmentFrequency.daily,
                  child: Text('Todos os dias'),
                ),
                DropdownMenuItem(
                  value: TreatmentFrequency.weekdays,
                  child: Text('Dias úteis'),
                ),
                DropdownMenuItem(
                  value: TreatmentFrequency.everyOtherDay,
                  child: Text('Dia sim, dia não'),
                ),
                DropdownMenuItem(
                  value: TreatmentFrequency.weekly,
                  child: Text('Semanal'),
                ),
              ],
              onChanged: (value) {
                if (value != null) setState(() => _frequency = value);
              },
            ),
            // Semanal: "1x por semana" não diz qual dia — os chips são
            // onde o usuário escolhe (a receita pode ter deixado marcado).
            AnimatedSize(
              duration: AppDurations.medium,
              curve: AppCurves.emphasized,
              alignment: Alignment.topCenter,
              child: _frequency == TreatmentFrequency.weekly
                  ? Align(
                      alignment: Alignment.centerLeft,
                      child: Padding(
                        padding: const EdgeInsets.only(top: AppSpacing.sm),
                        child: Wrap(
                          spacing: AppSpacing.sm,
                          runSpacing: 4,
                          children: [
                            for (var day = 1; day <= 7; day++)
                              FilterChip(
                                label: Text(_weekdayLabels[day - 1]),
                                selected: _weekdays.contains(day),
                                onSelected: (selected) => setState(
                                  () => selected
                                      ? _weekdays.add(day)
                                      : _weekdays.remove(day),
                                ),
                              ),
                          ],
                        ),
                      ),
                    )
                  : const SizedBox(width: double.infinity),
            ),
          ],
        ),
        // ── Passo 2: horários ──────────────────────────────────────────────
        FormStep(
          title: 'Horários',
          validate: () =>
              _doseTimes.isEmpty ? 'Adicione pelo menos um horário.' : null,
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: Wrap(
                spacing: AppSpacing.sm,
                runSpacing: 4,
                children: [
                  for (final intervalHours in const [8, 12, 24])
                    ActionChip(
                      label: Text('A cada ${intervalHours}h'),
                      onPressed: () => _applyInterval(intervalHours),
                    ),
                  for (final preset in DoseSchedulePresets.routinePresets)
                    _PresetChip(
                      label: preset.label,
                      active: _hasDoseTime(preset.time),
                      onPressed: () => _toggleDoseTime(preset.time),
                    ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Align(
              alignment: Alignment.centerLeft,
              child: Wrap(
                spacing: AppSpacing.sm,
                runSpacing: 4,
                children: [
                  ..._doseTimes.map(
                    (time) => Chip(
                      label: Text(
                        '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}',
                      ),
                      onDeleted: () => setState(() => _doseTimes.remove(time)),
                    ),
                  ),
                  ActionChip(
                    avatar: const Icon(Icons.add, size: 18),
                    label: const Text('Adicionar'),
                    onPressed: _addTime,
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            _buildUpcomingPreview(),
          ],
        ),
        // ── Passo 3: duração, estoque e quem receitou ─────────────────────
        FormStep(
          title: 'Duração, estoque e receita',
          validate: () =>
              _validNumber(_stockController.text) ??
              _validNumber(_thresholdController.text) ??
              _validatePrescriberFragments(),
          children: [
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _pickStartDate,
                    icon: const Icon(Icons.event_outlined),
                    label: Text(
                      'Início\n${_startDate.day.toString().padLeft(2, '0')}/${_startDate.month.toString().padLeft(2, '0')}',
                      textAlign: TextAlign.left,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _pickEndDate,
                    icon: const Icon(Icons.event_available_outlined),
                    label: Text(
                      _endDate == null
                          ? 'Sem término'
                          : 'Fim\n${_endDate!.day.toString().padLeft(2, '0')}/${_endDate!.month.toString().padLeft(2, '0')}',
                      textAlign: TextAlign.left,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _stockController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Estoque',
                      suffixText: 'un.',
                    ),
                    validator: (value) => _validNumber(value),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: TextFormField(
                    controller: _thresholdController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Avisar com',
                      suffixText: 'un.',
                    ),
                    validator: (value) => _validNumber(value),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            TextFormField(
              controller: _instructionsController,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Observações (opcional)',
                hintText: 'Ex.: após o almoço',
              ),
            ),
            // ── Quem receitou (opcional) ───────────────────────────────────
            const SizedBox(height: AppSpacing.lg),
            const Divider(),
            _buildPrescriberSection(),
          ],
        ),
      ],
      onSave: _save,
    );
  }

  /// "Quem receitou" é OPCIONAL (regra do produto desde a avaliação de
  /// 25/12/2026, achado F8): remédios de venda livre não têm prescritor.
  /// O que continua bloqueando é trecho incompleto — CRM ou UF digitados
  /// sem nome não fazem sentido: ou preenche o nome, ou limpa o resto.
  String? _validatePrescriberFragments() {
    final name = _prescriberNameController.text.trim();
    final crm = _prescriberCrmController.text.trim();
    final uf = _prescriberUfController.text.trim();
    if (name.isEmpty && (crm.isNotEmpty || uf.isNotEmpty)) {
      return 'Informe o nome de quem receitou — ou apague CRM/UF se não '
          'houver receita.';
    }
    return null;
  }

  String get _prescribedOnLabel =>
      '${_prescribedOn.day.toString().padLeft(2, '0')}/'
      '${_prescribedOn.month.toString().padLeft(2, '0')}/'
      '${_prescribedOn.year}';

  /// Seção "Quem receitou" (opcional): escolhe do catálogo, cadastra o
  /// médico ali mesmo ou digita, com a data da receita; na edição, o
  /// histórico fica à disposição aqui.
  Widget _buildPrescriberSection() {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'Quem receitou (opcional)',
          style: theme.textTheme.labelLarge?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Para remédios de venda livre (dipirona, paracetamol…) não há '
          'receita — pode salvar sem. Preencha quando houver prescrição: '
          'quem prescreveu e em que dia fica no registro.',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        if (_mergedCatalog.isEmpty) ...[
          // Com o catálogo vazio, quem quiser registrar o prescritor
          // cadastra ali mesmo — o nome já digitado vai pré-preenchido.
          InlineDoctorBanner(
            draft: _prescriberDraft,
            onDoctorCreated: _applyInlineDoctor,
            message:
                'Nenhum médico cadastrado. Para registrar quem receitou, '
                'cadastre aqui — opcional para remédios de venda livre.',
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
        if (_mergedCatalog.isNotEmpty) ...[
          DropdownButtonFormField<Doctor>(
            initialValue: _selectedCatalogDoctor,
            decoration: const InputDecoration(
              labelText: 'Do catálogo',
              hintText: 'Escolher médico já cadastrado',
            ),
            items: [
              for (final doctor in _mergedCatalog)
                DropdownMenuItem(
                  value: doctor,
                  child: Text(
                    doctor.crmLabel.isEmpty
                        ? doctor.name
                        : '${doctor.name} · ${doctor.crmLabel}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
            onChanged: (doctor) {
              if (doctor == null) return;
              setState(() {
                _selectedCatalogDoctor = doctor;
                _prescriberNameController.text = doctor.name;
                _prescriberCrmController.text = doctor.crm;
                _prescriberUfController.text = doctor.crmState;
              });
            },
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
        TextFormField(
          controller: _prescriberNameController,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(
            labelText: 'Médico que receitou',
            hintText: 'Ex.: Dr. Carlos Almeida',
          ),
          onChanged: (_) {
            // Digitar por cima do catálogo desvincula a seleção: o que
            // vale é o texto conferido pelo usuário.
            if (_selectedCatalogDoctor != null) {
              setState(() => _selectedCatalogDoctor = null);
            }
          },
        ),
        const SizedBox(height: AppSpacing.sm),
        Row(
          children: [
            Expanded(
              flex: 3,
              child: TextFormField(
                controller: _prescriberCrmController,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(
                  labelText: 'CRM (opcional)',
                  hintText: '123456',
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              flex: 2,
              child: TextFormField(
                controller: _prescriberUfController,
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
        const SizedBox(height: AppSpacing.sm),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            onPressed: _pickPrescribedOn,
            icon: const Icon(Icons.history_edu_outlined),
            label: Text('Receita emitida em $_prescribedOnLabel'),
          ),
        ),
        ..._buildPrescriptionHistory(theme),
      ],
    );
  }

  /// Histórico de receitas anteriores — só na edição e quando existe
  /// registro: quem receitou e em que dia, sempre à disposição.
  List<Widget> _buildPrescriptionHistory(ThemeData theme) {
    if (widget.prescriptionHistory.isEmpty) return const [];
    final dateFormat = DateFormat('dd/MM/yyyy');
    return [
      const SizedBox(height: AppSpacing.sm),
      ExpansionTile(
        tilePadding: EdgeInsets.zero,
        childrenPadding: const EdgeInsets.only(bottom: 8),
        title: Text(
          'Histórico de receitas (${widget.prescriptionHistory.length})',
          style: theme.textTheme.labelLarge,
        ),
        subtitle: const Text('Receitas anteriores deste tratamento'),
        children: [
          for (final record in widget.prescriptionHistory)
            ListTile(
              dense: true,
              leading: const Icon(Icons.history_edu_outlined, size: 22),
              title: Text(
                record.crmLabel.isEmpty
                    ? record.doctorName
                    : '${record.doctorName} · ${record.crmLabel}',
              ),
              subtitle: Text(
                'Receita em ${dateFormat.format(record.prescribedOn)}'
                ' · ${record.source.label}',
              ),
            ),
        ],
      ),
    ];
  }

  /// Mostra as próximas doses reais antes de salvar — o feedback que tira a
  /// dúvida de "a cada 8h a partir de quando?" e de frequências especiais.
  Widget _buildUpcomingPreview() {
    if (_doseTimes.isEmpty) return const SizedBox.shrink();
    final now = DateTime.now();
    // O Treatment de regra só existe para reusar isScheduledOn (fonte única
    // de verdade da frequência). Os campos obrigatórios não vazios são
    // placeholders: nada disto é exibido além da regra de frequência.
    final rule = Treatment(
      id: 'preview',
      name: 'prévia',
      dosage: '1x',
      presentation: 'un',
      instructions: '',
      startDate: _startDate,
      endDate: _endDate,
      frequency: _frequency,
      doseTimes: List.unmodifiable(_doseTimes),
      weekdays: _frequency == TreatmentFrequency.weekly
          ? List.unmodifiable(_weekdays.toList())
          : const [],
      stock: null,
      refillThreshold: null,
    );
    final instants = DoseSchedulePresets.upcomingInstants(
      doseTimes: _doseTimes,
      isScheduledOn: rule.isScheduledOn,
      now: now,
    );
    if (instants.isEmpty) return const SizedBox.shrink();
    return Align(
      alignment: Alignment.centerLeft,
      child: Text(
        'Próximas doses: ${DoseSchedulePresets.formatInstants(instants, now)}',
        style: Theme.of(context).textTheme.bodySmall,
      ),
    );
  }

  String? _validNumber(String? value) {
    if (value == null || value.trim().isEmpty) return null;
    if (int.tryParse(value.trim()) == null) return 'Use um número inteiro';
    return null;
  }
}

/// Chip de horário predefinido ("Café 08:00"). Ação e estado no mesmo
/// componente: quando o horário já está na lista, o chip fica PREENCHIDO
/// com o azul de ação e troca o + por um check — seleção impossível de
/// não ver (antes só o ícone mudava e o chip parecia sempre desligado).
class _PresetChip extends StatelessWidget {
  const _PresetChip({
    required this.label,
    required this.active,
    required this.onPressed,
  });

  final String label;
  final bool active;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Tooltip(
      message: active ? 'Remover $label' : 'Adicionar $label',
      child: ActionChip(
        avatar: Icon(
          active ? Icons.check_rounded : Icons.add,
          size: 18,
          color: active ? colorScheme.onPrimary : colorScheme.primary,
        ),
        label: Text(label),
        labelStyle: TextStyle(
          fontWeight: FontWeight.w700,
          color: active ? colorScheme.onPrimary : colorScheme.onSurfaceVariant,
        ),
        backgroundColor: active ? colorScheme.primary : null,
        side: active
            ? BorderSide.none
            : BorderSide(
                color: colorScheme.outlineVariant.withValues(alpha: .5),
              ),
        onPressed: onPressed,
      ),
    );
  }
}
