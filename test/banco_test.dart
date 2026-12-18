// TESTE DO BANCO: usa um banco de mentira, numa pasta temporária, e faz o
// caminho completo: montar ficha, treinar, ganhar troféu, calendário e backup.

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:goxtosofit/banco.dart';
import 'package:goxtosofit/modelos.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('caminho completo', () async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfiNoIsolate;
    final pasta = await Directory.systemTemp.createTemp('goxtosofit');
    await databaseFactory.setDatabasesPath(pasta.path);
    final banco = Banco.instancia;

    // Busca sem acento
    final achados = await banco.buscarExercicios('triceps', null);
    expect(achados.first.nome, startsWith('Tríceps'));
    final supino = (await banco.buscarExercicios('supino', 'Peito')).first;

    // Mais de 4 treinos, sem limite
    for (var dia = 1; dia <= 6; dia++) {
      await banco.criarTreino('Treino $dia', dia);
    }
    final treino = (await banco.treinos()).first;
    expect(await banco.treinos(), hasLength(6));
    expect(await banco.adicionarAoTreino(treino.id, supino.id), isTrue);
    expect(await banco.adicionarAoTreino(treino.id, supino.id), isFalse);
    expect(await banco.itensDoTreino(treino.id), hasLength(1));

    // Primeira semana: sem troféu
    final s1 = await banco.iniciarSessao(treino);
    await banco.salvarSerie(
        s1.id, supino.id, Serie(numero: 1, repeticoes: 10, carga: 40));
    expect((await banco.sessaoAberta())?.id, s1.id);
    final fim1 = await banco.concluirSessao(s1.id);
    expect(fim1.conquistas, isEmpty);
    expect(fim1.duracao, inInclusiveRange(0, 60));
    expect(await banco.sessaoAberta(), isNull);

    // Segunda semana: aumentou a carga, ganhou troféu
    final s2 = await banco.iniciarSessao(treino);
    expect((await banco.ultimaVez(supino.id)).single.carga, 40);
    await banco.salvarSerie(
        s2.id, supino.id, Serie(numero: 1, repeticoes: 8, carga: 42.5));
    final trofeus = (await banco.concluirSessao(s2.id)).conquistas;
    expect(trofeus.single.melhora.depois, 42.5);
    expect(fim1.volume, 400); // 10 x 40
    expect(fim1.volumeAnterior, isNull); // primeira vez nessa ficha
    expect(await banco.volumeDaSessao(s2.id), 340); // 8 x 42,5
    expect(await banco.volumeDoTreinoAnterior(s2.id), 400);

    // Calendário
    final dias = await banco.diasTreinados(DateTime(2020), DateTime(2100));
    expect(dias, {s2.data: 1});
    expect(await banco.sessoesDoDia(s2.data), hasLength(2));
    expect(await banco.historicoDoExercicio(supino.id), hasLength(2));

    // Perfil, medidas e evolução
    final hoje = DateTime.now();
    await banco.salvarPerfil(
        Perfil(nascimento: DateTime(2000), altura: 175, pesoMeta: 75));
    await banco.salvarMedida(
        Medida(data: s2.data, peso: 85, corpo: {'cintura': 92}));
    await banco.salvarPesoDeHoje(84);
    expect((await banco.perfil())?.pesoMeta, 75);
    expect((await banco.medidas()).single.peso, 84);
    expect((await banco.medidas()).single.corpo, {'cintura': 92});
    final evolucao = await banco.evolucao(
        supino.id, DateTime(hoje.year), DateTime(hoje.year + 1));
    expect(evolucao.unidade, 'kg');
    expect(evolucao.pontos.single.valor, 42.5);
    expect((await banco.exerciciosFeitos()).single.id, supino.id);
    final resumo = await banco.resumoDoMes(DateTime(2020), DateTime(2100));
    expect(resumo.treinos, 2);
    expect(resumo.volume, 740);
    expect(await banco.volumePorDia(DateTime(2020), DateTime(2100)),
        {s2.data: 740});

    // Backup: guarda, apaga tudo e traz de volta
    final copia = await File(await banco.gerarBackup()).readAsBytes();
    await banco.apagarTreino(treino.id);
    expect(await banco.treinos(), hasLength(5));
    expect(await banco.restaurarBackup(Uint8List.fromList([1, 2, 3])), isFalse);
    expect(await banco.treinos(), hasLength(5));
    expect(await banco.restaurarBackup(copia), isTrue);
    expect(await banco.treinos(), hasLength(6));
  });
}
