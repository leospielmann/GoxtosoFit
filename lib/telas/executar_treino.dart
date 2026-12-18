// TREINANDO: marca cada série com carga e repetições, conta o descanso
// e mostra o troféu quando tu melhora.

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../banco.dart';
import '../cores.dart';
import '../modelos.dart';
import '../regras.dart';
import 'comuns.dart';
import 'detalhe_exercicio.dart';

/// Uma linha da tabela: dois campos e o "feito".
class _Linha {
  _Linha(String carga, String repeticoes, this.feita)
    : carga = TextEditingController(text: carga),
      repeticoes = TextEditingController(text: repeticoes);

  final TextEditingController carga;
  final TextEditingController repeticoes;
  Serie? feita; // null = ainda não fez

  void dispose() {
    carga.dispose();
    repeticoes.dispose();
  }
}

/// Um exercício na tela, com as linhas dele.
class _Bloco {
  _Bloco(this.item, this.linhas, this.anteriores, this.ultimaVez);

  final ItemTreino item;
  final List<_Linha> linhas;
  final List<Serie> anteriores; // tudo que já fez antes
  final List<Serie> ultimaVez; // só o último treino

  List<Serie> get feitas => [
    for (final linha in linhas)
      if (linha.feita != null) linha.feita!,
  ];

  Melhora? get melhora => avaliarMelhora(anteriores, feitas);

  /// Quantos kg tu já levantou nesse exercício hoje.
  double get volume => volumeDasSeries(feitas);
}

class TelaExecutarTreino extends StatefulWidget {
  const TelaExecutarTreino({super.key, required this.sessao});

  final Sessao sessao;

  @override
  State<TelaExecutarTreino> createState() => _TelaExecutarTreinoState();
}

class _TelaExecutarTreinoState extends State<TelaExecutarTreino> {
  List<_Bloco> _blocos = [];
  bool _carregando = true;
  bool _concluindo = false;

  Timer? _relogio;
  DateTime? _fimDoDescanso;
  int _totalDescanso = 1; // em segundos, pra desenhar a barrinha

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  @override
  void dispose() {
    _relogio?.cancel();
    for (final bloco in _blocos) {
      for (final linha in bloco.linhas) {
        linha.dispose();
      }
    }
    super.dispose();
  }

  Future<void> _carregar() async {
    final banco = Banco.instancia;
    final treinoId = widget.sessao.treinoId;
    final itens = treinoId == null
        ? <ItemTreino>[]
        : await banco.itensDoTreino(treinoId);
    final blocos = <_Bloco>[];

    for (final item in itens) {
      final id = item.exercicio.id;
      final anteriores = await banco.seriesAnteriores(id);
      final ultima = await banco.ultimaVez(id);
      final jaFeitas = await banco.seriesDaSessao(widget.sessao.id, id);

      var total = item.series;
      for (final s in jaFeitas) {
        if (s.numero > total) total = s.numero;
      }
      blocos.add(
        _Bloco(
          item,
          [
            for (var n = 1; n <= total; n++)
              _criarLinha(item, _daLista(jaFeitas, n), _daLista(ultima, n)),
          ],
          anteriores,
          ultima,
        ),
      );
    }

    if (!mounted) return;
    setState(() {
      _blocos = blocos;
      _carregando = false;
    });
  }

  Serie? _daLista(List<Serie> series, int numero) {
    for (final s in series) {
      if (s.numero == numero) return s;
    }
    return null;
  }

  /// Preenche com o que já marcou hoje; senão, com a última vez; senão, a meta.
  _Linha _criarLinha(ItemTreino item, Serie? feita, Serie? ultima) {
    final base = feita ?? ultima;
    final carga = base == null || base.carga == 0 ? '' : textoCarga(base.carga);
    final reps = (base?.repeticoes ?? item.repeticoes).toString();
    return _Linha(carga, reps, feita);
  }

  Future<void> _marcar(_Bloco bloco, int indice) async {
    final linha = bloco.linhas[indice];
    final numero = indice + 1;
    final exercicioId = bloco.item.exercicio.id;

    // Tocar de novo desmarca, pra poder corrigir.
    if (linha.feita != null) {
      setState(() => linha.feita = null);
      await Banco.instancia.removerSerie(widget.sessao.id, exercicioId, numero);
      return;
    }

    final carga = lerCarga(linha.carga.text);
    final repeticoes = int.tryParse(linha.repeticoes.text.trim());
    if (carga == null || repeticoes == null || repeticoes < 1) {
      avisar(context, 'Confere a carga e as repetições dessa série.');
      return;
    }

    final serie = Serie(numero: numero, repeticoes: repeticoes, carga: carga);
    final jaTinhaTrofeu = bloco.melhora != null;
    FocusScope.of(context).unfocus(); // fecha o teclado
    HapticFeedback.lightImpact();
    setState(() => linha.feita = serie);
    _comecarDescanso(bloco.item.descanso);
    await Banco.instancia.salvarSerie(widget.sessao.id, exercicioId, serie);

    final melhora = bloco.melhora;
    if (mounted && !jaTinhaTrofeu && melhora != null) {
      HapticFeedback.heavyImpact();
      avisar(context, '🏆 Tu melhorou! ${textoMelhora(melhora)}');
    }
  }

