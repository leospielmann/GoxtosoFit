# GoxtosoFit

App de treino para Android, feito com Flutter. Funciona sem internet e sem login: tudo fica salvo no próprio celular, em SQLite.

| Montar treino | Treinando | Perfil | Evolução |
|---|---|---|---|
| ![Tela de montar treino](docs/montar.png) | ![Tela do treino em andamento](docs/treinando.png) | ![Tela de perfil](docs/perfil.png) | ![Gráficos de evolução](docs/evolucao.png) |

As telas acima usam dados de exemplo.

## O que faz

- **Treinos sem limite**, cada um ligado a um dia da semana
- **873 exercícios em português**, com foto, instruções e busca por nome ou músculo
- **Registro de séries** com carga e repetições, já preenchido com os valores da última vez
- **Volume do treino** (carga x repetições) ao vivo, no resumo final, comparado com a última vez, e por semana no perfil
- **Cronômetro** do treino e contador de descanso
- **Troféu** quando bate o recorde de carga, ou faz mais repetições com ela
- **Calendário** com os dias treinados
- **Perfil** com IMC, meta de peso, medidas do corpo e gráficos de progressão
- **Backup** para exportar e restaurar os dados

O IMC segue as faixas do SISVAN (Ministério da Saúde) e serve só como referência geral. Não substitui avaliação profissional.

## Tecnologias

Flutter e Dart, SQLite (`sqflite`) e gráficos desenhados com `CustomPainter`, sem biblioteca externa.

## Como rodar

Precisa do [Flutter](https://docs.flutter.dev/install) 3.50 ou mais novo e das ferramentas do Android.

```bash
flutter pub get
flutter test
flutter run
```

Para gerar o instalador:

```bash
flutter build apk --release
```

No Windows também dá para usar os atalhos, com dois cliques:

| Arquivo | O que faz |
|---|---|
| `1_preparar.bat` | Baixa os pacotes, roda os testes e confere a instalação |
| `2_instalar_no_celular.bat` | Instala no celular conectado pelo cabo |
| `3_gerar_apk.bat` | Gera o `GoxtosoFit.apk` |

## Organização do código

| Arquivo | O que tem |
|---|---|
| `lib/main.dart` | Começo do app e as quatro abas |
| `lib/cores.dart` | Paleta de cores |
| `lib/regras.dart` | Contas e decisões: troféu, IMC, meta, tempo |
| `lib/modelos.dart` | Exercício, Treino, Sessão, Série, Medida... |
| `lib/banco.dart` | Tudo que lê e grava no SQLite |
| `lib/telas/` | Uma tela por arquivo |
| `assets/` | Base de exercícios e fotos |
| `test/` | Testes das regras, do banco e das telas |

Quando uma série é marcada:

1. `executar_treino.dart` lê a carga e as repetições digitadas.
2. `banco.dart` grava a série no SQLite.
3. `regras.dart` compara com o histórico daquele exercício.
4. Se melhorou, a tela mostra o troféu.

Ao mudar as tabelas do banco, aumente `versao` e acrescente a mudança em `_atualizar`, no `banco.dart`, para quem já usa o app não perder os dados.

## Créditos

- Exercícios em português: [exercicios-bd-ptbr](https://github.com/joao-gugel/exercicios-bd-ptbr) (CC0), com alguns nomes ajustados
- Fotos: [free-exercise-db](https://github.com/yuhonas/free-exercise-db) (Unlicense)
