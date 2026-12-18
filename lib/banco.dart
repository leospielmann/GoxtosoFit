// BANCO: todo o SQL do app mora aqui. As telas só chamam estas funções.
//
// O SQLite é um arquivo (goxtosofit.db) na pasta particular do app.
// Ninguém precisa instalar nada: o Android já sabe ler esse arquivo.
//
//   treinos ---< treino_exercicios >--- exercicios      (a ficha montada)
//   sessoes ---< series_feitas     >--- exercicios      (o que tu fez)
//   sessoes ---< conquistas        >--- exercicios      (os troféus)

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'modelos.dart';
import 'regras.dart';

class Banco {
  Banco._();
  static final Banco instancia = Banco._(); // um banco só pro app inteiro

  static const versao = 2;
  Future<Database>? _aberto;

  /// Abre o arquivo na primeira vez e depois reaproveita.
  Future<Database> get _db => _aberto ??= _abrir();

  Future<String> _caminho() async =>
      p.join(await getDatabasesPath(), 'goxtosofit.db');

  Future<Database> _abrir() async {
    return openDatabase(
      await _caminho(),
      version: versao,
      onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
      onCreate: _criar, // só roda quando o arquivo ainda não existe
      onUpgrade: _atualizar, // só roda quando o app novo acha um banco antigo
    );
  }

  Future<void> _criar(Database db, int versao) async {
    for (final comando in [...criarTabelas, ...novidadesVersao2]) {
      await db.execute(comando);
    }
    // Copia os exercícios do JSON pra dentro do banco.
    final texto = await rootBundle.loadString('assets/exercicios.json');
    final lista = jsonDecode(texto) as List<dynamic>;
    final lote = db.batch(); // batch = manda tudo de uma vez, bem mais rápido
    for (final item in lista) {
      final e = item as Map<String, dynamic>;
      lote.insert('exercicios', {
        'codigo': e['codigo'],
        'nome': e['nome'],
        'busca': e['busca'],
        'musculo': e['musculo'],
        'equipamento': e['equipamento'],
        'categoria': e['categoria'],
        'instrucoes': e['instrucoes'],
      });
    }
    await lote.commit(noResult: true);
  }

  /// Acrescenta o que é novo sem mexer no que já estava salvo.
  Future<void> _atualizar(Database db, int antiga, int nova) async {
    if (antiga < 2) {
      for (final comando in novidadesVersao2) {
        await db.execute(comando);
      }
    }
  }

  /// Versão 2: tempo de treino, perfil e medidas.
  static const novidadesVersao2 = [
    'ALTER TABLE sessoes ADD COLUMN inicio INTEGER',
    'ALTER TABLE sessoes ADD COLUMN duracao INTEGER',
    '''
    CREATE TABLE perfil (
      id INTEGER PRIMARY KEY CHECK (id = 1),
      nascimento TEXT NOT NULL,
      altura REAL NOT NULL,
      peso_meta REAL
    )''',
    '''
    CREATE TABLE medidas (
      data TEXT PRIMARY KEY,
      peso REAL,
      peito REAL,
      braco REAL,
      cintura REAL,
      quadril REAL,
      coxa REAL,
      panturrilha REAL
    )''',
  ];

