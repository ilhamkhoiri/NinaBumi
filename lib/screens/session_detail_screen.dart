import 'package:flutter/material.dart';

import '../core/sleep_analyzer.dart';
import '../models/sleep_models.dart';
import '../services/app_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';

/// Layar Detail Sesi Tidur & Konfirmasi Skor Pemulihan Harian
/// (sesuai desain konfirmasi_skor_tidur_harian + Hipnogram + Metrik Persisten).
class SessionDetailScreen extends StatefulWidget {
  final SleepSession session;
  final bool askJournal;
  final bool showSavedBanner;

  const SessionDetailScreen({
    super.key,
    required this.session,
    this.askJournal = false,
    this.showSavedBanner = false,
  });

  @override
  State<SessionDetailScreen> createState() => _SessionDetailScreenState();
}

class _SessionDetailScreenState extends State<SessionDetailScreen> {
  final c = AppController.instance;
  late TextEditingController _noteCtrl;
  late int _quality;

  @override
  void initState() {
    super.initState();
    _quality =
        widget.session.qualityRating ?? widget.session.moodRating ?? 4;
    _noteCtrl = TextEditingController(text: widget.session.note ?? '');
    if (widget.askJournal) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _openQuickJournal());
    }
  }

  @override
  void dispose() {
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _openQuickJournal() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: NbColors.surfaceContainer,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        var tempRating = _quality;
        return StatefulBuilder(
          builder: (ctx, setModal) => Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              20,
              20,
              MediaQuery.of(ctx).viewInsets.bottom + 24,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Bagaimana kualitas tidurmu? 🌅',
                  style: NbTheme.heading(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Beri bintang & catatan singkat agar skor 4 pilar tidurmu semakin presisi.',
                  style:
                      TextStyle(fontSize: 12.5, color: NbColors.onSurfaceVariant),
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(5, (i) {
                    final v = i + 1;
                    return IconButton(
                      onPressed: () => setModal(() => tempRating = v),
                      icon: Icon(
                        v <= tempRating
                            ? Icons.star_rounded
                            : Icons.star_outline_rounded,
                        size: 36,
                        color: NbColors.statusFair,
                      ),
                    );
                  }),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _noteCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    hintText: 'Catatan pagi (opsional)...',
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () async {
                      _quality = tempRating;
                      await c.saveJournal(
                          widget.session, _quality, _noteCtrl.text);
                      if (ctx.mounted) Navigator.pop(ctx);
                      if (mounted) setState(() {});
                    },
                    child: const Text('Simpan Refleksi Pagi (+10 XP)'),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.session;
    return Scaffold(
      body: NightSkyBackground(
        child: SafeArea(
          child: FutureBuilder<SleepReport>(
            future: c.reportFor(s),
            builder: (context, snap) {
              final r = snap.data;
              return Column(
                children: [
                  // Top Bar
                  Padding(
                    padding: const EdgeInsets.fromLTRB(8, 6, 8, 4),
                    child: Row(
                      children: [
                        IconButton(
                          onPressed: () => Navigator.pop(context),
                          icon: const Icon(Icons.arrow_back_rounded),
                        ),
                        Expanded(
                          child: Text(
                            widget.showSavedBanner
                                ? 'Konfirmasi & Skor Tidur'
                                : formatDate(s.start),
                            style: NbTheme.heading(
                              fontSize: 16.5,
                              fontWeight: FontWeight.w700,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        IconButton(
                          tooltip: 'Sunting Refleksi',
                          onPressed: _openQuickJournal,
                          icon: const Icon(Icons.edit_note_rounded),
                        ),
                        IconButton(
                          key: const Key('btn_delete_session'),
                          tooltip: 'Hapus Catatan',
                          onPressed: () async {
                            await c.deleteSession(s);
                            if (context.mounted) Navigator.pop(context);
                          },
                          icon: const Icon(Icons.delete_outline_rounded,
                              color: NbColors.statusAttention),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: r == null
                        ? const Center(child: CircularProgressIndicator())
                        : _buildReportBody(s, r),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildReportBody(SleepSession s, SleepReport r) {
    final scColor = NbColors.score(r.score);
    final p = r.pillars;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 36),
      children: [
        if (widget.showSavedBanner) ...[
          Center(
            child: Container(
              width: 58,
              height: 58,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: NbColors.surfaceHigh,
                border: Border.all(
                    color: NbColors.tertiary.withValues(alpha: 0.45), width: 2),
              ),
              child: const Icon(Icons.check_circle_outline_rounded,
                  color: NbColors.tertiary, size: 30),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'Jurnal Tidur Tersimpan!',
            textAlign: TextAlign.center,
            style: NbTheme.heading(
              fontSize: 23,
              fontWeight: FontWeight.w800,
            ),
          ),
          Text(
            'Catatan malam ${formatShortDate(s.start)} telah disinkronkan ke profil tidur Anda.',
            textAlign: TextAlign.center,
            style: const TextStyle(
                fontSize: 12.5, color: NbColors.onSurfaceVariant),
          ),
          const SizedBox(height: 18),
        ],

        // 1. Hero Skor Pemulihan Harian + Breakdown 4 Pilar
        GlassCard(
          elevatedGlow: true,
          child: Column(
            children: [
              const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.nights_stay_outlined,
                      size: 14, color: NbColors.primary),
                  SizedBox(width: 6),
                  Text(
                    'SKOR PEMULIHAN HARIAN',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.7,
                      color: NbColors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              ScoreRing(score: r.score, size: 152, subtitle: '/ 100'),
              const SizedBox(height: 14),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 13, vertical: 6),
                decoration: BoxDecoration(
                  color: scColor.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '● ${r.scoreLabel}',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: scColor,
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Breakdown Metrik 4 Pilar (PRD 6.4)
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: NbColors.surfaceLow,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'BREAKDOWN METRIK (BOBOT)',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: NbColors.onSurfaceVariant,
                          ),
                        ),
                        Text(
                          'Status',
                          style: TextStyle(
                            fontSize: 10.5,
                            color: NbColors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    _pillarRow(
                      icon: Icons.timelapse_rounded,
                      label: 'Durasi Tidur (40%)',
                      value:
                          '${formatDuration(r.totalSleepMinutes)} (${p.durationScore}%)',
                      progress: p.durationScore / 100,
                      color: NbColors.tertiary,
                    ),
                    const SizedBox(height: 10),
                    _pillarRow(
                      icon: Icons.sync_alt_rounded,
                      label: 'Konsistensi Ritme (25%)',
                      value: 'Deviasi ±${p.bedtimeDeviationMinutes}m',
                      progress: p.consistencyScore / 100,
                      color: NbColors.primary,
                    ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: NbColors.surfaceContainer,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('Tidur: ${hhmm(r.start)}',
                              style: const TextStyle(fontSize: 11.5)),
                          Text('Bangun: ${hhmm(r.end)}',
                              style: const TextStyle(fontSize: 11.5)),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('⭐ Kualitas Diri (20%)',
                            style: TextStyle(fontSize: 12)),
                        Text(
                          s.qualityRating != null
                              ? '${'★' * s.qualityRating!}${'☆' * (5 - s.qualityRating!)}'
                              : '${p.subjectiveScore}/100',
                          style: const TextStyle(
                            fontSize: 12,
                            color: NbColors.statusFair,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Flexible(
                          child: Text('🔔 Gangguan (15%)',
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 12)),
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            '${r.awakenings}x Terbangun (WASO ${r.wasoMinutes}m)',
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontSize: 12, color: NbColors.onSurfaceVariant),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // 2. Hipnogram Siklus Tidur & Komposisi Fase (Fokus Pengujian Akurasi Metrik)
        GlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      'Arsitektur & Siklus Tidur',
                      overflow: TextOverflow.ellipsis,
                      style: NbTheme.heading(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    r.sourceType == SleepDataSourceType.manualDiary
                        ? 'Jurnal Subjektif'
                        : '${r.estimatedCycles} Siklus (~90m)',
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: NbColors.tertiary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              // Badge asal sumber data murni (Hybrid / Smartwatch / Sensor HP / Jurnal Manual)
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: NbColors.surfaceLow,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: NbColors.glassBorder),
                ),
                child: Row(
                  children: [
                    Icon(
                      switch (r.sourceType) {
                        SleepDataSourceType.hybrid => Icons.hub_outlined,
                        SleepDataSourceType.smartwatch => Icons.watch_rounded,
                        SleepDataSourceType.phoneSensor =>
                          Icons.sensors_rounded,
                        SleepDataSourceType.manualDiary =>
                          Icons.edit_note_rounded,
                      },
                      size: 15,
                      color: switch (r.sourceType) {
                        SleepDataSourceType.hybrid => NbColors.tertiary,
                        SleepDataSourceType.smartwatch => NbColors.tertiary,
                        SleepDataSourceType.phoneSensor => NbColors.primary,
                        SleepDataSourceType.manualDiary => NbColors.statusFair,
                      },
                    ),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        switch (r.sourceType) {
                          SleepDataSourceType.hybrid =>
                            'Fusi Saling Melengkapi: Smartwatch + Sensor HP (${s.sourceDevice})',
                          SleepDataSourceType.smartwatch =>
                            'Biometrik Murni Smartwatch via Health Connect (${s.sourceDevice})',
                          SleepDataSourceType.phoneSensor => s.isDemo
                              ? 'Pratinjau Simulasi Aktigrafi (${s.sourceDevice})'
                              : 'Murni Sensor Akselerometer HP (Aktigrafi Gerak Kasur)',
                          SleepDataSourceType.manualDiary =>
                            'Catatan Jurnal Manual (Tanpa Klaim REM/Deep Buatan)',
                        },
                        style: const TextStyle(
                          fontSize: 11,
                          color: NbColors.onSurfaceVariant,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              if (r.sourceType == SleepDataSourceType.manualDiary) ...[
                Container(
                  padding: const EdgeInsets.all(13),
                  decoration: BoxDecoration(
                    color: NbColors.surfaceLow,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                        color: NbColors.statusFair.withValues(alpha: 0.35)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Data REM & Deep Tidak Direkayasa pada Jurnal Manual',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: NbColors.warmCream,
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Ninabumi hanya menampilkan fase REM & Tidur Nyenyak murni dari rekaman Sensor Akselerometer HP atau Sinkronisasi Smartwatch (Health Connect). Ketuk tombol di bawah bila Anda memakai smartwatch semalam untuk menggabungkan datanya ke jurnal ini.',
                        style: TextStyle(
                          fontSize: 11.5,
                          height: 1.42,
                          color: NbColors.onSurfaceVariant,
                        ),
                      ),
                      if (!c.isGuest) ...[
                        const SizedBox(height: 10),
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            onPressed: c.syncingSmartwatch
                                ? null
                                : () async {
                                    final messenger =
                                        ScaffoldMessenger.of(context);
                                    final res = await c.syncSmartwatch();
                                    if (!mounted) return;
                                    messenger
                                      ..hideCurrentSnackBar()
                                      ..showSnackBar(
                                          SnackBar(content: Text(res.message)));
                                    if (res.success) setState(() {});
                                  },
                            icon: const Icon(Icons.watch_rounded,
                                size: 16, color: NbColors.tertiary),
                            label: const Text(
                                'Lengkapi REM & Deep dari Smartwatch'),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 12),
              ] else ...[
                Hypnogram(report: r),
                if (r.sourceType == SleepDataSourceType.phoneSensor &&
                    !s.isDemo &&
                    r.timeInBedMinutes < 15) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(11),
                    decoration: BoxDecoration(
                      color: NbColors.surfaceLow,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                          color: NbColors.primary.withValues(alpha: 0.35)),
                    ),
                    child: Text(
                      'Rekaman uji singkat (${r.timeInBedMinutes} menit). Sensor gerak HP membutuhkan minimal ≥10 menit tidur tenang beruntun untuk mendeteksi fase Tidur Ringan/Nyenyak dan ≥70 menit untuk siklus REM penuh, atau sinkronkan Smartwatch Anda di Beranda.',
                      style: const TextStyle(
                        fontSize: 11.5,
                        height: 1.4,
                        color: NbColors.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 14),
              ],
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                childAspectRatio: 1.55,
                children: [
                  MetricTile(
                    title: 'Nyenyak (Deep)',
                    value: r.sourceType == SleepDataSourceType.manualDiary
                        ? '—'
                        : formatDuration(r.deepMinutes),
                    subtitle: r.sourceType == SleepDataSourceType.manualDiary
                        ? 'Butuh Sensor / Watch'
                        : '${r.pctOfSleep(r.deepMinutes).toStringAsFixed(0)}% tidur',
                    icon: Icons.nights_stay_rounded,
                    color: const Color(0xFF5C6FC8),
                    valueKey: 'val_deep',
                  ),
                  MetricTile(
                    title: 'Fase REM',
                    value: r.sourceType == SleepDataSourceType.manualDiary
                        ? '—'
                        : formatDuration(r.remMinutes),
                    subtitle: r.sourceType == SleepDataSourceType.manualDiary
                        ? 'Butuh Smartwatch / Sensor'
                        : '${r.pctOfSleep(r.remMinutes).toStringAsFixed(0)}% tidur',
                    icon: Icons.auto_awesome_rounded,
                    color: NbColors.tertiary,
                    valueKey: 'val_rem',
                  ),
                  MetricTile(
                    title: r.sourceType == SleepDataSourceType.manualDiary
                        ? 'Total Tertidur'
                        : 'Tidur Ringan',
                    value: formatDuration(r.lightMinutes),
                    subtitle: r.sourceType == SleepDataSourceType.manualDiary
                        ? 'Dari durasi jurnal'
                        : '${r.pctOfSleep(r.lightMinutes).toStringAsFixed(0)}% tidur',
                    icon: Icons.cloud_outlined,
                    color: NbColors.primary,
                    valueKey: 'val_light',
                  ),
                  MetricTile(
                    title: 'Efisiensi & Latensi',
                    value: '${r.efficiency.toStringAsFixed(0)}%',
                    subtitle: r.sourceType == SleepDataSourceType.manualDiary
                        ? '${r.awakenings}x terbangun'
                        : 'Terlelap ${r.sleepLatencyMinutes}m',
                    icon: Icons.speed_rounded,
                    color: NbColors.warmCream,
                    valueKey: 'val_efficiency',
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // 3. Metrik Ketahanan Background Service & Smart Alarm (Fokus Pengujian)
        GlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.shield_moon_outlined,
                      color: NbColors.primary, size: 19),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Telemetri Sensor HP, Smartwatch & Alarm Pintar',
                      overflow: TextOverflow.ellipsis,
                      style: NbTheme.heading(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              _telemetryRow(
                'Sumber Data Tidur',
                s.sourceDevice,
              ),
              if (s.avgHeartRateBpm != null)
                _telemetryRow(
                  'Detak Jantung Tidur (Smartwatch)',
                  'Rata-rata ${s.avgHeartRateBpm} bpm${s.minHeartRateBpm != null ? ' • Min ${s.minHeartRateBpm} bpm' : ''}',
                ),
              _telemetryRow(
                'Cakupan Rekaman Latar Belakang',
                r.sourceType == SleepDataSourceType.manualDiary
                    ? 'Tidak direkam (Input Manual)'
                    : '${r.coverage.toStringAsFixed(0)}% (${r.recordedMinutes}/${r.timeInBedMinutes} mnt)',
              ),
              _telemetryRow(
                'Pemulihan Otomatis Service (Restart)',
                '${s.serviceRestarts}x pemulihan sistem',
              ),
              _telemetryRow(
                'Pemicu Smart Wake (Fase Ringan)',
                s.smartWakeTriggered
                    ? 'Ya • Dibangunkan pukul ${s.alarmFiredAt != null ? hhmm(s.alarmFiredAt!) : '-'}'
                    : (s.isManualEntry
                        ? 'Entri Jurnal Manual'
                        : 'Standar / Manual'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // 4. Level & XP Progress Card
        GlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      color: NbColors.surfaceHighest,
                    ),
                    child: const Icon(Icons.military_tech_rounded,
                        color: NbColors.primary),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('+20 XP Diperoleh',
                            style: TextStyle(
                                fontSize: 11, color: NbColors.tertiary)),
                        Text(
                          'Level ${c.profile.level}: ${c.profile.levelTitle}',
                          style: NbTheme.heading(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: NbColors.surfaceHigh,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '🔥 ${c.profile.currentStreak} Hari',
                      style: const TextStyle(
                          fontSize: 12, fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Progres ke Level ${c.profile.level + 1}',
                      style: const TextStyle(
                          fontSize: 11.5, color: NbColors.onSurfaceVariant)),
                  Text(
                      '${c.profile.xpInCurrentLevel} / ${c.profile.xpForNextLevel} XP',
                      style: const TextStyle(
                          fontSize: 11.5, fontWeight: FontWeight.w700)),
                ],
              ),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: LinearProgressIndicator(
                  value: c.profile.xpInCurrentLevel / c.profile.xpForNextLevel,
                  minHeight: 6,
                  backgroundColor: NbColors.surfaceLow,
                  valueColor: const AlwaysStoppedAnimation(NbColors.tertiary),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // 5. Catatan & Kondisi Pribadi
        if (s.mood != null || s.note != null) ...[
          GlassCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'KONDISI & CATATAN PRIBADI',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: NbColors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 10),
                if (s.mood != null)
                  Row(
                    children: [
                      Text(s.mood!.emoji,
                          style: const TextStyle(fontSize: 22)),
                      const SizedBox(width: 10),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Mood Saat Bangun',
                              style: TextStyle(
                                  fontSize: 11,
                                  color: NbColors.onSurfaceVariant)),
                          Text(s.mood!.title,
                              style:
                                  const TextStyle(fontWeight: FontWeight.w700)),
                        ],
                      ),
                    ],
                  ),
                if (s.note != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    '"${s.note}"',
                    style: const TextStyle(
                      fontSize: 13,
                      fontStyle: FontStyle.italic,
                      color: NbColors.onSurface,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
        ],

        FilledButton.icon(
          onPressed: () => Navigator.pop(context),
          icon: const Icon(Icons.arrow_forward_rounded, size: 18),
          iconAlignment: IconAlignment.end,
          label: const Text('Kembali ke Dashboard'),
        ),
        const SizedBox(height: 16),
        const MedicalDisclaimerBanner(),
      ],
    );
  }

  Widget _pillarRow({
    required IconData icon,
    required String label,
    required String value,
    required double progress,
    required Color color,
  }) {
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Row(
                children: [
                  Icon(icon, size: 14, color: color),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(label,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12)),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                value,
                overflow: TextOverflow.ellipsis,
                style:
                    const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
        const SizedBox(height: 5),
        ClipRRect(
          borderRadius: BorderRadius.circular(99),
          child: LinearProgressIndicator(
            value: progress.clamp(0.05, 1.0),
            minHeight: 5,
            backgroundColor: NbColors.surfaceContainer,
            valueColor: AlwaysStoppedAnimation(color),
          ),
        ),
      ],
    );
  }

  Widget _telemetryRow(String label, String val) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label,
              style: const TextStyle(
                  fontSize: 12, color: NbColors.onSurfaceVariant)),
          Text(val,
              style:
                  const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}
