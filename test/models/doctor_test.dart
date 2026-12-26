import 'package:flutter_test/flutter_test.dart';

import 'package:remedios_app_flutter/models/doctor.dart';

Doctor doctorOf() {
  return const Doctor(
    id: 'd1',
    name: 'Dra. Ana Ferreira',
    specialty: 'Cardiologia',
    crm: '123456',
    crmState: 'SP',
    phone: '(11) 98888-7777',
    email: 'ana@cardio.com.br',
    clinic: 'Instituto do Coração',
    street: 'Av. Paulista',
    number: '1000',
    complement: 'conjunto 42',
    neighborhood: 'Bela Vista',
    city: 'São Paulo',
    state: 'SP',
    postalCode: '01310-100',
    healthPlans: 'Unimed, Bradesco Saúde',
    notes: 'Atende por ordem de chegada',
  );
}

void main() {
  group('Doctor.fromJson — tolerância a campos ausentes', () {
    test('todos os campos opcionais viram string vazia', () {
      final doctor = Doctor.fromJson({'id': 'd9', 'name': 'Dr. Bruno'});
      expect(doctor.id, 'd9');
      expect(doctor.name, 'Dr. Bruno');
      expect(doctor.specialty, '');
      expect(doctor.crm, '');
      expect(doctor.crmState, '');
      expect(doctor.city, '');
      expect(doctor.healthPlans, '');
      expect(doctor.notes, '');
    });
  });

  group('Doctor round-trip', () {
    test('toJson → fromJson preserva os 17 campos', () {
      final doctor = doctorOf();
      final restored = Doctor.fromJson(doctor.toJson());
      expect(restored.id, doctor.id);
      expect(restored.name, doctor.name);
      expect(restored.specialty, doctor.specialty);
      expect(restored.crm, doctor.crm);
      expect(restored.crmState, doctor.crmState);
      expect(restored.phone, doctor.phone);
      expect(restored.email, doctor.email);
      expect(restored.clinic, doctor.clinic);
      expect(restored.street, doctor.street);
      expect(restored.number, doctor.number);
      expect(restored.complement, doctor.complement);
      expect(restored.neighborhood, doctor.neighborhood);
      expect(restored.city, doctor.city);
      expect(restored.state, doctor.state);
      expect(restored.postalCode, doctor.postalCode);
      expect(restored.healthPlans, doctor.healthPlans);
      expect(restored.notes, doctor.notes);
    });
  });

  group('Doctor.copyWith', () {
    test('altera campos informados e preserva id', () {
      final doctor = doctorOf();
      final edited = doctor.copyWith(specialty: 'Arritmia', phone: '');
      expect(edited.id, 'd1');
      expect(edited.specialty, 'Arritmia');
      expect(edited.phone, '');
      expect(edited.name, doctor.name);
    });
  });

  group('Doctor — campos derivados', () {
    test('fullAddress junta só os componentes preenchidos', () {
      expect(doctorOf().fullAddress,
          'Av. Paulista, 1000, conjunto 42, Bela Vista, São Paulo, SP, 01310-100');
      expect(
        const Doctor(id: 'd2', name: 'X', city: 'Recife', state: 'PE')
            .fullAddress,
        'Recife, PE',
      );
      expect(const Doctor(id: 'd3', name: 'Y').fullAddress, '');
    });

    test('crmLabel junta CRM e UF com barra', () {
      expect(doctorOf().crmLabel, 'CRM 123456/SP');
      expect(
        const Doctor(id: 'd2', name: 'X', crm: '789', crmState: 'ba').crmLabel,
        'CRM 789/BA',
        reason: 'UF em minúscula é normalizada para maiúscula',
      );
      expect(const Doctor(id: 'd3', name: 'Y', crm: '789').crmLabel, 'CRM 789');
      expect(const Doctor(id: 'd4', name: 'Z').crmLabel, '');
    });
  });
}
