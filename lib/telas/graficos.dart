// GRÁFICOS: desenhados à mão, sem pacote de fora.
// O CustomPainter é como um papel em branco: a gente diz onde vai cada linha.

import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../cores.dart';
import '../modelos.dart';
import '../regras.dart';

/// Gráfico de linha. Toca ou arrasta o dedo pra ver o valor de cada dia.
class GraficoLinha extends StatefulWidget {
  const GraficoLinha({
    super.key,
    required this.pontos,
    required this.unidade,
    this.meta,
  });

  final List<PontoGrafico> pontos; // do mais antigo pro mais novo
  final String unidade;
  final double? meta; // linha tracejada, opcional

  @override
  State<GraficoLinha> createState() => _GraficoLinhaState();
}

class _GraficoLinhaState extends State<GraficoLinha>
    with SingleTickerProviderStateMixin {
  int? _tocado;

  // A linha "se desenha" da esquerda pra direita quando aparece.
  late final AnimationController _desenhar = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..forward();
  late final Animation<double> _curva = CurvedAnimation(
    parent: _desenhar,
    curve: Curves.easeOutCubic,
  );

  @override
  void dispose() {
    _desenhar.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(GraficoLinha antigo) {
    super.didUpdateWidget(antigo);
    if (antigo.pontos.length != widget.pontos.length) _tocado = null;
  }

  void _tocar(Offset onde, Size tamanho) {
    final desenho = _DesenhoLinha(widget.pontos, widget.meta, 0);
    var perto = 0;
    for (var i = 1; i < widget.pontos.length; i++) {
      final distancia = (desenho.lugar(i, tamanho).dx - onde.dx).abs();
      if (distancia < (desenho.lugar(perto, tamanho).dx - onde.dx).abs()) {
        perto = i;
      }
    }
    setState(() => _tocado = perto);
  }

  @override
  Widget build(BuildContext context) {
    final pontos = widget.pontos;
    if (pontos.isEmpty) return const SizedBox.shrink();
    final escolhido = min(_tocado ?? pontos.length - 1, pontos.length - 1);
    final ponto = pontos[escolhido];
    final texto =
        '${dataBonita(dataParaTexto(ponto.data))}: '
        '${textoNumero(ponto.valor)} ${widget.unidade}';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(texto, style: const TextStyle(color: corTextoFraco)),
        const SizedBox(height: 8),
        LayoutBuilder(
          builder: (contexto, espaco) {
            final tamanho = Size(espaco.maxWidth, 180);
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: (toque) => _tocar(toque.localPosition, tamanho),
              onHorizontalDragUpdate: (toque) =>
                  _tocar(toque.localPosition, tamanho),
              child: AnimatedBuilder(
                animation: _curva,
                builder: (contexto, _) => CustomPaint(
                  size: tamanho,
                  painter: _DesenhoLinha(
                    pontos,
                    widget.meta,
                    escolhido,
                    _curva.value,
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}

class _DesenhoLinha extends CustomPainter {
  _DesenhoLinha(this.pontos, this.meta, this.escolhido, [this.parte = 1]) {
    final valores = [for (final p in pontos) p.valor];
    if (meta != null) valores.add(meta!);
    final menor = valores.reduce(min);
    final maior = valores.reduce(max);
    _passo = _passoBonito((maior - menor) / 3);
    _base = (menor / _passo).floor() * _passo;
    _topo = (maior / _passo).ceil() * _passo;
    if (_topo == _base) {
      _base = max(0.0, _base - _passo);
      _topo += _passo;
    }
  }

  final List<PontoGrafico> pontos;
  final double? meta;
  final int escolhido;
  final double parte; // de 0 a 1: quanto da linha já foi desenhado
  late final double _passo;
  late double _base;
  late double _topo;

  static const _esquerda = 40.0; // espaço pros números
  static const _direita = 12.0;
  static const _cima = 10.0;
  static const _baixo = 24.0; // espaço pras datas

  /// Escolhe um intervalo "redondo": 1, 2, 5, 10, 20, 50...
  static double _passoBonito(double bruto) {
    if (bruto <= 0) return 5;
    final potencia = pow(10, (log(bruto) / ln10).floor()).toDouble();
    for (final n in [1, 2, 5]) {
      if (bruto <= n * potencia) return n * potencia;
    }
    return 10 * potencia;
  }

  double _altura(double valor, Size t) {
    final parte = (valor - _base) / (_topo - _base);
    return t.height - _baixo - parte * (t.height - _baixo - _cima);
  }

  Offset lugar(int i, Size t) {
    final largura = t.width - _esquerda - _direita;
    final total = pontos.last.data.difference(pontos.first.data).inHours;
    final parte = total == 0
        ? 0.5
        : pontos[i].data.difference(pontos.first.data).inHours / total;
    return Offset(_esquerda + parte * largura, _altura(pontos[i].valor, t));
  }

  @override
  void paint(Canvas canvas, Size size) {
    final grade = Paint()
      ..color = corLinha
      ..strokeWidth = 1;
    final linhas = ((_topo - _base) / _passo).round();
    for (var i = 0; i <= linhas; i++) {
      final valor = _base + i * _passo;
      final y = _altura(valor, size);
      canvas.drawLine(
        Offset(_esquerda, y),
        Offset(size.width - _direita, y),
        grade,
      );
      _escrever(canvas, textoNumero(valor), Offset(_esquerda - 8, y - 8), 1);
    }

    final alvo = meta;
    if (alvo != null) {
      final y = _altura(alvo, size);
      final tinta = Paint()
        ..color = corTexto
        ..strokeWidth = 1.5;
      for (var x = _esquerda; x < size.width - _direita; x += 10) {
        canvas.drawLine(Offset(x, y), Offset(x + 5, y), tinta);
      }
    }

    final caminho = Path();
    for (var i = 0; i < pontos.length; i++) {
      final p = lugar(i, size);
      if (i == 0) {
        caminho.moveTo(p.dx, p.dy);
      } else {
        caminho.lineTo(p.dx, p.dy);
      }
    }
    // Desenha só o pedaço da linha que já "chegou".
    final desenhado = Path();
    var ateX = lugar(0, size).dx; // até onde a linha já foi
    for (final trecho in caminho.computeMetrics()) {
      final comprimento = trecho.length * parte;
      desenhado.addPath(trecho.extractPath(0, comprimento), Offset.zero);
      ateX = trecho.getTangentForOffset(comprimento)?.position.dx ?? ateX;
    }

    // Uma sombra azul bem fraquinha embaixo da linha.
    if (pontos.length > 1) {
      final area = Path.from(desenhado)
        ..lineTo(
          min(lugar(pontos.length - 1, size).dx, ateX),
          size.height - _baixo,
        )
        ..lineTo(lugar(0, size).dx, size.height - _baixo)
        ..close();
      canvas.drawPath(
        area,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              corDestaque.withValues(alpha: 0.25),
              corDestaque.withValues(alpha: 0),
            ],
          ).createShader(Offset.zero & size),
      );
    }

    canvas.drawPath(
      desenhado,
      Paint()
        ..color = corDestaque
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeJoin = StrokeJoin.round,
    );

    for (var i = 0; i < pontos.length; i++) {
      if (lugar(i, size).dx > ateX + 0.5) continue; // ainda não chegou ali
      final raio = i == escolhido ? 6.0 : 4.0;
      canvas.drawCircle(lugar(i, size), raio + 2, Paint()..color = corCartao);
      canvas.drawCircle(
        lugar(i, size),
        raio,
        Paint()..color = i == escolhido ? corTexto : corDestaque,
      );
    }

    // Datas do começo e do fim
    final y = size.height - 16;
    if (pontos.first.data == pontos.last.data) {
      _escrever(canvas, _dia(pontos.first), Offset(lugar(0, size).dx, y), 0.5);
    } else {
      _escrever(canvas, _dia(pontos.first), Offset(_esquerda, y), 0);
      _escrever(canvas, _dia(pontos.last), Offset(size.width - _direita, y), 1);
    }
  }

  String _dia(PontoGrafico p) =>
      dataBonita(dataParaTexto(p.data)).substring(0, 5);

  /// alinhar: 0 = começa no ponto, 0.5 = no meio, 1 = termina no ponto
  void _escrever(Canvas canvas, String texto, Offset onde, double alinhar) {
    final pintor = TextPainter(
      text: TextSpan(
        text: texto,
        style: const TextStyle(
          color: corTextoFraco,
          fontSize: 12,
          fontFamily: 'Roboto',
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    pintor.paint(canvas, onde.translate(-pintor.width * alinhar, 0));
  }

  @override
  bool shouldRepaint(_DesenhoLinha oldDelegate) => true;
}

/// Uma barra por semana do mês, com o número em cima.
/// As barras crescem de baixo pra cima quando o gráfico aparece.
class GraficoBarras extends StatelessWidget {
  const GraficoBarras({
    super.key,
    required this.nomes,
    required this.valores,
    this.formatar,
  });

  final List<String> nomes;
  final List<double> valores;
  final String Function(double)? formatar; // como escrever o número

  @override
  Widget build(BuildContext context) {
    final maior = valores.fold<double>(0, max);
    final escrever = formatar ?? (double v) => '${v.round()}';
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (var i = 0; i < valores.length; i++)
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                FittedBox(child: Text(escrever(valores[i]))),
                const SizedBox(height: 4),
                // Cada barra começa um tiquinho depois da anterior.
                TweenAnimationBuilder<double>(
                  tween: Tween(
                    begin: 0,
                    end: maior == 0 ? 0 : 100 * valores[i] / maior,
                  ),
                  duration: Duration(milliseconds: 600 + i * 90),
                  curve: Curves.easeOutCubic,
                  builder: (contexto, altura, _) => Container(
                    width: 24,
                    height: altura,
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [corDestaque, corPrincipal],
                      ),
                      borderRadius: BorderRadius.vertical(
                        top: Radius.circular(6),
                      ),
                    ),
                  ),
                ),
                Container(height: 1, color: corLinha),
                const SizedBox(height: 6),
                Text(
                  nomes[i],
                  style: const TextStyle(color: corTextoFraco, fontSize: 12),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
