import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../core/sleep_analyzer.dart';
import '../models/sleep_models.dart';
import '../services/app_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import 'alarm_screen.dart';
import 'auth_screen.dart';
import 'streak_calendar_screen.dart';

/// Halaman Profil & Preferensi Tidur (sesuai desain profil_preferensi_tidur
/// + Kebijakan Privasi & Penghapusan Data Play Store).
class ProfileScreen extends StatefulWidget {
  final void Function(int)? onNavigate;
  const ProfileScreen({super.key, this.onNavigate});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final c = AppController.instance;

  Future<void> _editProfileDialog() async {
    final nameCtrl = TextEditingController(text: c.profile.name);
    final emailCtrl = TextEditingController(text: c.profile.email);
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: NbColors.surfaceContainer,
        title: const Text('Sunting Profil & Akun'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(labelText: 'Nama Panggilan'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: emailCtrl,
              decoration: const InputDecoration(labelText: 'Email'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () async {
              await c.updateProfile(
                c.profile.copyWith(
                  name: nameCtrl.text.trim().isEmpty
                      ? c.profile.name
                      : nameCtrl.text.trim(),
                  email: emailCtrl.text.trim(),
                ),
              );
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
  }

  Future<void> _pickBedtime() async {
    final p = c.profile;
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: p.bedtimeHour, minute: p.bedtimeMinute),
    );
    if (t == null) return;
    final dur = SleepAnalyzer.calculateCrossMidnightDurationMinutes(
      DateTime(2026, 1, 1, t.hour, t.minute),
      DateTime(2026, 1, 1, p.wakeHour, p.wakeMinute),
    );
    await c.updateProfile(
      p.copyWith(
        bedtimeHour: t.hour,
        bedtimeMinute: t.minute,
        targetDurationMinutes: dur.clamp(240, 720),
      ),
    );
  }

  Future<void> _pickWaketime() async {
    final p = c.profile;
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: p.wakeHour, minute: p.wakeMinute),
    );
    if (t == null) return;
    await c.saveAlarm(c.alarm.copyWith(hour: t.hour, minute: t.minute));
  }

