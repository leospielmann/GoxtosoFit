// ABA PERFIL: teus dados, IMC, meta, medidas e os gráficos de evolução.

import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../banco.dart';
import '../cores.dart';
import '../modelos.dart';
import '../regras.dart';
import 'comuns.dart';
import 'formularios_perfil.dart';
import 'graficos.dart';

class TelaPerfil extends StatefulWidget {
  const TelaPerfil({super.key});

  @override
  State<TelaPerfil> createState() => _TelaPerfilState();
}

class _TelaPerfilState extends State<TelaPerfil> {
  bool _carregando = true;
  Perfil? _perfil;
  List<Medida> _medidas = []; // da mais antiga pra mais nova

  late DateTime _mes; // sempre o dia 1
  ResumoMes _resumo = ResumoMes(treinos: 0, segundos: 0);
  Map<String, int> _trofeusPorDia = {};
  Map<String, double> _volumePorDia = {};
  List<({int id, String nome})> _exercicios = [];
  int? _exercicioId;
  Evolucao _evolucao = Evolucao(unidade: 'kg', pontos: []);

  @override
  void initState() {
    super.initState();
    final hoje = DateTime.now();
    _mes = DateTime(hoje.year, hoje.month);
    _carregar();
  }

  Future<void> _carregar() async {
    final banco = Banco.instancia;
    final perfil = await banco.perfil();
    final medidas = await banco.medidas();
    final exercicios = await banco.exerciciosFeitos();
    if (!mounted) return;
    setState(() {
      _perfil = perfil;
      _medidas = medidas;
      _exercicios = exercicios;
      _exercicioId ??= exercicios.isEmpty ? null : exercicios.first.id;
      _carregando = false;
    });
    await _carregarMes();
  }

  Future<void> _carregarMes() async {
    final mes = _mes;
    final exercicioId = _exercicioId;
    final fim = DateTime(mes.year, mes.month + 1, 0);
    final banco = Banco.instancia;
    final resumo = await banco.resumoDoMes(mes, fim);
    final trofeus = await banco.diasTreinados(mes, fim);
    final volume = await banco.volumePorDia(mes, fim);
    final evolucao = exercicioId == null
        ? Evolucao(unidade: 'kg', pontos: [])
        : await banco.evolucao(exercicioId, mes, fim);
    if (!mounted || mes != _mes || exercicioId != _exercicioId) return;
    setState(() {
      _resumo = resumo;
      _trofeusPorDia = trofeus;
      _volumePorDia = volume;
      _evolucao = evolucao;
    });
  }

  void _mudarMes(int quanto) {
    setState(() => _mes = DateTime(_mes.year, _mes.month + quanto));
    _carregarMes();
  }

