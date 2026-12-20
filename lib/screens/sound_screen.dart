import 'package:flutter/material.dart';

import '../services/sound_service.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import 'breathing_screen.dart';

/// Halaman Katalog Suara Lelap & Audio Therapy (sesuai desain sounds_audio).
class SoundScreen extends StatefulWidget {
  final void Function(int)? onNavigate;
  const SoundScreen({super.key, this.onNavigate});

  @override
  State<SoundScreen> createState() => _SoundScreenState();
}

class _SoundScreenState extends State<SoundScreen> {
  final snd = SoundService.instance;
  String _selectedCat = 'Semua';

  static const _categories = [
    'Semua',
    'Hujan & Air',
    'Suasana Alam',
    'Binaural & Melodi',
    'Favorit',
  ];

  List<EarthSound> get _filteredTracks {
    return EarthSound.values.where((s) {
      if (_selectedCat == 'Semua') return true;
      if (_selectedCat == 'Favorit') return snd.isFavorite(s);
      return s.category == _selectedCat;
    }).toList();
  }

  IconData _iconFor(EarthSound s) => switch (s) {
        EarthSound.rain => Icons.water_drop_outlined,
        EarthSound.ocean => Icons.waves_rounded,
        EarthSound.wind => Icons.air_rounded,
        EarthSound.delta => Icons.graphic_eq_rounded,
        EarthSound.fireplace => Icons.local_fire_department_outlined,
        EarthSound.lullaby => Icons.music_note_rounded,
      };

  List<Color> _gradientFor(EarthSound s) => switch (s) {
        EarthSound.rain => const [Color(0xFF1E3B4B), Color(0xFF2B4F55)],
        EarthSound.ocean => const [Color(0xFF1A3154), Color(0xFF28557A)],
        EarthSound.wind => const [Color(0xFF243949), Color(0xFF3E5A68)],
        EarthSound.delta => const [Color(0xFF2C2559), Color(0xFF4B3D8F)],
        EarthSound.fireplace => const [Color(0xFF4B2B23), Color(0xFF70422E)],
        EarthSound.lullaby => const [Color(0xFF2A325E), Color(0xFF47578D)],
      };

