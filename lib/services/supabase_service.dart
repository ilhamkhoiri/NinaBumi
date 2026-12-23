import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/supabase_config.dart';
import '../core/sleep_analyzer.dart';
import '../models/sleep_models.dart';

/// Service autentikasi Email (dengan verifikasi Gmail), Mode Tamu, dan
/// sinkronisasi database PostgreSQL Supabase per akun pengguna.
class SupabaseService {
  SupabaseService._();
  static final SupabaseService instance = SupabaseService._();

  static const _guestKey = 'ninabumi_is_guest';
  bool _initialized = false;

  bool get isReady => _initialized;

  SupabaseClient? get _client =>
      _initialized ? Supabase.instance.client : null;

  User? get currentUser => _client?.auth.currentUser;
  bool get isLoggedIn => currentUser != null;

  Stream<AuthState>? get authStateChanges => _client?.auth.onAuthStateChange;

  /// Inisialisasi Supabase secara aman. Jika URL/Key masih placeholder,
  /// aplikasi tetap berjalan normal (Mode Tamu / Lokal) tanpa crash.
  Future<void> init() async {
    if (_initialized) return;
    if (!SupabaseConfig.isConfigured) {
      debugPrint(
        'SupabaseConfig belum diisi. Jalankan dalam mode offline/tamu hingga URL & Key diisi.',
      );
      return;
    }
    try {
      await Supabase.initialize(
        url: SupabaseConfig.url,
        publishableKey: SupabaseConfig.anonKey,
      );
      _initialized = true;
    } catch (e) {
      debugPrint('Supabase init gagal: $e');
    }
  }

  // ---------------- Mode Tamu (SharedPreferences) ----------------