  Future<void> _abrir(Widget tela) async {
    await Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (contexto) => tela),
    );
    await _carregar();
  }

  Future<void> _apagarMedida(Medida medida) async {
    final certeza = await confirmar(
      context,
      titulo: 'Apagar medidas',
      texto: 'As medidas de ${dataBonita(medida.data)} vão ser apagadas.',
      botao: 'Apagar',
    );
    if (!certeza) return;
    await Banco.instancia.apagarMedida(medida.data);
    await _carregar();
  }

  List<PontoGrafico> get _pesos => [
    for (final m in _medidas)
      if (m.peso != null) PontoGrafico(DateTime.parse(m.data), m.peso!),
  ];

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Meu perfil'),
        actions: [
          IconButton(
            tooltip: 'Editar dados',
            icon: const Icon(Icons.edit),
            onPressed: _carregando
                ? null
                : () => _abrir(
                    TelaEditarPerfil(
                      perfil: _perfil,
                      pesoAtual: _pesos.isEmpty ? null : _pesos.last.valor,
                    ),
                  ),
          ),
        ],
      ),
      body: _carregando
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _cartaoCorpo(),
                if (_perfil != null) ...[
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: () =>
                        _abrir(TelaRegistrarMedidas(medidas: _medidas)),
                    icon: const Icon(Icons.straighten),
                    label: const Text('Registrar peso e medidas'),
                  ),
                ],
                if (_pesos.length > 1) _cartaoPeso(),
                if (_medidas.isNotEmpty) _cartaoMedidas(),
                const SizedBox(height: 24),
                Text('Evolução nos treinos', style: textos.titleLarge),
                Row(
                  children: [
                    IconButton(
                      tooltip: 'Mês anterior',
                      onPressed: () => _mudarMes(-1),
                      icon: const Icon(Icons.chevron_left),
                    ),
                    Expanded(
                      child: Text(
                        '${nomesDosMeses[_mes.month - 1]} ${_mes.year}',
                        textAlign: TextAlign.center,
                        style: textos.titleMedium,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Próximo mês',
                      onPressed: () => _mudarMes(1),
                      icon: const Icon(Icons.chevron_right),
                    ),
                  ],
                ),
                _numerosDoMes(),
                _cartaoVolume(),
                _cartaoCarga(),
                _cartaoSemanas(),
              ],
            ),
    );
  }

  // --------------------------------------------------------------- meu corpo

  Widget _cartaoCorpo() {
    final perfil = _perfil;
    final textos = Theme.of(context).textTheme;
    if (perfil == null || _pesos.isEmpty) {
      return _Cartao(
        titulo: 'Teus dados',
        filhos: [
          const Text(
            'Coloca teu peso, altura e idade pra ver o IMC, '
            'a tua meta e quanto falta pra chegar nela.',
          ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: () =>
                _abrir(TelaEditarPerfil(perfil: perfil, pesoAtual: null)),
            child: const Text('Preencher'),
          ),
        ],
      );
    }

    final peso = _pesos.last.valor;
    final idade = calcularIdade(perfil.nascimento, DateTime.now());
    final avaliacao = avaliarPeso(peso, perfil.altura, idade);
    final classe = avaliacao.classificacao;

    return _Cartao(
      titulo: '$idade anos · ${textoNumero(perfil.altura)} cm',
      filhos: [
        Text('${textoNumero(peso)} kg', style: textos.displaySmall),
        Text(
          'IMC ${textoNumero(avaliacao.imc)}'
          '${classe == null ? '' : ' · $classe'}',
        ),
        const SizedBox(height: 12),
        Text(textoFaixa(avaliacao)),
        ..._linhasDaMeta(perfil, peso, avaliacao),
        const SizedBox(height: 12),
        const Text(
          'O IMC não separa músculo de gordura: quem treina pesado pode dar '
          'acima da faixa sem ter gordura sobrando. Usa como uma ideia geral.',
          style: TextStyle(color: corTextoFraco, fontSize: 12),
        ),
      ],
    );
  }

  List<Widget> _linhasDaMeta(Perfil perfil, double peso, AvaliacaoPeso a) {
    final meta = perfil.pesoMeta;
    if (meta == null) return const [];
    final minimo = a.minimo;
    final comeco = _pesos.first.valor;
    return [
      const Divider(height: 32),
      Text(
        'Minha meta: ${textoNumero(meta)} kg',
        style: Theme.of(context).textTheme.titleMedium,
      ),
      const SizedBox(height: 8),
      // A barra enche devagar até onde tu está.
      TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: progressoDaMeta(comeco, peso, meta)),
        duration: const Duration(milliseconds: 900),
        curve: Curves.easeOutCubic,
        builder: (contexto, parte, _) => LinearProgressIndicator(
          value: parte,
          minHeight: 8,
          borderRadius: BorderRadius.circular(4),
          color: corDestaque,
          backgroundColor: corFundo,
        ),
      ),
      const SizedBox(height: 8),
      Text(textoMeta(comeco, peso, meta)),
      if (minimo != null && meta < minimo)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(
            'Atenção: essa meta fica abaixo da faixa adequada pra '
            'tua altura (${textoNumero(minimo)} kg). Vale conversar com um '
            'nutricionista ou médico antes.',
          ),
        ),
    ];
  }

  Widget _cartaoPeso() {
    final meta = _perfil?.pesoMeta;
    return _Cartao(
      titulo: 'Meu peso',
      filhos: [
        GraficoLinha(pontos: _pesos, unidade: 'kg', meta: meta),
        if (meta != null)
          Text(
            'Linha tracejada: meta de ${textoNumero(meta)} kg',
            style: const TextStyle(color: corTextoFraco, fontSize: 12),
          ),
      ],
    );
  }

  Widget _cartaoMedidas() {
    return _Cartao(
      titulo: 'Minhas medidas',
      filhos: [
        for (final campo in nomesDasMedidas.entries) ..._linhaMedida(campo),
        ExpansionTile(
          tilePadding: EdgeInsets.zero,
          shape: const Border(),
          title: const Text('Ver todos os registros'),
          children: [
            for (final medida in _medidas.reversed)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(dataBonita(medida.data)),
                subtitle: Text(
                  [
                    if (medida.peso != null) '${textoNumero(medida.peso!)} kg',
                    for (final m in medida.corpo.entries)
                      '${nomesDasMedidas[m.key]} ${textoNumero(m.value)} cm',
                  ].join(' · '),
                ),
                trailing: IconButton(
                  tooltip: 'Apagar',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () => _apagarMedida(medida),
                ),
              ),
          ],
        ),
      ],
    );
  }

  /// Valor atual e quanto mudou desde o primeiro registro.
  List<Widget> _linhaMedida(MapEntry<String, String> campo) {
    final valores = [
      for (final m in _medidas)
        if (m.corpo[campo.key] != null) m.corpo[campo.key]!,
    ];
    if (valores.isEmpty) return const [];
    final mudou = valores.last - valores.first;
    return [
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            Expanded(child: Text(campo.value)),
            Text('${textoNumero(valores.last)} cm'),
            SizedBox(
              width: 88,
              child: Text(
                valores.length < 2 ? '' : textoDiferenca(mudou, 'cm'),
                textAlign: TextAlign.end,
                style: const TextStyle(color: corTextoFraco),
              ),
            ),
          ],
        ),
      ),
    ];
  }

  // -------------------------------------------------------- evolução no mês

  Widget _numerosDoMes() {
    final trofeus = _trofeusPorDia.values.fold<int>(0, (a, b) => a + b);
    return Row(
      children: [
        _Numero(valor: '${_resumo.treinos}', nome: 'Treinos'),
        _Numero(valor: textoDuracao(_resumo.segundos), nome: 'Tempo'),
        _Numero(valor: textoVolumeCurto(_resumo.volume), nome: 'Volume'),
        _Numero(valor: '$trofeus', nome: 'Troféus'),
      ],
    );
  }

  Widget _cartaoCarga() {
    final pontos = _evolucao.pontos;
    final unidade = _evolucao.unidade;
    return _Cartao(
      titulo: 'Progressão de carga',
      filhos: [
        if (_exercicios.isEmpty)
          const Text('Conclui teu primeiro treino pra ver a evolução aqui.')
        else ...[
          DropdownButton<int>(
            value: _exercicioId,
            isExpanded: true,
            dropdownColor: corCartao,
            items: [
              for (final e in _exercicios)
                DropdownMenuItem(
                  value: e.id,
                  child: Text(e.nome, overflow: TextOverflow.ellipsis),
                ),
            ],
            onChanged: (id) {
              setState(() => _exercicioId = id);
              _carregarMes();
            },
          ),
          const SizedBox(height: 8),
          if (pontos.isEmpty)
            const Text('Nenhum registro desse exercício no mês.')
          else ...[
            if (pontos.length > 1)
              Text(
                'No mês: ${textoDiferenca(pontos.last.valor - pontos.first.valor, unidade)}',
                style: Theme.of(context).textTheme.titleMedium,
              ),
            GraficoLinha(
              key: ValueKey('$_exercicioId $_mes'),
              pontos: pontos,
              unidade: unidade,
            ),
          ],
        ],
      ],
    );
  }

  /// Soma um valor por dia em blocos de 7 dias: "1 a 7", "8 a 14"...
  ({List<String> nomes, List<double> valores}) _porSemana(
    Map<String, num> porDia,
  ) {
    final ultimoDia = DateTime(_mes.year, _mes.month + 1, 0).day;
    final nomes = <String>[];
    final valores = <double>[];
    for (var dia = 1; dia <= ultimoDia; dia += 7) {
      final fim = min(dia + 6, ultimoDia);
      nomes.add(dia == fim ? '$dia' : '$dia a $fim');
      var total = 0.0;
      for (var d = dia; d <= fim; d++) {
        final data = dataParaTexto(DateTime(_mes.year, _mes.month, d));
        total += porDia[data] ?? 0;
      }
      valores.add(total);
    }
    return (nomes: nomes, valores: valores);
  }

  Widget _cartaoVolume() {
    final semanas = _porSemana(_volumePorDia);
    return _Cartao(
      titulo: 'Volume por semana',
      filhos: [
        Text(
          'Volume = carga x repetições de todas as séries. '
          'No mês: ${textoVolume(_resumo.volume)}.',
          style: const TextStyle(color: corTextoFraco, fontSize: 12),
        ),
        const SizedBox(height: 12),
        GraficoBarras(
          key: ValueKey('volume $_mes'),
          nomes: semanas.nomes,
          valores: semanas.valores,
          formatar: textoVolumeCurto,
        ),
      ],
    );
  }

  Widget _cartaoSemanas() {
    final semanas = _porSemana(_trofeusPorDia);
    return _Cartao(
      titulo: 'Troféus por semana',
      filhos: [
        GraficoBarras(
          key: ValueKey('trofeus $_mes'),
          nomes: semanas.nomes,
          valores: semanas.valores,
        ),
      ],
    );
  }
}

class _Cartao extends StatelessWidget {
  const _Cartao({required this.titulo, required this.filhos});

  final String titulo;
  final List<Widget> filhos;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(top: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(titulo, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 12),
            ...filhos,
          ],
        ),
      ),
    );
  }
}

class _Numero extends StatelessWidget {
  const _Numero({required this.valor, required this.nome});

  final String valor;
  final String nome;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Card(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
          child: Column(
            children: [
              FittedBox(
                child: Text(
                  valor,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              Text(nome, style: const TextStyle(color: corTextoFraco)),
            ],
          ),
        ),
      ),
    );
  }
}
