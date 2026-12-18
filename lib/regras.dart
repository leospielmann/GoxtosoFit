// REGRAS: contas e decisões do app, sem tela e sem banco.
// Por não depender de mais nada, é a parte mais fácil de ler e de testar
// (os testes estão em test/regras_test.dart).

import 'modelos.dart';

const nomesDosDias = [
  'Segunda', 'Terça', 'Quarta', 'Quinta', 'Sexta', 'Sábado', 'Domingo', //
];

const nomesDosMeses = [
  'Janeiro', 'Fevereiro', 'Março', 'Abril', 'Maio', 'Junho', 'Julho', //
  'Agosto', 'Setembro', 'Outubro', 'Novembro', 'Dezembro',
];

/// No Dart, weekday vai de 1 (segunda) a 7 (domingo).
String nomeDoDia(int? dia) =>
    dia == null ? 'Sem dia fixo' : nomesDosDias[dia - 1];

/// Decide se teve melhora num exercício. É isto que dá o troféu!
///
/// 1. Carga maior que o teu recorde                  -> troféu de carga
/// 2. Mesma carga recorde, mas com mais repetições   -> troféu de repetições
///
/// Na primeira vez que tu faz um exercício não tem com o que comparar,
/// então não ganha troféu.
Melhora? avaliarMelhora(List<Serie> anteriores, List<Serie> atuais) {
  if (anteriores.isEmpty || atuais.isEmpty) return null;

  final recorde = _maiorCarga(anteriores);
  final hoje = _maiorCarga(atuais);

  if (hoje > recorde) {
    return Melhora(tipo: 'carga', antes: recorde, depois: hoje, carga: hoje);
  }

  if (hoje == recorde) {
    final repsAntes = _maisRepeticoes(anteriores, recorde);
    final repsHoje = _maisRepeticoes(atuais, recorde);
    if (repsHoje > repsAntes) {
      return Melhora(
        tipo: 'repeticoes',
        antes: repsAntes.toDouble(),
        depois: repsHoje.toDouble(),
        carga: recorde,
      );
    }
  }
  return null;
}

double _maiorCarga(List<Serie> series) {
  double maior = 0;
  for (final s in series) {
    if (s.carga > maior) maior = s.carga;
  }
  return maior;
}

int _maisRepeticoes(List<Serie> series, double carga) {
  int maior = 0;
  for (final s in series) {
    if (s.carga == carga && s.repeticoes > maior) maior = s.repeticoes;
  }
  return maior;
}

/// Tira acentos e pontuação, pra "triceps" também achar "Tríceps".
String normalizar(String texto) {
  const com = 'áàâãäéèêëíìîïóòôõöúùûüçñ';
  const sem = 'aaaaaeeeeiiiiooooouuuucn';
  final resultado = StringBuffer();
  for (final letra in texto.toLowerCase().split('')) {
    final posicao = com.indexOf(letra);
    resultado.write(posicao >= 0 ? sem[posicao] : letra);
  }
  return resultado.toString().replaceAll(RegExp('[^a-z0-9]+'), ' ').trim();
}

/// Aceita "22,5" e "22.5". Campo vazio vale 0 (só o peso do corpo).
/// Devolve null se o texto não for um número válido.
double? lerCarga(String texto) {
  final limpo = texto.trim().replaceAll(',', '.');
  if (limpo.isEmpty) return 0;
  final valor = double.tryParse(limpo);
  if (valor == null || !valor.isFinite || valor < 0) return null;
  return valor;
}

/// 20.0 vira "20" e 22.5 vira "22,5".
String textoCarga(double carga) {
  if (carga == carga.roundToDouble()) return carga.toInt().toString();
  return carga.toString().replaceAll('.', ',');
}

/// "10 x 40 kg" ou só "10 reps" quando não tem carga.
String textoSerie(Serie s) => s.carga == 0
    ? '${s.repeticoes} reps'
    : '${s.repeticoes} x ${textoCarga(s.carga)} kg';

// ---------------------------------------------------------------------- volume

/// Volume = carga x repetições, somando todas as séries.
/// 3 séries de 10 x 40 kg = 1200 kg. Exercício só com o peso do corpo
/// (carga 0) não entra na conta, igual nos outros apps de treino.
double volumeDasSeries(Iterable<Serie> series) =>
    series.fold(0, (soma, s) => soma + s.carga * s.repeticoes);

