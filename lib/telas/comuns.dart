// Pedacinhos de tela usados em mais de um lugar.

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../cores.dart';
import '../modelos.dart';
import '../regras.dart';

/// Foto do exercício (ou um ícone, se tu criou o exercício).
class FotoExercicio extends StatelessWidget {
  const FotoExercicio(this.exercicio, {super.key, this.tamanho = 56});

  final Exercicio exercicio;
  final double tamanho;

  @override
  Widget build(BuildContext context) {
    final foto = exercicio.foto(0);
    final semFoto = Container(
      width: tamanho,
      height: tamanho,
      color: corFundo,
      child: const Icon(Icons.fitness_center),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: foto == null
          ? semFoto
          : Image.asset(
              foto,
              width: tamanho,
              height: tamanho,
              fit: BoxFit.cover,
              errorBuilder: (context, erro, pilha) => semFoto,
            ),
    );
  }
}

/// Mostra há quanto tempo o treino começou. Como guarda a HORA do começo,
/// continua certo mesmo se tu sair do app ou bloquear a tela.
class Cronometro extends StatefulWidget {
  const Cronometro(this.inicio, {super.key});

  final DateTime inicio;

  @override
  State<Cronometro> createState() => _CronometroState();
}

class _CronometroState extends State<Cronometro> {
  late final Timer _relogio;

  @override
  void initState() {
    super.initState();
    _relogio = Timer.periodic(
      const Duration(seconds: 1),
      (relogio) => setState(() {}),
    );
  }

  @override
  void dispose() {
    _relogio.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final segundos = DateTime.now().difference(widget.inicio).inSeconds;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.timer_outlined, size: 18, color: corDestaque),
        const SizedBox(width: 4),
        Text(
          textoCronometro(segundos < 0 ? 0 : segundos),
          style: const TextStyle(
            color: corDestaque,
            fontSize: 16,
            // números com a mesma largura, pra não ficar tremendo
            fontFeatures: [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

/// Linha com o troféu e o que melhorou.
class LinhaTrofeu extends StatelessWidget {
  const LinhaTrofeu(this.conquista, {super.key});

  final Conquista conquista;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: const Icon(Icons.emoji_events, color: corDestaque, size: 32),
      title: Text(conquista.nomeExercicio),
      subtitle: Text(textoMelhora(conquista.melhora)),
    );
  }
}

String textoMelhora(Melhora m) {
  if (m.tipo == 'carga') {
    return 'Carga: ${textoCarga(m.antes)} kg → ${textoCarga(m.depois)} kg';
  }
  final carga = m.carga == 0 ? '' : ' com ${textoCarga(m.carga)} kg';
  return 'Repetições$carga: ${m.antes.toInt()} → ${m.depois.toInt()}';
}

// ------------------------------------------------------------------ animações

/// Faz o que estiver dentro aparecer suave: surge do nada e sobe um pouquinho.
/// [ordem] dá um atraso pequeno pra cada item, então uma lista vai
/// aparecendo um item depois do outro, tipo cascata.
class Entrada extends StatefulWidget {
  const Entrada({super.key, required this.child, this.ordem = 0});

  final Widget child;
  final int ordem;

  @override
  State<Entrada> createState() => _EntradaState();
}

class _EntradaState extends State<Entrada> with SingleTickerProviderStateMixin {
  static const _atraso = 60; // milissegundos entre um item e outro
  static const _duracao = 380;

  late final AnimationController _controle;
  late final Animation<double> _curva;

  @override
  void initState() {
    super.initState();
    // O atraso vira parte da animação (Interval), assim não precisa de Timer.
    final atraso = (widget.ordem.clamp(0, 8)) * _atraso;
    final total = atraso + _duracao;
    _controle = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: total),
    )..forward();
    _curva = CurvedAnimation(
      parent: _controle,
      curve: Interval(atraso / total, 1, curve: Curves.easeOutCubic),
    );
  }

  @override
  void dispose() {
    _controle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _curva,
      child: SlideTransition(
        position: Tween(
          begin: const Offset(0, 0.08),
          end: Offset.zero,
        ).animate(_curva),
        child: widget.child,
      ),
    );
  }
}

/// Número que "corre" do valor antigo até o novo, tipo placar.
class NumeroAnimado extends StatelessWidget {
  const NumeroAnimado({
    super.key,
    required this.valor,
    required this.formatar,
    this.estilo,
  });

  final double valor;
  final String Function(double) formatar;
  final TextStyle? estilo;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(end: valor),
      duration: const Duration(milliseconds: 600),
      curve: Curves.easeOutCubic,
      builder: (contexto, atual, _) => Text(
        formatar(atual),
        style: (estilo ?? const TextStyle()).copyWith(
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}

/// Um número grande com o nome embaixo: "4.320 kg / Volume".
class Estatistica extends StatelessWidget {
  const Estatistica({
    super.key,
    required this.icone,
    required this.nome,
    required this.valor,
  });

  final IconData icone;
  final String nome;
  final Widget valor;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icone, size: 14, color: corTextoFraco),
              const SizedBox(width: 4),
              Text(
                nome,
                style: const TextStyle(color: corTextoFraco, fontSize: 12),
              ),
            ],
          ),
          const SizedBox(height: 2),
          FittedBox(
            child: DefaultTextStyle.merge(
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: corTexto,
              ),
              child: valor,
            ),
          ),
        ],
      ),
    );
  }
}

/// Mensagem rápida no rodapé.
void avisar(BuildContext context, String texto) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(texto)));
}

/// Pergunta de sim ou não. Devolve true só se confirmar.
Future<bool> confirmar(
  BuildContext context, {
  required String titulo,
  required String texto,
  required String botao,
}) async {
  final resposta = await showDialog<bool>(
    context: context,
    builder: (contexto) => AlertDialog(
      title: Text(titulo),
      content: Text(texto),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(contexto, false),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(contexto, true),
          child: Text(botao),
        ),
      ],
    ),
  );
  return resposta ?? false;
}
