import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../core/sleep_analyzer.dart';
import '../models/sleep_models.dart';
import '../services/app_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import 'session_detail_screen.dart';
import 'streak_calendar_screen.dart';

/// Halaman Analisis & Tren Tidur (Insights) — sesuai desain insights_laporan
/// dan insights_data_belum_cukup (bila catatan < 3 malam).
class ReportScreen extends StatefulWidget {
  final void Function(int)? onNavigate;
  const ReportScreen({super.key, this.onNavigate});

  @override
  State<ReportScreen> createState() => _ReportScreenState();
}

class _ReportScreenState extends State<ReportScreen> {
  int _periodIndex = 0; // 0: Mingguan (7), 1: Bulanan (30), 2: Tren 90 Hari (90)

  @override
  Widget build(BuildContext context) {
    final c = AppController.instance;
    return NightSkyBackground(
      child: SafeArea(
        child: ListenableBuilder(
          listenable: c,
          builder: (context, _) {
            final list = c.completed;
            return Column(
              children: [
                NinabumiTopBar(
                  sectionTitle: 'Insights',
                  onAvatarTap: () => widget.onNavigate?.call(4),
                  trailingAction: IconButton(
                    visualDensity: VisualDensity.compact,
                    tooltip: 'Kalender Streak',
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute(
                          builder: (_) => const StreakCalendarScreen()),
                    ),
                    icon: const Icon(Icons.calendar_month_rounded,
                        size: 20, color: NbColors.primary),
                  ),
                ),
                Expanded(
                  child: FutureBuilder<List<SleepReport>>(
                    future: Future.wait(list.map(c.reportFor)),
                    builder: (context, snap) {
                      final reports = snap.data;
                      if (list.isNotEmpty && reports == null) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      final rList = reports ?? const <SleepReport>[];
                      return ListView(
                        padding: const EdgeInsets.fromLTRB(20, 8, 20, 92),
                        children: [
                          // Title + Share button
                          Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Analisis & Tren Tidur',
                                      style: NbTheme.heading(
                                        fontSize: 23,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    Text(
                                      list.isEmpty
                                          ? 'Mulai kumpulkan catatan tidurmu'
                                          : 'Data ${list.length} sesi tercatat',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: NbColors.onSurfaceVariant,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (list.isNotEmpty)
                                IconButton.filledTonal(
                                  onPressed: () async {
                                    final f = await c.exportCsv();
                                    await SharePlus.instance.share(
                                      ShareParams(
                                        files: [XFile(f.path)],
                                        text: 'Laporan Analisis Tidur Ninabumi',
                                      ),
                                    );
                                  },
                                  icon:
                                      const Icon(Icons.share_rounded, size: 18),
                                ),
                            ],
                          ),
                          const SizedBox(height: 14),

                          // Segmented Tabs (Mingguan | Bulanan | Tren 90 Hari)
                          Container(
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: NbColors.surfaceLow,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: NbColors.glassBorder),
                            ),
                            child: Row(
                              children: [
                                ('Mingguan', 0),
                                ('Bulanan', 1),
                                ('Tren 90 Hari', 2),
                              ].map((tab) {
                                final sel = _periodIndex == tab.$2;
                                return Expanded(
                                  child: GestureDetector(
                                    onTap: () =>
                                        setState(() => _periodIndex = tab.$2),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                          vertical: 9),
                                      decoration: BoxDecoration(
                                        color: sel
                                            ? NbColors.surfaceHighest
                                            : Colors.transparent,
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: Center(
                                        child: Text(
                                          tab.$1,
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: sel
                                                ? FontWeight.w700
                                                : FontWeight.w500,
                                            color: sel
                                                ? NbColors.onSurface
                                                : NbColors.onSurfaceVariant,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                );
                              }).toList(),
                            ),
                          ),
                          const SizedBox(height: 18),

                          if (list.length < 3)
                            _buildInsufficientDataState(c, list, rList)
                          else
                            _buildFullAnalyticsState(c, list, rList),

                          const SizedBox(height: 18),
                          const MedicalDisclaimerBanner(),
                        ],
                      );
                    },
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  // ---------------- STATE < 3 CATATAN (insights_data_belum_cukup) ----------------
  Widget _buildInsufficientDataState(
    AppController c,
    List<SleepSession> list,
    List<SleepReport> reports,
  ) {
    final count = list.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GlassCard(
          elevatedGlow: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: NbColors.surfaceHighest,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '● Tahap Pengumpulan Data • $count/3 Hari Terpenuhi',
                  key: const Key('txt_report_empty'),
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: NbColors.primary,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Buka Analisis Tren Sirkadian AI Anda',
                style: NbTheme.heading(
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Ninabumi memerlukan minimal 3 catatan tidur untuk menyusun arsitektur tidur, ritme sirkadian presisi, dan komposisi 4 pilar.',
                style: TextStyle(
                  fontSize: 12.5,
                  color: NbColors.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: NbColors.surfaceLow,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Flexible(
                          child: Text('Progres Milestone',
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 11.5)),
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                              '$count dari 3 Hari (${(count * 100 ~/ 3)}%)',
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  fontSize: 11.5, fontWeight: FontWeight.w700)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(99),
                      child: LinearProgressIndicator(
                        value: count / 3,
                        minHeight: 6,
                        backgroundColor: NbColors.surfaceContainer,
                        valueColor:
                            const AlwaysStoppedAnimation(NbColors.primary),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: () => widget.onNavigate?.call(1),
                  icon: const Icon(Icons.add_circle_outline_rounded, size: 18),
                  label: const Text('Catat Jurnal Hari Ini'),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  key: const Key('btn_report_demo'),
                  onPressed: () => c.generateDemo(),
                  icon: const Icon(Icons.auto_graph_rounded, size: 18),
                  label: const Text('Muat 7 Hari Data Contoh (Demo Cepat)'),
                ),
              ),
            ],
          ),
        ),
        if (list.isNotEmpty) ...[
          const SizedBox(height: 18),
          Text(
            'Tinjauan Catatan Terbaru',
            style: NbTheme.heading(
              fontSize: 15.5,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 10),
          for (var i = 0; i < math.min(list.length, reports.length); i++)
            _sessionHistoryTile(list[i], reports[i]),
        ],
      ],
    );
  }

  // ---------------- STATE >= 3 CATATAN (insights_laporan) ----------------
  Widget _buildFullAnalyticsState(
    AppController c,
    List<SleepSession> sessions,
    List<SleepReport> reports,
  ) {
    final limit = _periodIndex == 0 ? 7 : (_periodIndex == 1 ? 30 : 90);
    final n = math.min(reports.length, limit);
    final subReports = reports.take(n).toList();
    final subSessions = sessions.take(n).toList();

    final avgScore =
        (subReports.map((r) => r.score).reduce((a, b) => a + b) / n).round();
    final avgTst =
        subReports.map((r) => r.totalSleepMinutes).reduce((a, b) => a + b) ~/ n;
    final avgDurPillar = (subReports
                .map((r) => r.pillars.durationScore)
                .reduce((a, b) => a + b) /
            n)
        .round();
    final avgConsPillar = (subReports
                .map((r) => r.pillars.consistencyScore)
                .reduce((a, b) => a + b) /
            n)
        .round();
    final avgSubjPillar = (subReports
                .map((r) => r.pillars.subjectiveScore)
                .reduce((a, b) => a + b) /
            n)
        .round();
    final avgDistPillar = (subReports
                .map((r) => r.pillars.disturbanceScore)
                .reduce((a, b) => a + b) /
            n)
        .round();

    // 7 Bar terbaru untuk grafik Ritme Sirkadian 7 Hari
    final chartN = math.min(subReports.length, 7);
    final chartR = subReports.take(chartN).toList().reversed.toList();
    final chartS = subSessions.take(chartN).toList().reversed.toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 1. Top 3 Summary Metric Cards
        Row(
          children: [
            Expanded(
              child: MetricTile(
                title: 'Rata-rata Skor',
                value: '$avgScore',
                subtitle: '● ${avgScore >= 85 ? 'Excellent' : avgScore >= 70 ? 'Baik (Good)' : 'Fair'}',
                icon: Icons.nights_stay_outlined,
                color: NbColors.score(avgScore),
                valueKey: 'avg_score',
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: MetricTile(
                title: 'Durasi Harian',
                value: formatDuration(avgTst),
                subtitle: 'Target ${(c.profile.targetDurationMinutes / 60).round()}j',
                icon: Icons.schedule_rounded,
                color: NbColors.tertiary,
                valueKey: 'avg_tst',
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: MetricTile(
                title: 'Konsistensi',
                value: '$avgConsPillar%',
                subtitle:
                    '${hhmmFromParts(c.profile.bedtimeHour, c.profile.bedtimeMinute)} WIB',
                icon: Icons.verified_outlined,
                color: NbColors.primary,
                valueKey: 'avg_eff',
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),

        // 2. Ritme Sirkadian 7 Hari Bar Chart
        GlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Ritme Sirkadian 7 Hari',
                          overflow: TextOverflow.ellipsis,
                          style: NbTheme.heading(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          'Target harian: ${(c.profile.targetDurationMinutes / 60).round()} Jam tidur malam',
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: NbColors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  InkWell(
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                          builder: (_) => const StreakCalendarScreen()),
                    ),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: NbColors.surfaceHighest,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: const Text(
                        '● Kalender >',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: NbColors.primary,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              SizedBox(
                height: 150,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: List.generate(chartR.length, (i) {
                    final r = chartR[i];
                    final s = chartS[i];
                    final hrs = r.totalSleepMinutes / 60.0;
                    final ratio = (r.totalSleepMinutes /
                            math.max(360, c.profile.targetDurationMinutes))
                        .clamp(0.18, 1.0);
                    final isLow = r.score < 70;
                    return Expanded(
                      child: GestureDetector(
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                              builder: (_) => SessionDetailScreen(session: s)),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            Text(
                              '${hrs.toStringAsFixed(1)}j',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: isLow
                                    ? NbColors.statusFair
                                    : NbColors.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: 5),
                            Container(
                              height: 105 * ratio,
                              margin:
                                  const EdgeInsets.symmetric(horizontal: 6),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(99),
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: isLow
                                      ? [
                                          NbColors.statusFair,
                                          NbColors.statusFair
                                              .withValues(alpha: 0.35),
                                        ]
                                      : (i.isEven
                                          ? [
                                              NbColors.primary,
                                              NbColors.primary
                                                  .withValues(alpha: 0.35),
                                            ]
                                          : [
                                              NbColors.tertiary,
                                              NbColors.tertiary
                                                  .withValues(alpha: 0.35),
                                            ]),
                                ),
                              ),
                            ),
                            const SizedBox(height: 7),
                            Text(
                              shortDayName(s.start.weekday),
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight:
                                    isLow ? FontWeight.w700 : FontWeight.w500,
                                color: isLow
                                    ? NbColors.statusFair
                                    : NbColors.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
                ),
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: NbColors.surfaceLow,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Row(
                        children: [
                          const Icon(Icons.bedtime_outlined,
                              size: 18, color: NbColors.primary),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text('Rata-rata Tidur',
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                        fontSize: 10.5,
                                        color: NbColors.onSurfaceVariant)),
                                Text(
                                  '${hhmm(subSessions.first.start)} WIB',
                                  overflow: TextOverflow.ellipsis,
                                  style: NbTheme.heading(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: Row(
                        children: [
                          const Icon(Icons.wb_sunny_outlined,
                              size: 18, color: NbColors.tertiary),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text('Rata-rata Bangun',
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                        fontSize: 10.5,
                                        color: NbColors.onSurfaceVariant)),
                                Text(
                                  '${hhmm(subSessions.first.end ?? DateTime.now())} WIB',
                                  overflow: TextOverflow.ellipsis,
                                  style: NbTheme.heading(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),

        // 3. Komposisi Skor Tidur (4 Pilar PRD)
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Komposisi Skor Tidur',
                    overflow: TextOverflow.ellipsis,
                    style: NbTheme.heading(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const Text(
                    'Dihitung dari 4 pilar kualitas tidur PRD',
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      color: NbColors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              decoration: BoxDecoration(
                color: NbColors.surfaceHigh,
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Text(
                'Standar Wellness',
                style: TextStyle(fontSize: 10.5, color: NbColors.onSurfaceVariant),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _pillarCard(
          icon: Icons.timelapse_rounded,
          title: 'Durasi Tidur',
          weight: 'Bobot 40%',
          subtitle: 'Rerata ${formatDuration(avgTst)} dari target ${(c.profile.targetDurationMinutes / 60).round()}j',
          score: avgDurPillar,
          color: NbColors.primary,
        ),
        const SizedBox(height: 10),
        _pillarCard(
          icon: Icons.event_repeat_rounded,
          title: 'Konsistensi Jadwal',
          weight: 'Bobot 25%',
          subtitle: avgConsPillar >= 80
              ? 'Bagus (Deviasi jam tidur terkendali)'
              : 'Perlu jadwal tidur lebih teratur',
          score: avgConsPillar,
          color: NbColors.tertiary,
        ),
        const SizedBox(height: 10),
        _pillarCard(
          icon: Icons.sentiment_satisfied_alt_rounded,
          title: 'Kualitas Subjektif',
          weight: 'Bobot 20%',
          subtitle: 'Refleksi bintang & kesegaran jurnal pagi',
          score: avgSubjPillar,
          color: NbColors.statusFair,
        ),
        const SizedBox(height: 10),
        _pillarCard(
          icon: Icons.notifications_paused_outlined,
          title: 'Minim Gangguan',
          weight: 'Bobot 15%',
          subtitle: 'Kontinuitas fase Deep & REM malam hari',
          score: avgDistPillar,
          color: NbColors.softPurple,
        ),
        const SizedBox(height: 18),

        // 4. Rekomendasi Pintar AI Ninabumi
        GlassCard(
          elevatedGlow: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(10),
                      color: NbColors.surfaceHighest,
                    ),
                    child: const Icon(Icons.auto_awesome_rounded,
                        color: NbColors.primary, size: 18),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Rekomendasi Pintar AI Ninabumi',
                          style: NbTheme.heading(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const Text(
                          'Personal Sleep Coach • Berbasis Data Lokal',
                          style: TextStyle(
                            fontSize: 11,
                            color: NbColors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(13),
                decoration: BoxDecoration(
                  color: NbColors.surfaceLow,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(
                  'Menjaga konsistensi waktu tidur di sekitar pukul ${hhmmFromParts(c.profile.bedtimeHour, c.profile.bedtimeMinute)} WIB membantu menstabilkan hormon melatonin alami dan memperdalam proporsi Deep Sleep di separuh awal malam.',
                  style: const TextStyle(fontSize: 12.5, height: 1.45),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),

        // 5. Riwayat Lengkap Sesi
        Text(
          'Riwayat Sesi & Rekaman',
          style: NbTheme.heading(
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 10),
        for (var i = 0; i < subSessions.length; i++)
          _sessionHistoryTile(subSessions[i], subReports[i]),
      ],
    );
  }

  Widget _pillarCard({
    required IconData icon,
    required String title,
    required String weight,
    required String subtitle,
    required int score,
    required Color color,
  }) {
    return GlassCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        children: [
          Row(
            children: [
              Icon(icon, size: 19, color: color),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(title,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  fontWeight: FontWeight.w700, fontSize: 13.5)),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: NbColors.surfaceHighest,
                            borderRadius: BorderRadius.circular(5),
                          ),
                          child: Text(
                            weight,
                            style: const TextStyle(
                                fontSize: 9.5, color: NbColors.onSurfaceVariant),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: NbColors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              RichText(
                text: TextSpan(
                  children: [
                    TextSpan(
                      text: '$score',
                      style: NbTheme.heading(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: NbColors.onSurface,
                      ),
                    ),
                    const TextSpan(
                      text: '/100',
                      style: TextStyle(
                        fontSize: 11,
                        color: NbColors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: (score / 100).clamp(0.05, 1.0),
              minHeight: 6,
              backgroundColor: NbColors.surfaceLow,
              valueColor: AlwaysStoppedAnimation(color),
            ),
          ),
        ],
      ),
    );
  }

  Widget _sessionHistoryTile(SleepSession session, SleepReport report) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: GlassCard(
        key: Key('session_${session.id}'),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(
              builder: (_) => SessionDetailScreen(session: session)),
        ),
        child: Row(
          children: [
            ScoreRing(score: report.score, size: 48),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    formatDate(session.start),
                    style: const TextStyle(
                        fontWeight: FontWeight.w700, fontSize: 13.5),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${hhmm(session.start)} – ${hhmm(session.end!)} • ${formatDuration(report.totalSleepMinutes)} tidur'
                    '${session.isDemo ? ' • contoh' : ''}',
                    style: const TextStyle(
                        color: NbColors.onSurfaceVariant, fontSize: 11.5),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded,
                color: NbColors.onSurfaceVariant),
          ],
        ),
      ),
    );
  }
}
