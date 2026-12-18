// CORES: a paleta do app inteiro. Muda aqui e muda em tudo.

import 'package:material_ui/material_ui.dart';

const corFundo = Color(0xFF0F172A); // azul quase preto, atrás de tudo
const corCartao = Color(0xFF1E293B); // cartões e barra de baixo
const corPrincipal = Color(0xFF2563EB); // botões e o que está marcado
const corDestaque = Color(0xFF60A5FA); // linhas dos gráficos, troféus, links
const corTexto = Color(0xFFF8FAFC);
const corTextoFraco = Color(0xB3F8FAFC); // a mesma, 70% visível
const corLinha = Color(0x33F8FAFC); // a mesma, 20% visível

final temaDoApp = ThemeData(
  colorScheme: ColorScheme.fromSeed(
    seedColor: corPrincipal,
    brightness: Brightness.dark,
    surface: corFundo,
    onSurface: corTexto,
    onSurfaceVariant: corTextoFraco,
    surfaceContainerLow: corCartao,
    surfaceContainer: corCartao,
    surfaceContainerHigh: corCartao,
    surfaceContainerHighest: corCartao,
    primary: corDestaque,
    onPrimary: corFundo,
    primaryContainer: corPrincipal,
    onPrimaryContainer: corTexto,
    secondary: corDestaque,
    onSecondary: corFundo,
    secondaryContainer: corPrincipal,
    onSecondaryContainer: corTexto,
    outline: corTextoFraco,
    outlineVariant: corLinha,
    surfaceTint: Colors.transparent,
  ),
  filledButtonTheme: FilledButtonThemeData(
    style: FilledButton.styleFrom(
      backgroundColor: corPrincipal,
      foregroundColor: corTexto,
    ),
  ),
);
