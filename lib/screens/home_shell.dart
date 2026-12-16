import 'package:flutter/material.dart';

import 'alarm_screen.dart';
import 'home_screen.dart';
import 'report_screen.dart';
import 'sound_screen.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => HomeShellState();
}

class HomeShellState extends State<HomeShell> {
  int index = 0;

  void goTo(int i) => setState(() => index = i);

  @override
  Widget build(BuildContext context) {
    final pages = [
      HomeScreen(onNavigate: goTo),
      const AlarmScreen(),
      const ReportScreen(),
      const SoundScreen(),
    ];
    return Scaffold(
      body: IndexedStack(index: index, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: index,
        onDestinationSelected: goTo,
        destinations: const [
          NavigationDestination(
              key: Key('nav_home'),
              icon: Icon(Icons.nightlight_outlined),
              selectedIcon: Icon(Icons.nightlight_round),
              label: 'Beranda'),
          NavigationDestination(
              key: Key('nav_alarm'),
              icon: Icon(Icons.alarm_outlined),
              selectedIcon: Icon(Icons.alarm),
              label: 'Alarm'),
          NavigationDestination(
              key: Key('nav_report'),
              icon: Icon(Icons.insights_outlined),
              selectedIcon: Icon(Icons.insights),
              label: 'Laporan'),
          NavigationDestination(
              key: Key('nav_sound'),
              icon: Icon(Icons.forest_outlined),
              selectedIcon: Icon(Icons.forest),
              label: 'Suara Bumi'),
        ],
      ),
    );
  }
}
