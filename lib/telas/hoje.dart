// ABA HOJE: o treino do dia, quantos dias tu treinou na semana e o backup.

import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart' show ShareParams, SharePlus;

import '../banco.dart';
import '../modelos.dart';
import '../regras.dart';
import 'comuns.dart';
import 'executar_treino.dart';

class TelaHoje extends StatefulWidget {
  const TelaHoje({super.key});

  @override
  State<TelaHoje> createState() => _TelaHojeState();
}

class _TelaHojeState extends State<TelaHoje> {
  bool _carregando = true;
  List<Treino> _treinos = [];
  Sessao? _aberta;
  int _diasNaSemana = 0;

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  // async/await: ler o banco demora um pouquinho, então a gente "espera"
  // sem travar a tela.
  Future<void> _carregar() async {
    final agora = DateTime.now();
    final segunda =
        DateTime(agora.year, agora.month, agora.day - (agora.weekday - 1));
    final domingo = DateTime(segunda.year, segunda.month, segunda.day + 6);

    final treinos = await Banco.instancia.treinos();
    final aberta = await Banco.instancia.sessaoAberta();
    final dias = await Banco.instancia.diasTreinados(segunda, domingo);

    if (!mounted) return; // a tela pode ter fechado enquanto esperava
    setState(() {
      _treinos = treinos;
      _aberta = aberta;
      _diasNaSemana = dias.length;
      _carregando = false;
    });
  }

  Future<void> _abrirSessao(Sessao sessao) async {
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
          builder: (contexto) => TelaExecutarTreino(sessao: sessao)),
    );
    await _carregar();
  }

  Future<void> _comecar(Treino treino) async {
    if (treino.totalExercicios == 0) {
      avisar(context, 'Esse treino ainda não tem exercícios.');
      return;
    }
    final aberta = _aberta;
    if (aberta != null) {
      final feitos = await Banco.instancia.feitosNaSessao(aberta.id);
      if (!mounted) return;
      if (feitos.isNotEmpty) {
        final trocar = await confirmar(
          context,
          titulo: 'Já tem um treino começado',
          texto: 'Se começar "${treino.nome}", o que tu marcou em '
              '"${aberta.nomeTreino}" e não concluiu vai ser apagado.',
          botao: 'Apagar e começar',
        );
        if (!trocar) return;
      }
      await Banco.instancia.apagarSessao(aberta.id);
    }
    final sessao = await Banco.instancia.iniciarSessao(treino);
    if (!mounted) return;
    await _abrirSessao(sessao);
  }

  Future<void> _exportar() async {
    try {
      final caminho = await Banco.instancia.gerarBackup();
      await SharePlus.instance.share(ShareParams(files: [XFile(caminho)]));
    } catch (erro) {
      if (mounted) avisar(context, 'Não consegui gerar o backup: $erro');
    }
  }

  Future<void> _restaurar() async {
    final certeza = await confirmar(
      context,
      titulo: 'Restaurar backup',
      texto: 'Os treinos e o histórico que estão no app agora vão ser '
          'trocados pelos do arquivo.',
      botao: 'Escolher arquivo',
    );
    if (!certeza) return;
    try {
      final arquivo = await openFile();
      if (arquivo == null) return;
      final deuCerto =
          await Banco.instancia.restaurarBackup(await arquivo.readAsBytes());
      if (!mounted) return;
      avisar(context,
          deuCerto ? 'Backup restaurado!' : 'Esse arquivo não é um backup do app.');
      await _carregar();
    } catch (erro) {
      if (mounted) avisar(context, 'Não consegui restaurar: $erro');
    }
  }

  @override
  Widget build(BuildContext context) {
    final hoje = DateTime.now();
    final deHoje =
        _treinos.where((t) => t.diaSemana == hoje.weekday).toList();
    final outros =
        _treinos.where((t) => t.diaSemana != hoje.weekday).toList();
    final aberta = _aberta;
    final textos = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('GoxtosoFit'),
        actions: [
          PopupMenuButton<String>(
            onSelected: (opcao) =>
                opcao == 'exportar' ? _exportar() : _restaurar(),
            itemBuilder: (contexto) => const [
              PopupMenuItem(value: 'exportar', child: Text('Exportar backup')),
              PopupMenuItem(value: 'restaurar', child: Text('Restaurar backup')),
            ],
          ),
        ],
      ),
      body: _carregando
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(nomeDoDia(hoje.weekday), style: textos.headlineMedium),
                Text(
                  _diasNaSemana == 1
                      ? '1 dia treinado nesta semana'
                      : '$_diasNaSemana dias treinados nesta semana',
                ),
                const SizedBox(height: 16),
                if (aberta != null)
                  Card(
                    color: Theme.of(context).colorScheme.primaryContainer,
                    child: ListTile(
                      leading: const Icon(Icons.play_circle, size: 36),
                      title: Text(aberta.nomeTreino),
                      subtitle: Text(
                          'Começado em ${dataBonita(aberta.data)}. Toca pra continuar.'),
                      onTap: () => _abrirSessao(aberta),
                    ),
                  ),
                if (_treinos.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 32),
                    child: Text(
                        'Nenhum treino montado ainda. Vai na aba Treinos e cria o primeiro.'),
                  )
                else if (deHoje.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 16),
                    child: Text('Hoje não tem treino marcado.'),
                  ),
                for (final treino in deHoje)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(treino.nome, style: textos.titleLarge),
                          Text('${treino.totalExercicios} exercícios'),
                          const SizedBox(height: 12),
                          FilledButton.icon(
                            onPressed: () => _comecar(treino),
                            icon: const Icon(Icons.play_arrow),
                            label: const Text('Começar treino'),
                          ),
                        ],
                      ),
                    ),
                  ),
                if (outros.isNotEmpty) ...[
                  const SizedBox(height: 24),
                  Text('Outros treinos', style: textos.titleMedium),
                  for (final treino in outros)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(treino.nome),
                      subtitle: Text(nomeDoDia(treino.diaSemana)),
                      trailing: IconButton(
                        tooltip: 'Começar',
                        icon: const Icon(Icons.play_arrow),
                        onPressed: () => _comecar(treino),
                      ),
                    ),
                ],
              ],
            ),
    );
  }
}