  @override
  Widget build(BuildContext context) {
    return NightSkyBackground(
      child: SafeArea(
        child: ListenableBuilder(
          listenable: snd,
          builder: (context, _) {
            final current = snd.playing ?? snd.selected;
            final isPlaying = snd.playing == current;

            return Column(
              children: [
                NinabumiTopBar(
                  sectionTitle: 'Sounds',
                  onAvatarTap: () => widget.onNavigate?.call(4),
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
                    children: [
                      // Title Row
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              'Katalog Suara Lelap',
                              overflow: TextOverflow.ellipsis,
                              style: NbTheme.heading(
                                fontSize: 22,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          Text(
                            '${EarthSound.values.length} Suara Bumi',
                            style: const TextStyle(
                              fontSize: 12,
                              color: NbColors.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),

                      // Filter Category Pills
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: _categories.map((cat) {
                            final sel = _selectedCat == cat;
                            return Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: ChoiceChip(
                                label: Text(cat),
                                selected: sel,
                                onSelected: (_) =>
                                    setState(() => _selectedCat = cat),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Hero Audio Player Card
                      GlassCard(
                        elevatedGlow: true,
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 8,
                                  height: 8,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: isPlaying
                                        ? NbColors.tertiary
                                        : NbColors.outline,
                                  ),
                                ),
                                const SizedBox(width: 7),
                                Text(
                                  isPlaying
                                      ? 'SEDANG DIPUTAR • ${current.category.toUpperCase()}'
                                      : 'SIAP DIPUTAR • ${current.category.toUpperCase()}',
                                  style: const TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                    color: NbColors.tertiary,
                                    letterSpacing: 0.6,
                                  ),
                                ),
                                const Spacer(),
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  onPressed: () => snd.toggleFavorite(current),
                                  icon: Icon(
                                    snd.isFavorite(current)
                                        ? Icons.favorite_rounded
                                        : Icons.favorite_border_rounded,
                                    color: snd.isFavorite(current)
                                        ? NbColors.statusAttention
                                        : NbColors.onSurfaceVariant,
                                    size: 20,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),

                            // Circular Atmospheric Visualizer Orb
                            Container(
                              width: 156,
                              height: 156,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: LinearGradient(
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  colors: _gradientFor(current),
                                ),
                                border: Border.all(
                                  color: NbColors.primary.withValues(alpha: 0.25),
                                  width: 8,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: isPlaying
                                        ? NbColors.tertiary
                                            .withValues(alpha: 0.26)
                                        : NbColors.primary
                                            .withValues(alpha: 0.12),
                                    blurRadius: 36,
                                    spreadRadius: 4,
                                  ),
                                ],
                              ),
                              child: Center(
                                child: Container(
                                  width: 54,
                                  height: 54,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: NbColors.surfaceLowest
                                        .withValues(alpha: 0.65),
                                  ),
                                  child: Icon(
                                    _iconFor(current),
                                    color: NbColors.tertiary,
                                    size: 26,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 14),

                            // Equalizer Bars
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [8.0, 16.0, 11.0, 22.0, 14.0, 19.0, 9.0]
                                  .map((h) => Container(
                                        width: 3.5,
                                        height: isPlaying ? h : 5,
                                        margin: const EdgeInsets.symmetric(
                                            horizontal: 2.5),
                                        decoration: BoxDecoration(
                                          color: isPlaying
                                              ? NbColors.tertiary
                                              : NbColors.outlineVariant,
                                          borderRadius:
                                              BorderRadius.circular(99),
                                        ),
                                      ))
                                  .toList(),
                            ),
                            const SizedBox(height: 12),

                            Text(
                              current.title,
                              textAlign: TextAlign.center,
                              style: NbTheme.heading(
                                fontSize: 19,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              current.subtitle,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 12,
                                color: NbColors.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: 14),

                            // Volume Slider
                            Row(
                              children: [
                                const Icon(Icons.volume_down_rounded,
                                    size: 18, color: NbColors.onSurfaceVariant),
                                Expanded(
                                  child: Slider(
                                    value: snd.volume,
                                    onChanged: (v) => snd.setVolume(v),
                                  ),
                                ),
                                Text(
                                  '${(snd.volume * 100).round()}%',
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    color: NbColors.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),

                            // Play / Prev / Next Controls
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                IconButton(
                                  onPressed: () {
                                    final prevIdx = (current.index -
                                            1 +
                                            EarthSound.values.length) %
                                        EarthSound.values.length;
                                    snd.toggle(EarthSound.values[prevIdx]);
                                  },
                                  icon: const Icon(Icons.skip_previous_rounded,
                                      size: 28),
                                ),
                                const SizedBox(width: 14),
                                GestureDetector(
                                  key: const Key('btn_play_main_sound'),
                                  onTap: snd.loading
                                      ? null
                                      : () => snd.toggle(current),
                                  child: Container(
                                    width: 64,
                                    height: 64,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      gradient: const LinearGradient(
                                        colors: [
                                          NbColors.primary,
                                          NbColors.softPurple,
                                        ],
                                      ),
                                      boxShadow: [
                                        BoxShadow(
                                          color: NbColors.primary
                                              .withValues(alpha: 0.35),
                                          blurRadius: 24,
                                          offset: const Offset(0, 6),
                                        ),
                                      ],
                                    ),
                                    child: Center(
                                      child: snd.loading
                                          ? const SizedBox(
                                              width: 24,
                                              height: 24,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2.5,
                                                color: NbColors.onPrimary,
                                              ),
                                            )
                                          : Icon(
                                              isPlaying
                                                  ? Icons.pause_rounded
                                                  : Icons.play_arrow_rounded,
                                              size: 32,
                                              color: NbColors.onPrimary,
                                            ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 14),
                                IconButton(
                                  onPressed: () {
                                    final nextIdx = (current.index + 1) %
                                        EarthSound.values.length;
                                    snd.toggle(EarthSound.values[nextIdx]);
                                  },
                                  icon: const Icon(Icons.skip_next_rounded,
                                      size: 28),
                                ),
                              ],
                            ),
                            const SizedBox(height: 18),

                            // Sleep Timer Selector (15m, 30m, 45m, 60m)
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Row(
                                  children: [
                                    Icon(Icons.timer_outlined,
                                        size: 16,
                                        color: NbColors.onSurfaceVariant),
                                    SizedBox(width: 6),
                                    Text(
                                      'Timer Tidur Otomatis',
                                      style: TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w600),
                                    ),
                                  ],
                                ),
                                if (snd.activeTimerMinutes != null)
                                  GestureDetector(
                                    onTap: () => snd.setTimer(null),
                                    child: Text(
                                      '● ${snd.activeTimerMinutes} Menit (Matikan)',
                                      style: const TextStyle(
                                        fontSize: 11,
                                        color: NbColors.tertiary,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: [15, 30, 45, 60].map((m) {
                                final active = snd.activeTimerMinutes == m;
                                return Expanded(
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 3),
                                    child: InkWell(
                                      onTap: () =>
                                          snd.setTimer(active ? null : m),
                                      borderRadius: BorderRadius.circular(12),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                            vertical: 9),
                                        decoration: BoxDecoration(
                                          color: active
                                              ? NbColors.primary
                                                  .withValues(alpha: 0.25)
                                              : NbColors.surfaceLow,
                                          borderRadius:
                                              BorderRadius.circular(12),
                                          border: Border.all(
                                            color: active
                                                ? NbColors.primary
                                                : NbColors.glassBorder,
                                          ),
                                        ),
                                        child: Center(
                                          child: Text(
                                            '${m}m',
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w700,
                                              color: active
                                                  ? NbColors.primary
                                                  : NbColors.onSurfaceVariant,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                );
                              }).toList(),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),

                      // Guided Breathing 4-7-8 Promo Card
                      GlassCard(
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                              builder: (_) => const BreathingScreen()),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(13),
                                color: NbColors.surfaceHighest,
                              ),
                              child: const Icon(Icons.all_inclusive_rounded,
                                  color: NbColors.tertiary, size: 22),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 8, vertical: 3),
                                        decoration: BoxDecoration(
                                          color: NbColors.surfaceHighest,
                                          borderRadius:
                                              BorderRadius.circular(6),
                                        ),
                                        child: const Text(
                                          'METODE TERPANDU',
                                          style: TextStyle(
                                            fontSize: 9.5,
                                            fontWeight: FontWeight.w700,
                                            color: NbColors.tertiary,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      const Text('• 3 Menit',
                                          style: TextStyle(
                                              fontSize: 11,
                                              color:
                                                  NbColors.onSurfaceVariant)),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    'Latihan Pernapasan 4–7–8',
                                    style: NbTheme.heading(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  const Text(
                                    'Tarik napas 4 dtk, tahan 7 dtk, hembuskan 8 dtk untuk menurunkan detak jantung sebelum tidur.',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: NbColors.onSurfaceVariant,
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  FilledButton.icon(
                                    style: FilledButton.styleFrom(
                                      backgroundColor: NbColors.tertiary,
                                      foregroundColor: NbColors.onTertiary,
                                      minimumSize: const Size(0, 38),
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 16, vertical: 8),
                                    ),
                                    onPressed: () => Navigator.of(context).push(
                                      MaterialPageRoute(
                                          builder: (_) =>
                                              const BreathingScreen()),
                                    ),
                                    icon: const Icon(Icons.play_arrow_rounded,
                                        size: 18),
                                    label: const Text('Mulai Latihan',
                                        style: TextStyle(fontSize: 12.5)),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),

                      // Pilihan Lelap Malam Ini
                      Text(
                        'Pilihan Lelap Malam Ini',
                        style: NbTheme.heading(
                          fontSize: 16.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const Text(
                        'Telah dikurasi untuk siklus gelombang tidur nyenyak',
                        style: TextStyle(
                          fontSize: 12,
                          color: NbColors.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 12),
                      ..._filteredTracks.map((track) {
                        final active = snd.playing == track;
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: GlassCard(
                            onTap: () => snd.toggle(track),
                            padding: const EdgeInsets.all(12),
                            child: Row(
                              children: [
                                Container(
                                  width: 50,
                                  height: 50,
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(13),
                                    gradient: LinearGradient(
                                      colors: _gradientFor(track),
                                    ),
                                  ),
                                  child: Icon(_iconFor(track),
                                      color: NbColors.tertiary, size: 22),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        track.title,
                                        style: NbTheme.heading(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w700,
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      const SizedBox(height: 4),
                                      Row(
                                        children: [
                                          Text(
                                            '★ ${track.rating}',
                                            style: const TextStyle(
                                              fontSize: 11.5,
                                              color: NbColors.statusFair,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Text(
                                            '• ${track.recommendedMinutes} Menit',
                                            style: const TextStyle(
                                              fontSize: 11.5,
                                              color: NbColors.onSurfaceVariant,
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 7, vertical: 2),
                                            decoration: BoxDecoration(
                                              color: NbColors.surfaceHighest,
                                              borderRadius:
                                                  BorderRadius.circular(6),
                                            ),
                                            child: Text(
                                              track.tag,
                                              style: const TextStyle(
                                                fontSize: 10,
                                                color: NbColors.tertiary,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  onPressed: () => snd.toggleFavorite(track),
                                  icon: Icon(
                                    snd.isFavorite(track)
                                        ? Icons.favorite_rounded
                                        : Icons.favorite_border_rounded,
                                    size: 19,
                                    color: snd.isFavorite(track)
                                        ? NbColors.statusAttention
                                        : NbColors.onSurfaceVariant,
                                  ),
                                ),
                                Container(
                                  width: 36,
                                  height: 36,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: active
                                        ? NbColors.primary
                                        : NbColors.surfaceHighest,
                                  ),
                                  child: Icon(
                                    active
                                        ? Icons.pause_rounded
                                        : Icons.play_arrow_rounded,
                                    size: 20,
                                    color: active
                                        ? NbColors.onPrimary
                                        : NbColors.primary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      }),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