  void _maisUmaSerie(_Bloco bloco) {
    final ultima = bloco.linhas.last;
    setState(
      () => bloco.linhas.add(
        _Linha(ultima.carga.text, ultima.repeticoes.text, null),
      ),
    );
  }

  // --------------------------------------------------------------- descanso

  void _comecarDescanso(int segundos) {
    _relogio?.cancel();
    if (segundos == 0) {
      setState(() => _fimDoDescanso = null);
      return;
    }
    // Guarda a HORA em que acaba. Assim a conta continua certa mesmo se
    // tu sair do app no meio do descanso.
    setState(() {
      _totalDescanso = segundos;
      _fimDoDescanso = DateTime.now().add(Duration(seconds: segundos));
    });
    _relogio = Timer.periodic(const Duration(milliseconds: 500), (relogio) {
      if (_falta() <= 0) {
        HapticFeedback.vibrate();
        SystemSound.play(SystemSoundType.alert);
        _pararDescanso();
      } else {
        setState(() {}); // só atualiza o número na tela
      }
    });
  }

  void _pararDescanso() {
    _relogio?.cancel();
    setState(() => _fimDoDescanso = null);
  }

  int _falta() {
    final fim = _fimDoDescanso;
    if (fim == null) return 0;
    return (fim.difference(DateTime.now()).inMilliseconds / 1000).ceil();
  }

  /// De 1 (acabou de começar) até 0 (acabou o descanso).
  double _parteQueFalta() {
    final fim = _fimDoDescanso;
    if (fim == null) return 0;
    final ms = fim.difference(DateTime.now()).inMilliseconds;
    return (ms / (_totalDescanso * 1000)).clamp(0.0, 1.0).toDouble();
  }

  // Números do treino todo, pra faixa lá em cima.
  int get _totalSeries =>
      _blocos.fold<int>(0, (soma, b) => soma + b.linhas.length);
  int get _seriesFeitas =>
      _blocos.fold<int>(0, (soma, b) => soma + b.feitas.length);
  double get _volume => _blocos.fold<double>(0, (soma, b) => soma + b.volume);
  int get _recordes => _blocos.where((b) => b.melhora != null).length;

  // --------------------------------------------------------------- concluir

  Future<void> _concluir() async {
    final total = _totalSeries;
    final feitas = _seriesFeitas;

    if (feitas == 0) {
      avisar(context, 'Marca pelo menos uma série antes de concluir.');
      return;
    }
    if (feitas < total) {
      final certeza = await confirmar(
        context,
        titulo: 'Concluir treino?',
        texto: 'Tu marcou $feitas de $total séries.',
        botao: 'Concluir',
      );
      if (!certeza || !mounted) return;
    }

    setState(() => _concluindo = true);
    _relogio?.cancel();
    final resultado = await Banco.instancia.concluirSessao(widget.sessao.id);
    final conquistas = resultado.conquistas;
    final duracao = resultado.duracao;
    if (!mounted) return;

    await showDialog<void>(
      context: context,
      builder: (contexto) => _ResumoDoTreino(
        conquistas: conquistas,
        duracao: duracao,
        volume: resultado.volume,
        volumeAnterior: resultado.volumeAnterior,
        series: feitas,
      ),
    );
    if (mounted) Navigator.pop(context);
  }

  Future<void> _descartar() async {
    final certeza = await confirmar(
      context,
      titulo: 'Descartar treino',
      texto: 'As séries marcadas hoje vão ser apagadas.',
      botao: 'Descartar',
    );
    if (!certeza) return;
    await Banco.instancia.apagarSessao(widget.sessao.id);
    if (mounted) Navigator.pop(context);
  }

  // ------------------------------------------------------------------- tela