  Future<bool> isGuestMode() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(_guestKey) ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> enterGuestMode() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_guestKey, true);
    } catch (_) {}
  }

  Future<void> clearGuestMode() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_guestKey, false);
    } catch (_) {}
  }

  // ---------------- Autentikasi Email & Verifikasi ----------------

  Future<({bool ok, bool needsEmailVerification, String message})>
      signUpWithEmail({
    required String email,
    required String password,
    required String fullName,
  }) async {
    final c = _client;
    if (c == null) {
      return (
        ok: false,
        needsEmailVerification: false,
        message:
            'Koneksi Supabase belum dikonfigurasi. Isi SUPABASE_URL & SUPABASE_ANON_KEY di lib/config/supabase_config.dart terlebih dahulu.',
      );
    }
    try {
      final res = await c.auth.signUp(
        email: email.trim(),
        password: password,
        emailRedirectTo: SupabaseConfig.redirectUrl,
        data: {'full_name': fullName.trim()},
      );
      // Jika Confirm Email ON di Supabase, session == null sampai user klik link di Gmail
      final needsVerify = res.session == null;
      if (!needsVerify) {
        await clearGuestMode();
      }
      return (
        ok: true,
        needsEmailVerification: needsVerify,
        message: needsVerify
            ? 'Tautan verifikasi telah dikirim otomatis ke ${email.trim()}. Buka Gmail Anda dan klik link verifikasi, lalu masuk kembali.'
            : 'Akun berhasil dibuat dan langsung terhubung!',
      );
    } on AuthException catch (e) {
      return (
        ok: false,
        needsEmailVerification: false,
        message: e.message,
      );
    } catch (e) {
      return (
        ok: false,
        needsEmailVerification: false,
        message: 'Gagal mendaftar: $e',
      );
    }
  }

  Future<({bool ok, String message})> signInWithEmail({
    required String email,
    required String password,
  }) async {
    final c = _client;
    if (c == null) {
      return (
        ok: false,
        message:
            'Koneksi Supabase belum dikonfigurasi. Isi URL & Publishable Key di lib/config/supabase_config.dart.',
      );
    }
    try {
      await c.auth.signInWithPassword(
        email: email.trim(),
        password: password,
      );
      await clearGuestMode();
      return (ok: true, message: 'Berhasil masuk ke akun Ninabumi.');
    } on AuthException catch (e) {
      final msg = e.message.toLowerCase().contains('email not confirmed')
          ? 'Email belum diverifikasi. Silakan buka Gmail Anda dan klik tautan verifikasi dari Ninabumi.'
          : e.message;
      return (ok: false, message: msg);
    } catch (e) {
      return (ok: false, message: 'Gagal masuk: $e');
    }
  }

  Future<void> signOut() async {
    try {
      await _client?.auth.signOut();
    } catch (_) {}
    await clearGuestMode();
  }

  // ---------------- Sinkronisasi Cloud Database (Per User) ----------------

  Future<void> syncProfile(UserProfile profile) async {
    final c = _client;
    final user = currentUser;
    if (c == null || user == null) return;
    try {
      await c.from('profiles').upsert({
        'id': user.id,
        'full_name': profile.name,
        'email': user.email ?? profile.email,
        'bedtime_hour': profile.bedtimeHour,
        'bedtime_minute': profile.bedtimeMinute,
        'wake_hour': profile.wakeHour,
        'wake_minute': profile.wakeMinute,
        'target_duration_minutes': profile.targetDurationMinutes,
        'user_category': profile.userCategory,
        'favorite_sound': profile.favoriteSound,
        'total_xp': profile.totalXp,
        'current_streak': profile.currentStreak,
        'longest_streak': profile.longestStreak,
        'updated_at': DateTime.now().toIso8601String(),
      });
    } catch (e) {
      debugPrint('Supabase syncProfile error: $e');
    }
  }

  Future<UserProfile?> fetchProfile(UserProfile fallback) async {
    final c = _client;
    final user = currentUser;
    if (c == null || user == null) return null;
    try {
      final row = await c
          .from('profiles')
          .select()
          .eq('id', user.id)
          .maybeSingle();
      if (row == null) {
        return fallback.copyWith(
          name: (user.userMetadata?['full_name'] as String?) ?? fallback.name,
          email: user.email ?? fallback.email,
          isGuest: false,
          onboardingCompleted: true,
        );
      }
      return fallback.copyWith(
        name: (row['full_name'] as String?) ?? fallback.name,
        email: (row['email'] as String?) ?? user.email ?? fallback.email,
        isGuest: false,
        onboardingCompleted: true,
        bedtimeHour: (row['bedtime_hour'] as int?) ?? fallback.bedtimeHour,
        bedtimeMinute:
            (row['bedtime_minute'] as int?) ?? fallback.bedtimeMinute,
        wakeHour: (row['wake_hour'] as int?) ?? fallback.wakeHour,
        wakeMinute: (row['wake_minute'] as int?) ?? fallback.wakeMinute,
        targetDurationMinutes: (row['target_duration_minutes'] as int?) ??
            fallback.targetDurationMinutes,
        userCategory:
            (row['user_category'] as String?) ?? fallback.userCategory,
        favoriteSound:
            (row['favorite_sound'] as String?) ?? fallback.favoriteSound,
        totalXp: (row['total_xp'] as int?) ?? fallback.totalXp,
        currentStreak:
            (row['current_streak'] as int?) ?? fallback.currentStreak,
        longestStreak:
            (row['longest_streak'] as int?) ?? fallback.longestStreak,
      );
    } catch (e) {
      debugPrint('Supabase fetchProfile error: $e');
      return null;
    }
  }

  Future<void> upsertSleepSession(
      SleepSession session, SleepReport report) async {
    final c = _client;
    final user = currentUser;
    if (c == null || user == null || session.isActive || session.isDemo) return;
    try {
      await c.from('sleep_sessions').upsert({
        'id': session.id,
        'user_id': user.id,
        'source_device': session.sourceDevice,
        'start_time': session.start.toIso8601String(),
        'end_time': (session.end ?? DateTime.now()).toIso8601String(),
        'deep_minutes': report.deepMinutes,
        'rem_minutes': report.remMinutes,
        'light_minutes': report.lightMinutes,
        'awake_minutes': report.awakeMinutes,
        'sleep_efficiency': report.efficiency,
        'sleep_latency_minutes': report.sleepLatencyMinutes,
        'cycles_count': report.estimatedCycles,
        'score': report.score,
        'quality_rating': session.qualityRating,
        'mood': session.mood?.name,
        'energy_level': session.energyLevel,
        'awakenings': report.awakenings,
        'smart_wake_triggered': session.smartWakeTriggered,
        'service_restarts': session.serviceRestarts,
        'note': session.note,
        'tags': session.tags,
      });

      // Simpan blok tahapan tidur ke sleep_stages baik dari Smartwatch maupun
      // hasil aktigrafi Sensor HP (bukan Jurnal Manual murni) agar riwayat
      // hipnogram tetap utuh saat akun dibuka di perangkat lain.
      final stagesToStore = session.syncedStages.isNotEmpty
          ? session.syncedStages
          : (!session.isManualEntry && report.hasBiometricStages
              ? report.segments
                  .map((seg) => SyncedStageBlock(
                        stage: seg.stage,
                        startTime:
                            report.start.add(Duration(minutes: seg.startMinute)),
                        endTime:
                            report.start.add(Duration(minutes: seg.endMinute)),
                      ))
                  .toList()
              : const <SyncedStageBlock>[]);

      if (stagesToStore.isNotEmpty) {
        await c.from('sleep_stages').delete().eq('session_id', session.id);
        final rows = stagesToStore
            .map((st) => {
                  'session_id': session.id,
                  'user_id': user.id,
                  'stage': st.stage.name,
                  'start_time': st.startTime.toIso8601String(),
                  'end_time': st.endTime.toIso8601String(),
                })
            .toList();
        await c.from('sleep_stages').insert(rows);
      }
    } catch (e) {
      debugPrint('Supabase upsertSleepSession error: $e');
    }
  }

  Future<List<SleepSession>> fetchUserSleepSessions() async {
    final c = _client;
    final user = currentUser;
    if (c == null || user == null) return [];
    try {
      final rows = await c
          .from('sleep_sessions')
          .select('*, sleep_stages(*)')
          .eq('user_id', user.id)
          .order('start_time', ascending: false);

      return (rows as List).map((raw) {
        final j = Map<String, dynamic>.from(raw as Map);
        final rawStages = (j['sleep_stages'] as List?) ?? [];
        final stages = rawStages.map((s) {
          final m = Map<String, dynamic>.from(s as Map);
          return SyncedStageBlock(
            stage: SyncedStageBlock.parseStage((m['stage'] as String?) ?? 'light'),
            startTime: DateTime.parse(m['start_time'] as String).toLocal(),
            endTime: DateTime.parse(m['end_time'] as String).toLocal(),
          );
        }).toList()
          ..sort((a, b) => a.startTime.compareTo(b.startTime));

        MorningMood? parsedMood;
        final moodName = j['mood'] as String?;
        if (moodName != null) {
          for (final m in MorningMood.values) {
            if (m.name == moodName) parsedMood = m;
          }
        }

        return SleepSession(
          id: j['id'] as String,
          start: DateTime.parse(j['start_time'] as String).toLocal(),
          end: DateTime.parse(j['end_time'] as String).toLocal(),
          sourceDevice: (j['source_device'] as String?) ?? 'Supabase Cloud',
          syncedStages: stages,
          qualityRating: j['quality_rating'] as int?,
          mood: parsedMood,
          moodRating: j['quality_rating'] as int?,
          energyLevel: j['energy_level'] as int?,
          manualAwakenings: j['awakenings'] as int?,
          smartWakeTriggered: (j['smart_wake_triggered'] as bool?) ?? false,
          serviceRestarts: (j['service_restarts'] as int?) ?? 0,
          note: j['note'] as String?,
          tags: (j['tags'] as List?)?.map((e) => e.toString()).toList() ?? [],
          isManualEntry: stages.isEmpty &&
              ((j['source_device'] as String?) ?? '')
                  .toLowerCase()
                  .contains('manual'),
        );
      }).toList();
    } catch (e) {
      debugPrint('Supabase fetchUserSleepSessions error: $e');
      return [];
    }
  }

  Future<void> deleteSleepSession(String id) async {
    final c = _client;
    if (c == null || currentUser == null) return;
    try {
      await c.from('sleep_sessions').delete().eq('id', id);
    } catch (e) {
      debugPrint('Supabase deleteSleepSession error: $e');
    }
  }
}