/// "850 kg", "4.320 kg" ou "12.450 kg" (com o ponto dos milhares).
String textoVolume(double kg) => '${_milhares(kg.round())} kg';

/// Versão curta pros gráficos: "850", "4,3 mil", "12 mil".
String textoVolumeCurto(double kg) {
  if (kg < 1000) return '${kg.round()}';
  final mil = kg / 1000;
  return '${mil >= 10 ? mil.round() : textoNumero(mil)} mil';
}

/// Compara com a vez anterior: "+320 kg (+8%) a mais que a última vez".
/// Devolve null se não tem com o que comparar.
String? textoComparacaoVolume(double antes, double agora) {
  if (antes <= 0) return null;
  final diferenca = agora - antes;
  if (diferenca.round() == 0) return 'Mesmo volume da última vez';
  final porcento = (diferenca / antes * 100).round().abs();
  final sinal = diferenca > 0 ? '+' : '-';
  return '$sinal${textoVolume(diferenca.abs())} ($sinal$porcento%) '
      '${diferenca > 0 ? 'a mais' : 'a menos'} que a última vez';
}

String _milhares(int n) {
  final texto = n.abs().toString();
  final resultado = StringBuffer(n < 0 ? '-' : '');
  for (var i = 0; i < texto.length; i++) {
    if (i > 0 && (texto.length - i) % 3 == 0) resultado.write('.');
    resultado.write(texto[i]);
  }
  return resultado.toString();
}

/// Guardamos as datas no banco como texto "2026-12-31",
/// porque nesse formato a ordem alfabética é igual à ordem do tempo.
String dataParaTexto(DateTime d) =>
    '${d.year}-${_dois(d.month)}-${_dois(d.day)}';

/// "2026-12-31" vira "31/12/2026".
String dataBonita(String data) => data.split('-').reversed.join('/');

String textoTempo(int segundos) => '${segundos ~/ 60}:${_dois(segundos % 60)}';

String _dois(int n) => n.toString().padLeft(2, '0');

// ------------------------------------------------------------- tempo de treino

/// Relógio correndo: "12:05" ou "1:02:05".
String textoCronometro(int segundos) {
  final horas = segundos ~/ 3600;
  if (horas == 0) return textoTempo(segundos);
  return '$horas:${_dois(segundos % 3600 ~/ 60)}:${_dois(segundos % 60)}';
}

/// Tempo pronto: "45s", "52min" ou "1h 05min".
String textoDuracao(int segundos) {
  if (segundos > 0 && segundos < 60) return '${segundos}s';
  final horas = segundos ~/ 3600;
  final minutos = segundos % 3600 ~/ 60;
  return horas == 0 ? '${minutos}min' : '${horas}h ${_dois(minutos)}min';
}

/// Duração em segundos. Mais de 5 horas quer dizer que o treino ficou
/// esquecido aberto, então o tempo não é guardado (null).
int? duracaoDoTreino(DateTime? inicio, DateTime fim) {
  if (inicio == null) return null;
  final segundos = fim.difference(inicio).inSeconds;
  return segundos < 0 || segundos > 5 * 3600 ? null : segundos;
}

// --------------------------------------------------------------- peso e medidas

/// Número com no máximo uma casa: 78.0 vira "78" e 78.54 vira "78,5".
String textoNumero(double valor) {
  final texto = valor.toStringAsFixed(1);
  return (texto.endsWith('.0') ? texto.substring(0, texto.length - 2) : texto)
      .replaceAll('.', ',');
}

/// "+2,5 kg", "-3 cm" ou "igual".
String textoDiferenca(double valor, String unidade) {
  final texto = textoNumero(valor);
  if (texto == '0' || texto == '-0') return 'igual';
  return '${valor > 0 ? '+' : ''}$texto $unidade';
}

/// Lê um número e só aceita se estiver entre o mínimo e o máximo.
double? lerEntre(String texto, double minimo, double maximo) {
  final valor = lerCarga(texto);
  return valor == null || valor < minimo || valor > maximo ? null : valor;
}

/// Aceita "1,75" ou "175" e devolve em centímetros.
double? lerAltura(String texto) {
  final valor = lerCarga(texto);
  if (valor == null) return null;
  final cm = valor < 3 ? valor * 100 : valor;
  return cm < 100 || cm > 250 ? null : cm;
}

