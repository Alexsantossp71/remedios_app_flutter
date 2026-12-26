import 'package:flutter_test/flutter_test.dart';

import 'package:remedios_app_flutter/models/doctor.dart';
import 'package:remedios_app_flutter/providers/doctor_provider.dart';
import 'package:remedios_app_flutter/services/database_service.dart';

import '../database_setup.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    await setupTestDatabase();
  });

  tearDown(() async {
    await DatabaseService.instance.close();
  });

  Doctor doctorOf(
    String id,
    String name, {
    String specialty = '',
    String phone = '',
    String email = '',
    String clinic = '',
    String healthPlans = '',
  }) {
    return Doctor(
      id: id,
      name: name,
      specialty: specialty,
      crm: '123456',
      crmState: 'SP',
      phone: phone,
      email: email,
      clinic: clinic,
      city: 'São Paulo',
      state: 'SP',
      healthPlans: healthPlans,
    );
  }

  test('initialize carrega médicos ordenados por nome (caixa ignorada)',
      () async {
    final provider = DoctorProvider();
    await provider.saveDoctor(doctorOf('d1', 'Zulmira'));
    await provider.saveDoctor(doctorOf('d2', 'ana'));
    await provider.saveDoctor(doctorOf('d3', 'Bruno'));

    final reloaded = DoctorProvider();
    await reloaded.initialize();

    expect(reloaded.doctors.map((d) => d.name).toList(), ['ana', 'Bruno', 'Zulmira']);
    expect(reloaded.isLoading, isFalse);
  });

  test('saveDoctor insere e atualiza pela mesma chamada, mantendo ordem',
      () async {
    final provider = DoctorProvider();
    await provider.saveDoctor(doctorOf('d1', 'Bruno'));
    expect(provider.doctors.single.name, 'Bruno');

    await provider.saveDoctor(
      doctorOf('d1', 'Bruno Almeida', specialty: 'Cardiologia'),
    );
    expect(provider.doctors.length, 1);
    expect(provider.doctors.single.name, 'Bruno Almeida');
    expect(provider.doctors.single.specialty, 'Cardiologia');

    await provider.saveDoctor(doctorOf('d2', 'Ana'));
    expect(provider.doctors.map((d) => d.name).toList(), ['Ana', 'Bruno Almeida']);

    final reloaded = DoctorProvider();
    await reloaded.initialize();
    expect(reloaded.doctors.singleWhere((d) => d.id == 'd1').specialty,
        'Cardiologia');
  });

  test('removeDoctor apaga do estado e do banco', () async {
    final provider = DoctorProvider();
    await provider.saveDoctor(doctorOf('d1', 'Bruno'));
    await provider.removeDoctor('d1');
    expect(provider.doctors, isEmpty);

    final reloaded = DoctorProvider();
    await reloaded.initialize();
    expect(reloaded.doctors, isEmpty);
  });

  test('search varre todos os campos do diretório', () async {
    final provider = DoctorProvider();
    await provider.saveDoctor(
      doctorOf(
        'd1',
        'Bruno Almeida',
        specialty: 'Cardiologia',
        phone: '(11) 98888-7777',
        email: 'contato@exemplo.com.br',
        clinic: 'Clínica Central',
        healthPlans: 'Unimed',
      ),
    );
    await provider.saveDoctor(doctorOf('d2', 'Ana', specialty: 'Dermatologia'));

    expect(provider.search('bruno').map((d) => d.id), ['d1']);
    expect(provider.search('dermatologia').map((d) => d.id), ['d2']);
    expect(provider.search('98888-7777').map((d) => d.id), ['d1']);
    expect(provider.search('unimed').map((d) => d.id), ['d1']);
    expect(provider.search('clínica central').map((d) => d.id), ['d1']);
    expect(provider.search('contato@exemplo.com.br').map((d) => d.id), ['d1']);
    expect(provider.search(''), hasLength(2));
    expect(provider.search('inexistente'), isEmpty);
  });

  test('search filtra por especialidade e ignora caixa', () async {
    final provider = DoctorProvider();
    await provider.saveDoctor(
      doctorOf('d1', 'Bruno', specialty: 'Cardiologia'),
    );
    await provider.saveDoctor(
      doctorOf('d2', 'Ana', specialty: 'Cardiologia Pediátrica'),
    );

    // Especialidade exata: só a coincidente sobrevive; a busca de texto
    // continua aplicada.
    expect(provider.search('bruno', specialty: 'Cardiologia').map((d) => d.id),
        ['d1']);
    expect(provider.search('', specialty: 'Cardiologia').map((d) => d.id),
        ['d1']);
  });
}
