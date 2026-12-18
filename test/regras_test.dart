// TESTES: conferem sozinhos se as regras estão certas.
// Roda no terminal com:  flutter test

import 'package:flutter_test/flutter_test.dart';
import 'package:goxtosofit/modelos.dart';
import 'package:goxtosofit/regras.dart';

Serie s(int reps, double carga) =>
    Serie(numero: 1, repeticoes: reps, carga: carga);

void main() {
  test('primeira vez não dá troféu', () {
    expect(avaliarMelhora([], [s(10, 40)]), isNull);
  });

  test('aumentou a carga: troféu de carga', () {
    final m = avaliarMelhora([s(10, 40)], [s(8, 42.5)]);
    expect(m?.tipo, 'carga');
    expect(m?.antes, 40);
    expect(m?.depois, 42.5);
  });

  test('mesma carga, mais repetições: troféu de repetições', () {
    final m = avaliarMelhora([s(8, 40)], [s(10, 40)]);
    expect(m?.tipo, 'repeticoes');
    expect(m?.antes, 8);
    expect(m?.depois, 10);
  });

  test('igual ou pior não dá troféu', () {
    expect(avaliarMelhora([s(10, 40)], [s(10, 40)]), isNull);
    expect(avaliarMelhora([s(10, 40)], [s(15, 35)]), isNull);
  });

  test('peso do corpo conta por repetições', () {
    expect(avaliarMelhora([s(8, 0)], [s(9, 0)])?.tipo, 'repeticoes');
  });

  test('textos e números', () {
    expect(normalizar('Tríceps - Polia'), 'triceps polia');
    expect(lerCarga('22,5'), 22.5);
    expect(lerCarga(''), 0);
    expect(lerCarga('abc'), isNull);
    expect(textoCarga(20), '20');
    expect(textoCarga(22.5), '22,5');
    expect(dataParaTexto(DateTime(2026, 1, 5)), '2026-01-05');
    expect(dataBonita('2026-01-05'), '05/01/2026');
    expect(textoTempo(75), '1:15');
  });

  test('tempo de treino', () {
    expect(textoCronometro(65), '1:05');
    expect(textoCronometro(3725), '1:02:05');
    expect(textoDuracao(45), '45s');
    expect(textoDuracao(3900), '1h 05min');
    final inicio = DateTime(2026, 1, 1, 18);
    expect(duracaoDoTreino(inicio, DateTime(2026, 1, 1, 19)), 3600);
    expect(duracaoDoTreino(inicio, DateTime(2026, 1, 2, 19)), isNull);
    expect(duracaoDoTreino(null, inicio), isNull);
  });

  test('leitura dos dados do perfil', () {
    expect(lerAltura('1,75'), 175);
    expect(lerAltura('175'), 175);
    expect(lerAltura('17'), isNull);
    expect(lerData('25/03/2001'), DateTime(2001, 3, 25));
    expect(lerData('31/02/2001'), isNull);
    expect(calcularIdade(DateTime(2000, 12, 18), DateTime(2026, 12, 17)), 25);
    expect(calcularIdade(DateTime(2000, 12, 17), DateTime(2026, 12, 17)), 26);
  });

  test('IMC e faixa de peso', () {
    final acima = avaliarPeso(90, 175, 25); // 90 / 1,75² = 29,4
    expect(textoNumero(acima.imc), '29,4');
    expect(acima.classificacao, 'Sobrepeso');
    expect(textoNumero(acima.minimo!), '56,7');
    expect(textoNumero(acima.maximo!), '76,5');
    expect(textoFaixa(acima), contains('perder 13,5 kg'));
    expect(avaliarPeso(70, 175, 25).classificacao, 'Adequado');
    expect(textoFaixa(avaliarPeso(50, 175, 25)), contains('ganhar 6,7 kg'));
    expect(avaliarPeso(80, 175, 65).classificacao, 'Adequado');
    expect(avaliarPeso(90, 175, 17).classificacao, isNull);
    for (final altura in [150.0, 163.0, 175.0, 188.0, 200.0]) {
      final a = avaliarPeso(80, altura, 30);
      expect(avaliarPeso(a.maximo!, altura, 30).classificacao, 'Adequado');
      expect(avaliarPeso(a.minimo!, altura, 30).classificacao, 'Adequado');
    }
  });

  test('meta de peso', () {
    expect(progressoDaMeta(90, 85, 80), 0.5);
    expect(progressoDaMeta(60, 65, 70), 0.5);
    expect(progressoDaMeta(90, 95, 80), 0);
    expect(textoMeta(90, 85, 80), 'Falta perder 5 kg.');
    expect(textoMeta(60, 65, 70), 'Falta ganhar 5 kg.');
    expect(textoMeta(90, 79, 80), 'Tu chegou na meta!');
    expect(textoDiferenca(-3, 'cm'), '-3 cm');
    expect(textoDiferenca(0, 'kg'), 'igual');
  });

  test('volume: carga x repetições somando as séries', () {
    expect(volumeDasSeries([s(10, 40), s(10, 40), s(8, 42.5)]), 1140);
    expect(volumeDasSeries([s(15, 0)]), 0); // só peso do corpo
    expect(textoVolume(1140), '1.140 kg');
    expect(textoVolume(850), '850 kg');
    expect(textoVolume(1234567), '1.234.567 kg');
    expect(textoVolumeCurto(850), '850');
    expect(textoVolumeCurto(4320), '4,3 mil');
    expect(textoVolumeCurto(12450), '12 mil');
  });

  test('volume: comparação com a última vez', () {
    expect(textoComparacaoVolume(0, 1000), isNull);
    expect(textoComparacaoVolume(4000, 4320),
        '+320 kg (+8%) a mais que a última vez');
    expect(textoComparacaoVolume(4000, 3000),
        '-1.000 kg (-25%) a menos que a última vez');
    expect(textoComparacaoVolume(4000, 4000.2), 'Mesmo volume da última vez');
  });
}
