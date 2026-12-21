import 'package:flutter/material.dart';

import '../core/sleep_analyzer.dart';
import '../models/sleep_models.dart';
import '../services/app_controller.dart';
import '../services/notification_service.dart';
import '../services/sleep_tracking_service.dart';
import '../services/sound_service.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import 'alarm_screen.dart';
import 'auth_screen.dart';
import 'breathing_screen.dart';
import 'session_detail_screen.dart';
import 'streak_calendar_screen.dart';
import 'tracking_screen.dart';

class HomeScreen extends StatefulWidget {
  final void Function(int) onNavigate;
  const HomeScreen({super.key, required this.onNavigate});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final c = AppController.instance;
  bool _starting = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await SleepTrackingController.requestPermissions();
      await NotificationService.requestPermissions();
    });
  }

  String get _greeting {
    final h = DateTime.now().hour;
    if (h < 4) return 'Selamat malam';
    if (h < 11) return 'Selamat pagi';
    if (h < 15) return 'Selamat siang';
    if (h < 18) return 'Selamat sore';
    return 'Selamat malam';
  }

  Future<void> _startSleep() async {
    if (c.isGuest) {
      await showGuestUpgradeDialog(
        context,
        featureName: 'Rekam Siklus Tidur Pribadi',
        onOpenAuth: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const AuthScreen()),
        ),
      );
      return;
    }
    setState(() => _starting = true);
    try {
      if (c.active == null) await c.startTracking();
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const TrackingScreen()),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal memulai perekaman: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _starting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return NightSkyBackground(
      child: SafeArea(
        child: ListenableBuilder(
          listenable: c,
          builder: (context, _) {
            final last = c.completed.firstOrNull;
            final firstName = c.profile.name.trim().split(RegExp(r'\s+')).first;
            final targetHours =
                (c.profile.targetDurationMinutes / 60).toStringAsFixed(0);
            final now = DateTime.now();

            return Column(
              children: [
                NinabumiTopBar(
                  sectionTitle: 'Beranda',
                  onAvatarTap: () => widget.onNavigate(4),
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 92),
                    children: [
                      // 0. Banner Mode Tamu (jika masuk tanpa email)
                      if (c.isGuest) ...[
                        GlassCard(
                          key: const Key('banner_guest_mode'),
                          borderColor:
                              NbColors.statusFair.withValues(alpha: 0.5),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 11),
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(
                                builder: (_) => const AuthScreen()),
                          ),
                          child: const Row(
                            children: [
                              Icon(Icons.explore_outlined,
                                  size: 18, color: NbColors.statusFair),
                              SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  'Mode Tamu — Daftar / Masuk email untuk sinkronisasi Smartwatch & Cloud',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: NbColors.warmCream,
                                  ),
                                ),
                              ),
                              Icon(Icons.chevron_right_rounded,
                                  size: 18, color: NbColors.statusFair),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                      ],

                      // 1. Circadian Status Chip + Current Time
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 11, vertical: 5),
                            decoration: BoxDecoration(
                              color:
                                  NbColors.surfaceHigh.withValues(alpha: 0.75),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(color: NbColors.glassBorder),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 7,
                                  height: 7,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: c.active != null
                                        ? Colors.greenAccent
                                        : NbColors.tertiary,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  c.active != null
                                      ? 'MEREKAM SIKLUS DI LATAR'
                                      : 'RITME CIRCADIAN SIAP',
                                  style: NbTheme.heading(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    color: NbColors.tertiary,
                                    letterSpacing: 0.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Row(
                            children: [
                              const Icon(Icons.nights_stay_outlined,
                                  size: 14, color: NbColors.primary),
                              const SizedBox(width: 4),
                              Text(
                                '${hhmm(now)} WIB',
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  color: NbColors.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      // Greeting
                      Text(
                        '$_greeting, $firstName ✨',
                        style: NbTheme.heading(
                          fontSize: 27,
                          fontWeight: FontWeight.w800,
                          color: NbColors.onSurface,
                          letterSpacing: -0.5,
                        ),
                      ),
                      const SizedBox(height: 4),
                      RichText(
                        text: TextSpan(
                          style: const TextStyle(
                            fontSize: 13.5,
                            color: NbColors.onSurfaceVariant,
                          ),
                          children: [
                            const TextSpan(
                                text: 'Kesiapan tidur optimal. Target tidurmu: '),
                            TextSpan(
                              text: '$targetHours jam',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                color: NbColors.warmCream,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),

                      // 2. Sleep Score Hero Card (FR-04, FR-07)
                      if (last != null)
                        _buildHeroScoreCard(last)
                      else
                        _buildEmptyHeroCard(),
                      const SizedBox(height: 16),

                      // 3. Perekam Siklus Tidur Latar Belakang CTA (Background Service Persistence)
                      _buildBackgroundTrackerCard(),
                      const SizedBox(height: 12),

                      // 3b. Sinkronisasi Smartwatch General (Android Health Connect)
                      _buildSmartwatchSyncCard(),
                      const SizedBox(height: 22),

                      // 4. Pintasan Malam (2x2 Grid)
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              'Pintasan Malam',
                              overflow: TextOverflow.ellipsis,
                              style: NbTheme.heading(
                                fontSize: 16.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const Text(
                            'Sentuh untuk buka',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: NbColors.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      _buildShortcutsGrid(),
                      const SizedBox(height: 18),

                      // 5. Ninabumi AI Insight Malam Ini
                      _buildAiInsightCard(last),
                      const SizedBox(height: 18),

                      // 6. Misi Sehat Hari Ini + 7-Day Consistency Strip
                      _buildDailyMissionsCard(),
                      const SizedBox(height: 16),

                      // 7. Mode Redupkan Malam Banner
                      _buildWindDownBanner(),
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

  Widget _buildHeroScoreCard(SleepSession session) {
    return FutureBuilder<SleepReport>(
      future: c.reportFor(session),
      builder: (context, snap) {
        final r = snap.data;
        if (r == null) {
          return const GlassCard(
            child: SizedBox(
              height: 140,
              child: Center(child: CircularProgressIndicator()),
            ),
          );
        }
        final statusColor = NbColors.score(r.score);
        final targetHrs = (c.profile.targetDurationMinutes / 60).round();

        return GlassCard(
          key: const Key('card_last_night'),
          elevatedGlow: true,
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => SessionDetailScreen(session: session),
            ),
          ),
          child: Column(
            children: [
              Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: NbColors.surfaceHighest,
                      borderRadius: BorderRadius.circular(10),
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
                          'Skor Tidur Semalam',
                          style: NbTheme.heading(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          'Diperbarui pukul ${hhmm(session.end ?? session.start)} • ${formatShortDate(session.start)}',
                          style: const TextStyle(
                            fontSize: 11,
                            color: NbColors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: statusColor.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 6,
                          height: 6,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: statusColor,
                          ),
                        ),
                        const SizedBox(width: 5),
                        Text(
                          r.shortScoreLabel,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: statusColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  ScoreRing(score: r.score, size: 118),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 11, vertical: 9),
                          decoration: BoxDecoration(
                            color: NbColors.surfaceLow.withValues(alpha: 0.75),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Flexible(
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.timelapse_rounded,
                                        size: 15, color: NbColors.secondary),
                                    SizedBox(width: 6),
                                    Flexible(
                                      child: Text('Durasi',
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                              fontSize: 11.5,
                                              color:
                                                  NbColors.onSurfaceVariant)),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  '${formatDuration(r.totalSleepMinutes)} / ${targetHrs}j',
                                  overflow: TextOverflow.ellipsis,
                                  style: NbTheme.heading(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: Container(
                                padding: const EdgeInsets.all(9),
                                decoration: BoxDecoration(
                                  color: NbColors.surfaceLow
                                      .withValues(alpha: 0.75),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Row(
                                      children: [
                                        Icon(Icons.bedtime_outlined,
                                            size: 12,
                                            color: NbColors.softPurple),
                                        SizedBox(width: 4),
                                        Text('Tidur',
                                            style: TextStyle(
                                                fontSize: 10.5,
                                                color:
                                                    NbColors.onSurfaceVariant)),
                                      ],
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      hhmm(session.start),
                                      style: NbTheme.heading(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Container(
                                padding: const EdgeInsets.all(9),
                                decoration: BoxDecoration(
                                  color: NbColors.surfaceLow
                                      .withValues(alpha: 0.75),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Row(
                                      children: [
                                        Icon(Icons.wb_sunny_outlined,
                                            size: 12,
                                            color: NbColors.statusFair),
                                        SizedBox(width: 4),
                                        Text('Bangun',
                                            style: TextStyle(
                                                fontSize: 10.5,
                                                color:
                                                    NbColors.onSurfaceVariant)),
                                      ],
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      hhmm(session.end ?? DateTime.now()),
                                      style: NbTheme.heading(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w700,
                                      ),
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
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  _miniMetricPill(
                    icon: Icons.speed_rounded,
                    color: NbColors.tertiary,
                    value: '${r.efficiency.toStringAsFixed(0)}%',
                    label: 'Efisiensi Tidur',
                  ),
                  const SizedBox(width: 8),
                  _miniMetricPill(
                    icon: Icons.schedule_rounded,
                    color: NbColors.primary,
                    value: '${r.sleepLatencyMinutes}m',
                    label: 'Waktu Terlelap',
                  ),
                  const SizedBox(width: 8),
                  _miniMetricPill(
                    icon: Icons.waves_rounded,
                    color: NbColors.statusFair,
                    value: '${r.awakenings}x',
                    label: 'Gangguan',
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _miniMetricPill({
    required IconData icon,
    required Color color,
    required String value,
    required String label,
  }) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
        decoration: BoxDecoration(
          color: NbColors.surfaceLow.withValues(alpha: 0.65),
          borderRadius: BorderRadius.circular(13),
        ),
        child: Column(
          children: [
            Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: color.withValues(alpha: 0.15),
              ),
              child: Icon(icon, size: 13, color: color),
            ),
            const SizedBox(height: 5),
            Text(
              value,
              style: NbTheme.heading(
                fontSize: 15.5,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 10.5,
                color: NbColors.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyHeroCard() {
    return GlassCard(
      elevatedGlow: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  color: NbColors.surfaceHighest,
                ),
                child: const Icon(Icons.nights_stay_rounded,
                    color: NbColors.primary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Belum Ada Skor Tidur',
                      style: NbTheme.heading(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const Text(
                      'Mulai rekam tidur malam ini atau muat data contoh 7 hari.',
                      style: TextStyle(
                        fontSize: 12,
                        color: NbColors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  key: const Key('btn_home_demo'),
                  onPressed: () => c.generateDemo(),
                  icon: const Icon(Icons.auto_graph_rounded, size: 17),
                  label: const Text('Muat 7 Hari Contoh'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.icon(
                  onPressed: () => widget.onNavigate(1),
                  icon: const Icon(Icons.edit_note_rounded, size: 18),
                  label: const Text('Catat Diary'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildBackgroundTrackerCard() {
    final active = c.active != null;
    return GlassCard(
      key: const Key('btn_start_sleep'),
      backgroundColor: active
          ? NbColors.tertiary.withValues(alpha: 0.16)
          : NbColors.primary.withValues(alpha: 0.13),
      borderColor: active
          ? NbColors.tertiary.withValues(alpha: 0.5)
          : NbColors.primary.withValues(alpha: 0.38),
      onTap: _starting ? null : _startSleep,
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Container(
            width: 50,
            height: 50,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                colors: active
                    ? [NbColors.tertiary, NbColors.primary]
                    : [NbColors.primary, NbColors.softPurple],
              ),
              boxShadow: [
                BoxShadow(
                  color: NbColors.primary.withValues(alpha: 0.35),
                  blurRadius: 16,
                ),
              ],
            ),
            child: _starting
                ? const Padding(
                    padding: EdgeInsets.all(13),
                    child: CircularProgressIndicator(
                        strokeWidth: 2.4, color: NbColors.onPrimary),
                  )
                : Icon(
                    active ? Icons.graphic_eq_rounded : Icons.bedtime_rounded,
                    color: NbColors.onPrimary,
                    size: 25,
                  ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  active
                      ? 'Sedang Merekam Siklus Tidur'
                      : 'Rekam Siklus Tidur Malam Ini',
                  style: NbTheme.heading(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: NbColors.warmCream,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  active
                      ? 'Aktif sejak ${hhmm(c.active!.start)} di latar belakang • Ketuk buka'
                      : 'Deteksi fase Deep/REM & Smart Wake di latar belakang',
                  key: const Key('txt_tracking_status'),
                  style: const TextStyle(
                    fontSize: 12,
                    color: NbColors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const Icon(Icons.arrow_forward_ios_rounded,
              size: 16, color: NbColors.primary),
        ],
      ),
    );
  }

  Widget _buildSmartwatchSyncCard() {
    final locked = c.isGuest;
    return GlassCard(
      key: const Key('btn_sync_smartwatch'),
      padding: const EdgeInsets.all(15),
      onTap: c.syncingSmartwatch
          ? null
          : () async {
              if (locked) {
                await showGuestUpgradeDialog(
                  context,
                  featureName: 'Sinkronisasi Smartwatch (Health Connect)',
                  onOpenAuth: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const AuthScreen()),
                  ),
                );
                return;
              }
              final res = await c.syncSmartwatch();
              if (!mounted) return;
              ScaffoldMessenger.of(context)
                ..hideCurrentSnackBar()
                ..showSnackBar(SnackBar(content: Text(res.message)));
            },
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(13),
              color: NbColors.surfaceHighest,
            ),
            child: c.syncingSmartwatch
                ? const Padding(
                    padding: EdgeInsets.all(11),
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Icon(
                    locked ? Icons.lock_outline_rounded : Icons.watch_rounded,
                    color: locked ? NbColors.statusFair : NbColors.tertiary,
                    size: 22,
                  ),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Sinkronkan Smartwatch',
                  style: NbTheme.heading(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  locked
                      ? 'Login email untuk sinkronisasi Health Connect (REM/Deep)'
                      : (c.lastSyncDevice != null
                          ? 'Terakhir dari ${c.lastSyncDevice} • Ketuk sinkron ulang'
                          : 'Samsung, Mi Fitness, Zepp, Fitbit, Garmin via Health Connect'),
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: NbColors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          Icon(
            locked ? Icons.chevron_right_rounded : Icons.sync_rounded,
            color: NbColors.tertiary,
            size: 20,
          ),
        ],
      ),
    );
  }

  Widget _buildShortcutsGrid() {
    final alarmLabel = c.alarm.enabled
        ? 'Pintar: ${hhmmFromParts(c.alarm.hour, c.alarm.minute)} WIB'
        : 'Nonaktif • Ketuk atur';

    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 12,
      crossAxisSpacing: 12,
      childAspectRatio: 1.38,
      children: [
        _shortcutTile(
          tileKey: const Key('shortcut_diary'),
          icon: Icons.edit_note_rounded,
          iconColor: NbColors.primary,
          title: 'Catat Diary',
          subtitle: 'Refleksi pikiran malam',
          onTap: () => widget.onNavigate(1),
        ),
        _shortcutTile(
          tileKey: const Key('shortcut_sounds'),
          icon: Icons.graphic_eq_rounded,
          iconColor: NbColors.tertiary,
          title: 'Audio Tidur',
          subtitle: 'Hujan & suara bumi',
          onTap: () => widget.onNavigate(2),
        ),
        _shortcutTile(
          tileKey: const Key('shortcut_breathing'),
          icon: Icons.air_rounded,
          iconColor: NbColors.tertiary,
          title: 'Latihan Napas',
          subtitle: 'Relaksasi 4-7-8 (3 mnt)',
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const BreathingScreen()),
          ),
        ),
        _shortcutTile(
          tileKey: const Key('shortcut_alarm'),
          icon: Icons.alarm_rounded,
          iconColor: NbColors.softPurple,
          title: 'Pasang Alarm',
          subtitle: alarmLabel,
          subtitleKey: const Key('txt_home_alarm'),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const AlarmScreen()),
          ),
        ),
      ],
    );
  }

  Widget _shortcutTile({
    Key? tileKey,
    required IconData icon,
    required Color iconColor,
    required String title,
    required String subtitle,
    Key? subtitleKey,
    required VoidCallback onTap,
  }) {
    return GlassCard(
      key: tileKey,
      onTap: onTap,
      padding: const EdgeInsets.all(15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: NbColors.surfaceHighest,
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(icon, color: iconColor, size: 20),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: NbTheme.heading(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                key: subtitleKey,
                style: const TextStyle(
                  fontSize: 11.5,
                  color: NbColors.onSurfaceVariant,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildAiInsightCard(SleepSession? last) {
    final targetBed =
        hhmmFromParts(c.profile.bedtimeHour, c.profile.bedtimeMinute);
    final bodyText = c.completed.length >= 3
        ? 'Pola tidurmu tercatat ${c.completed.length} malam. Cobalah minum air hangat dan redupkan layar 30 menit sebelum pukul $targetBed untuk mendorong fase Deep & REM serta mencapai skor Excellent (85+).'
        : 'Mulai catat minimal 3 malam berturut-turut agar Ninabumi AI memetakan konsistensi ritme sirkadian dan korelasi suara alam terbaik untukmu.';

    return GlassCard(
      onTap: () => widget.onNavigate(3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Flexible(
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: NbColors.surfaceHighest,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.auto_awesome,
                          size: 13, color: NbColors.primary),
                      SizedBox(width: 5),
                      Flexible(
                        child: Text(
                          'INSIGHT TIDUR MALAM INI',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: NbColors.primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              const Text(
                'Ninabumi AI',
                style: TextStyle(
                  fontSize: 11.5,
                  color: NbColors.onSurfaceVariant,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            bodyText,
            style: const TextStyle(
              fontSize: 13.5,
              color: NbColors.onSurface,
              height: 1.48,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    const Icon(Icons.lightbulb_outline_rounded,
                        size: 15, color: NbColors.statusFair),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Target malam ini: tidur pkl $targetBed',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: NbColors.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Pelajari',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: NbColors.primary,
                    ),
                  ),
                  Icon(Icons.chevron_right_rounded,
                      size: 16, color: NbColors.primary),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDailyMissionsCard() {
    final mBreath = c.isMissionDoneToday('breathing_3m');
    final mDiary = c.isMissionDoneToday('morning_diary');
    final mSleep = c.isMissionDoneToday('sleep_on_time');
    final doneCount = [mBreath, mDiary, mSleep].where((e) => e).length;
    final todayWeekday = DateTime.now().weekday; // 1..7

    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(10),
                  color: NbColors.surfaceHighest,
                ),
                child: const Icon(Icons.verified_outlined,
                    color: NbColors.statusFair, size: 18),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Misi Sehat Hari Ini',
                      style: NbTheme.heading(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const Text(
                      'Selesaikan untuk tidur tenang',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: NbColors.onSurfaceVariant,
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
                  '$doneCount/3 Selesai  |  +40 XP',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: NbColors.statusFair,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          _missionRow(
            done: mBreath,
            title: 'Latihan napas 3m',
            xp: '+15 XP',
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const BreathingScreen()),
            ),
          ),
          const SizedBox(height: 10),
          _missionRow(
            done: mDiary,
            title: 'Isi diary tidur pagi hari',
            xp: '+15 XP',
            onTap: () => widget.onNavigate(1),
          ),
          const SizedBox(height: 10),
          _missionRow(
            done: mSleep,
            title:
                'Tidur sebelum ${hhmmFromParts(c.profile.bedtimeHour, c.profile.bedtimeMinute)}',
            xp: '+10 XP',
            onTap: _startSleep,
          ),
          const Divider(height: 26, color: NbColors.glassBorder),
          InkWell(
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const StreakCalendarScreen()),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '🔥 Konsistensi Minggu Ini: ${c.completed.take(7).length} Catatan',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 12, fontWeight: FontWeight.w600),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Streak ${c.profile.currentStreak} Hari! >',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: NbColors.primary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: List.generate(7, (i) {
                    final wd = i + 1;
                    final isToday = wd == todayWeekday;
                    final isPastDone = wd < todayWeekday &&
                        c.completed.length >= (todayWeekday - wd);
                    return Column(
                      children: [
                        Text(
                          shortDayName(wd),
                          style: const TextStyle(
                            fontSize: 10.5,
                            color: NbColors.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Container(
                          width: 38,
                          height: 32,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(10),
                            color: isToday
                                ? NbColors.primary
                                : (isPastDone
                                    ? NbColors.surfaceHighest
                                    : NbColors.surfaceLow),
                          ),
                          child: Center(
                            child: isToday
                                ? const Text(
                                    'Kini',
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w800,
                                      color: NbColors.onPrimary,
                                    ),
                                  )
                                : Icon(
                                    isPastDone
                                        ? Icons.check_rounded
                                        : Icons.circle,
                                    size: isPastDone ? 15 : 5,
                                    color: isPastDone
                                        ? NbColors.tertiary
                                        : NbColors.outlineVariant,
                                  ),
                          ),
                        ),
                      ],
                    );
                  }),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _missionRow({
    required bool done,
    required String title,
    required String xp,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: done ? NbColors.tertiary : NbColors.surfaceHighest,
              ),
              child: Icon(
                done ? Icons.check_rounded : Icons.circle,
                size: done ? 15 : 7,
                color: done ? NbColors.onTertiary : NbColors.primary,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  fontSize: 13.5,
                  color: done ? NbColors.onSurfaceVariant : NbColors.onSurface,
                  decoration: done ? TextDecoration.lineThrough : null,
                ),
              ),
            ),
            Text(
              xp,
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: NbColors.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildWindDownBanner() {
    final snd = SoundService.instance;
    return ListenableBuilder(
      listenable: snd,
      builder: (context, _) {
        final playingRain = snd.playing == EarthSound.rain;
        return GlassCard(
          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: NbColors.surfaceHighest,
                ),
                child: const Icon(Icons.self_improvement_rounded,
                    color: NbColors.softPurple, size: 22),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Mode Redupkan Malam',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      'Putar suara hujan hutan pinus',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: NbColors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              FilledButton.icon(
                onPressed: () {
                  snd.toggle(EarthSound.rain);
                  if (!playingRain) snd.setTimer(30);
                },
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 38),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                ),
                icon: Icon(
                  playingRain ? Icons.stop_rounded : Icons.play_arrow_rounded,
                  size: 17,
                ),
                label: Text(playingRain ? 'Hentikan' : 'Mulai',
                    style: const TextStyle(fontSize: 12.5)),
              ),
            ],
          ),
        );
      },
    );
  }
}
