// BUSCA: digita "supino" e escolhe. Também dá pra criar um exercício teu.

import 'package:material_ui/material_ui.dart';

import '../banco.dart';
import '../modelos.dart';
import 'comuns.dart';
import 'detalhe_exercicio.dart';

class TelaBuscarExercicio extends StatefulWidget {
  const TelaBuscarExercicio({super.key});

  @override
  State<TelaBuscarExercicio> createState() => _TelaBuscarExercicioState();
}

class _TelaBuscarExercicioState extends State<TelaBuscarExercicio> {
  final _texto = TextEditingController();
  List<Exercicio> _resultado = [];
  List<String> _musculos = [];
  String? _musculo;
  int _pedido = 0;

  @override
  void initState() {
    super.initState();
    _carregarMusculos();
    _buscar();
  }

  @override
  void dispose() {
    _texto.dispose();
    super.dispose();
  }

  Future<void> _carregarMusculos() async {
    final musculos = await Banco.instancia.musculos();
    if (mounted) setState(() => _musculos = musculos);
  }

  Future<void> _buscar() async {
    // Digitando rápido saem várias buscas; só a última vale.
    final pedido = ++_pedido;
    final resultado =
        await Banco.instancia.buscarExercicios(_texto.text, _musculo);
    if (mounted && pedido == _pedido) setState(() => _resultado = resultado);
  }

  Future<void> _criar() async {
    final criado = await showDialog<Exercicio>(
      context: context,
      builder: (contexto) => _DialogoCriar(
        nomeInicial: _texto.text.trim(),
        musculos: _musculos,
        musculoInicial: _musculo,
      ),
    );
    if (criado != null && mounted) Navigator.pop(context, criado);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: TextField(
          controller: _texto,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: 'Buscar exercício',
            border: InputBorder.none,
          ),
          onChanged: (texto) => _buscar(),
        ),
        actions: [
          IconButton(
            tooltip: 'Criar exercício',
            icon: const Icon(Icons.add),
            onPressed: _musculos.isEmpty ? null : _criar,
          ),
        ],
      ),
      body: Column(
        children: [
          SizedBox(
            height: 56,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              children: [
                for (final musculo in _musculos)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: ChoiceChip(
                      label: Text(musculo),
                      selected: _musculo == musculo,
                      onSelected: (marcado) {
                        setState(() => _musculo = marcado ? musculo : null);
                        _buscar();
                      },
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: _resultado.isEmpty
                ? const Center(
                    child: Text('Nada encontrado. Toca no + pra criar.'))
                // O builder só desenha o que aparece na tela,
                // então uma lista grande não trava.
                : ListView.builder(
                    itemCount: _resultado.length,
                    itemBuilder: (contexto, i) {
                      final exercicio = _resultado[i];
                      return ListTile(
                        leading: FotoExercicio(exercicio),
                        title: Text(exercicio.nome),
                        subtitle: Text(
                            '${exercicio.musculo} · ${exercicio.equipamento}'),
                        trailing: IconButton(
                          tooltip: 'Como fazer',
                          icon: const Icon(Icons.info_outline),
                          onPressed: () => Navigator.push(
                            context,
                            MaterialPageRoute<void>(
                                builder: (contexto) =>
                                    TelaDetalheExercicio(exercicio)),
                          ),
                        ),
                        onTap: () => Navigator.pop(context, exercicio),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _DialogoCriar extends StatefulWidget {
  const _DialogoCriar({
    required this.nomeInicial,
    required this.musculos,
    required this.musculoInicial,
  });

  final String nomeInicial;
  final List<String> musculos;
  final String? musculoInicial;

  @override
  State<_DialogoCriar> createState() => _DialogoCriarState();
}

class _DialogoCriarState extends State<_DialogoCriar> {
  late final _nome = TextEditingController(text: widget.nomeInicial);
  late String? _musculo = widget.musculoInicial;
  String? _erro;

  @override
  void dispose() {
    _nome.dispose();
    super.dispose();
  }

  Future<void> _salvar() async {
    final nome = _nome.text.trim();
    final musculo = _musculo;
    if (nome.isEmpty || musculo == null) {
      setState(() => _erro = 'Preenche o nome e escolhe o músculo.');
      return;
    }
    final criado = await Banco.instancia.criarExercicio(nome, musculo);
    if (mounted) Navigator.pop(context, criado);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Criar exercício'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _nome,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(labelText: 'Nome', errorText: _erro),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              children: [
                for (final musculo in widget.musculos)
                  ChoiceChip(
                    label: Text(musculo),
                    selected: _musculo == musculo,
                    onSelected: (marcado) => setState(() => _musculo = musculo),
                  ),
              ],
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar')),
        FilledButton(onPressed: _salvar, child: const Text('Criar')),
      ],
    );
  }
}
