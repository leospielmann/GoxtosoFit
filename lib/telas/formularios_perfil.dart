// FORMULÁRIOS do perfil: os teus dados e o registro de medidas.

import 'package:material_ui/material_ui.dart';

import '../banco.dart';
import '../modelos.dart';
import '../regras.dart';
import 'comuns.dart';

class TelaEditarPerfil extends StatefulWidget {
  const TelaEditarPerfil(
      {super.key, required this.perfil, required this.pesoAtual});

  final Perfil? perfil;
  final double? pesoAtual;

  @override
  State<TelaEditarPerfil> createState() => _TelaEditarPerfilState();
}

class _TelaEditarPerfilState extends State<TelaEditarPerfil> {
  late final _nascimento = TextEditingController(
      text: widget.perfil == null
          ? ''
          : dataBonita(dataParaTexto(widget.perfil!.nascimento)));
  late final _altura =
      TextEditingController(text: _texto(widget.perfil?.altura));
  late final _peso = TextEditingController(text: _texto(widget.pesoAtual));
  late final _meta =
      TextEditingController(text: _texto(widget.perfil?.pesoMeta));

  String _texto(double? valor) => valor == null ? '' : textoNumero(valor);

  @override
  void dispose() {
    for (final campo in [_nascimento, _altura, _peso, _meta]) {
      campo.dispose();
    }
    super.dispose();
  }

  Future<void> _salvar() async {
    final nascimento = lerData(_nascimento.text);
    final altura = lerAltura(_altura.text);
    final peso = lerEntre(_peso.text, 30, 400);
    final meta = lerEntre(_meta.text, 30, 400);

    if (nascimento == null) {
      avisar(context, 'Confere a data de nascimento. Exemplo: 25/03/2001');
      return;
    }
    if (altura == null) {
      avisar(context, 'Confere a altura. Exemplo: 175');
      return;
    }
    if (peso == null) {
      avisar(context, 'Confere o peso. Exemplo: 78,5');
      return;
    }
    if (meta == null && _meta.text.trim().isNotEmpty) {
      avisar(context, 'Confere a meta, ou deixa em branco.');
      return;
    }

    await Banco.instancia.salvarPerfil(
        Perfil(nascimento: nascimento, altura: altura, pesoMeta: meta));
    if (peso != widget.pesoAtual) {
      await Banco.instancia.salvarPesoDeHoje(peso);
    }
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Meus dados')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          CampoNumero(_nascimento, 'Data de nascimento', 'dd/mm/aaaa',
              data: true),
          CampoNumero(_altura, 'Altura', 'cm'),
          CampoNumero(_peso, 'Peso hoje', 'kg'),
          CampoNumero(_meta, 'Quero chegar em (opcional)', 'kg'),
          const SizedBox(height: 8),
          FilledButton(onPressed: _salvar, child: const Text('Salvar')),
        ],
      ),
    );
  }
}

class TelaRegistrarMedidas extends StatefulWidget {
  const TelaRegistrarMedidas({super.key, required this.medidas});

  final List<Medida> medidas;

  @override
  State<TelaRegistrarMedidas> createState() => _TelaRegistrarMedidasState();
}

class _TelaRegistrarMedidasState extends State<TelaRegistrarMedidas> {
  final _hoje = dataParaTexto(DateTime.now());
  final _peso = TextEditingController();
  final _corpo = {
    for (final chave in nomesDasMedidas.keys) chave: TextEditingController(),
  };

  @override
  void initState() {
    super.initState();
    // Se já registrou hoje, abre preenchido pra corrigir.
    for (final m in widget.medidas) {
      if (m.data != _hoje) continue;
      if (m.peso != null) _peso.text = textoNumero(m.peso!);
      for (final medida in m.corpo.entries) {
        _corpo[medida.key]?.text = textoNumero(medida.value);
      }
    }
  }

  @override
  void dispose() {
    _peso.dispose();
    for (final campo in _corpo.values) {
      campo.dispose();
    }
    super.dispose();
  }

  Future<void> _salvar() async {
    final peso = lerEntre(_peso.text, 30, 400);
    if (peso == null && _peso.text.trim().isNotEmpty) {
      avisar(context, 'Confere o peso. Exemplo: 78,5');
      return;
    }
    final corpo = <String, double>{};
    for (final campo in _corpo.entries) {
      if (campo.value.text.trim().isEmpty) continue;
      final valor = lerEntre(campo.value.text, 10, 300);
      if (valor == null) {
        avisar(context,
            'Confere a medida: ${nomesDasMedidas[campo.key]}, em centímetros.');
        return;
      }
      corpo[campo.key] = valor;
    }
    if (peso == null && corpo.isEmpty) {
      avisar(context, 'Preenche pelo menos um campo.');
      return;
    }
    await Banco.instancia
        .salvarMedida(Medida(data: _hoje, peso: peso, corpo: corpo));
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Medidas de ${dataBonita(_hoje)}')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text('Preenche só o que tu mediu hoje.'),
          const SizedBox(height: 16),
          CampoNumero(_peso, 'Peso', 'kg'),
          for (final campo in _corpo.entries)
            CampoNumero(campo.value, nomesDasMedidas[campo.key]!, 'cm'),
          const SizedBox(height: 8),
          FilledButton(onPressed: _salvar, child: const Text('Salvar')),
        ],
      ),
    );
  }
}

class CampoNumero extends StatelessWidget {
  const CampoNumero(this.controle, this.nome, this.unidade,
      {super.key, this.data = false});

  final TextEditingController controle;
  final String nome;
  final String unidade;
  final bool data;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: TextField(
        controller: controle,
        keyboardType: data
            ? TextInputType.datetime
            : const TextInputType.numberWithOptions(decimal: true),
        decoration: InputDecoration(
          labelText: nome,
          hintText: data ? unidade : null,
          suffixText: data ? null : unidade,
          border: const OutlineInputBorder(),
        ),
      ),
    );
  }
}
