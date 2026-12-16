import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../core/sleep_analyzer.dart';
import '../models/sleep_models.dart';
import '../services/app_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';

/// Halaman Riwayat & Kalender Streak Kepatuhan Tidur
/// (sesuai desain riwayat_kalender_streak_kepatuhan_tidur).
class StreakCalendarScreen extends StatefulWidget {
  const StreakCalendarScreen({super.key});

  @override
  State<StreakCalendarScreen> createState() => _StreakCalendarScreenState();
}

class _StreakCalendarScreenState extends State<StreakCalendarScreen> {
  final c = AppController.instance;
  late DateTime _month;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _month = DateTime(now.year, now.month);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: NightSkyBackground(
        child: SafeArea(
          child: ListenableBuilder(
            listenable: c,
            builder: (context, _) {
              final list = c.completed;
              return FutureBuilder<List<SleepReport>>(
                future: Future.wait(list.map(c.reportFor)),
                builder: (context, snap) {
                  final reports = snap.data ?? const <SleepReport>[];
                  final byDay = <int, (SleepSession, SleepReport)>{};
                  for (var i = 0; i < list.length && i < reports.length; i++) {
                    final d = list[i].start;
                    if (d.year == _month.year && d.month == _month.month) {
                      byDay[d.day] = (list[i], reports[i]);
                    }
                  }

                  final daysInMonth =
                      DateUtils.getDaysInMonth(_month.year, _month.month);
                  final firstWeekday =
                      DateTime(_month.year, _month.month, 1).weekday; // 1=Mon

                  return ListView(
                    padding: const EdgeInsets.fromLTRB(20, 10, 20, 36),
                    children: [
                      // Header
                      Row(
                        children: [
                          IconButton.filledTonal(
                            onPressed: () => Navigator.pop(context),
                            icon: const Icon(Icons.arrow_back_rounded, size: 20),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Riwayat & Kalender Streak',
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const Text(
                                  'Pantau konsistensi ritme sirkadian & akumulasi XP',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: NbColors.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),

                      // 1. Streak Hero Card
                      GlassCard(
                        elevatedGlow: true,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 10, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: NbColors.statusFair
                                        .withValues(alpha: 0.16),
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    '🏅 Tingkat: ${c.profile.levelTitle}',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: NbColors.statusFair,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 10, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: NbColors.surfaceHighest,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    '✨ ${c.profile.totalXp} Total XP',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: NbColors.tertiary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'STREAK KONSISTENSI',
                                        style: TextStyle(
                                          fontSize: 10.5,
                                          letterSpacing: 0.6,
                                          color: NbColors.onSurfaceVariant,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.baseline,
                                        textBaseline: TextBaseline.alphabetic,
                                        children: [
                                          Text(
                                            '${c.profile.currentStreak}',
                                            style: GoogleFonts.plusJakartaSans(
                                              fontSize: 42,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          const Text(
                                            'Hari Beruntun 🔥',
                                            style: TextStyle(
                                              fontSize: 16,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                                ScoreRing(
                                  score: math.min(
                                      100, (c.profile.currentStreak * 12 + 4)),
                                  size: 68,
                                  label: 'Target',
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Expanded(
                                  child: Container(
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      color: NbColors.surfaceLow,
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        const Text('🏆 Rekor Terpanjang',
                                            style: TextStyle(
                                                fontSize: 10.5,
                                                color:
                                                    NbColors.onSurfaceVariant)),
                                        const SizedBox(height: 2),
                                        Text(
                                          '${c.profile.longestStreak} Hari Penuh',
                                          style: const TextStyle(
                                              fontWeight: FontWeight.w700,
                                              fontSize: 13),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Container(
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      color: NbColors.surfaceLow,
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        const Text('🕒 Target Ritme',
                                            style: TextStyle(
                                                fontSize: 10.5,
                                                color:
                                                    NbColors.onSurfaceVariant)),
                                        const SizedBox(height: 2),
                                        Text(
                                          '${hhmmFromParts(c.profile.bedtimeHour, c.profile.bedtimeMinute)} – ${hhmmFromParts(c.profile.wakeHour, c.profile.wakeMinute)}',
                                          style: const TextStyle(
                                              fontWeight: FontWeight.w700,
                                              fontSize: 13),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      // 2. Monthly Calendar Grid
                      GlassCard(
                        child: Column(
                          children: [
                            Row(
                              children: [
                                const Icon(Icons.calendar_month_rounded,
                                    color: NbColors.primary, size: 20),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Bulan ${_month.month}/${_month.year}',
                                        style: GoogleFonts.plusJakartaSans(
                                          fontSize: 15.5,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      Text(
                                        '${byDay.length} dari $daysInMonth Hari Tercatat',
                                        style: const TextStyle(
                                          fontSize: 11,
                                          color: NbColors.onSurfaceVariant,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  onPressed: () => setState(() => _month =
                                      DateTime(_month.year, _month.month - 1)),
                                  icon: const Icon(Icons.chevron_left_rounded),
                                ),
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  onPressed: () => setState(() => _month =
                                      DateTime(_month.year, _month.month + 1)),
                                  icon: const Icon(Icons.chevron_right_rounded),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceAround,
                              children: List.generate(
                                7,
                                (i) => Text(
                                  shortDayName(i + 1),
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: NbColors.onSurfaceVariant,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 8),
                            GridView.builder(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              itemCount: daysInMonth + (firstWeekday - 1),
                              gridDelegate:
                                  const SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 7,
                                mainAxisSpacing: 6,
                                crossAxisSpacing: 6,
                              ),
                              itemBuilder: (context, idx) {
                                if (idx < firstWeekday - 1) {
                                  return const SizedBox.shrink();
                                }
                                final day = idx - (firstWeekday - 1) + 1;
                                final entry = byDay[day];
                                final score = entry?.$2.score;
                                final dotColor = score == null
                                    ? Colors.transparent
                                    : NbColors.score(score);
                                return Container(
                                  decoration: BoxDecoration(
                                    color: entry != null
                                        ? dotColor.withValues(alpha: 0.22)
                                        : NbColors.surfaceLow,
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: entry != null
                                          ? dotColor.withValues(alpha: 0.5)
                                          : NbColors.glassBorder,
                                    ),
                                  ),
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Text(
                                        '$day',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: entry != null
                                              ? FontWeight.w800
                                              : FontWeight.w400,
                                        ),
                                      ),
                                      if (entry != null)
                                        Container(
                                          width: 5,
                                          height: 5,
                                          margin: const EdgeInsets.only(top: 2),
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            color: dotColor,
                                          ),
                                        ),
                                    ],
                                  ),
                                );
                              },
                            ),
                            const SizedBox(height: 12),
                            const Wrap(
                              spacing: 12,
                              children: [
                                _LegendDot(
                                    color: NbColors.tertiary,
                                    label: 'Optimal (≥85)'),
                                _LegendDot(
                                    color: NbColors.primary,
                                    label: 'Baik (70–84)'),
                                _LegendDot(
                                    color: NbColors.statusFair,
                                    label: 'Toleransi'),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      // 3. Milestone & Lencana Gamifikasi
                      GlassCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Milestone & Lencana',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Container(
                              padding: const EdgeInsets.all(13),
                              decoration: BoxDecoration(
                                color: NbColors.surfaceLow,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      const Text(
                                        '🎯 Misi 10 Hari Tanpa Putus',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 13.5,
                                        ),
                                      ),
                                      Text(
                                        '${math.min(10, c.profile.currentStreak)}/10 Hari',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          color: NbColors.primary,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(99),
                                    child: LinearProgressIndicator(
                                      value:
                                          (c.profile.currentStreak / 10).clamp(
                                        0.05,
                                        1.0,
                                      ),
                                      minHeight: 6,
                                      backgroundColor:
                                          NbColors.surfaceContainer,
                                      valueColor: const AlwaysStoppedAnimation(
                                          NbColors.softPurple),
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  const Text(
                                    'Reward: Lencana "Penjelajah Malam Bumi" +150 XP',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: NbColors.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  );
                },
              );
            },
          ),
        ),
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  final Color color;
  final String label;
  const _LegendDot({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(shape: BoxShape.circle, color: color),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style:
              const TextStyle(fontSize: 10.5, color: NbColors.onSurfaceVariant),
        ),
      ],
    );
  }
}
