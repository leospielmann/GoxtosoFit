// ABA TREINOS: lista das fichas. Sem limite de quantidade!

import 'package:material_ui/material_ui.dart';

import '../banco.dart';
import '../modelos.dart';
import '../regras.dart';
import 'editar_treino.dart';

class TelaTreinos extends StatefulWidget {
  const TelaTreinos({super.key});

  @override
  State<TelaTreinos> createState() => _TelaTreinosState();
}

class _TelaTreinosState extends State<TelaTreinos> {
  List<Treino>? _treinos; // null = ainda carregando

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  Future<void> _carregar() async {
    final treinos = await Banco.instancia.treinos();
    if (mounted) setState(() => _treinos = treinos);
  }

  Future<void> _editar(int id) async {
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
          builder: (contexto) => TelaEditarTreino(treinoId: id)),
    );
    await _carregar();
  }

  Future<void> _novo() async {
    // Treino 1, Treino 2... Tu troca o nome na tela seguinte.
    final numero = (_treinos?.length ?? 0) + 1;
    final id = await Banco.instancia.criarTreino('Treino $numero', null);
    if (mounted) await _editar(id);
  }

  @override
  Widget build(BuildContext context) {
    final treinos = _treinos;
    return Scaffold(
      appBar: AppBar(title: const Text('Meus treinos')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _novo,
        icon: const Icon(Icons.add),
        label: const Text('Novo treino'),
      ),
      body: treinos == null
          ? const Center(child: CircularProgressIndicator())
          : treinos.isEmpty
              ? const Center(child: Text('Toca em "Novo treino" pra começar.'))
              : ListView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                  children: [
                    for (final treino in treinos)
                      Card(
                        child: ListTile(
                          title: Text(treino.nome),
                          subtitle: Text('${nomeDoDia(treino.diaSemana)} · '
                              '${treino.totalExercicios} exercícios'),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => _editar(treino.id),
                        ),
                      ),
                  ],
                ),
    );
  }
}
