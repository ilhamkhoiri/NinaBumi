import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../services/sound_service.dart';
import '../theme/app_theme.dart';
import 'diary_screen.dart';
import 'home_screen.dart';
import 'profile_screen.dart';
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
      DiaryScreen(onNavigate: goTo),
      SoundScreen(onNavigate: goTo),
      ReportScreen(onNavigate: goTo),
      ProfileScreen(onNavigate: goTo),
    ];

    final snd = SoundService.instance;
    return Scaffold(
      body: Stack(
        children: [
          IndexedStack(index: index, children: pages),
          // Sticky Audio Mini-Player (sesuai DESIGN.md: floats 16px above bottom nav bar)
          ListenableBuilder(
            listenable: snd,
            builder: (context, _) {
              if (snd.playing == null || index == 2) {
                return const SizedBox.shrink();
              }
              final track = snd.playing!;
              return Positioned(
                left: 16,
                right: 16,
                bottom: 12,
                child: GestureDetector(
                  onTap: () => goTo(2),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      color: NbColors.glassElevated,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                          color: NbColors.primary.withValues(alpha: 0.3)),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.35),
                          blurRadius: 20,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 34,
                          height: 34,
                          decoration: const BoxDecoration(
                            shape: BoxShape.circle,
                            color: NbColors.surfaceHighest,
                          ),
                          child: const Icon(Icons.graphic_eq_rounded,
                              color: NbColors.tertiary, size: 18),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                track.title,
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                              Text(
                                snd.activeTimerMinutes != null
                                    ? 'Timer ${snd.activeTimerMinutes}m aktif • Ketuk untuk buka'
                                    : 'Suara Bumi diputar • Ketuk untuk buka',
                                style: const TextStyle(
                                  fontSize: 10.5,
                                  color: NbColors.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          onPressed: () => snd.stop(),
                          icon: const Icon(Icons.pause_circle_filled_rounded,
                              color: NbColors.primary, size: 28),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          border: Border(
            top: BorderSide(color: NbColors.glassBorder, width: 1),
          ),
        ),
        child: NavigationBar(
          selectedIndex: index,
          onDestinationSelected: goTo,
          destinations: const [
            NavigationDestination(
              key: Key('nav_home'),
              icon: Icon(Icons.nightlight_outlined),
              selectedIcon: Icon(Icons.nightlight_round),
              label: 'Beranda',
            ),
            NavigationDestination(
              key: Key('nav_diary'),
              icon: Icon(Icons.menu_book_outlined),
              selectedIcon: Icon(Icons.menu_book_rounded),
              label: 'Diary',
            ),
            NavigationDestination(
              key: Key('nav_sound'),
              icon: Icon(Icons.headphones_outlined),
              selectedIcon: Icon(Icons.headphones_rounded),
              label: 'Sounds',
            ),
            NavigationDestination(
              key: Key('nav_report'),
              icon: Icon(Icons.insights_outlined),
              selectedIcon: Icon(Icons.insights_rounded),
              label: 'Insights',
            ),
            NavigationDestination(
              key: Key('nav_profile'),
              icon: Icon(Icons.person_outline_rounded),
              selectedIcon: Icon(Icons.person_rounded),
              label: 'Profil',
            ),
          ],
        ),
      ),
    );
  }
}
