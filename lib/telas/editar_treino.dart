// MONTAR A FICHA: nome, dia da semana e exercícios.
// Tudo é salvo na hora, por isso não tem botão "salvar".

import 'package:material_ui/material_ui.dart';

import '../banco.dart';
import '../modelos.dart';
import '../regras.dart';
import 'buscar_exercicio.dart';
import 'comuns.dart';
import 'detalhe_exercicio.dart';

class TelaEditarTreino extends StatefulWidget {
  const TelaEditarTreino({super.key, required this.treinoId});

  final int treinoId;

  @override
  State<TelaEditarTreino> createState() => _TelaEditarTreinoState();
}

class _TelaEditarTreinoState extends State<TelaEditarTreino> {
  final _nome = TextEditingController(); // guarda o texto digitado
  int? _dia;
  List<ItemTreino> _itens = [];
  bool _carregando = true;

  @override
  void initState() {
    super.initState();
    _carregarTudo();
  }

  @override
  void dispose() {
    _nome.dispose();
    super.dispose();
  }

  Future<void> _carregarTudo() async {
    final treinos = await Banco.instancia.treinos();
    final treino = treinos.firstWhere((t) => t.id == widget.treinoId);
    final itens = await Banco.instancia.itensDoTreino(widget.treinoId);
    if (!mounted) return;
    setState(() {
      _nome.text = treino.nome;
      _dia = treino.diaSemana;
      _itens = itens;
      _carregando = false;
    });
  }

  Future<void> _carregarItens() async {
    final itens = await Banco.instancia.itensDoTreino(widget.treinoId);
    if (mounted) setState(() => _itens = itens);
  }

  Future<void> _salvarCabecalho() async {
    final nome = _nome.text.trim();
    await Banco.instancia.atualizarTreino(
        widget.treinoId, nome.isEmpty ? 'Treino sem nome' : nome, _dia);
  }

  Future<void> _adicionar() async {
    // A tela de busca devolve o exercício escolhido.
    final escolhido = await Navigator.push(
      context,
      MaterialPageRoute<Exercicio>(
          builder: (contexto) => const TelaBuscarExercicio()),
    );
    if (escolhido == null) return;
    final entrou = await Banco.instancia
        .adicionarAoTreino(widget.treinoId, escolhido.id);
    if (!mounted) return;
    if (!entrou) avisar(context, 'Esse exercício já está no treino.');
    await _carregarItens();
  }

  Future<void> _editarMeta(ItemTreino item) async {
    var series = item.series;
    var repeticoes = item.repeticoes;
    var descanso = item.descanso;

    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (contexto) => StatefulBuilder(
        builder: (contexto, atualizar) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(item.exercicio.nome,
                    style: Theme.of(contexto).textTheme.titleMedium),
                _Contador(
                  titulo: 'Séries',
                  texto: '$series',
                  menos: series > 1 ? () => atualizar(() => series--) : null,
                  mais: series < 20 ? () => atualizar(() => series++) : null,
                ),
                _Contador(
                  titulo: 'Repetições',
                  texto: '$repeticoes',
                  menos: repeticoes > 1
                      ? () => atualizar(() => repeticoes--)
                      : null,
                  mais: repeticoes < 100
                      ? () => atualizar(() => repeticoes++)
                      : null,
                ),
                _Contador(
                  titulo: 'Descanso',
                  texto: textoTempo(descanso),
                  menos: descanso >= 15
                      ? () => atualizar(() => descanso -= 15)
                      : null,
                  mais: descanso < 600
                      ? () => atualizar(() => descanso += 15)
                      : null,
                ),
              ],
            ),
          ),
        ),
      ),
    );
    // Chega aqui quando a janelinha fecha.
    await Banco.instancia.atualizarItem(item.id, series, repeticoes, descanso);
    await _carregarItens();
  }

  Future<void> _reordenar(int de, int para) async {
    setState(() => _itens.insert(para, _itens.removeAt(de)));
    await Banco.instancia.salvarOrdem(_itens);
  }

  Future<void> _remover(ItemTreino item) async {
    await Banco.instancia.removerItem(item.id);
    await _carregarItens();
  }

  Future<void> _apagarTreino() async {
    final certeza = await confirmar(
      context,
      titulo: 'Apagar treino',
      texto: 'A ficha "${_nome.text}" vai ser apagada. '
          'O histórico do que tu já treinou continua no calendário.',
      botao: 'Apagar',
    );
    if (!certeza) return;
    await Banco.instancia.apagarTreino(widget.treinoId);
    if (mounted) Navigator.pop(context);
  }

  void _escolherDia(int? dia) {
    setState(() => _dia = dia);
    _salvarCabecalho();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Montar treino'),
        actions: [
          IconButton(
            tooltip: 'Apagar treino',
            icon: const Icon(Icons.delete_outline),
            onPressed: _carregando ? null : _apagarTreino,
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _carregando ? null : _adicionar,
        icon: const Icon(Icons.add),
        label: const Text('Exercício'),
      ),
      body: _carregando
          ? const Center(child: CircularProgressIndicator())
          : ReorderableListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
              onReorderItem: _reordenar,
              header: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: _nome,
                    textCapitalization: TextCapitalization.sentences,
                    decoration:
                        const InputDecoration(labelText: 'Nome do treino'),
                    onChanged: (texto) => _salvarCabecalho(),
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (var dia = 1; dia <= 7; dia++)
                        ChoiceChip(
                          label: Text(nomeDoDia(dia)),
                          selected: _dia == dia,
                          onSelected: (marcado) =>
                              _escolherDia(marcado ? dia : null),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text(_itens.isEmpty
                      ? 'Toca em "Exercício" pra buscar e adicionar.'
                      : 'Toca pra mudar séries e repetições. '
                          'Segura e arrasta pra mudar a ordem.'),
                  const SizedBox(height: 8),
                ],
              ),
              children: [
                for (final item in _itens)
                  Card(
                    key: ValueKey(item.id), // identifica o item ao arrastar
                    child: ListTile(
                      leading: GestureDetector(
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute<void>(
                              builder: (contexto) =>
                                  TelaDetalheExercicio(item.exercicio)),
                        ),
                        child: FotoExercicio(item.exercicio),
                      ),
                      title: Text(item.exercicio.nome),
                      subtitle: Text('${item.series} x ${item.repeticoes} · '
                          'descanso ${textoTempo(item.descanso)}'),
                      trailing: IconButton(
                        tooltip: 'Tirar do treino',
                        icon: const Icon(Icons.close),
                        onPressed: () => _remover(item),
                      ),
                      onTap: () => _editarMeta(item),
                    ),
                  ),
              ],
            ),
    );
  }
}

/// Linha com botões de menos e mais. Botão com onPressed null fica apagado.
class _Contador extends StatelessWidget {
  const _Contador({
    required this.titulo,
    required this.texto,
    required this.menos,
    required this.mais,
  });

  final String titulo;
  final String texto;
  final VoidCallback? menos;
  final VoidCallback? mais;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Row(
        children: [
          Expanded(child: Text(titulo)),
          IconButton.filledTonal(
              tooltip: 'Diminuir',
              onPressed: menos,
              icon: const Icon(Icons.remove)),
          SizedBox(
            width: 64,
            child: Text(texto,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleLarge),
          ),
          IconButton.filledTonal(
              tooltip: 'Aumentar',
              onPressed: mais,
              icon: const Icon(Icons.add)),
        ],
      ),
    );
  }
}