  // As tabelas da versão 1. Não mexer: celulares antigos foram criados assim.
  static const criarTabelas = [
    '''
    CREATE TABLE exercicios (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      codigo TEXT UNIQUE,
      nome TEXT NOT NULL,
      busca TEXT NOT NULL,
      musculo TEXT NOT NULL,
      equipamento TEXT NOT NULL,
      categoria TEXT NOT NULL,
      instrucoes TEXT NOT NULL
    )''',
    '''
    CREATE TABLE treinos (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      nome TEXT NOT NULL,
      dia_semana INTEGER
    )''',
    '''
    CREATE TABLE treino_exercicios (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      treino_id INTEGER NOT NULL REFERENCES treinos(id) ON DELETE CASCADE,
      exercicio_id INTEGER NOT NULL REFERENCES exercicios(id),
      ordem INTEGER NOT NULL,
      series INTEGER NOT NULL,
      repeticoes INTEGER NOT NULL,
      descanso INTEGER NOT NULL,
      UNIQUE (treino_id, exercicio_id)
    )''',
    '''
    CREATE TABLE sessoes (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      treino_id INTEGER REFERENCES treinos(id) ON DELETE SET NULL,
      nome_treino TEXT NOT NULL,
      data TEXT NOT NULL,
      concluida INTEGER NOT NULL DEFAULT 0
    )''',
    '''
    CREATE TABLE series_feitas (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      sessao_id INTEGER NOT NULL REFERENCES sessoes(id) ON DELETE CASCADE,
      exercicio_id INTEGER NOT NULL REFERENCES exercicios(id),
      numero INTEGER NOT NULL,
      repeticoes INTEGER NOT NULL,
      carga REAL NOT NULL,
      UNIQUE (sessao_id, exercicio_id, numero)
    )''',
    '''
    CREATE TABLE conquistas (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      sessao_id INTEGER NOT NULL REFERENCES sessoes(id) ON DELETE CASCADE,
      exercicio_id INTEGER NOT NULL REFERENCES exercicios(id),
      tipo TEXT NOT NULL,
      antes REAL NOT NULL,
      depois REAL NOT NULL,
      carga REAL NOT NULL
    )''',
    'CREATE INDEX idx_series_exercicio ON series_feitas (exercicio_id)',
    'CREATE INDEX idx_sessoes_data ON sessoes (data)',
  ];

  // ---------------------------------------------------------------- exercícios

  /// "supino halteres" acha tudo que tem as duas palavras, em qualquer ordem.
  Future<List<Exercicio>> buscarExercicios(
    String texto,
    String? musculo,
  ) async {
    final condicoes = <String>[];
    final valores = <Object?>[];
    final palavras = normalizar(texto).split(' ');
    final primeira = palavras.first;
    for (final palavra in palavras) {
      if (palavra.isEmpty) continue;
      condicoes.add('busca LIKE ?'); // o ? é trocado pelo valor com segurança
      valores.add('%$palavra%');
    }
    if (musculo != null) {
      condicoes.add('musculo = ?');
      valores.add(musculo);
    }
    final linhas = await (await _db).query(
      'exercicios',
      where: condicoes.isEmpty ? null : condicoes.join(' AND '),
      whereArgs: valores.isEmpty ? null : valores,
      // Os de força primeiro, e na frente os que têm a palavra no começo do
      // nome. (normalizar só deixa letras e números, por isso é seguro aqui.)
      orderBy:
          "categoria <> 'Força', instr(busca, '$primeira'), "
          'length(nome), nome',
    );
    return linhas.map(Exercicio.doBanco).toList();
  }

  Future<List<String>> musculos() async {
    final linhas = await (await _db).rawQuery(
      'SELECT DISTINCT musculo FROM exercicios ORDER BY musculo',
    );
    return linhas.map((l) => l['musculo'] as String).toList();
  }

  Future<Exercicio> criarExercicio(String nome, String musculo) async {
    final db = await _db;
    final id = await db.insert('exercicios', {
      'nome': nome,
      'busca': normalizar('$nome $musculo'),
      'musculo': musculo,
      'equipamento': 'Criado por mim',
      'categoria': 'Força',
      'instrucoes': '',
    });
    final linhas = await db.query(
      'exercicios',
      where: 'id = ?',
      whereArgs: [id],
    );
    return Exercicio.doBanco(linhas.first);
  }

  // ------------------------------------------------------------------- treinos

  Future<List<Treino>> treinos() async {
    final linhas = await (await _db).rawQuery('''
      SELECT t.*, COUNT(te.id) AS total
      FROM treinos t
      LEFT JOIN treino_exercicios te ON te.treino_id = t.id
      GROUP BY t.id
      ORDER BY COALESCE(t.dia_semana, 8), t.id
    ''');
    return linhas.map(Treino.doBanco).toList();
  }

  Future<int> criarTreino(String nome, int? dia) async =>
      (await _db).insert('treinos', {'nome': nome, 'dia_semana': dia});

