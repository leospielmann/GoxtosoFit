// ABA CALENDÁRIO: os dias treinados ficam pintados. Toca num dia pra ver
// o que tu fez.

import 'package:material_ui/material_ui.dart';

import '../banco.dart';
import '../cores.dart';
import '../modelos.dart';
import '../regras.dart';
import 'comuns.dart';

/// Tudo de um treino feito, pronto pra mostrar.
class _TreinoFeito {
  _TreinoFeito(this.sessao, this.exercicios, this.conquistas);

  final Sessao sessao;
  final List<ExercicioFeito> exercicios;
  final List<Conquista> conquistas;
}

class TelaCalendario extends StatefulWidget {
  const TelaCalendario({super.key});

  @override
  State<TelaCalendario> createState() => _TelaCalendarioState();
}

class _TelaCalendarioState extends State<TelaCalendario> {
  late DateTime _mes; // sempre o dia 1 do mês mostrado
  late String _selecionado;
  Map<String, int> _dias = {}; // data -> quantos troféus
  List<_TreinoFeito> _feitos = [];

  @override
  void initState() {
    super.initState();
    final hoje = DateTime.now();
    _mes = DateTime(hoje.year, hoje.month);
    _selecionado = dataParaTexto(hoje);
    _carregarMes();
    _carregarDia();
  }

  Future<void> _carregarMes() async {
    final mes = _mes;
    // Dia 0 do mês seguinte = último dia deste mês.
    final ultimo = DateTime(mes.year, mes.month + 1, 0);
    final dias = await Banco.instancia.diasTreinados(mes, ultimo);
    if (mounted && mes == _mes) setState(() => _dias = dias);
  }

  Future<void> _carregarDia() async {
    final data = _selecionado;
    final feitos = <_TreinoFeito>[];
    for (final sessao in await Banco.instancia.sessoesDoDia(data)) {
      feitos.add(_TreinoFeito(
        sessao,
        await Banco.instancia.feitosNaSessao(sessao.id),
        await Banco.instancia.conquistasDaSessao(sessao.id),
      ));
    }
    if (mounted && data == _selecionado) setState(() => _feitos = feitos);
  }

  void _mudarMes(int quanto) {
    setState(() {
      _mes = DateTime(_mes.year, _mes.month + quanto);
      _dias = {};
    });
    _carregarMes();
  }

  void _escolherDia(String data) {
    setState(() {
      _selecionado = data;
      _feitos = [];
    });
    _carregarDia();
  }

  Future<void> _apagar(Sessao sessao) async {
    final certeza = await confirmar(
      context,
      titulo: 'Apagar do histórico',
      texto: 'O treino "${sessao.nomeTreino}" de ${dataBonita(sessao.data)} '
          'e os troféus dele vão ser apagados.',
      botao: 'Apagar',
    );
    if (!certeza) return;
    await Banco.instancia.apagarSessao(sessao.id);
    await _carregarMes();
    await _carregarDia();
  }

  @override
  Widget build(BuildContext context) {
    final total = _dias.length;
    return Scaffold(
      appBar: AppBar(title: const Text('Calendário')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            children: [
              IconButton(
                  tooltip: 'Mês anterior',
                  onPressed: () => _mudarMes(-1),
                  icon: const Icon(Icons.chevron_left)),
              Expanded(
                child: Text(
                  '${nomesDosMeses[_mes.month - 1]} ${_mes.year}',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              IconButton(
                  tooltip: 'Próximo mês',
                  onPressed: () => _mudarMes(1),
                  icon: const Icon(Icons.chevron_right)),
            ],
          ),
          const SizedBox(height: 8),
          _grade(),
          const SizedBox(height: 8),
          Text(total == 1
              ? '1 dia treinado no mês'
              : '$total dias treinados no mês'),
          const Divider(height: 32),
          Text(dataBonita(_selecionado),
              style: Theme.of(context).textTheme.titleMedium),
          if (_feitos.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text('Nenhum treino nesse dia.'),
            ),
          for (final feito in _feitos) _cartao(feito),
        ],
      ),
    );
  }

  Widget _grade() {
    // A semana começa no domingo. weekday do domingo é 7, e 7 % 7 = 0,
    // então o resto da divisão diz quantos quadrinhos ficam vazios antes.
    final vazios = _mes.weekday % 7;
    final diasNoMes = DateTime(_mes.year, _mes.month + 1, 0).day;

    return GridView.count(
      crossAxisCount: 7,
      shrinkWrap: true,
      padding: EdgeInsets.zero,
      physics: const NeverScrollableScrollPhysics(),
      children: [
        for (final letra in ['D', 'S', 'T', 'Q', 'Q', 'S', 'S'])
          Center(child: Text(letra)),
        for (var i = 0; i < vazios; i++) const SizedBox.shrink(),
        for (var dia = 1; dia <= diasNoMes; dia++) _quadradinho(dia),
      ],
    );
  }

  Widget _quadradinho(int dia) {
    final cores = Theme.of(context).colorScheme;
    final data = dataParaTexto(DateTime(_mes.year, _mes.month, dia));
    final trofeus = _dias[data]; // null = não treinou
    final treinou = trofeus != null;

    return Padding(
      padding: const EdgeInsets.all(3),
      child: Material(
        color: treinou ? cores.primaryContainer : Colors.transparent,
        shape: CircleBorder(
          side: data == _selecionado
              ? BorderSide(color: cores.onSurface, width: 2)
              : BorderSide.none,
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _escolherDia(data),
          child: Stack(
            alignment: Alignment.center,
            children: [
              Text('$dia',
                  style: TextStyle(
                      color: treinou ? cores.onPrimaryContainer : cores.onSurface)),
              if (trofeus != null && trofeus > 0)
                const Positioned(
                  bottom: 2,
                  child: Icon(Icons.emoji_events,
                      size: 12, color: corTexto),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _cartao(_TreinoFeito feito) {
    return Card(
      margin: const EdgeInsets.only(top: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(feito.sessao.nomeTreino,
                          style: Theme.of(context).textTheme.titleMedium),
                      if (feito.sessao.duracao != null)
                        Text('Durou ${textoDuracao(feito.sessao.duracao!)}'),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Apagar do histórico',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () => _apagar(feito.sessao),
                ),
              ],
            ),
            for (final conquista in feito.conquistas) LinhaTrofeu(conquista),
            for (final exercicio in feito.exercicios)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(exercicio.nome),
                subtitle: Text(exercicio.series.map(textoSerie).join('   ')),
              ),
          ],
        ),
      ),
    );
  }
}