  @override
  Widget build(BuildContext context) {
    final descansando = _fimDoDescanso != null;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.sessao.nomeTreino),
        actions: [
          if (widget.sessao.inicio != null && !_concluindo)
            Cronometro(widget.sessao.inicio!),
          IconButton(
            tooltip: 'Descartar treino',
            icon: const Icon(Icons.delete_outline),
            onPressed: _concluindo ? null : _descartar,
          ),
        ],
        bottom: _carregando
            ? null
            : PreferredSize(
                preferredSize: const Size.fromHeight(64),
                child: _faixaDoTreino(),
              ),
      ),
      body: _carregando
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(12),
              children: [
                for (var i = 0; i < _blocos.length; i++)
                  Entrada(ordem: i, child: _cartao(_blocos[i])),
                const SizedBox(height: 8),
                Entrada(
                  ordem: _blocos.length,
                  child: FilledButton.icon(
                    onPressed: _concluindo ? null : _concluir,
                    icon: const Icon(Icons.check),
                    label: const Text('Concluir treino'),
                  ),
                ),
                const SizedBox(height: 24),
              ],
            ),
      // A barra do descanso sobe de baixo quando começa e desce quando acaba.
      bottomNavigationBar: AnimatedSwitcher(
        duration: const Duration(milliseconds: 300),
        transitionBuilder: (barra, animacao) => SizeTransition(
          sizeFactor: CurvedAnimation(
            parent: animacao,
            curve: Curves.easeOutCubic,
          ),
          alignment: Alignment.topCenter,
          child: barra,
        ),
        child: descansando
            ? KeyedSubtree(
                key: const ValueKey('descanso'),
                child: _barraDescanso(),
              )
            : const SizedBox.shrink(key: ValueKey('nada')),
      ),
    );
  }

  /// Volume, séries e recordes do treino, com uma barra de progresso.
  Widget _faixaDoTreino() {
    final total = _totalSeries;
    final feitas = _seriesFeitas;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Column(
        children: [
          Row(
            children: [
              Estatistica(
                icone: Icons.fitness_center,
                nome: 'Volume',
                valor: NumeroAnimado(valor: _volume, formatar: textoVolume),
              ),
              Estatistica(
                icone: Icons.check_circle_outline,
                nome: 'Séries',
                valor: Text('$feitas de $total'),
              ),
              Estatistica(
                icone: Icons.emoji_events_outlined,
                nome: 'Recordes',
                valor: Text('$_recordes'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          TweenAnimationBuilder<double>(
            tween: Tween(end: total == 0 ? 0 : feitas / total),
            duration: const Duration(milliseconds: 400),
            curve: Curves.easeOutCubic,
            builder: (contexto, parte, _) => LinearProgressIndicator(
              value: parte,
              minHeight: 4,
              borderRadius: BorderRadius.circular(2),
              color: corDestaque,
              backgroundColor: corCartao,
            ),
          ),
        ],
      ),
    );
  }

  Widget _barraDescanso() {
    return BottomAppBar(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              const Icon(Icons.timer),
              const SizedBox(width: 12),
              Text(
                textoTempo(_falta()),
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const Spacer(),
              TextButton(
                onPressed: _pararDescanso,
                child: const Text('Pular descanso'),
              ),
            ],
          ),
          // A barrinha vai esvaziando conforme o descanso passa.
          TweenAnimationBuilder<double>(
            tween: Tween(end: _parteQueFalta()),
            duration: const Duration(milliseconds: 500),
            builder: (contexto, parte, _) => LinearProgressIndicator(
              value: parte,
              minHeight: 4,
              borderRadius: BorderRadius.circular(2),
              color: corDestaque,
              backgroundColor: corFundo,
            ),
          ),
        ],
      ),
    );
  }

  Widget _cartao(_Bloco bloco) {
    final item = bloco.item;
    final melhora = bloco.melhora;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: FotoExercicio(item.exercicio),
              title: Text(item.exercicio.nome),
              subtitle: Text(
                bloco.ultimaVez.isEmpty
                    ? 'Meta: ${item.series} x ${item.repeticoes}'
                    : 'Última vez: ${bloco.ultimaVez.map(textoSerie).join(', ')}',
              ),
              // O troféu entra "pulando" quando tu bate o recorde.
              trailing: AnimatedSwitcher(
                duration: const Duration(milliseconds: 500),
                transitionBuilder: (icone, animacao) => ScaleTransition(
                  scale: CurvedAnimation(
                    parent: animacao,
                    curve: Curves.elasticOut,
                  ),
                  child: icone,
                ),
                child: melhora == null
                    ? const SizedBox.shrink()
                    : const Icon(
                        Icons.emoji_events,
                        color: corDestaque,
                        size: 32,
                      ),
              ),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (contexto) => TelaDetalheExercicio(item.exercicio),
                ),
              ),
            ),
            for (var i = 0; i < bloco.linhas.length; i++) _linhaSerie(bloco, i),
            Row(
              children: [
                TextButton.icon(
                  onPressed: () => _maisUmaSerie(bloco),
                  icon: const Icon(Icons.add),
                  label: const Text('Mais uma série'),
                ),
                const Spacer(),
                // Volume só desse exercício, aparece depois da 1ª série.
                AnimatedOpacity(
                  opacity: bloco.volume > 0 ? 1 : 0,
                  duration: const Duration(milliseconds: 300),
                  child: NumeroAnimado(
                    valor: bloco.volume,
                    formatar: textoVolume,
                    estilo: const TextStyle(color: corTextoFraco),
                  ),
                ),
                const SizedBox(width: 8),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _linhaSerie(_Bloco bloco, int i) {
    final linha = bloco.linhas[i];
    final feita = linha.feita != null;
    // AnimatedContainer: quando muda a cor, ele faz a transição sozinho.
    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOut,
      margin: const EdgeInsets.symmetric(vertical: 2),
      padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 4),
      decoration: BoxDecoration(
        color: feita
            ? corPrincipal.withValues(alpha: 0.18)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          SizedBox(width: 24, child: Text('${i + 1}')),
          Expanded(child: _campo(linha.carga, 'kg', !feita, true)),
          const SizedBox(width: 8),
          Expanded(child: _campo(linha.repeticoes, 'reps', !feita, false)),
          const SizedBox(width: 8),
          // Dá uma "pulsada" quando marca.
          TweenAnimationBuilder<double>(
            key: ValueKey(feita),
            tween: Tween(begin: feita ? 0.7 : 1, end: 1),
            duration: const Duration(milliseconds: 400),
            curve: Curves.elasticOut,
            builder: (contexto, tamanho, botao) =>
                Transform.scale(scale: tamanho, child: botao),
            child: IconButton.filledTonal(
              tooltip: feita ? 'Desmarcar série' : 'Marcar série como feita',
              isSelected: feita,
              style: IconButton.styleFrom(
                backgroundColor: feita ? corPrincipal : corFundo,
                foregroundColor: feita ? corTexto : corTextoFraco,
              ),
              onPressed: _concluindo ? null : () => _marcar(bloco, i),
              icon: const Icon(Icons.check),
            ),
          ),
        ],
      ),
    );
  }

  Widget _campo(
    TextEditingController controle,
    String unidade,
    bool ativo,
    bool decimal,
  ) {
    return TextField(
      controller: controle,
      enabled: ativo,
      textAlign: TextAlign.center,
      keyboardType: TextInputType.numberWithOptions(decimal: decimal),
      decoration: InputDecoration(
        isDense: true,
        hintText: unidade, // aparece quando o campo está vazio
        suffixText: unidade,
      ),
    );
  }
}

