// Confere que o app novo abre o banco da versão 1 sem perder nada.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:goxtosofit/banco.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('atualiza da versão 1 sem perder o histórico', () async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfiNoIsolate;
    final pasta = await Directory.systemTemp.createTemp('goxtosofit_v1');
    await databaseFactory.setDatabasesPath(pasta.path);

    final antigo = await databaseFactory.openDatabase(
      '${pasta.path}${Platform.pathSeparator}goxtosofit.db',
      options: OpenDatabaseOptions(
        version: 1,
        onCreate: (db, versao) async {
          for (final comando in Banco.criarTabelas) {
            await db.execute(comando);
          }
        },
      ),
    );
    await antigo.execute("INSERT INTO exercicios VALUES "
        "(1, 'x', 'Supino', 'supino', 'Peito', 'Barra', 'Força', '')");
    await antigo.execute("INSERT INTO treinos VALUES (1, 'segunda', 1)");
    await antigo.execute("INSERT INTO sessoes VALUES "
        "(1, 1, 'segunda', '2026-12-17', 1), (2, 1, 'segunda', '2026-12-17', 0)");
    await antigo
        .execute("INSERT INTO series_feitas VALUES (1, 1, 1, 1, 10, 20)");
    await antigo.close();

    final banco = Banco.instancia;
    expect((await banco.treinos()).single.nome, 'segunda');
    final sessao = (await banco.sessoesDoDia('2026-12-17')).single;
    expect(sessao.duracao, isNull);
    final feito = (await banco.feitosNaSessao(sessao.id)).single;
    expect(feito.series.single.carga, 20);
    expect(await banco.perfil(), isNull);
    expect(await banco.medidas(), isEmpty);

    // Treino que estava aberto na hora de atualizar também conclui
    final aberta = await banco.sessaoAberta();
    expect(aberta?.inicio, isNull);
    expect((await banco.concluirSessao(aberta!.id)).duracao, isNull);
  });
}