  Future<void> atualizarTreino(int id, String nome, int? dia) async {
    await (await _db).update(
      'treinos',
      {'nome': nome, 'dia_semana': dia},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// Apaga a ficha. O histórico do que tu já treinou continua guardado.
  Future<void> apagarTreino(int id) async {
    await (await _db).transaction((t) async {
      await t.delete(
        'sessoes',
        where: 'treino_id = ? AND concluida = 0',
        whereArgs: [id],
      );
      await t.delete('treinos', where: 'id = ?', whereArgs: [id]);
    });
  }

  Future<List<ItemTreino>> itensDoTreino(int treinoId) async {
    final linhas = await (await _db).rawQuery(
      '''
      SELECT e.*, te.id AS item_id, te.series, te.repeticoes, te.descanso
      FROM treino_exercicios te
      JOIN exercicios e ON e.id = te.exercicio_id
      WHERE te.treino_id = ?
      ORDER BY te.ordem, te.id
    ''',
      [treinoId],
    );
    return linhas
        .map(
          (l) => ItemTreino(
            id: l['item_id'] as int,
            exercicio: Exercicio.doBanco(l),
            series: l['series'] as int,
            repeticoes: l['repeticoes'] as int,
            descanso: l['descanso'] as int,
          ),
        )
        .toList();
  }

  /// Devolve false se o exercício já estava na ficha.
  Future<bool> adicionarAoTreino(int treinoId, int exercicioId) async {
    final db = await _db;
    final jaTem = await db.query(
      'treino_exercicios',
      where: 'treino_id = ? AND exercicio_id = ?',
      whereArgs: [treinoId, exercicioId],
    );
    if (jaTem.isNotEmpty) return false;

    final ultima = await db.rawQuery(
      'SELECT COALESCE(MAX(ordem), 0) AS m FROM treino_exercicios WHERE treino_id = ?',
      [treinoId],
    );
    await db.insert('treino_exercicios', {
      'treino_id': treinoId,
      'exercicio_id': exercicioId,
      'ordem': (ultima.first['m'] as int) + 1,
      'series': 3,
      'repeticoes': 10,
      'descanso': 60,
    });
    return true;
  }

  Future<void> atualizarItem(
    int itemId,
    int series,
    int repeticoes,
    int descanso,
  ) async {
    await (await _db).update(
      'treino_exercicios',
      {'series': series, 'repeticoes': repeticoes, 'descanso': descanso},
      where: 'id = ?',
      whereArgs: [itemId],
    );
  }

  Future<void> removerItem(int itemId) async {
    await (await _db).delete(
      'treino_exercicios',
      where: 'id = ?',
      whereArgs: [itemId],
    );
  }

  Future<void> salvarOrdem(List<ItemTreino> itens) async {
    final lote = (await _db).batch();
    for (var i = 0; i < itens.length; i++) {
      lote.update(
        'treino_exercicios',
        {'ordem': i},
        where: 'id = ?',
        whereArgs: [itens[i].id],
      );
    }
    await lote.commit(noResult: true);
  }

  // ----------------------------------------------------------- treinando agora

  /// Treino começado e ainda não concluído (se o app fechou no meio, por ex.).
  Future<Sessao?> sessaoAberta() async {
    final linhas = await (await _db).query(
      'sessoes',
      where: 'concluida = 0',
      orderBy: 'id DESC',
      limit: 1,
    );
    return linhas.isEmpty ? null : Sessao.doBanco(linhas.first);
  }

  Future<Sessao> iniciarSessao(Treino treino) async {
    final db = await _db;
    final id = await db.insert('sessoes', {
      'treino_id': treino.id,
      'nome_treino': treino.nome,
      'data': dataParaTexto(DateTime.now()),
      'inicio': DateTime.now().millisecondsSinceEpoch,
    });
    final linhas = await db.query('sessoes', where: 'id = ?', whereArgs: [id]);
    return Sessao.doBanco(linhas.first);
  }

  Future<void> apagarSessao(int id) async {
    await (await _db).delete('sessoes', where: 'id = ?', whereArgs: [id]);
  }

  /// Cada série é salva na hora em que tu marca, então nada se perde.
  Future<void> salvarSerie(int sessaoId, int exercicioId, Serie s) async {
    await (await _db).insert('series_feitas', {
      'sessao_id': sessaoId,
      'exercicio_id': exercicioId,
      'numero': s.numero,
      'repeticoes': s.repeticoes,
      'carga': s.carga,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> removerSerie(int sessaoId, int exercicioId, int numero) async {
    await (await _db).delete(
      'series_feitas',
      where: 'sessao_id = ? AND exercicio_id = ? AND numero = ?',
      whereArgs: [sessaoId, exercicioId, numero],
    );
  }

  Future<List<Serie>> seriesDaSessao(int sessaoId, int exercicioId) async =>
      _seriesDaSessao(await _db, sessaoId, exercicioId);

  Future<List<Serie>> _seriesDaSessao(
    DatabaseExecutor db,
    int sessaoId,
    int exercicioId,
  ) async {
    final linhas = await db.query(
      'series_feitas',
      where: 'sessao_id = ? AND exercicio_id = ?',
      whereArgs: [sessaoId, exercicioId],
      orderBy: 'numero',
    );
    return linhas.map(Serie.doBanco).toList();
  }

  /// Tudo que tu já fez desse exercício em treinos concluídos.
  Future<List<Serie>> seriesAnteriores(int exercicioId) async =>
      _seriesAnteriores(await _db, exercicioId);

  Future<List<Serie>> _seriesAnteriores(
    DatabaseExecutor db,
    int exercicioId,
  ) async {
    final linhas = await db.rawQuery(
      '''
      SELECT sf.* FROM series_feitas sf
      JOIN sessoes s ON s.id = sf.sessao_id
      WHERE sf.exercicio_id = ? AND s.concluida = 1
    ''',
      [exercicioId],
    );
    return linhas.map(Serie.doBanco).toList();
  }

  /// As séries da última vez, pra já deixar a carga preenchida.
  Future<List<Serie>> ultimaVez(int exercicioId) async {
    final linhas = await (await _db).rawQuery(
      '''
      SELECT * FROM series_feitas
      WHERE exercicio_id = ? AND sessao_id = (
        SELECT s.id FROM sessoes s
        JOIN series_feitas sf ON sf.sessao_id = s.id
        WHERE sf.exercicio_id = ? AND s.concluida = 1
        ORDER BY s.data DESC, s.id DESC LIMIT 1
      )
      ORDER BY numero
    ''',
      [exercicioId, exercicioId],
    );
    return linhas.map(Serie.doBanco).toList();
  }

  /// Conclui o treino: distribui os troféus, guarda quanto tempo durou e
  /// marca o dia no calendário.
  /// transaction = ou grava tudo, ou não grava nada.
  Future<
    ({
      List<Conquista> conquistas,
      int? duracao,
      double volume,
      double? volumeAnterior,
    })
  >
  concluirSessao(int sessaoId) async {
    int? duracao;
    await (await _db).transaction((t) async {
      final exercicios = await t.rawQuery(
        'SELECT DISTINCT exercicio_id FROM series_feitas WHERE sessao_id = ?',
        [sessaoId],
      );
      for (final linha in exercicios) {
        final exercicioId = linha['exercicio_id'] as int;
        final melhora = avaliarMelhora(
          await _seriesAnteriores(t, exercicioId),
          await _seriesDaSessao(t, sessaoId, exercicioId),
        );
        if (melhora == null) continue;
        await t.insert('conquistas', {
          'sessao_id': sessaoId,
          'exercicio_id': exercicioId,
          'tipo': melhora.tipo,
          'antes': melhora.antes,
          'depois': melhora.depois,
          'carga': melhora.carga,
        });
      }
      final linhas = await t.query(
        'sessoes',
        where: 'id = ?',
        whereArgs: [sessaoId],
      );
      final sessao = Sessao.doBanco(linhas.first);
      duracao = duracaoDoTreino(sessao.inicio, DateTime.now());
      await t.update(
        'sessoes',
        {'concluida': 1, 'duracao': duracao},
        where: 'id = ?',
        whereArgs: [sessaoId],
      );
    });
    final conquistas = await conquistasDaSessao(sessaoId);
    return (
      conquistas: conquistas,
      duracao: duracao,
      volume: await volumeDaSessao(sessaoId),
      volumeAnterior: await volumeDoTreinoAnterior(sessaoId),
    );
  }

  // -------------------------------------------------------------------- volume

  /// Soma de carga x repetições de todas as séries do treino.
  Future<double> volumeDaSessao(int sessaoId) async {
    final linhas = await (await _db).rawQuery(
      '''
      SELECT COALESCE(SUM(carga * repeticoes), 0) AS volume
      FROM series_feitas WHERE sessao_id = ?
    ''',
      [sessaoId],
    );
    return (linhas.first['volume'] as num).toDouble();
  }

  /// Volume da última vez que tu fez esta mesma ficha, pra comparar.
  /// null = primeira vez (ou a ficha foi apagada).
  Future<double?> volumeDoTreinoAnterior(int sessaoId) async {
    final linhas = await (await _db).rawQuery(
      '''
      SELECT (SELECT COALESCE(SUM(sf.carga * sf.repeticoes), 0)
              FROM series_feitas sf WHERE sf.sessao_id = a.id) AS volume
      FROM sessoes atual
      JOIN sessoes a ON a.treino_id = atual.treino_id AND a.id <> atual.id
      WHERE atual.id = ? AND a.concluida = 1
        AND (a.data < atual.data OR (a.data = atual.data AND a.id < atual.id))
      ORDER BY a.data DESC, a.id DESC LIMIT 1
    ''',
      [sessaoId],
    );
    return linhas.isEmpty ? null : (linhas.first['volume'] as num).toDouble();
  }

  /// Volume de cada dia treinado entre duas datas (data -> kg).
  Future<Map<String, double>> volumePorDia(DateTime de, DateTime ate) async {
    final linhas = await (await _db).rawQuery(
      '''
      SELECT s.data, COALESCE(SUM(sf.carga * sf.repeticoes), 0) AS volume
      FROM sessoes s LEFT JOIN series_feitas sf ON sf.sessao_id = s.id
      WHERE s.concluida = 1 AND s.data BETWEEN ? AND ?
      GROUP BY s.data
    ''',
      [dataParaTexto(de), dataParaTexto(ate)],
    );
    return {
      for (final l in linhas)
        l['data'] as String: (l['volume'] as num).toDouble(),
    };
  }

  // ----------------------------------------------------- calendário e histórico

  Future<List<Conquista>> conquistasDaSessao(int sessaoId) async {
    final linhas = await (await _db).rawQuery(
      '''
      SELECT c.*, e.nome FROM conquistas c
      JOIN exercicios e ON e.id = c.exercicio_id
      WHERE c.sessao_id = ? ORDER BY c.id
    ''',
      [sessaoId],
    );
    return linhas
        .map(
          (l) => Conquista(
            exercicioId: l['exercicio_id'] as int,
            nomeExercicio: l['nome'] as String,
            melhora: Melhora(
              tipo: l['tipo'] as String,
              antes: (l['antes'] as num).toDouble(),
              depois: (l['depois'] as num).toDouble(),
              carga: (l['carga'] as num).toDouble(),
            ),
          ),
        )
        .toList();
  }

  /// Dias treinados entre duas datas. O valor diz quantos troféus teve no dia.
  Future<Map<String, int>> diasTreinados(DateTime de, DateTime ate) async {
    final linhas = await (await _db).rawQuery(
      '''
      SELECT s.data, COUNT(c.id) AS trofeus
      FROM sessoes s LEFT JOIN conquistas c ON c.sessao_id = s.id
      WHERE s.concluida = 1 AND s.data BETWEEN ? AND ?
      GROUP BY s.data
    ''',
      [dataParaTexto(de), dataParaTexto(ate)],
    );
    return {for (final l in linhas) l['data'] as String: l['trofeus'] as int};
  }

  Future<List<Sessao>> sessoesDoDia(String data) async {
    final linhas = await (await _db).query(
      'sessoes',
      where: 'concluida = 1 AND data = ?',
      whereArgs: [data],
      orderBy: 'id',
    );
    return linhas.map(Sessao.doBanco).toList();
  }

  Future<List<ExercicioFeito>> feitosNaSessao(int sessaoId) =>
      _feitos('s.id = ?', sessaoId);

  /// Histórico de um exercício, do mais novo pro mais antigo.
  Future<List<ExercicioFeito>> historicoDoExercicio(int exercicioId) =>
      _feitos('s.concluida = 1 AND e.id = ?', exercicioId);

  Future<List<ExercicioFeito>> _feitos(String filtro, int valor) async {
    final linhas = await (await _db).rawQuery(
      '''
      SELECT sf.*, s.data, e.nome
      FROM series_feitas sf
      JOIN sessoes s ON s.id = sf.sessao_id
      JOIN exercicios e ON e.id = sf.exercicio_id
      WHERE $filtro
      ORDER BY s.data DESC, s.id DESC,
        (SELECT MIN(x.id) FROM series_feitas x
         WHERE x.sessao_id = sf.sessao_id AND x.exercicio_id = sf.exercicio_id),
        sf.numero
    ''',
      [valor],
    );

    // Junta as séries do mesmo exercício no mesmo treino.
    final grupos = <String, ExercicioFeito>{};
    for (final l in linhas) {
      final chave = '${l['sessao_id']}-${l['exercicio_id']}';
      final grupo = grupos.putIfAbsent(
        chave,
        () => ExercicioFeito(
          exercicioId: l['exercicio_id'] as int,
          nome: l['nome'] as String,
          data: l['data'] as String,
          series: [],
        ),
      );
      grupo.series.add(Serie.doBanco(l));
    }
    return grupos.values.toList();
  }

  // -------------------------------------------------------- perfil e evolução

  Future<Perfil?> perfil() async {
    final linhas = await (await _db).query('perfil');
    if (linhas.isEmpty) return null;
    final l = linhas.first;
    return Perfil(
      nascimento: DateTime.parse(l['nascimento'] as String),
      altura: (l['altura'] as num).toDouble(),
      pesoMeta: (l['peso_meta'] as num?)?.toDouble(),
    );
  }

  Future<void> salvarPerfil(Perfil perfil) async {
    await (await _db).insert('perfil', {
      'id': 1, // só existe um perfil: o teu
      'nascimento': dataParaTexto(perfil.nascimento),
      'altura': perfil.altura,
      'peso_meta': perfil.pesoMeta,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<List<Medida>> medidas() async {
    final linhas = await (await _db).query('medidas', orderBy: 'data');
    return linhas.map(Medida.doBanco).toList();
  }

  /// Um registro por dia: salvar de novo no mesmo dia corrige o anterior.
  Future<void> salvarMedida(Medida m) async {
    await (await _db).insert('medidas', {
      'data': m.data,
      'peso': m.peso,
      ...m.corpo,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  /// Muda só o peso de hoje e mantém as outras medidas do dia.
  Future<void> salvarPesoDeHoje(double peso) async {
    final hoje = dataParaTexto(DateTime.now());
    final corpo = <String, double>{
      for (final m in await medidas())
        if (m.data == hoje) ...m.corpo,
    };
    await salvarMedida(Medida(data: hoje, peso: peso, corpo: corpo));
  }

  Future<void> apagarMedida(String data) async {
    await (await _db).delete('medidas', where: 'data = ?', whereArgs: [data]);
  }

  /// Exercícios que tu já fez, os mais repetidos primeiro.
  Future<List<({int id, String nome})>> exerciciosFeitos() async {
    final linhas = await (await _db).rawQuery('''
      SELECT e.id, e.nome, COUNT(DISTINCT s.id) AS vezes
      FROM series_feitas sf
      JOIN sessoes s ON s.id = sf.sessao_id
      JOIN exercicios e ON e.id = sf.exercicio_id
      WHERE s.concluida = 1
      GROUP BY e.id ORDER BY vezes DESC, e.nome
    ''');
    return [
      for (final l in linhas) (id: l['id'] as int, nome: l['nome'] as String),
    ];
  }

  /// A maior carga de cada dia. Sem carga nenhuma, usa as repetições.
  Future<Evolucao> evolucao(int exercicioId, DateTime de, DateTime ate) async {
    final linhas = await (await _db).rawQuery(
      '''
      SELECT s.data, MAX(sf.carga) AS carga, MAX(sf.repeticoes) AS reps
      FROM series_feitas sf JOIN sessoes s ON s.id = sf.sessao_id
      WHERE s.concluida = 1 AND sf.exercicio_id = ? AND s.data BETWEEN ? AND ?
      GROUP BY s.data ORDER BY s.data
    ''',
      [exercicioId, dataParaTexto(de), dataParaTexto(ate)],
    );
    final temCarga = linhas.any((l) => (l['carga'] as num) > 0);
    return Evolucao(
      unidade: temCarga ? 'kg' : 'reps',
      pontos: [
        for (final l in linhas)
          PontoGrafico(
            DateTime.parse(l['data'] as String),
            (l[temCarga ? 'carga' : 'reps'] as num).toDouble(),
          ),
      ],
    );
  }

  Future<ResumoMes> resumoDoMes(DateTime de, DateTime ate) async {
    final linhas = await (await _db).rawQuery(
      '''
      SELECT COUNT(*) AS treinos, COALESCE(SUM(duracao), 0) AS segundos
      FROM sessoes WHERE concluida = 1 AND data BETWEEN ? AND ?
    ''',
      [dataParaTexto(de), dataParaTexto(ate)],
    );
    final volume = await volumePorDia(de, ate);
    return ResumoMes(
      treinos: linhas.first['treinos'] as int,
      segundos: linhas.first['segundos'] as int,
      volume: volume.values.fold(0, (soma, kg) => soma + kg),
    );
  }

  // -------------------------------------------------------------------- backup

  /// Faz uma cópia do arquivo do banco e devolve onde ela está.
  Future<String> gerarBackup() async {
    await _fechar(); // fecha antes, pra copiar o arquivo inteiro
    final destino = p.join(
      Directory.systemTemp.path,
      'goxtosofit-backup-${dataParaTexto(DateTime.now())}.db',
    );
    await File(await _caminho()).copy(destino);
    return destino;
  }

  /// Troca todos os dados pelos do backup. Devolve false se o arquivo
  /// escolhido não for um backup do GoxtosoFit (e aí não mexe em nada).
  Future<bool> restaurarBackup(Uint8List conteudo) async {
    final teste = File('${await _caminho()}.teste');
    await teste.writeAsBytes(conteudo, flush: true);
    try {
      if (!await _backupValido(teste.path)) return false;
      await _fechar();
      await teste.copy(await _caminho());
      return true;
    } finally {
      if (await teste.exists()) await teste.delete();
    }
  }

  Future<bool> _backupValido(String caminho) async {
    Database? db;
    try {
      db = await openDatabase(caminho, readOnly: true, singleInstance: false);
      final v = await db.rawQuery('PRAGMA user_version');
      final versaoDoArquivo = v.first.values.first as int;
      // Backup antigo também serve: ele é atualizado quando o app abrir.
      if (versaoDoArquivo < 1 || versaoDoArquivo > versao) return false;
      final linhas = await db.rawQuery('''
        SELECT COUNT(*) AS n FROM sqlite_master WHERE type = 'table' AND name IN
        ('exercicios', 'treinos', 'treino_exercicios', 'sessoes',
         'series_feitas', 'conquistas')
      ''');
      return linhas.first['n'] == 6;
    } catch (_) {
      return false;
    } finally {
      await db?.close();
    }
  }

  Future<void> _fechar() async {
    final db = await _db;
    _aberto = null;
    await db.close();
  }
}
