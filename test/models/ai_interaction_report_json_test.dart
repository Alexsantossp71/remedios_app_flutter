import 'package:flutter_test/flutter_test.dart';
import 'package:remedios_app_flutter/services/ai/ai_models.dart';

/// Round-trip da serialização do relatório de interações — o formato que o
/// histórico grava em `ai_interaction_reports.report_json` e que o backup
/// leva para outro dispositivo. Campos ausentes/tipos inesperados voltam
/// como defaults (app antigo lendo dado novo não pode quebrar).
void main() {
  group('AiInteractionReport JSON round-trip', () {
    test('preserva todos os campos', () {
      const original = AiInteractionReport(
        summary: 'Duas combinações merecem atenção.',
        duplicates: [
          AiDuplicateGroup(
            activeIngredient: 'AAS',
            medications: ['AAS 100mg', 'Aspirina 100mg'],
            note: 'Mesmo princípio ativo em dois produtos.',
          ),
        ],
        interactions: [
          AiInteractionAlert(
            severity: AiInteractionSeverity.moderada,
            medications: ['Losartana — 50mg', 'AAS'],
            description: 'Risco de redução do efeito.',
            recommendation: 'Confirme com o médico.',
          ),
          AiInteractionAlert(
            severity: AiInteractionSeverity.alta,
            medications: ['Varfarina — 5mg'],
            description: 'Sangramento aumentado.',
            recommendation: 'Acompanhamento clínico.',
          ),
        ],
        sources: ['Bulas (ANVISA)', 'Prontuário do PWA'],
      );

      final decoded = AiInteractionReport.fromJson(original.toJson());

      expect(decoded.summary, original.summary);
      expect(decoded.sources, original.sources);
      expect(decoded.duplicates, hasLength(1));
      expect(decoded.duplicates.single.activeIngredient, 'AAS');
      expect(
        decoded.duplicates.single.medications,
        ['AAS 100mg', 'Aspirina 100mg'],
      );
      expect(decoded.duplicates.single.note, 'Mesmo princípio ativo em dois produtos.');
      expect(decoded.interactions, hasLength(2));
      expect(
        decoded.interactions.first.severity,
        AiInteractionSeverity.moderada,
      );
      expect(
        decoded.interactions.last.severity,
        AiInteractionSeverity.alta,
      );
      expect(decoded.interactions.last.description, 'Sangramento aumentado.');

      // JSON também tem de ser estável (para backup/restore).
      expect(decoded.toJson(), original.toJson());
    });

    test('campos ausentes ou nulos viram defaults', () {
      final decoded = AiInteractionReport.fromJson(const {});

      expect(decoded.summary, isEmpty);
      expect(decoded.interactions, isEmpty);
      expect(decoded.duplicates, isEmpty);
      expect(decoded.sources, isEmpty);
    });

    test('severity desconhecida cai em baixa (compatibilidade)', () {
      final alert = AiInteractionAlert.fromJson(const {
        'severity': 'critica_e_nova',
        'medications': ['X'],
        'description': 'd',
        'recommendation': 'r',
      });

      expect(alert.severity, AiInteractionSeverity.baixa);
    });

    test('listas com itens não-string são filtradas, não lançam', () {
      final alert = AiInteractionAlert.fromJson(const {
        'medications': ['AAS', 42, null, 'Losartana'],
      });

      expect(alert.medications, ['AAS', 'Losartana']);
    });
  });
}
