import 'package:flutter/material.dart';

import '../core/sleep_analyzer.dart';
import '../models/sleep_models.dart';
import '../services/app_controller.dart';
import '../services/sound_service.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';

/// Alur Onboarding Lengkap Ninabumi (Welcome -> Auth/Guest -> 3 Langkah Setup Sirkadian).
class OnboardingScreen extends StatefulWidget {
  final VoidCallback onFinished;
  const OnboardingScreen({super.key, required this.onFinished});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  // 0: Welcome, 1: Login/Register, 2: Step 1 (Goals), 3: Step 2 (Schedule), 4: Step 3 (Relaxation & Mission)
  int _page = 0;
  bool _isLoginMode = true;
  bool _isGuest = false;
  bool _obscurePassword = true;

  final _emailCtrl = TextEditingController(text: 'amanda@ninabumi.id');
  final _passCtrl = TextEditingController();
  final _nameCtrl = TextEditingController(text: 'Amanda Clarissa');

  final List<String> _selectedGoals = [
    'Membangun Waktu Tidur Konsisten',
    'Mudah Terlelap & Rileks',
  ];
  String _category = 'Mahasiswa / Pelajar';

  int _bedHour = 23;
  int _bedMin = 0;
  int _wakeHour = 7;
  int _wakeMin = 0;
  bool _windDown = true;
  bool _smartWake = true;