/// A janelinha do fim: tempo, volume, séries, comparação e troféus.
class _ResumoDoTreino extends StatelessWidget {
  const _ResumoDoTreino({
    required this.conquistas,
    required this.duracao,
    required this.volume,
    required this.volumeAnterior,
    required this.series,
  });

  final List<Conquista> conquistas;
  final int? duracao;
  final double volume;
  final double? volumeAnterior;
  final int series;

  @override
  Widget build(BuildContext context) {
    final anterior = volumeAnterior;
    final comparacao = anterior == null
        ? null
        : textoComparacaoVolume(anterior, volume);
    final subiu = anterior != null && volume > anterior;

    return AlertDialog(
      icon: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 700),
        curve: Curves.elasticOut,
        builder: (contexto, tamanho, icone) =>
            Transform.scale(scale: tamanho, child: icone),
        child: Icon(
          conquistas.isEmpty ? Icons.check_circle : Icons.emoji_events,
          color: corDestaque,
          size: 48,
        ),
      ),
      title: Text(conquistas.isEmpty ? 'Treino concluído!' : 'Tu melhorou!'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Estatistica(
                  icone: Icons.schedule,
                  nome: 'Tempo',
                  valor: Text(duracao == null ? '—' : textoDuracao(duracao!)),
                ),
                Estatistica(
                  icone: Icons.fitness_center,
                  nome: 'Volume',
                  valor: NumeroAnimado(valor: volume, formatar: textoVolume),
                ),
                Estatistica(
                  icone: Icons.check_circle_outline,
                  nome: 'Séries',
                  valor: Text('$series'),
                ),
              ],
            ),
            if (comparacao != null) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(
                  vertical: 8,
                  horizontal: 12,
                ),
                decoration: BoxDecoration(
                  color: corFundo,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Icon(
                      subiu ? Icons.trending_up : Icons.trending_down,
                      color: corDestaque,
                    ),
                    const SizedBox(width: 8),
                    Expanded(child: Text(comparacao)),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 12),
            const Text(
              'O dia já está marcado no calendário.',
              style: TextStyle(color: corTextoFraco),
            ),
            for (var i = 0; i < conquistas.length; i++)
              Entrada(ordem: i + 2, child: LinhaTrofeu(conquistas[i])),
          ],
        ),
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Fechar'),
        ),
      ],
    );
  }
}