/// Lê "25/03/2001". Também aceita sem as barras: "25032001".
DateTime? lerData(String texto) {
  final n = texto.replaceAll(RegExp('[^0-9]'), '');
  if (n.length != 8) return null;
  final dia = int.parse(n.substring(0, 2));
  final mes = int.parse(n.substring(2, 4));
  final data = DateTime(int.parse(n.substring(4)), mes, dia);
  // 31/02 viraria 03/03 sozinho; esta conferência não deixa.
  if (data.day != dia || data.month != mes) return null;
  if (data.year < 1900 || data.isAfter(DateTime.now())) return null;
  return data;
}

int calcularIdade(DateTime nascimento, DateTime hoje) {
  final jaFez =
      hoje.month > nascimento.month ||
      (hoje.month == nascimento.month && hoje.day >= nascimento.day);
  return hoje.year - nascimento.year - (jaFez ? 0 : 1);
}

/// IMC = peso dividido pela altura (em metros) ao quadrado.
///
/// Faixas usadas no Brasil (SISVAN, Ministério da Saúde):
///   20 a 59 anos: adequado de 18,5 até menos de 25
///   60 ou mais:   adequado acima de 22 e abaixo de 27
/// Antes dos 20 anos a conta usa tabelas por idade e sexo, então mostramos só
/// o número, sem dizer quanto perder ou ganhar.
AvaliacaoPeso avaliarPeso(double peso, double alturaCm, int idade) {
  final metros = alturaCm / 100;
  final quadrado = metros * metros;
  final imc = peso / quadrado;
  if (idade < 20) return AvaliacaoPeso(imc: imc, peso: peso);

  final idoso = idade >= 60;
  // Arredonda pra dentro da faixa, de 100 em 100 gramas.
  final minimo = idoso
      ? (22 * quadrado * 10).floor() / 10 + 0.1
      : (18.5 * quadrado * 10).ceil() / 10;
  final maximo = ((idoso ? 27 : 25) * quadrado * 10).ceil() / 10 - 0.1;
  return AvaliacaoPeso(
    imc: imc,
    peso: peso,
    classificacao: idoso ? _classeIdoso(imc) : _classeAdulto(imc),
    minimo: minimo,
    maximo: maximo,
  );
}

String _classeAdulto(double imc) {
  if (imc < 18.5) return 'Baixo peso';
  if (imc < 25) return 'Adequado';
  if (imc < 30) return 'Sobrepeso';
  if (imc < 35) return 'Obesidade grau 1';
  if (imc < 40) return 'Obesidade grau 2';
  return 'Obesidade grau 3';
}

String _classeIdoso(double imc) {
  if (imc <= 22) return 'Baixo peso';
  if (imc < 27) return 'Adequado';
  return 'Sobrepeso';
}

String textoFaixa(AvaliacaoPeso a) {
  final minimo = a.minimo;
  final maximo = a.maximo;
  if (minimo == null || maximo == null) {
    return 'Antes dos 20 anos a faixa de peso depende da idade e do sexo, '
        'então o app não calcula quanto perder. Um médico ou nutricionista '
        'consegue te dizer.';
  }
  final faixa =
      'Faixa adequada pra tua altura: '
      '${textoNumero(minimo)} a ${textoNumero(maximo)} kg.';
  final passou = a.peso - maximo;
  final falta = minimo - a.peso;
  if (passou >= 0.05) {
    return '$faixa\nPra entrar nela: perder ${textoNumero(passou)} kg.';
  }
  if (falta >= 0.05) {
    return '$faixa\nPra entrar nela: ganhar ${textoNumero(falta)} kg.';
  }
  return '$faixa\nTu já está dentro dela.';
}

/// De 0 (peso do começo) até 1 (chegou na meta). Serve pra perder e pra ganhar.
double progressoDaMeta(double comeco, double atual, double meta) {
  if (comeco == meta) return atual == meta ? 1 : 0;
  return ((comeco - atual) / (comeco - meta)).clamp(0.0, 1.0).toDouble();
}

String textoMeta(double comeco, double atual, double meta) {
  final bool chegou;
  if (comeco > meta) {
    chegou = atual <= meta;
  } else if (comeco < meta) {
    chegou = atual >= meta;
  } else {
    chegou = atual == meta;
  }
  if (chegou) return 'Tu chegou na meta!';
  return atual > meta
      ? 'Falta perder ${textoNumero(atual - meta)} kg.'
      : 'Falta ganhar ${textoNumero(meta - atual)} kg.';
}