  EarthSound _favSound = EarthSound.rain;
  WakeMissionType _mission = WakeMissionType.math;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passCtrl.dispose();
    _nameCtrl.dispose();
    super.dispose();
  }

  Future<void> _finish() async {
    await SoundService.instance.stop();
    await AppController.instance.completeOnboarding(
      name: _nameCtrl.text,
      email: _isGuest ? 'tamu@ninabumi.id' : _emailCtrl.text.trim(),
      isGuest: _isGuest,
      goals: _selectedGoals,
      category: _category,
      bedtimeHour: _bedHour,
      bedtimeMinute: _bedMin,
      wakeHour: _wakeHour,
      wakeMinute: _wakeMin,
      favoriteSound: _favSound.name,
      missionType: _mission,
      windDownEnabled: _windDown,
      smartWakeEnabled: _smartWake,
    );
    widget.onFinished();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: NightSkyBackground(
        child: SafeArea(
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 280),
            child: switch (_page) {
              0 => _buildWelcome(),
              1 => _buildAuth(),
              2 => _buildStepGoals(),
              3 => _buildStepSchedule(),
              _ => _buildStepFinal(),
            },
          ),
        ),
      ),
    );
  }

  // ---------------- 0. WELCOME SCREEN ----------------
  Widget _buildWelcome() {
    return ListView(
      key: const ValueKey('welcome'),
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: NbColors.surfaceHigh,
              ),
              child: const Icon(Icons.nights_stay_rounded,
                  color: NbColors.primary, size: 20),
            ),
            const SizedBox(width: 10),
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Ninabumi',
                      style: NbTheme.heading(
                          fontSize: 18, fontWeight: FontWeight.w700)),
                  const Text('AI Sleep & Earth Serenity Companion',
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 11, color: NbColors.onSurfaceVariant)),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 22),
        GlassCard(
          padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 20),
          child: Column(
            children: [
              Container(
                width: 138,
                height: 138,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: NbColors.surfaceHigh.withValues(alpha: 0.7),
                  border: Border.all(
                      color: NbColors.primary.withValues(alpha: 0.25),
                      width: 2),
                  boxShadow: [
                    BoxShadow(
                      color: NbColors.primary.withValues(alpha: 0.22),
                      blurRadius: 40,
                      spreadRadius: 4,
                    ),
                  ],
                ),
                child: Center(
                  child: Container(
                    width: 86,
                    height: 86,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          NbColors.warmCream,
                          NbColors.primary,
                          NbColors.tertiary,
                        ],
                      ),
                    ),
                    child: const Icon(
                      Icons.nights_stay_outlined,
                      size: 42,
                      color: NbColors.onPrimary,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                decoration: BoxDecoration(
                  color: NbColors.surfaceLow,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: NbColors.glassBorder),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.auto_awesome,
                        size: 14, color: NbColors.tertiary),
                    SizedBox(width: 6),
                    Flexible(
                      child: Text('Sirkadian Seimbang & Suasana Bumi',
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              fontSize: 11.5, color: NbColors.onSurface)),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        Text.rich(
          TextSpan(
            style: NbTheme.heading(
              fontSize: 27,
              fontWeight: FontWeight.w800,
              color: NbColors.onSurface,
              height: 1.25,
            ),
            children: const [
              TextSpan(text: 'Tidur Lebih Nyenyak,\n'),
              TextSpan(
                text: 'Bangun Lebih Segar',
                style: TextStyle(color: NbColors.tertiary),
              ),
            ],
          ),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 10),
        const Text(
          'Terinspirasi dari lembutnya nina bobo dan ketenangan bumi—harmonikan jam biologis Anda lewat perekaman siklus malam, suara alam, dan alarm adaptif.',
          textAlign: TextAlign.center,
          style: TextStyle(color: NbColors.onSurfaceVariant, fontSize: 13.5),
        ),
        const SizedBox(height: 22),
        _featureTile(
          icon: Icons.schedule_rounded,
          badge: 'Alami',
          title: 'Ritme Sirkadian Seimbang',
          desc:
              'Sinkronisasi jam tidur dan perekaman siklus tidur latar belakang yang persisten.',
        ),
        const SizedBox(height: 12),
        _featureTile(
          icon: Icons.air_rounded,
          badge: 'Spasial',
          title: 'Suara Bumi & Napas 4-7-8',
          desc:
              'Rintik hujan hutan pinus, ombak pantai, senandung nina bobo, dan relaksasi napas.',
        ),
        const SizedBox(height: 12),
        _featureTile(
          icon: Icons.alarm_on_rounded,
          badge: 'Smart Wake',
          title: 'Alarm Pintar & Misi Pagi',
          desc:
              'Membangunkan tepat di fase tidur ringan dilengkapi misi kognitif penyegar pikiran.',
        ),
        const SizedBox(height: 24),
        FilledButton.icon(
          key: const Key('btn_onboarding_start'),
          onPressed: () => setState(() {
            _isGuest = false;
            _page = 2;
          }),
          icon: const Icon(Icons.arrow_forward_rounded, size: 18),
          iconAlignment: IconAlignment.end,
          label: const Text('Mulai Perjalanan Tidur Sehat'),
        ),
        const SizedBox(height: 14),
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 4,
          children: [
            const Text('Sudah punya akun?',
                style:
                    TextStyle(fontSize: 13, color: NbColors.onSurfaceVariant)),
            GestureDetector(
              onTap: () => setState(() {
                _isLoginMode = true;
                _page = 1;
              }),
              child: const Text(
                'Masuk',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: NbColors.primary,
                  decoration: TextDecoration.underline,
                ),
              ),
            ),
            TextButton.icon(
              key: const Key('btn_guest_mode'),
              onPressed: () {
                _isGuest = true;
                _nameCtrl.text = 'Sahabat Bumi';
                _finish();
              },
              icon: const Icon(Icons.explore_outlined,
                  size: 16, color: NbColors.tertiary),
              label: const Text('Coba sebagai Tamu',
                  style: TextStyle(fontSize: 13, color: NbColors.onSurface)),
            ),
          ],
        ),
        const SizedBox(height: 10),
        const MedicalDisclaimerBanner(),
      ],
    );
  }

  Widget _featureTile({
    required IconData icon,
    required String badge,
    required String title,
    required String desc,
  }) {
    return GlassCard(
      padding: const EdgeInsets.all(15),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: NbColors.surfaceHighest,
            ),
            child: Icon(icon, color: NbColors.primary, size: 20),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        style: NbTheme.heading(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 9, vertical: 3),
                      decoration: BoxDecoration(
                        color: NbColors.surfaceHighest,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        badge,
                        style: const TextStyle(
                            fontSize: 10.5, color: NbColors.tertiary),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  desc,
                  style: const TextStyle(
                      fontSize: 12.5, color: NbColors.onSurfaceVariant),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ---------------- 1. LOGIN / REGISTER SCREEN ----------------
  Widget _buildAuth() {
    return ListView(
      key: const ValueKey('auth'),
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 28),
      children: [
        Row(
          children: [
            IconButton(
              onPressed: () => setState(() => _page = 0),
              icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 18),
            ),
            const Spacer(),
            const Icon(Icons.nights_stay_rounded,
                color: NbColors.primary, size: 20),
            const SizedBox(width: 6),
            Text('Ninabumi',
                style: NbTheme.heading(
                    fontSize: 17, fontWeight: FontWeight.w700)),
            const Spacer(),
            const SizedBox(width: 40),
          ],
        ),
        const SizedBox(height: 18),
        Center(
          child: Container(
            width: 66,
            height: 66,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: NbColors.surfaceHigh,
              boxShadow: [
                BoxShadow(
                  color: NbColors.primary.withValues(alpha: 0.2),
                  blurRadius: 24,
                ),
              ],
            ),
            child: const Icon(Icons.nights_stay_outlined,
                color: NbColors.primary, size: 32),
          ),
        ),
        const SizedBox(height: 18),
        Text(
          _isLoginMode ? 'Selamat Datang\nKembali' : 'Buat Akun\nNinabumi Baru',
          textAlign: TextAlign.center,
          style: NbTheme.heading(
            fontSize: 26,
            fontWeight: FontWeight.w800,
            color: NbColors.warmCream,
            height: 1.2,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          _isLoginMode
              ? 'Lanjutkan perjalanan tidur nyenyak dan ritme sirkadian optimal Anda.'
              : 'Simpan jurnal tidur, skor pemulihan, dan streak konsistensi Anda.',
          textAlign: TextAlign.center,
          style:
              const TextStyle(color: NbColors.onSurfaceVariant, fontSize: 13.5),
        ),
        const SizedBox(height: 22),
        GlassCard(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!_isLoginMode) ...[
                const Text('Nama Panggilan',
                    style:
                        TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                const SizedBox(height: 6),
                TextField(
                  controller: _nameCtrl,
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.person_outline_rounded, size: 20),
                    hintText: 'Nama lengkap / sapaan',
                  ),
                ),
                const SizedBox(height: 14),
              ],
              const Text('Alamat Email',
                  style:
                      TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
              const SizedBox(height: 6),
              TextField(
                controller: _emailCtrl,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.mail_outline_rounded, size: 20),
                  hintText: 'nama@email.com',
                ),
              ),
              const SizedBox(height: 14),
              const Text('Kata Sandi',
                  style:
                      TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
              const SizedBox(height: 6),
              TextField(
                controller: _passCtrl,
                obscureText: _obscurePassword,
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.lock_outline_rounded, size: 20),
                  hintText: '••••••••',
                  suffixIcon: IconButton(
                    icon: Icon(
                      _obscurePassword
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                      size: 19,
                    ),
                    onPressed: () =>
                        setState(() => _obscurePassword = !_obscurePassword),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: () {
                  if (_emailCtrl.text.trim().isEmpty) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                          content: Text('Masukkan alamat email terlebih dahulu')),
                    );
                    return;
                  }
                  setState(() {
                    _isGuest = false;
                    _page = 2;
                  });
                },
                icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                iconAlignment: IconAlignment.end,
                label: Text(_isLoginMode ? 'Masuk ke Akun' : 'Daftar & Lanjut'),
              ),
              const SizedBox(height: 14),
              OutlinedButton.icon(
                onPressed: () {
                  _isGuest = true;
                  _nameCtrl.text = 'Sahabat Bumi';
                  _finish();
                },
                icon: const Icon(Icons.explore_outlined, size: 18),
                label: const Text('Ingin eksplorasi dulu? Coba Mode Tamu'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              _isLoginMode
                  ? 'Belum memiliki akun Ninabumi? '
                  : 'Sudah punya akun? ',
              style:
                  const TextStyle(color: NbColors.onSurfaceVariant, fontSize: 13),
            ),
            GestureDetector(
              onTap: () => setState(() => _isLoginMode = !_isLoginMode),
              child: Text(
                _isLoginMode ? 'Daftar Sekarang' : 'Masuk',
                style: const TextStyle(
                  color: NbColors.primary,
                  fontWeight: FontWeight.w700,
                  decoration: TextDecoration.underline,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _stepHeader(int step, String subtitle, VoidCallback onBack) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            IconButton(
              onPressed: onBack,
              icon: const Icon(Icons.arrow_back_rounded),
            ),
            const Spacer(),
            const Icon(Icons.nights_stay_rounded,
                color: NbColors.primary, size: 18),
            const SizedBox(width: 6),
            Text('Ninabumi',
                style: NbTheme.heading(
                    fontSize: 16, fontWeight: FontWeight.w700)),
            const Spacer(),
            TextButton(
              onPressed: _finish,
              child: const Text('Lewati',
                  style: TextStyle(color: NbColors.onSurfaceVariant)),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: LinearProgressIndicator(
            value: step / 3,
            minHeight: 5,
            backgroundColor: NbColors.surfaceHigh,
            valueColor: const AlwaysStoppedAnimation(NbColors.primary),
          ),
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
          decoration: BoxDecoration(
            color: NbColors.surfaceHigh,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            'LANGKAH $step DARI 3 • $subtitle',
            style: const TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              color: NbColors.primary,
              letterSpacing: 0.4,
            ),
          ),
        ),
      ],
    );
  }

  // ---------------- 2. STEP 1: WELLNESS GOALS ----------------
  Widget _buildStepGoals() {
    const goals = [
      (
        'Membangun Waktu Tidur Konsisten',
        'Memperbaiki ritme sirkadian dan jam biologis tubuh secara alami.',
        Icons.schedule_rounded
      ),
      (
        'Mudah Terlelap & Rileks',
        'Menenangkan pikiran dari stres & kecemasan sebelum beristirahat.',
        Icons.spa_outlined
      ),
      (
        'Bangun Pagi Lebih Berenergi',
        'Menghilangkan lemas dan kantuk berat (sleep inertia) saat terjaga.',
        Icons.bolt_rounded
      ),
      (
        'Meningkatkan Kualitas & Durasi',
        'Memperpanjang fase deep sleep restoratif untuk regenerasi fisik.',
        Icons.bed_rounded
      ),
      (
        'Mengurangi Gangguan Bangun',
        'Meredam kegelisahan malam hari agar tidur pulas tanpa terjeda.',
        Icons.nights_stay_outlined
      ),
    ];

    return ListView(
      key: const ValueKey('step1'),
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
      children: [
        _stepHeader(1, 'TUJUAN TIDUR', () => setState(() => _page = 0)),
        const SizedBox(height: 14),
        Text(
          'Apa tujuan utama kualitas tidur Anda?',
          style: NbTheme.heading(
              fontSize: 25, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 6),
        const Text(
          'Pilih 1 atau beberapa fokus agar Ninabumi dapat menyesuaikan rekomendasi harian Anda.',
          style: TextStyle(color: NbColors.onSurfaceVariant, fontSize: 13.5),
        ),
        const SizedBox(height: 18),
        for (final g in goals) ...[
          Builder(builder: (context) {
            final selected = _selectedGoals.contains(g.$1);
            return Padding(
              padding: const EdgeInsets.only(bottom: 11),
              child: GlassCard(
                backgroundColor: selected
                    ? NbColors.primary.withValues(alpha: 0.16)
                    : NbColors.surfaceContainer.withValues(alpha: 0.65),
                borderColor: selected
                    ? NbColors.primary.withValues(alpha: 0.55)
                    : NbColors.glassBorder,
                onTap: () {
                  setState(() {
                    if (selected && _selectedGoals.length > 1) {
                      _selectedGoals.remove(g.$1);
                    } else if (!selected) {
                      _selectedGoals.add(g.$1);
                    }
                  });
                },
                padding: const EdgeInsets.all(15),
                child: Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        color: selected
                            ? NbColors.primary
                            : NbColors.surfaceHighest,
                      ),
                      child: Icon(
                        g.$3,
                        color:
                            selected ? NbColors.onPrimary : NbColors.onSurface,
                        size: 21,
                      ),
                    ),
                    const SizedBox(width: 13),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(g.$1,
                              style: NbTheme.heading(
                                  fontWeight: FontWeight.w700, fontSize: 14.5)),
                          const SizedBox(height: 3),
                          Text(g.$2,
                              style: const TextStyle(
                                  fontSize: 12,
                                  color: NbColors.onSurfaceVariant)),
                        ],
                      ),
                    ),
                    Icon(
                      selected
                          ? Icons.check_circle_rounded
                          : Icons.radio_button_unchecked_rounded,
                      color:
                          selected ? NbColors.primary : NbColors.outlineVariant,
                    ),
                  ],
                ),
              ),
            );
          }),
        ],
        const SizedBox(height: 8),
        const Text('Kategori Anda saat ini',
            style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5)),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            'Mahasiswa / Pelajar',
            'Pekerja / Profesional',
            'Wellness Umum',
          ].map((cat) {
            final sel = _category == cat;
            return ChoiceChip(
              label: Text(cat),
              selected: sel,
              onSelected: (_) => setState(() => _category = cat),
            );
          }).toList(),
        ),
        const SizedBox(height: 22),
        FilledButton.icon(
          onPressed: () => setState(() => _page = 3),
          icon: const Icon(Icons.arrow_forward_rounded, size: 18),
          iconAlignment: IconAlignment.end,
          label: const Text('Lanjut: Atur Jadwal Tidur'),
        ),
      ],
    );
  }

  // ---------------- 3. STEP 2: CIRCADIAN SCHEDULE ----------------
  Widget _buildStepSchedule() {
    final bedDt = DateTime(2026, 1, 1, _bedHour, _bedMin);
    final wakeDt = DateTime(2026, 1, 1, _wakeHour, _wakeMin);
    final durMins =
        SleepAnalyzer.calculateCrossMidnightDurationMinutes(bedDt, wakeDt);

    return ListView(
      key: const ValueKey('step2'),
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
      children: [
        _stepHeader(2, 'JAM SIRKADIAN', () => setState(() => _page = 2)),
        const SizedBox(height: 14),
        Text(
          'Tentukan Ritme Sirkadian Ideal Anda',
          style: NbTheme.heading(
              fontSize: 25, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 6),
        const Text(
          'Waktu tidur dan bangun yang teratur adalah kunci pemulihan fisik dan kejernihan kognitif.',
          style: TextStyle(color: NbColors.onSurfaceVariant, fontSize: 13.5),
        ),
        const SizedBox(height: 18),
        GlassCard(
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Siklus 24 Jam Teratur',
                      style: TextStyle(fontWeight: FontWeight.w700)),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: NbColors.surfaceHighest,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: const Text('Sains Sirkadian',
                        style:
                            TextStyle(fontSize: 11, color: NbColors.tertiary)),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              ScoreRing(
                score: ((durMins / 480) * 100).round().clamp(0, 100),
                size: 138,
                label: formatDuration(durMins),
              ),
              const SizedBox(height: 8),
              Text(
                'Durasi Target: ${formatDurationLong(durMins)} (${(durMins / 90).toStringAsFixed(1)} siklus)',
                style: const TextStyle(
                    fontSize: 12.5, color: NbColors.onSurfaceVariant),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: _timePickerBox(
                      label: 'Target Tidur',
                      icon: Icons.bedtime_outlined,
                      color: NbColors.softPurple,
                      hour: _bedHour,
                      minute: _bedMin,
                      onTap: () async {
                        final t = await showTimePicker(
                          context: context,
                          initialTime:
                              TimeOfDay(hour: _bedHour, minute: _bedMin),
                        );
                        if (t != null) {
                          setState(() {
                            _bedHour = t.hour;
                            _bedMin = t.minute;
                          });
                        }
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _timePickerBox(
                      label: 'Target Bangun',
                      icon: Icons.wb_twilight_rounded,
                      color: NbColors.statusFair,
                      hour: _wakeHour,
                      minute: _wakeMin,
                      onTap: () async {
                        final t = await showTimePicker(
                          context: context,
                          initialTime:
                              TimeOfDay(hour: _wakeHour, minute: _wakeMin),
                        );
                        if (t != null) {
                          setState(() {
                            _wakeHour = t.hour;
                            _wakeMin = t.minute;
                          });
                        }
                      },
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        GlassCard(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Pengingat Wind-Down 45 Menit',
                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
            subtitle: const Text(
                'Notifikasi santai sebelum tidur untuk meredupkan layar.',
                style:
                    TextStyle(fontSize: 12, color: NbColors.onSurfaceVariant)),
            value: _windDown,
            onChanged: (v) => setState(() => _windDown = v),
          ),
        ),
        const SizedBox(height: 10),
        GlassCard(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Jendela Alarm Bangun Cerdas',
                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
            subtitle: const Text(
                'Membangunkan lembut saat fase tidur ringan (20 menit sebelum target).',
                style:
                    TextStyle(fontSize: 12, color: NbColors.onSurfaceVariant)),
            value: _smartWake,
            onChanged: (v) => setState(() => _smartWake = v),
          ),
        ),
        const SizedBox(height: 22),
        FilledButton.icon(
          onPressed: () => setState(() => _page = 4),
          icon: const Icon(Icons.arrow_forward_rounded, size: 18),
          iconAlignment: IconAlignment.end,
          label: const Text('Lanjut: Personalisasi Relaksasi'),
        ),
      ],
    );
  }

  Widget _timePickerBox({
    required String label,
    required IconData icon,
    required Color color,
    required int hour,
    required int minute,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: NbColors.surfaceLow,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: NbColors.glassBorder),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 15, color: color),
                const SizedBox(width: 6),
                Text(label,
                    style: const TextStyle(
                        fontSize: 11.5, color: NbColors.onSurfaceVariant)),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  hhmmFromParts(hour, minute),
                  style: NbTheme.heading(
                    fontSize: 23,
                    fontWeight: FontWeight.w800,
                    color: NbColors.onSurface,
                  ),
                ),
                const SizedBox(width: 4),
                const Text('WIB',
                    style: TextStyle(
                        fontSize: 11, color: NbColors.onSurfaceVariant)),
              ],
            ),
            const SizedBox(height: 4),
            const Text('Ketuk ubah jam',
                style: TextStyle(fontSize: 10.5, color: NbColors.primary)),
          ],
        ),
      ),
    );
  }

  // ---------------- 4. STEP 3: RELAXATION & WAKE MISSION ----------------
  Widget _buildStepFinal() {
    final snd = SoundService.instance;
    return ListView(
      key: const ValueKey('step3'),
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
      children: [
        _stepHeader(3, 'PREFERENSI RELAKSASI', () => setState(() => _page = 3)),
        const SizedBox(height: 14),
        Text(
          'Personalisasi Pengantar Tidur & Bangun Pagi',
          style: NbTheme.heading(
              fontSize: 24, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 6),
        const Text(
          'Sesuaikan suasana suara bumi dan tantangan bangun pagi favorit Anda.',
          style: TextStyle(color: NbColors.onSurfaceVariant, fontSize: 13.5),
        ),
        const SizedBox(height: 18),
        const Text('Audio Pengantar Tidur Favorit',
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
        const SizedBox(height: 10),
        ListenableBuilder(
          listenable: snd,
          builder: (context, _) {
            return Column(
              children: [
                EarthSound.rain,
                EarthSound.ocean,
                EarthSound.lullaby,
              ].map((s) {
                final sel = _favSound == s;
                final playing = snd.playing == s;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: GlassCard(
                    backgroundColor: sel
                        ? NbColors.primary.withValues(alpha: 0.14)
                        : null,
                    borderColor:
                        sel ? NbColors.primary.withValues(alpha: 0.5) : null,
                    onTap: () => setState(() => _favSound = s),
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(12),
                            color: NbColors.surfaceHighest,
                          ),
                          child: const Icon(Icons.forest_rounded,
                              color: NbColors.tertiary, size: 20),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(s.title,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 13.5)),
                              Text(s.subtitle,
                                  style: const TextStyle(
                                      fontSize: 11.5,
                                      color: NbColors.onSurfaceVariant)),
                            ],
                          ),
                        ),
                        IconButton(
                          onPressed: () {
                            setState(() => _favSound = s);
                            snd.toggle(s);
                          },
                          icon: Icon(
                            playing
                                ? Icons.volume_up_rounded
                                : Icons.play_circle_outline_rounded,
                            color: NbColors.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            );
          },
        ),
        const SizedBox(height: 12),
        const Text('Misi Bangun Pagi Anti-Snooze',
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
        const SizedBox(height: 10),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 1.55,
          children: [
            WakeMissionType.math,
            WakeMissionType.memory,
            WakeMissionType.steps,
            WakeMissionType.none,
          ].map((m) {
            final sel = _mission == m;
            final icon = switch (m) {
              WakeMissionType.math => Icons.calculate_outlined,
              WakeMissionType.memory => Icons.grid_view_rounded,
              WakeMissionType.steps => Icons.directions_walk_rounded,
              WakeMissionType.none => Icons.notifications_none_rounded,
            };
            return GlassCard(
              backgroundColor:
                  sel ? NbColors.primary.withValues(alpha: 0.16) : null,
              borderColor:
                  sel ? NbColors.primary.withValues(alpha: 0.6) : null,
              onTap: () => setState(() => _mission = m),
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Icon(icon, color: NbColors.primary, size: 20),
                      Icon(
                        sel
                            ? Icons.check_circle_rounded
                            : Icons.circle_outlined,
                        size: 17,
                        color: sel ? NbColors.primary : NbColors.outlineVariant,
                      ),
                    ],
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(m.title,
                          style: const TextStyle(
                              fontWeight: FontWeight.w700, fontSize: 13)),
                      Text(m.subtitle,
                          style: const TextStyle(
                              fontSize: 11, color: NbColors.onSurfaceVariant)),
                    ],
                  ),
                ],
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 16),
        const Text('Nama Sapaan di Beranda',
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
        const SizedBox(height: 8),
        TextField(
          controller: _nameCtrl,
          decoration: const InputDecoration(
            prefixIcon: Icon(Icons.waving_hand_outlined, size: 19),
            hintText: 'Nama panggilan Anda',
          ),
        ),
        const SizedBox(height: 18),
        GlassCard(
          backgroundColor: NbColors.surfaceHigh.withValues(alpha: 0.75),
          child: Row(
            children: [
              const Icon(Icons.auto_awesome, color: NbColors.tertiary),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Ninabumi siap menjaga jadwal ${hhmmFromParts(_bedHour, _bedMin)} – ${hhmmFromParts(_wakeHour, _wakeMin)} WIB (+100 XP Onboarding!)',
                  style: const TextStyle(fontSize: 12.5),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        FilledButton.icon(
          key: const Key('btn_finish_onboarding'),
          onPressed: _finish,
          icon: const Icon(Icons.check_rounded, size: 18),
          label: const Text('Masuk ke Beranda Ninabumi'),
        ),
      ],
    );
  }
}
