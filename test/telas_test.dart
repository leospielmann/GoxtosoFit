// Abre cada tela com dados de exemplo e salva uma foto em build/telas.
// Se alguma tela quebrar ou faltar espaço, o teste falha.

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goxtosofit/banco.dart';
import 'package:goxtosofit/main.dart';
import 'package:goxtosofit/modelos.dart';
import 'package:goxtosofit/regras.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Future<void> carregarFontes() async {
  final pasta = '${Platform.environment['FLUTTER_ROOT']}'
      '/bin/cache/artifacts/material_fonts';
  for (final (familia, arquivo) in [
    ('Roboto', 'Roboto-Regular.ttf'),
    ('MaterialIcons', 'MaterialIcons-Regular.otf'),
    ('packages/material_ui/MaterialIcons', 'MaterialIcons-Regular.otf'),
  ]) {
    final fonte = File('$pasta/$arquivo');
    if (!fonte.existsSync()) continue;
    final bytes = ByteData.sublistView(await fonte.readAsBytes());
    await (FontLoader(familia)..addFont(Future.value(bytes))).load();
  }
}

Future<void> dadosDeExemplo() async {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfiNoIsolate;
  final pasta = await Directory.systemTemp.createTemp('goxtosofit_telas');
  await databaseFactory.setDatabasesPath(pasta.path);
  final banco = Banco.instancia;
  final hoje = DateTime.now();

  final supino =
      (await banco.buscarExercicios('supino reto barra', null)).first;
  final puxada = (await banco.buscarExercicios('puxada aberta', null)).first;
  await banco.criarTreino('Peito e costas', hoje.weekday);
  final treino = (await banco.treinos()).first;
  await banco.adicionarAoTreino(treino.id, supino.id);
  await banco.adicionarAoTreino(treino.id, puxada.id);

  final db = await databaseFactory
      .openDatabase('${pasta.path}${Platform.pathSeparator}goxtosofit.db');
  final cargas = [40.0, 42.5, 42.5, 47.5, 50.0];
  for (var i = 0; i < cargas.length; i++) {
    final s = await banco.iniciarSessao(treino);
    for (var n = 1; n <= 3; n++) {
      await banco.salvarSerie(
          s.id, supino.id, Serie(numero: n, repeticoes: 10, carga: cargas[i]));
    }
    await banco.concluirSessao(s.id);
    final dia = 1 + (hoje.day - 1) * i ~/ (cargas.length - 1);
    await db.update(
      'sessoes',
      {
        'data': dataParaTexto(DateTime(hoje.year, hoje.month, dia)),
        'duracao': 3000 + i * 240,
      },
      where: 'id = ?',
      whereArgs: [s.id],
    );
  }

  await banco.salvarPerfil(
      Perfil(nascimento: DateTime(2001, 3, 25), altura: 175, pesoMeta: 76));
  final pesos = [88.0, 86.9, 86.2, 84.5];
  for (var i = 0; i < pesos.length; i++) {
    final dia = DateTime(hoje.year, hoje.month, hoje.day - 14 * (3 - i));
    await banco.salvarMedida(Medida(
        data: dataParaTexto(dia),
        peso: pesos[i],
        corpo: {'cintura': 96.0 - i, 'braco': 34 + i * 0.5}));
  }
}

void main() {
  testWidgets('todas as telas abrem', (tester) async {
    debugDisableShadows = false; // sombras normais nas fotos
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      await carregarFontes();
      await dadosDeExemplo();
    });

    final chave = GlobalKey();
    Future<void> esperar() async {
      for (var i = 0; i < 15; i++) {
        await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 30)));
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    Future<void> foto(String nome) async {
      await esperar();
      final papel =
          chave.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      await tester.runAsync(() async {
        final imagem = await papel.toImage(pixelRatio: 2);
        final bytes = await imagem.toByteData(format: ui.ImageByteFormat.png);
        final arquivo = File('build/telas/$nome.png');
        await arquivo.create(recursive: true);
        await arquivo.writeAsBytes(bytes!.buffer.asUint8List());
      });
    }

    await tester
        .pumpWidget(RepaintBoundary(key: chave, child: const GoxtosoFit()));
    await foto('1_hoje');
    expect(find.text('Peito e costas'), findsOneWidget);

    await tester.tap(find.text('Começar treino'));
    await esperar();
    await tester.tap(find.byTooltip('Marcar série como feita').first);
    await foto('2_treinando');
    expect(find.byIcon(Icons.timer_outlined), findsOneWidget);
    expect(find.text('500 kg'), findsWidgets); // 10 x 50 kg
    await tester.drag(find.byType(ListView), const Offset(0, -1500));
    await esperar();
    await tester.tap(find.text('Concluir treino'));
    await esperar();
    await tester.tap(find.text('Concluir').last); // "marcou 1 de 6 séries"
    await foto('2b_concluido');
    expect(find.text('Treino concluído!'), findsOneWidget);
    await tester.tap(find.text('Fechar'));
    await esperar();

    await tester.tap(find.text('Treinos'));
    await esperar();
    await tester.tap(find.text('Peito e costas'));
    await foto('3_montar');
    await tester.pageBack();
    await esperar();

    await tester.tap(find.text('Calendário'));
    await foto('4_calendario');

    await tester.tap(find.text('Perfil'));
    await foto('5_perfil');
    expect(find.text('84,5 kg'), findsOneWidget);
    await tester.drag(find.byType(ListView), const Offset(0, -650));
    await foto('6_perfil_meio');
    await tester.drag(find.byType(ListView), const Offset(0, -900));
    await foto('7_perfil_fim');

    await tester.tap(find.byTooltip('Editar dados'));
    await foto('8_dados');
    await tester.pageBack();
    await esperar();

    await tester.pumpWidget(const SizedBox()); // desliga os relógios
    await tester.pump(const Duration(seconds: 10));
    debugDisableShadows = true;
  });
}
