import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../core/sleep_analyzer.dart';
import '../models/sleep_models.dart';
import '../services/app_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import 'auth_screen.dart';
import 'session_detail_screen.dart';

/// Halaman Diary Tidur Harian & Riwayat Jurnal (sesuai desain sleep_diary & riwayat_arsip_jurnal_tidur).
class DiaryScreen extends StatefulWidget {
  final void Function(int)? onNavigate;
  const DiaryScreen({super.key, this.onNavigate});

  @override
  State<DiaryScreen> createState() => _DiaryScreenState();
}

class _DiaryScreenState extends State<DiaryScreen> {
  final c = AppController.instance;
  bool _showHistoryView = false;

  // State Form Jurnal Harian
  int _selectedDayOffset = 0; // 0 = hari ini, -1 = kemarin, dst.
  int _sleepHour = 23;
  int _sleepMin = 0;
  int _wakeHour = 7;
  int _wakeMin = 15;
  int _quality = 4;
  MorningMood _mood = MorningMood.energetic;
  double _energy = 80;
  int _awakenings = 1;
  final List<String> _selectedTags = ['Suhu kamar dingin'];
  final _noteCtrl = TextEditingController();
  final _searchCtrl = TextEditingController();
  MorningMood? _filterMood;
  bool _saving = false;

  static const _causeTags = [
    '💧 Minum air',
    '❄️ Suhu kamar dingin',
    '💭 Mimpi hidup',
    '🔊 Suara bising',
    '🌧️ Audio Hujan Rintik',
    '📖 Membaca Buku',
  ];

  @override
  void dispose() {
    _noteCtrl.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  DateTime get _selectedDate {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day)
        .add(Duration(days: _selectedDayOffset));
  }

  int get _calculatedMinutes {
    final s = DateTime(2026, 1, 1, _sleepHour, _sleepMin);
    final w = DateTime(2026, 1, 1, _wakeHour, _wakeMin);
    return SleepAnalyzer.calculateCrossMidnightDurationMinutes(s, w);
  }

