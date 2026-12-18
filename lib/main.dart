// COMEÇO: o Flutter chama main() e tudo parte daqui.
//
// No Flutter tudo que aparece na tela é um "widget", e um widget vai dentro
// do outro, tipo blocos de Lego.

import 'package:material_ui/material_ui.dart';

import 'cores.dart';
import 'telas/calendario.dart';
import 'telas/hoje.dart';
import 'telas/perfil.dart';
import 'telas/treinos.dart';

void main() {
  runApp(const GoxtosoFit());
}

// StatelessWidget = tela que não muda sozinha.
class GoxtosoFit extends StatelessWidget {
  const GoxtosoFit({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'GoxtosoFit',
      debugShowCheckedModeBanner: false,
      theme: temaDoApp, // as cores ficam em cores.dart
      home: const TelaPrincipal(),
    );
  }
}

// StatefulWidget = tela que guarda um "estado" que muda.
// Aqui o estado é só qual aba está aberta.
class TelaPrincipal extends StatefulWidget {
  const TelaPrincipal({super.key});

  @override
  State<TelaPrincipal> createState() => _TelaPrincipalState();
}

class _TelaPrincipalState extends State<TelaPrincipal> {
  int _aba = 0;

  @override
  Widget build(BuildContext context) {
    const telas = [
      TelaHoje(),
      TelaTreinos(),
      TelaCalendario(),
      TelaPerfil(),
    ];

    return Scaffold(
      body: telas[_aba],
      bottomNavigationBar: NavigationBar(
        selectedIndex: _aba,
        // setState avisa o Flutter: "mudou, desenha de novo".
        onDestinationSelected: (nova) => setState(() => _aba = nova),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.today), label: 'Hoje'),
          NavigationDestination(
              icon: Icon(Icons.fitness_center), label: 'Treinos'),
          NavigationDestination(
              icon: Icon(Icons.calendar_month), label: 'Calendário'),
          NavigationDestination(icon: Icon(Icons.person), label: 'Perfil'),
        ],
      ),
    );
  }
}