  void _showPrivacyPolicyDialog() {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: NbColors.surfaceContainer,
        title: const Text('Kebijakan Privasi & Ketentuan Layanan'),
        content: const SingleChildScrollView(
          child: Text(
            'Kebijakan Privasi Ninabumi (BitForge - Kelompok 13)\n\n'
            '1. Penyimpanan Lokal (Local-First Privacy): Seluruh rekaman sensor gerak tidur, jurnal tidur harian, jadwal alarm, dan preferensi profil Anda disimpan secara privat di penyimpanan internal perangkat Anda.\n\n'
            '2. Penggunaan Sensor & Layanan Latar Belakang: Ninabumi menggunakan akselerometer perangkat melalui Android Foreground Service (tipe Health) hanya saat Anda menekan tombol "Rekam Siklus Tidur" untuk mengestimasi siklus tidur dan membangunkan Anda di fase tidur ringan (Smart Wake).\n\n'
            '3. Tidak Ada Pembagian Pihak Ketiga: Kami tidak menjual, mengunggah, atau membagikan data kesehatan/tidur Anda kepada pengiklan maupun pihak ketiga mana pun.\n\n'
            '4. Kendali & Penghapusan Data: Anda dapat mengekspor seluruh jurnal ke file CSV atau menghapus seluruh akun & data secara permanen kapan saja melalui menu Profil.',
            style: TextStyle(fontSize: 12.5, height: 1.48),
          ),
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Mengerti'),
          ),
        ],
      ),
    );
  }

  void _showMedicalDisclaimerDialog() {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: NbColors.surfaceContainer,
        title: const Text('Disclaimer Medis & Batasan Produk'),
        content: const Text(
          'Ninabumi merupakan aplikasi kebugaran & kebiasaan istirahat (wellness), bukan perangkat medis.\n\n'
          'Data gerakan yang dicatat, estimasi tahapan tidur (Ringan, Nyenyak, REM), serta skor pemulihan 0–100 tidak dimaksudkan untuk mendiagnosis, mengobati, atau mencegah gangguan tidur klinis (seperti sleep apnea atau insomnia kronis).\n\n'
          'Apabila Anda mengalami keluhan kesehatan atau gangguan tidur berkelanjutan, harap berkonsultasi dengan dokter atau tenaga kesehatan profesional.',
          style: TextStyle(fontSize: 12.5, height: 1.48),
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Tutup'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return NightSkyBackground(
      child: SafeArea(
        child: ListenableBuilder(
          listenable: c,
          builder: (context, _) {
            final p = c.profile;
            final initials = p.name.trim().isEmpty
                ? 'NB'
                : p.name
                    .trim()
                    .split(RegExp(r'\s+'))
                    .take(2)
                    .map((s) => s[0].toUpperCase())
                    .join();

            return Column(
              children: [
                const NinabumiTopBar(sectionTitle: 'Profil'),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 96),
                    children: [
                      // 1. User Hero Card (Avatar, Level, Streak, XP, Konsistensi)
                      GlassCard(
                        elevatedGlow: true,
                        child: Column(
                          children: [
                            Row(
                              children: [
                                Stack(
                                  alignment: Alignment.bottomCenter,
                                  children: [
                                    Container(
                                      width: 64,
                                      height: 64,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        gradient: const LinearGradient(
                                          colors: [
                                            NbColors.primary,
                                            NbColors.tertiary,
                                          ],
                                        ),
                                        border: Border.all(
                                            color: NbColors.warmCream,
                                            width: 1.5),
                                      ),
                                      child: Center(
                                        child: Text(
                                          initials,
                                          style: NbTheme.heading(
                                            fontSize: 22,
                                            fontWeight: FontWeight.w800,
                                            color: NbColors.onPrimary,
                                          ),
                                        ),
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 8, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: NbColors.primary,
                                        borderRadius:
                                            BorderRadius.circular(999),
                                      ),
                                      child: Text(
                                        'Lv. ${p.level}',
                                        style: const TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w800,
                                          color: NbColors.onPrimary,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Flexible(
                                            child: Text(
                                              p.name,
                                              style:
                                                  NbTheme.heading(
                                                fontSize: 18,
                                                fontWeight: FontWeight.w800,
                                              ),
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                          const SizedBox(width: 5),
                                          const Icon(Icons.verified_rounded,
                                              size: 16,
                                              color: NbColors.primary),
                                        ],
                                      ),
                                      Text(
                                        p.email,
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: NbColors.onSurfaceVariant,
                                        ),
                                      ),
                                      const SizedBox(height: 5),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 9, vertical: 3),
                                        decoration: BoxDecoration(
                                          color: NbColors.surfaceHighest,
                                          borderRadius:
                                              BorderRadius.circular(999),
                                        ),
                                        child: Text(
                                          c.isGuest
                                              ? '🧭 Mode Tamu (Fitur Terbatas)'
                                              : (c.isAuthenticated
                                                  ? '☁️ Akun Terverifikasi • ${p.levelTitle}'
                                                  : '🌙 ${p.levelTitle}'),
                                          style: const TextStyle(
                                            fontSize: 10.5,
                                            color: NbColors.primaryLight,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            InkWell(
                              onTap: () => Navigator.of(context).push(
                                MaterialPageRoute(
                                    builder: (_) =>
                                        const StreakCalendarScreen()),
                              ),
                              child: Row(
                                children: [
                                  _statBox('🔥 ${p.currentStreak}',
                                      'Hari Streak'),
                                  const SizedBox(width: 8),
                                  _statBox('⭐ ${p.totalXp}', 'Total XP'),
                                  const SizedBox(width: 8),
                                  _statBox(
                                      '📈 ${c.completed.length}', 'Sesi Tidur'),
                                ],
                              ),
                            ),
                            const SizedBox(height: 14),
                            if (c.isGuest)
                              SizedBox(
                                width: double.infinity,
                                child: FilledButton.icon(
                                  key: const Key('btn_profile_login'),
                                  onPressed: () => Navigator.of(context).push(
                                    MaterialPageRoute(
                                        builder: (_) => const AuthScreen()),
                                  ),
                                  icon: const Icon(Icons.login_rounded,
                                      size: 18),
                                  label:
                                      const Text('Buat Akun / Masuk dengan Email'),
                                ),
                              )
                            else
                              SizedBox(
                                width: double.infinity,
                                child: OutlinedButton.icon(
                                  onPressed: _editProfileDialog,
                                  icon:
                                      const Icon(Icons.edit_outlined, size: 16),
                                  label: const Text('Sunting Profil & Akun'),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),

                      // 1b. Koneksi Smartwatch (Health Connect) & Supabase Cloud
                      _sectionHeader(
                        icon: Icons.watch_rounded,
                        title: 'Smartwatch & Cloud Sync',
                        subtitle:
                            'Sinkronisasi data REM/Deep dari smartwatch general & Supabase',
                      ),
                      const SizedBox(height: 10),
                      GlassCard(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 6),
                        child: Column(
                          children: [
                            ListTile(
                              key: const Key('btn_profile_health_sync'),
                              contentPadding: EdgeInsets.zero,
                              leading: const Icon(Icons.watch_outlined,
                                  color: NbColors.tertiary),
                              title: const Text(
                                'Hubungkan Smartwatch (Health Connect)',
                                style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600),
                              ),
                              subtitle: Text(
                                c.lastSyncDevice != null
                                    ? 'Tersinkron dari ${c.lastSyncDevice}'
                                    : 'Samsung Health, Mi Fitness, Zepp, Fitbit, Garmin',
                                style: const TextStyle(
                                    fontSize: 11.5,
                                    color: NbColors.onSurfaceVariant),
                              ),
                              trailing: c.syncingSmartwatch
                                  ? const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                          strokeWidth: 2),
                                    )
                                  : const Icon(Icons.sync_rounded,
                                      color: NbColors.tertiary),
                              onTap: () async {
                                if (c.isGuest) {
                                  await showGuestUpgradeDialog(
                                    context,
                                    featureName:
                                        'Sinkronisasi Smartwatch (Health Connect)',
                                    onOpenAuth: () =>
                                        Navigator.of(context).push(
                                      MaterialPageRoute(
                                          builder: (_) => const AuthScreen()),
                                    ),
                                  );
                                  return;
                                }
                                final res = await c.syncSmartwatch();
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(content: Text(res.message)),
                                  );
                                }
                              },
                            ),
                            const Divider(
                                height: 1, color: NbColors.glassBorder),
                            ListTile(
                              key: const Key('btn_profile_cloud_sync'),
                              contentPadding: EdgeInsets.zero,
                              leading: const Icon(Icons.cloud_sync_outlined,
                                  color: NbColors.primary),
                              title: const Text(
                                'Sinkronkan Database Supabase',
                                style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600),
                              ),
                              subtitle: Text(
                                c.isAuthenticated
                                    ? 'Terhubung ke akun ${p.email}'
                                    : 'Masuk dengan email terverifikasi untuk aktifkan',
                                style: const TextStyle(
                                    fontSize: 11.5,
                                    color: NbColors.onSurfaceVariant),
                              ),
                              trailing: c.syncingCloud
                                  ? const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                          strokeWidth: 2),
                                    )
                                  : const Icon(Icons.chevron_right_rounded),
                              onTap: () async {
                                if (!c.isAuthenticated) {
                                  Navigator.of(context).push(
                                    MaterialPageRoute(
                                        builder: (_) => const AuthScreen()),
                                  );
                                  return;
                                }
                                await c.syncFromCloud();
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                          'Data profil & tidur berhasil disinkronkan dari Supabase!'),
                                    ),
                                  );
                                }
                              },
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),

                      // 2. Target Rutinitas Tidur
                      _sectionHeader(
                        icon: Icons.tune_rounded,
                        title: 'Target Rutinitas Tidur',
                        subtitle:
                            'Membantu AI menyusun rekomendasi ritme sirkadian optimal',
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: GlassCard(
                              onTap: _pickBedtime,
                              padding: const EdgeInsets.all(14),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text('Tidur Malam',
                                          style: TextStyle(
                                              fontSize: 11.5,
                                              color:
                                                  NbColors.onSurfaceVariant)),
                                      Icon(Icons.nights_stay_outlined,
                                          size: 16, color: NbColors.primary),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    '${hhmmFromParts(p.bedtimeHour, p.bedtimeMinute)} WIB',
                                    style: NbTheme.heading(
                                      fontSize: 21,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  const Text('Ubah Jam 🕒',
                                      style: TextStyle(
                                          fontSize: 11.5,
                                          color: NbColors.primary)),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: GlassCard(
                              onTap: _pickWaketime,
                              padding: const EdgeInsets.all(14),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text('Bangun Pagi',
                                          style: TextStyle(
                                              fontSize: 11.5,
                                              color:
                                                  NbColors.onSurfaceVariant)),
                                      Icon(Icons.wb_twilight_rounded,
                                          size: 16, color: NbColors.statusFair),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    '${hhmmFromParts(p.wakeHour, p.wakeMinute)} WIB',
                                    style: NbTheme.heading(
                                      fontSize: 21,
                                      fontWeight: FontWeight.w800,
                                      color: NbColors.statusFair,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  const Text('Ubah Jam 🕒',
                                      style: TextStyle(
                                          fontSize: 11.5,
                                          color: NbColors.primary)),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      GlassCard(
                        padding: const EdgeInsets.all(14),
                        child: Row(
                          children: [
                            const Icon(Icons.timelapse_rounded,
                                color: NbColors.tertiary),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text('Target Total Durasi',
                                      style: TextStyle(
                                          fontSize: 11.5,
                                          color: NbColors.onSurfaceVariant)),
                                  Text(
                                    formatDurationLong(p.targetDurationMinutes),
                                    style: NbTheme.heading(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 5),
                              decoration: BoxDecoration(
                                color:
                                    NbColors.tertiary.withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: const Text(
                                'Optimal Dewasa',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: NbColors.tertiary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      GlassCard(
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                              builder: (_) => const AlarmScreen()),
                        ),
                        padding: const EdgeInsets.all(14),
                        child: Row(
                          children: [
                            const Icon(Icons.alarm_on_rounded,
                                color: NbColors.primary),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text('Pengaturan Alarm Pintar & Misi',
                                      style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 13.5)),
                                  Text(
                                    'Jendela ${c.alarm.smartWindowMinutes}m • Misi: ${c.alarm.missionType.title}',
                                    style: const TextStyle(
                                        fontSize: 11.5,
                                        color: NbColors.onSurfaceVariant),
                                  ),
                                ],
                              ),
                            ),
                            const Icon(Icons.chevron_right_rounded),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),

                      // 3. Pengingat & Notifikasi Cerdas
                      _sectionHeader(
                        icon: Icons.notifications_active_outlined,
                        title: 'Pengingat & Notifikasi Cerdas',
                      ),
                      const SizedBox(height: 10),
                      GlassCard(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 6),
                        child: Column(
                          children: [
                            SwitchListTile(
                              contentPadding: EdgeInsets.zero,
                              title: const Text('Pengingat Wind-down Malam',
                                  style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w600)),
                                  subtitle: Text(
                                      '${p.windDownMinutes} menit sebelum jam tidur',
                                      style: const TextStyle(
                                          fontSize: 11.5,
                                          color: NbColors.onSurfaceVariant)),
                              value: p.windDownEnabled,
                              onChanged: (v) => c.updateProfile(
                                  p.copyWith(windDownEnabled: v)),
                            ),
                            SwitchListTile(
                              contentPadding: EdgeInsets.zero,
                              title: const Text('Pengingat Jurnal Pagi',
                                  style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w600)),
                              subtitle: const Text(
                                  'Catat diary sesaat setelah bangun',
                                  style: TextStyle(
                                      fontSize: 11.5,
                                      color: NbColors.onSurfaceVariant)),
                              value: p.morningJournalReminder,
                              onChanged: (v) => c.updateProfile(
                                  p.copyWith(morningJournalReminder: v)),
                            ),
                            SwitchListTile(
                              contentPadding: EdgeInsets.zero,
                              title: const Text('Misi Harian & XP Streak',
                                  style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w600)),
                              subtitle: const Text(
                                  'Peringatan ramah menjaga streak harian',
                                  style: TextStyle(
                                      fontSize: 11.5,
                                      color: NbColors.onSurfaceVariant)),
                              value: p.streakAlertEnabled,
                              onChanged: (v) => c.updateProfile(
                                  p.copyWith(streakAlertEnabled: v)),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),

                      // 4. Data, Pengujian & Ekspor
                      _sectionHeader(
                        icon: Icons.science_outlined,
                        title: 'Data, Pengujian & Ekspor',
                      ),
                      const SizedBox(height: 10),
                      GlassCard(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 6),
                        child: Column(
                          children: [
                            ListTile(
                              key: const Key('btn_generate_demo'),
                              contentPadding: EdgeInsets.zero,
                              leading: const Icon(Icons.auto_graph_rounded,
                                  color: NbColors.tertiary),
                              title: const Text(
                                  'Buat 7 Malam Data Contoh (Demo)',
                                  style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w600)),
                              subtitle: const Text(
                                  'Untuk menguji grafik laporan & kalender streak',
                                  style: TextStyle(
                                      fontSize: 11.5,
                                      color: NbColors.onSurfaceVariant)),
                              trailing: const Icon(Icons.chevron_right_rounded),
                              onTap: () async {
                                await c.generateDemo();
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                          '7 malam data contoh berhasil ditambahkan!'),
                                    ),
                                  );
                                }
                              },
                            ),
                            const Divider(
                                height: 1, color: NbColors.glassBorder),
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: const Icon(Icons.download_rounded,
                                  color: NbColors.primary),
                              title: const Text('Ekspor Data Jurnal Tidur (CSV)',
                                  style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w600)),
                              trailing: const Icon(Icons.chevron_right_rounded),
                              onTap: () async {
                                final file = await c.exportCsv();
                                await SharePlus.instance.share(
                                  ShareParams(
                                    files: [XFile(file.path)],
                                    text: 'Ekspor Jurnal Tidur Ninabumi',
                                  ),
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),

                      // 5. Privasi & Kepatuhan Play Store
                      _sectionHeader(
                        icon: Icons.shield_outlined,
                        title: 'Privasi & Kepatuhan Medis',
                      ),
                      const SizedBox(height: 10),
                      GlassCard(
                        child: const Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(Icons.lock_outline_rounded,
                                color: NbColors.tertiary, size: 20),
                            SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Penyimpanan Privat Lokal (On-Device)',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 13.5,
                                    ),
                                  ),
                                  SizedBox(height: 4),
                                  Text(
                                    'Data pola tidur dan jurnal harian Anda disimpan secara privat di perangkat. Ninabumi tidak pernah membagikan riwayat istirahat pribadi Anda ke pihak ketiga.',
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
                      ),
                      const SizedBox(height: 10),
                      GlassCard(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 4),
                        child: Column(
                          children: [
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: const Icon(Icons.policy_outlined,
                                  size: 20, color: NbColors.primary),
                              title: const Text(
                                  'Kebijakan Privasi & Ketentuan Layanan',
                                  style: TextStyle(fontSize: 13)),
                              trailing: const Icon(Icons.chevron_right_rounded),
                              onTap: _showPrivacyPolicyDialog,
                            ),
                            const Divider(
                                height: 1, color: NbColors.glassBorder),
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: const Icon(
                                  Icons.medical_information_outlined,
                                  size: 20,
                                  color: NbColors.statusFair),
                              title: const Text(
                                  'Disclaimer Medis & Batasan Produk',
                                  style: TextStyle(fontSize: 13)),
                              trailing: const Icon(Icons.chevron_right_rounded),
                              onTap: _showMedicalDisclaimerDialog,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Logout / Keluar Akun (kembali ke AuthScreen)
                      OutlinedButton.icon(
                        key: const Key('btn_profile_logout'),
                        onPressed: () async {
                          await c.signOut();
                        },
                        icon: const Icon(Icons.logout_rounded,
                            color: NbColors.statusAttention, size: 18),
                        label: Text(
                          c.isGuest
                              ? 'Keluar Mode Tamu -> Masuk Akun'
                              : 'Keluar dari Akun',
                          style:
                              const TextStyle(color: NbColors.statusAttention),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Center(
                        child: TextButton(
                          key: const Key('btn_clear_all'),
                          onPressed: () async {
                            final ok = await showDialog<bool>(
                              context: context,
                              builder: (ctx) => AlertDialog(
                                backgroundColor: NbColors.surfaceContainer,
                                title:
                                    const Text('Hapus Seluruh Data & Akun?'),
                                content: const Text(
                                  'Semua riwayat rekaman tidur, jurnal harian, jadwal alarm, dan XP akan dihapus permanen dari perangkat ini.',
                                ),
                                actions: [
                                  TextButton(
                                    onPressed: () => Navigator.pop(ctx, false),
                                    child: const Text('Batal'),
                                  ),
                                  FilledButton(
                                    style: FilledButton.styleFrom(
                                      backgroundColor: NbColors.statusAttention,
                                    ),
                                    onPressed: () => Navigator.pop(ctx, true),
                                    child: const Text('Hapus Permanen'),
                                  ),
                                ],
                              ),
                            );
                            if (ok == true) {
                              await c.clearAll();
                            }
                          },
                          child: const Text(
                            'Hapus Akun & Seluruh Data Permanen',
                            style: TextStyle(
                              fontSize: 12,
                              color: NbColors.statusAttention,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Center(
                        child: Text(
                          'Ninabumi v1.0.0 (BitForge • Kelompok 13)\nTerinspirasi dari nina bobo & suasana bumi yang tenang',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 11,
                            color: NbColors.onSurfaceVariant,
                          ),
                        ),
                      ),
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

  Widget _statBox(String value, String label) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: NbColors.surfaceLow,
          borderRadius: BorderRadius.circular(13),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: NbTheme.heading(
                fontSize: 15,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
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

  Widget _sectionHeader({
    required IconData icon,
    required String title,
    String? subtitle,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 19, color: NbColors.primary),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                title,
                overflow: TextOverflow.ellipsis,
                style: NbTheme.heading(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
        if (subtitle != null) ...[
          const SizedBox(height: 2),
          Text(
            subtitle,
            style: const TextStyle(
              fontSize: 11.5,
              color: NbColors.onSurfaceVariant,
            ),
          ),
        ],
      ],
    );
  }
}
