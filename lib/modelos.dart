// MODELOS: o "formato" de cada coisa que o app conhece.
// O banco devolve linhas soltas (Map); aqui a gente transforma cada linha
// num objeto com nome e tipo certo.

class Exercicio {
  final int id;
  final String? codigo; // nome das fotos; null nos exercícios que tu criar
  final String nome;
  final String musculo;
  final String equipamento;
  final String instrucoes;

  Exercicio({
    required this.id,
    required this.codigo,
    required this.nome,
    required this.musculo,
    required this.equipamento,
    required this.instrucoes,
  });

  factory Exercicio.doBanco(Map<String, Object?> linha) => Exercicio(
        id: linha['id'] as int,
        codigo: linha['codigo'] as String?,
        nome: linha['nome'] as String,
        musculo: linha['musculo'] as String,
        equipamento: linha['equipamento'] as String,
        instrucoes: linha['instrucoes'] as String,
      );

  /// Cada exercício tem duas fotos: 0 = início, 1 = fim do movimento.
  String? foto(int numero) =>
      codigo == null ? null : 'assets/fotos/${codigo}_$numero.webp';
}

/// Uma ficha, por exemplo "Treino A - Peito".
class Treino {
  final int id;
  final String nome;
  final int? diaSemana; // 1 = segunda ... 7 = domingo, null = sem dia fixo
  final int totalExercicios;

  Treino({
    required this.id,
    required this.nome,
    required this.diaSemana,
    required this.totalExercicios,
  });

  factory Treino.doBanco(Map<String, Object?> linha) => Treino(
        id: linha['id'] as int,
        nome: linha['nome'] as String,
        diaSemana: linha['dia_semana'] as int?,
        totalExercicios: (linha['total'] as int?) ?? 0,
      );
}

/// Um exercício dentro de uma ficha, com a meta de séries e repetições.
class ItemTreino {
  final int id;
  final Exercicio exercicio;
  final int series;
  final int repeticoes;
  final int descanso; // em segundos

  ItemTreino({
    required this.id,
    required this.exercicio,
    required this.series,
    required this.repeticoes,
    required this.descanso,
  });
}

/// Uma série que tu realmente fez.
class Serie {
  final int numero;
  final int repeticoes;
  final double carga;

  Serie({required this.numero, required this.repeticoes, required this.carga});

  factory Serie.doBanco(Map<String, Object?> linha) => Serie(
        numero: linha['numero'] as int,
        repeticoes: linha['repeticoes'] as int,
        carga: (linha['carga'] as num).toDouble(),
      );
}

/// Um dia de treino: a ficha que tu abriu naquela data.
class Sessao {
  final int id;
  final int? treinoId;
  final String nomeTreino;
  final String data;
  final DateTime? inicio; // hora em que tu tocou em "Começar"
  final int? duracao; // em segundos, só depois de concluir

  Sessao({
    required this.id,
    required this.treinoId,
    required this.nomeTreino,
    required this.data,
    required this.inicio,
    required this.duracao,
  });

  factory Sessao.doBanco(Map<String, Object?> linha) => Sessao(
        id: linha['id'] as int,
        treinoId: linha['treino_id'] as int?,
        nomeTreino: linha['nome_treino'] as String,
        data: linha['data'] as String,
        inicio: linha['inicio'] == null
            ? null
            : DateTime.fromMillisecondsSinceEpoch(linha['inicio'] as int),
        duracao: linha['duracao'] as int?,
      );
}

/// O que melhorou (resultado da regra do troféu).
class Melhora {
  final String tipo; // 'carga' ou 'repeticoes'
  final double antes;
  final double depois;
  final double carga;

  Melhora({
    required this.tipo,
    required this.antes,
    required this.depois,
    required this.carga,
  });
}

/// Um troféu já guardado, com o nome do exercício.
class Conquista {
  final int exercicioId;
  final String nomeExercicio;
  final Melhora melhora;

  Conquista({
    required this.exercicioId,
    required this.nomeExercicio,
    required this.melhora,
  });
}

/// Um exercício dentro do histórico: nome + séries feitas.
class ExercicioFeito {
  final int exercicioId;
  final String nome;
  final String data;
  final List<Serie> series;

  ExercicioFeito({
    required this.exercicioId,
    required this.nome,
    required this.data,
    required this.series,
  });
}

/// Teus dados fixos. O peso muda sempre, por isso fica nas medidas.
class Perfil {
  final DateTime nascimento;
  final double altura; // em centímetros
  final double? pesoMeta;

  Perfil(
      {required this.nascimento, required this.altura, required this.pesoMeta});
}

/// As medidas que existem: nome da coluna no banco -> nome na tela.
const nomesDasMedidas = {
  'peito': 'Peito',
  'braco': 'Braço',
  'cintura': 'Cintura',
  'quadril': 'Quadril',
  'coxa': 'Coxa',
  'panturrilha': 'Panturrilha',
};

/// O que tu mediu num dia. Pode ter só o peso, só a cintura...
class Medida {
  final String data;
  final double? peso;
  final Map<String, double> corpo;

  Medida({required this.data, required this.peso, required this.corpo});

  factory Medida.doBanco(Map<String, Object?> linha) => Medida(
        data: linha['data'] as String,
        peso: (linha['peso'] as num?)?.toDouble(),
        corpo: {
          for (final chave in nomesDasMedidas.keys)
            if (linha[chave] != null) chave: (linha[chave] as num).toDouble(),
        },
      );
}

/// Um pontinho do gráfico.
class PontoGrafico {
  final DateTime data;
  final double valor;

  PontoGrafico(this.data, this.valor);
}

/// Evolução de um exercício: em kg, ou em reps se for com o peso do corpo.
class Evolucao {
  final String unidade;
  final List<PontoGrafico> pontos;

  Evolucao({required this.unidade, required this.pontos});
}

class ResumoMes {
  final int treinos;
  final int segundos;

  ResumoMes({required this.treinos, required this.segundos});
}

/// Resultado da conta do IMC. Os campos ficam null quando a faixa de adulto
/// não vale (menos de 20 anos).
class AvaliacaoPeso {
  final double imc;
  final double peso;
  final String? classificacao;
  final double? minimo;
  final double? maximo;

  AvaliacaoPeso({
    required this.imc,
    required this.peso,
    this.classificacao,
    this.minimo,
    this.maximo,
  });
}
