import 'package:flutter_test/flutter_test.dart';

import 'package:remedios_app_flutter/models/doctor_draft.dart';

void main() {
  group('DoctorDraft — defaults', () {
    test('rascunho vazio nasce com campos em branco', () {
      const draft = DoctorDraft();
      expect(draft.name, '');
      expect(draft.crm, '');
      expect(draft.crmState, '');
    });
  });

  group('DoctorDraft.isEmpty', () {
    test('vazio quando nome e CRM estão em branco', () {
      const draft = DoctorDraft();
      expect(draft.isEmpty, isTrue);
      expect(const DoctorDraft(name: '   ', crm: '').isEmpty, isTrue);
    });

    test('preenchido quando o nome tem conteúdo', () {
      expect(const DoctorDraft(name: 'Dra. Ana').isEmpty, isFalse);
    });

    test('preenchido quando só o CRM veio da receita', () {
      expect(const DoctorDraft(crm: '123456').isEmpty, isFalse);
    });

    test('nome só de espaços não conta como conteúdo', () {
      expect(const DoctorDraft(name: '  \n', crm: '').isEmpty, isTrue);
    });
  });
}