  Future<void> _saveDiary() async {
    if (c.isGuest) {
      await showGuestUpgradeDialog(
        context,
        featureName: 'Simpan Jurnal Tidur Pribadi',
        onOpenAuth: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const AuthScreen()),
        ),
      );
      return;
    }
    setState(() => _saving = true);
    try {
      final wakeDate = _selectedDate;
      // Jika jam tidur >= 12:00 siang dan jam bangun < jam tidur -> mulai tidur kemarin malam
      final crossMidnight = _wakeHour * 60 + _wakeMin <=
          _sleepHour * 60 + _sleepMin;
      final sleepDate = crossMidnight
          ? wakeDate.subtract(const Duration(days: 1))
          : wakeDate;

      final sleepDt = DateTime(
        sleepDate.year,
        sleepDate.month,
        sleepDate.day,
        _sleepHour,
        _sleepMin,
      );
      final wakeDt = DateTime(
        wakeDate.year,
        wakeDate.month,
        wakeDate.day,
        _wakeHour,
        _wakeMin,
      );

      final saved = await c.saveManualDiaryEntry(
        sleepTime: sleepDt,
        wakeTime: wakeDt,
        qualityRating: _quality,
        mood: _mood,
        energyLevel: _energy.round(),
        awakenings: _awakenings,
        tags: List.of(_selectedTags),
        note: _noteCtrl.text,
      );
      _noteCtrl.clear();
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) =>
              SessionDetailScreen(session: saved, showSavedBanner: true),
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return NightSkyBackground(
      child: SafeArea(
        child: ListenableBuilder(
          listenable: c,
          builder: (context, _) {
            return Column(
              children: [
                NinabumiTopBar(
                  sectionTitle: 'Diary',
                  onAvatarTap: () => widget.onNavigate?.call(4),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: _modeTab(
                          selected: !_showHistoryView,
                          label: 'Catat Jurnal Pagi',
                          icon: Icons.edit_note_rounded,
                          onTap: () => setState(() => _showHistoryView = false),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _modeTab(
                          selected: _showHistoryView,
                          label: 'Riwayat (${c.completed.length})',
                          icon: Icons.history_edu_rounded,
                          onTap: () => setState(() => _showHistoryView = true),
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: _showHistoryView
                      ? _buildHistoryArchive()
                      : _buildDiaryForm(),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _modeTab({
    required bool selected,
    required String label,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 12),
        decoration: BoxDecoration(
          color: selected ? NbColors.primary : NbColors.surfaceContainer,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: NbColors.glassBorder),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 16,
              color: selected ? NbColors.onPrimary : NbColors.onSurfaceVariant,
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                overflow: TextOverflow.ellipsis,
                style: NbTheme.heading(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: selected ? NbColors.onPrimary : NbColors.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ---------------- FORM CATAT JURNAL TIDUR HARIAN ----------------
  Widget _buildDiaryForm() {
    final mins = _calculatedMinutes;
    final targetPct =
        ((mins / c.profile.targetDurationMinutes) * 100).round();
    final qualityLabels = [
      'Kurang Nyenyak',
      'Tidur Dangkal',
      'Cukup Baik',
      'Sangat Nyenyak',
      'Restoratif Sempurna',
    ];

    return ListView(
      key: const Key('list_diary_form'),
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 96),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'REFLEKSI PAGI',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: NbColors.primary,
                      letterSpacing: 0.6,
                    ),
                  ),
                  Text(
                    'Jurnal Tidur Harian',
                    overflow: TextOverflow.ellipsis,
                    style: NbTheme.heading(
                      fontSize: 23,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
              decoration: BoxDecoration(
                color: NbColors.surfaceHigh,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Row(
                children: [
                  const Icon(Icons.calendar_today_rounded,
                      size: 13, color: NbColors.statusFair),
                  const SizedBox(width: 6),
                  Text(
                    formatShortDate(_selectedDate),
                    style: const TextStyle(fontSize: 12),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),

        // 7-Day Selector Strip
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: List.generate(7, (idx) {
            final offset = idx - 6; // -6 .. 0
            final d = DateTime.now().add(Duration(days: offset));
            final selected = offset == _selectedDayOffset;
            return GestureDetector(
              onTap: () => setState(() => _selectedDayOffset = offset),
              child: Container(
                width: 44,
                padding: const EdgeInsets.symmetric(vertical: 9),
                decoration: BoxDecoration(
                  color: selected ? NbColors.primary : NbColors.surfaceLow,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: NbColors.glassBorder),
                ),
                child: Column(
                  children: [
                    Text(
                      shortDayName(d.weekday),
                      style: TextStyle(
                        fontSize: 10.5,
                        color: selected
                            ? NbColors.onPrimary
                            : NbColors.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${d.day}',
                      style: NbTheme.heading(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color:
                            selected ? NbColors.onPrimary : NbColors.onSurface,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),
        ),
        const SizedBox(height: 16),

        // 1. Durasi Tidur Card
        GlassCard(
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Durasi Tidur',
                    style: NbTheme.heading(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: NbColors.tertiary.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      'Target $targetPct%',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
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
                    child: _timeBox(
                      label: 'Mulai Tidur',
                      sub: 'Kemarin',
                      icon: Icons.bedtime_outlined,
                      hour: _sleepHour,
                      minute: _sleepMin,
                      onPick: () async {
                        final t = await showTimePicker(
                          context: context,
                          initialTime:
                              TimeOfDay(hour: _sleepHour, minute: _sleepMin),
                        );
                        if (t != null) {
                          setState(() {
                            _sleepHour = t.hour;
                            _sleepMin = t.minute;
                          });
                        }
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _timeBox(
                      label: 'Bangun Pagi',
                      sub: 'Pagi Ini',
                      icon: Icons.wb_sunny_outlined,
                      hour: _wakeHour,
                      minute: _wakeMin,
                      onPick: () async {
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
              const SizedBox(height: 12),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                decoration: BoxDecoration(
                  color: NbColors.surfaceLow,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.timelapse_rounded,
                            size: 16, color: NbColors.primary),
                        SizedBox(width: 8),
                        Text('Total Terlelap',
                            style: TextStyle(
                                fontSize: 12.5,
                                color: NbColors.onSurfaceVariant)),
                      ],
                    ),
                    Flexible(
                      child: Text(
                        formatDurationLong(mins),
                        key: const Key('txt_diary_duration'),
                        textAlign: TextAlign.end,
                        overflow: TextOverflow.ellipsis,
                        style: NbTheme.heading(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: NbColors.onSurface,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // 2. Kualitas Tidur (1-5 Stars)
        GlassCard(
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Kualitas Tidur',
                    style: NbTheme.heading(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Flexible(
                    child: Text(
                      '${qualityLabels[_quality - 1]} ($_quality/5)',
                      textAlign: TextAlign.end,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        color: NbColors.warmCream,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: List.generate(5, (i) {
                  final val = i + 1;
                  final active = val <= _quality;
                  return IconButton(
                    onPressed: () => setState(() => _quality = val),
                    icon: Icon(
                      active ? Icons.star_rounded : Icons.star_outline_rounded,
                      size: 34,
                      color: active
                          ? NbColors.statusFair
                          : NbColors.outlineVariant,
                    ),
                  );
                }),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // 3. Mood Pagi Ini
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Mood Pagi Ini',
              style: NbTheme.heading(
                fontSize: 15.5,
                fontWeight: FontWeight.w700,
              ),
            ),
            const Text('Pilih satu',
                style:
                    TextStyle(fontSize: 11.5, color: NbColors.onSurfaceVariant)),
          ],
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: MorningMood.values.map((m) {
            final sel = _mood == m;
            final width = m == MorningMood.anxious
                ? MediaQuery.of(context).size.width - 40
                : (MediaQuery.of(context).size.width - 50) / 2;
            return SizedBox(
              width: width,
              child: GlassCard(
                backgroundColor:
                    sel ? NbColors.primary.withValues(alpha: 0.18) : null,
                borderColor:
                    sel ? NbColors.primary.withValues(alpha: 0.6) : null,
                onTap: () => setState(() => _mood = m),
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                child: Row(
                  children: [
                    Text(m.emoji, style: const TextStyle(fontSize: 20)),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            m.title,
                            style: const TextStyle(
                                fontSize: 13, fontWeight: FontWeight.w700),
                          ),
                          Text(
                            m.subtitle,
                            style: const TextStyle(
                                fontSize: 11, color: NbColors.onSurfaceVariant),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 14),

        // 4. Tingkat Energi Slider
        GlassCard(
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        const Icon(Icons.bolt_rounded,
                            size: 18, color: NbColors.tertiary),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            'Tingkat Energi',
                            overflow: TextOverflow.ellipsis,
                            style: NbTheme.heading(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      '${_energy.round()}% (${_energy >= 70 ? 'Siap beraktivitas' : _energy >= 40 ? 'Optimal' : 'Lesu'})',
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: NbColors.primary,
                      ),
                    ),
                  ),
                ],
              ),
              Slider(
                value: _energy,
                min: 0,
                max: 100,
                divisions: 20,
                onChanged: (v) => setState(() => _energy = v),
              ),
              const Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: Text('Lesu (0%)',
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 10.5, color: NbColors.onSurfaceVariant)),
                  ),
                  Flexible(
                    child: Text('Optimal (50%)',
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 10.5, color: NbColors.onSurfaceVariant)),
                  ),
                  Flexible(
                    child: Text('Penuh Daya (100%)',
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 10.5, color: NbColors.onSurfaceVariant)),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // 5. Terbangun di Malam Hari
        GlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Terbangun di Malam Hari',
                          style: NbTheme.heading(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const Text(
                          'Frekuensi jeda tidur',
                          style: TextStyle(
                              fontSize: 11.5, color: NbColors.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                  IconButton.filledTonal(
                    onPressed: _awakenings > 0
                        ? () => setState(() => _awakenings--)
                        : null,
                    icon: const Icon(Icons.remove, size: 18),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Text(
                      '${_awakenings}x',
                      style: NbTheme.heading(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  IconButton.filledTonal(
                    onPressed: () => setState(() => _awakenings++),
                    icon: const Icon(Icons.add, size: 18),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              const Text('Faktor & suasana:',
                  style: TextStyle(
                      fontSize: 11.5, color: NbColors.onSurfaceVariant)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _causeTags.map((tag) {
                  final clean = tag.substring(tag.indexOf(' ') + 1);
                  final sel = _selectedTags.contains(clean);
                  return FilterChip(
                    label: Text(tag, style: const TextStyle(fontSize: 11.5)),
                    selected: sel,
                    onSelected: (v) {
                      setState(() {
                        if (v) {
                          _selectedTags.add(clean);
                        } else {
                          _selectedTags.remove(clean);
                        }
                      });
                    },
                  );
                }).toList(),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // 6. Catatan Malam
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                'Catatan Malam',
                overflow: TextOverflow.ellipsis,
                style: NbTheme.heading(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(width: 8),
            const Flexible(
              child: Text('Tersimpan privat',
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 11, color: NbColors.onSurfaceVariant)),
            ),
          ],
        ),
        const SizedBox(height: 8),
        TextField(
          key: const Key('input_diary_note'),
          controller: _noteCtrl,
          maxLines: 3,
          decoration: const InputDecoration(
            hintText:
                'Contoh: Membaca buku 15 menit sebelum tidur, mendengarkan hujan hutan pinus...',
          ),
        ),
        const SizedBox(height: 18),

        // Simpan Button
        Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            gradient: const LinearGradient(
              colors: [NbColors.primary, NbColors.tertiary],
            ),
          ),
          child: FilledButton.icon(
            key: const Key('btn_save_diary'),
            style: FilledButton.styleFrom(
              backgroundColor: Colors.transparent,
              shadowColor: Colors.transparent,
            ),
            onPressed: _saving ? null : _saveDiary,
            icon: const Icon(Icons.check_circle_outline_rounded),
            label: Text(_saving
                ? 'Menyimpan...'
                : 'Simpan Jurnal Tidur   (+20 XP)'),
          ),
        ),
      ],
    );
  }

  Widget _timeBox({
    required String label,
    required String sub,
    required IconData icon,
    required int hour,
    required int minute,
    required VoidCallback onPick,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: NbColors.surfaceLow,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: NbColors.glassBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 14, color: NbColors.onSurfaceVariant),
              const SizedBox(width: 5),
              Expanded(
                child: Text(label,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 11.5, color: NbColors.onSurfaceVariant)),
              ),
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
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(sub,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 10.5, color: NbColors.onSurfaceVariant)),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            height: 30,
            child: OutlinedButton(
              onPressed: onPick,
              style: OutlinedButton.styleFrom(
                padding: EdgeInsets.zero,
                minimumSize: const Size(0, 30),
              ),
              child: const Text('Ubah Jam', style: TextStyle(fontSize: 11.5)),
            ),
          ),
        ],
      ),
    );
  }

  // ---------------- RIWAYAT & ARSIP JURNAL TIDUR ----------------
  Widget _buildHistoryArchive() {
    final query = _searchCtrl.text.trim().toLowerCase();
    final filtered = c.completed.where((s) {
      if (_filterMood != null && s.mood != _filterMood) return false;
      if (query.isEmpty) return true;
      final noteMatch = (s.note ?? '').toLowerCase().contains(query);
      final tagMatch =
          s.tags.any((t) => t.toLowerCase().contains(query));
      final dateMatch = formatDate(s.start).toLowerCase().contains(query);
      return noteMatch || tagMatch || dateMatch;
    }).toList();

    return ListView(
      key: const Key('list_diary_form'),
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 96),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'ARSIP & ANALISIS',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: NbColors.primary,
                  ),
                ),
                Text(
                  'Riwayat Jurnal',
                  style: NbTheme.heading(
                    fontSize: 23,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, 38),
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              ),
              onPressed: () => setState(() => _showHistoryView = false),
              icon: const Icon(Icons.add_circle_outline_rounded, size: 16),
              label: const Text('+ Catat', style: TextStyle(fontSize: 12.5)),
            ),
          ],
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _searchCtrl,
          onChanged: (_) => setState(() {}),
          decoration: const InputDecoration(
            prefixIcon: Icon(Icons.search_rounded, size: 20),
            hintText: 'Cari catatan, tag relaksasi, atau tanggal...',
          ),
        ),
        const SizedBox(height: 10),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              ChoiceChip(
                label: const Text('✨ Semua Mood'),
                selected: _filterMood == null,
                onSelected: (_) => setState(() => _filterMood = null),
              ),
              const SizedBox(width: 8),
              ...MorningMood.values.map((m) => Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text('${m.emoji} ${m.title}'),
                      selected: _filterMood == m,
                      onSelected: (_) => setState(() => _filterMood = m),
                    ),
                  )),
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (filtered.isEmpty)
          GlassCard(
            child: Column(
              children: [
                const Icon(Icons.menu_book_outlined,
                    size: 38, color: NbColors.onSurfaceVariant),
                const SizedBox(height: 8),
                const Text('Belum ada catatan tidur yang cocok.'),
                const SizedBox(height: 12),
                OutlinedButton(
                  onPressed: () => c.generateDemo(),
                  child: const Text('Muat 7 Malam Contoh'),
                ),
              ],
            ),
          )
        else
          ...filtered.map((s) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: FutureBuilder<SleepReport>(
                  future: c.reportFor(s),
                  builder: (context, snap) {
                    final r = snap.data;
                    final score = r?.score ?? 80;
                    final scColor = NbColors.score(score);
                    return GlassCard(
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                            builder: (_) => SessionDetailScreen(session: s)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    formatDate(s.start),
                                    style: NbTheme.heading(
                                      fontSize: 14.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  Text(
                                    'Bangun pukul ${hhmm(s.end ?? s.start)} WIB',
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      color: NbColors.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 5),
                                decoration: BoxDecoration(
                                  color: scColor.withValues(alpha: 0.16),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  '★ $score ${r?.shortScoreLabel ?? ''}',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: scColor,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.all(11),
                            decoration: BoxDecoration(
                              color: NbColors.surfaceLow,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  '🌙 ${hhmm(s.start)} → ${hhmm(s.end ?? s.start)}',
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w600),
                                ),
                                Text(
                                  formatDuration(
                                      r?.totalSleepMinutes ?? s.durationMinutes),
                                  style: NbTheme.heading(
                                    fontWeight: FontWeight.w800,
                                    color: NbColors.tertiary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (s.mood != null || s.qualityRating != null) ...[
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                if (s.mood != null)
                                  Text(
                                    '${s.mood!.emoji} ${s.mood!.title}',
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                if (s.qualityRating != null) ...[
                                  const SizedBox(width: 12),
                                  Text(
                                    '★ ${s.qualityRating}/5',
                                    style: const TextStyle(
                                        fontSize: 12,
                                        color: NbColors.statusFair),
                                  ),
                                ],
                                const Spacer(),
                                Text(
                                  '${r?.awakenings ?? s.manualAwakenings ?? 0}x Terbangun',
                                  style: const TextStyle(
                                      fontSize: 11.5,
                                      color: NbColors.onSurfaceVariant),
                                ),
                              ],
                            ),
                          ],
                          if (s.tags.isNotEmpty) ...[
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: s.tags
                                  .map((t) => Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 8, vertical: 3),
                                        decoration: BoxDecoration(
                                          color: NbColors.surfaceHighest,
                                          borderRadius:
                                              BorderRadius.circular(8),
                                        ),
                                        child: Text(
                                          t,
                                          style: const TextStyle(
                                              fontSize: 10.5,
                                              color: NbColors.onSurfaceVariant),
                                        ),
                                      ))
                                  .toList(),
                            ),
                          ],
                          if (s.note != null) ...[
                            const SizedBox(height: 8),
                            Text(
                              '"${s.note}"',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12,
                                fontStyle: FontStyle.italic,
                                color: NbColors.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ],
                      ),
                    );
                  },
                ),
              )),
        const SizedBox(height: 8),
        GlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Ekspor Jurnal Tidur (CSV)',
                style: NbTheme.heading(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Unduh atau bagikan seluruh rekaman riwayat tidur untuk arsip pribadi secara offline.',
                style:
                    TextStyle(fontSize: 12, color: NbColors.onSurfaceVariant),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () async {
                    final file = await c.exportCsv();
                    await SharePlus.instance.share(
                      ShareParams(
                        files: [XFile(file.path)],
                        text: 'Arsip Jurnal Tidur Ninabumi',
                      ),
                    );
                  },
                  icon: const Icon(Icons.download_rounded, size: 18),
                  label: const Text('Ekspor & Bagikan CSV'),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
