// DETALHE: as fotos se alternando, como fazer, e o teu histórico.

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../banco.dart';
import '../modelos.dart';
import '../regras.dart';

class TelaDetalheExercicio extends StatefulWidget {
  const TelaDetalheExercicio(this.exercicio, {super.key});

  final Exercicio exercicio;

  @override
  State<TelaDetalheExercicio> createState() => _TelaDetalheExercicioState();
}

class _TelaDetalheExercicioState extends State<TelaDetalheExercicio> {
  int _foto = 0;
  Timer? _relogio;
  List<ExercicioFeito> _historico = [];

  @override
  void initState() {
    super.initState();
    // Troca entre as duas fotos a cada segundo, parece um GIF.
    _relogio = Timer.periodic(const Duration(seconds: 1), (relogio) {
      setState(() => _foto = 1 - _foto);
    });
    _carregar();
  }

  @override
  void dispose() {
    _relogio?.cancel(); // sempre desligar o relógio ao sair da tela
    super.dispose();
  }

  Future<void> _carregar() async {
    final historico =
        await Banco.instancia.historicoDoExercicio(widget.exercicio.id);
    if (mounted) setState(() => _historico = historico);
  }

  @override
  Widget build(BuildContext context) {
    final exercicio = widget.exercicio;
    final foto = exercicio.foto(_foto);
    final titulo = Theme.of(context).textTheme.titleMedium;
    final passos =
        exercicio.instrucoes.split('\n').where((p) => p.isNotEmpty).toList();

    return Scaffold(
      appBar: AppBar(title: Text(exercicio.nome)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (foto != null)
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Image.asset(
                foto,
                height: 240,
                fit: BoxFit.cover,
                gaplessPlayback: true, // não pisca na troca
                errorBuilder: (context, erro, pilha) => const SizedBox.shrink(),
              ),
            ),
          const SizedBox(height: 12),
          Text('${exercicio.musculo} · ${exercicio.equipamento}'),
          if (_historico.isNotEmpty) ...[
            const SizedBox(height: 24),
            Text('Teu histórico', style: titulo),
            for (final vez in _historico.take(10))
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(dataBonita(vez.data)),
                subtitle: Text(vez.series.map(textoSerie).join('   ')),
              ),
          ],
          if (passos.isNotEmpty) ...[
            const SizedBox(height: 24),
            Text('Como fazer', style: titulo),
            for (var i = 0; i < passos.length; i++)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text('${i + 1}. ${passos[i]}'),
              ),
          ],
        ],
      ),
    );
  }
}
