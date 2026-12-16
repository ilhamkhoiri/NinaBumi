import 'package:flutter/material.dart';

import '../core/sleep_analyzer.dart';
import '../models/sleep_models.dart';
import '../services/app_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import 'session_detail_screen.dart';

class ReportScreen extends StatelessWidget {
  const ReportScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final c = AppController.instance;
    return NightSkyBackground(
      showHills: false,
      child: SafeArea(
        child: ListenableBuilder(
          listenable: c,
          builder: (context, _) {
            final list = c.completed;
            return FutureBuilder<List<SleepReport>>(
              future: Future.wait(list.map(c.reportFor)),
              builder: (context, snap) {
                final reports = snap.data;
                return ListView(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 40),
                  children: [
                    const Text('Laporan Istirahat',
                        style: TextStyle(
                            fontSize: 26, fontWeight: FontWeight.w700)),
                    const Text('Jejak tidurmu dari malam ke malam.',
                        style: TextStyle(color: NbColors.textDim)),
                    const SizedBox(height: 20),
                    if (list.isEmpty)
                      const Card(
                        child: Padding(
                          padding: EdgeInsets.all(24),
                          child: Text(
                            'Belum ada laporan. Rekam tidurmu malam ini atau buat data contoh di Pengaturan.',
                            key: Key('txt_report_empty'),
                            style: TextStyle(color: NbColors.textDim),
                          ),
                        ),
                      )
                    else if (reports == null)
                      const Center(
                          child: Padding(
                              padding: EdgeInsets.all(40),
                              child: CircularProgressIndicator()))
                    else ...[
                      _WeeklySummary(sessions: list, reports: reports),
                      const SizedBox(height: 18),
                      const Text('Riwayat',
                          style: TextStyle(
                              fontSize: 16, fontWeight: FontWeight.w600)),
                      const SizedBox(height: 8),
                      for (var i = 0; i < list.length; i++)
                        _SessionTile(session: list[i], report: reports[i]),
                    ],
                  ],
                );
              },
            );
          },
        ),
      ),
    );
  }
}

class _WeeklySummary extends StatelessWidget {
  final List<SleepSession> sessions;
  final List<SleepReport> reports;
  const _WeeklySummary({required this.sessions, required this.reports});

  @override
  Widget build(BuildContext context) {
    final n = reports.length < 7 ? reports.length : 7;
    final recent = reports.take(n).toList();
    final recentS = sessions.take(n).toList();
    final avgScore =
        recent.map((r) => r.score).reduce((a, b) => a + b) / recent.length;
    final avgTst = recent.map((r) => r.totalSleepMinutes).reduce((a, b) => a + b) ~/
        recent.length;
    final avgEff =
        recent.map((r) => r.efficiency).reduce((a, b) => a + b) / recent.length;
    final avgDeep = recent.map((r) => r.deepMinutes).reduce((a, b) => a + b) ~/
        recent.length;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Rata-rata $n malam terakhir',
                style: const TextStyle(color: NbColors.textDim, fontSize: 13)),
            const SizedBox(height: 14),
            SizedBox(
              height: 130,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (var i = n - 1; i >= 0; i--)
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Text('${recent[i].score}',
                              style: const TextStyle(fontSize: 11)),
                          const SizedBox(height: 4),
                          Container(
                            height: 90 * (recent[i].score / 100).clamp(0.05, 1.0),
                            margin: const EdgeInsets.symmetric(horizontal: 6),
                            decoration: BoxDecoration(
                              color: NbColors.score(recent[i].score),
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(formatShortDate(recentS[i].start).split(' ').first,
                              style: const TextStyle(
                                  fontSize: 11, color: NbColors.textDim)),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 1.9,
              children: [
                MetricTile(
                    title: 'Skor rata-rata',
                    value: avgScore.toStringAsFixed(0),
                    icon: Icons.star_outline,
                    color: NbColors.moon,
                    valueKey: 'avg_score'),
                MetricTile(
                    title: 'Durasi tidur',
                    value: formatDuration(avgTst),
                    icon: Icons.bedtime_outlined,
                    valueKey: 'avg_tst'),
                MetricTile(
                    title: 'Efisiensi',
                    value: '${avgEff.toStringAsFixed(0)}%',
                    icon: Icons.speed,
                    color: NbColors.sky,
                    valueKey: 'avg_eff'),
                MetricTile(
                    title: 'Tidur nyenyak',
                    value: formatDuration(avgDeep),
                    icon: Icons.water_drop_outlined,
                    color: const Color(0xFF6C95D1),
                    valueKey: 'avg_deep'),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SessionTile extends StatelessWidget {
  final SleepSession session;
  final SleepReport report;
  const _SessionTile({required this.session, required this.report});

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        key: Key('session_${session.id}'),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        leading: ScoreRing(score: report.score, size: 46),
        title: Text(formatDate(session.start)),
        subtitle: Text(
          '${hhmm(session.start)} – ${hhmm(session.end!)} · ${formatDuration(report.totalSleepMinutes)} tidur'
          '${session.isDemo ? ' · contoh' : ''}',
          style: const TextStyle(color: NbColors.textDim, fontSize: 12),
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => Navigator.of(context).push(MaterialPageRoute(
            builder: (_) => SessionDetailScreen(session: session))),
      ),
    );
  }
}
