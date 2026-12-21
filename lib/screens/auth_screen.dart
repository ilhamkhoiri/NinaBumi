import 'package:flutter/material.dart';

import '../config/supabase_config.dart';
import '../services/app_controller.dart';
import '../services/supabase_service.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';

/// Layar Awal Autentikasi Ninabumi:
/// - Daftar Akun Baru via Email/Gmail (otomatis kirim tautan verifikasi Supabase)
/// - Masuk ke Akun Terverifikasi
/// - Akses Mode Tamu (tanpa email, fitur terbatas)
class AuthScreen extends StatefulWidget {
  final bool startInSignUp;
  final VoidCallback? onAuthenticated;

  const AuthScreen({
    super.key,
    this.startInSignUp = true,
    this.onAuthenticated,
  });

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  late bool _isSignUp;
  bool _obscurePassword = true;
  bool _loading = false;
  String? _errorMsg;

  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _isSignUp = widget.startInSignUp;
    AppController.instance.addListener(_onControllerAuthChange);
  }

  void _onControllerAuthChange() {
    if (!mounted) return;
    if (AppController.instance.isAuthenticated) {
      widget.onAuthenticated?.call();
      if (Navigator.of(context).canPop()) {
        Navigator.of(context).pop(true);
      }
    }
  }

  @override
  void dispose() {
    AppController.instance.removeListener(_onControllerAuthChange);
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final name = _nameCtrl.text.trim();
    final email = _emailCtrl.text.trim();
    final pass = _passCtrl.text;

    if (_isSignUp && name.isEmpty) {
      setState(() => _errorMsg = 'Masukkan nama panggilan Anda.');
      return;
    }
    if (email.isEmpty || !email.contains('@')) {
      setState(() => _errorMsg = 'Masukkan alamat email/Gmail yang valid.');
      return;
    }
    if (pass.length < 6) {
      setState(() => _errorMsg = 'Kata sandi minimal 6 karakter.');
      return;
    }

    setState(() {
      _loading = true;
      _errorMsg = null;
    });

    try {
      if (_isSignUp) {
        final res = await SupabaseService.instance.signUpWithEmail(
          email: email,
          password: pass,
          fullName: name,
        );
        if (!mounted) return;
        if (!res.ok) {
          setState(() => _errorMsg = res.message);
          return;
        }
        if (res.needsEmailVerification) {
          await showDialog<void>(
            context: context,
            builder: (ctx) => AlertDialog(
              backgroundColor: NbColors.surfaceContainer,
              title: const Row(
                children: [
                  Icon(Icons.mark_email_read_outlined,
                      color: NbColors.tertiary),
                  SizedBox(width: 10),
                  Expanded(child: Text('Verifikasi Email Dikirim')),
                ],
              ),
              content: Text(
                res.message,
                style: const TextStyle(fontSize: 13.5, height: 1.45),
              ),
              actions: [
                FilledButton(
                  onPressed: () {
                    Navigator.pop(ctx);
                    setState(() => _isSignUp = false);
                  },
                  child: const Text('Saya Sudah Klik Link -> Masuk'),
                ),
              ],
            ),
          );
        } else {
          await AppController.instance.syncFromCloud();
          widget.onAuthenticated?.call();
          if (mounted && Navigator.of(context).canPop()) {
            Navigator.of(context).pop(true);
          }
        }
      } else {
        final res = await SupabaseService.instance.signInWithEmail(
          email: email,
          password: pass,
        );
        if (!mounted) return;
        if (!res.ok) {
          setState(() => _errorMsg = res.message);
          return;
        }
        await AppController.instance.syncFromCloud();
        widget.onAuthenticated?.call();
        if (mounted && Navigator.of(context).canPop()) {
          Navigator.of(context).pop(true);
        }
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _enterGuest() async {
    setState(() => _loading = true);
    try {
      await AppController.instance.enterGuestMode();
      widget.onAuthenticated?.call();
      if (mounted && Navigator.of(context).canPop()) {
        Navigator.of(context).pop(true);
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final canPop = Navigator.of(context).canPop();
    return Scaffold(
      body: NightSkyBackground(
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 32),
            children: [
              if (canPop)
                Align(
                  alignment: Alignment.centerLeft,
                  child: IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.arrow_back_rounded),
                  ),
                ),
              const SizedBox(height: 6),
              // Logo & Branding
              Center(
                child: Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        NbColors.warmCream,
                        NbColors.primary,
                        NbColors.tertiary,
                      ],
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: NbColors.primary.withValues(alpha: 0.30),
                        blurRadius: 30,
                        spreadRadius: 2,
                      ),
                    ],
                  ),
                  child: const Icon(
                    Icons.nights_stay_rounded,
                    color: NbColors.onPrimary,
                    size: 36,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                _isSignUp ? 'Buat Akun Ninabumi' : 'Selamat Datang Kembali',
                textAlign: TextAlign.center,
                style: NbTheme.heading(
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  color: NbColors.warmCream,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                _isSignUp
                    ? 'Sinkronkan data tidur Smartwatch (REM/Deep) & simpan riwayat pribadi Anda secara aman di cloud.'
                    : 'Masuk dengan email terverifikasi untuk mengakses data tidur & sinkronisasi smartwatch Anda.',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 13,
                  color: NbColors.onSurfaceVariant,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 20),

              if (!SupabaseConfig.isConfigured) ...[
                GlassCard(
                  borderColor: NbColors.statusFair.withValues(alpha: 0.5),
                  padding: const EdgeInsets.all(13),
                  child: const Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.info_outline_rounded,
                          size: 18, color: NbColors.statusFair),
                      SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Info Developer: URL & Publishable Key Supabase belum diisi di lib/config/supabase_config.dart. Anda tetap dapat mencoba aplikasi dengan Mode Tamu di bawah.',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: NbColors.warmCream,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
              ],

              // Form Card
              GlassCard(
                elevatedGlow: true,
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Segmented Switcher Daftar / Masuk
                    Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: NbColors.surfaceLow,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: GestureDetector(
                              key: const Key('tab_auth_signup'),
                              onTap: () => setState(() {
                                _isSignUp = true;
                                _errorMsg = null;
                              }),
                              child: Container(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 10),
                                decoration: BoxDecoration(
                                  color: _isSignUp
                                      ? NbColors.primary
                                      : Colors.transparent,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Center(
                                  child: Text(
                                    'Daftar Akun',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: _isSignUp
                                          ? NbColors.onPrimary
                                          : NbColors.onSurfaceVariant,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          Expanded(
                            child: GestureDetector(
                              key: const Key('tab_auth_login'),
                              onTap: () => setState(() {
                                _isSignUp = false;
                                _errorMsg = null;
                              }),
                              child: Container(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 10),
                                decoration: BoxDecoration(
                                  color: !_isSignUp
                                      ? NbColors.primary
                                      : Colors.transparent,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Center(
                                  child: Text(
                                    'Masuk',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: !_isSignUp
                                          ? NbColors.onPrimary
                                          : NbColors.onSurfaceVariant,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),

                    if (_isSignUp) ...[
                      const Text('Nama Lengkap',
                          style: TextStyle(
                              fontSize: 12.5, fontWeight: FontWeight.w600)),
                      const SizedBox(height: 6),
                      TextField(
                        key: const Key('input_auth_name'),
                        controller: _nameCtrl,
                        textCapitalization: TextCapitalization.words,
                        decoration: const InputDecoration(
                          prefixIcon:
                              Icon(Icons.person_outline_rounded, size: 20),
                          hintText: 'Contoh: Amanda Clarissa',
                        ),
                      ),
                      const SizedBox(height: 14),
                    ],

                    const Text('Alamat Email / Gmail',
                        style: TextStyle(
                            fontSize: 12.5, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 6),
                    TextField(
                      key: const Key('input_auth_email'),
                      controller: _emailCtrl,
                      keyboardType: TextInputType.emailAddress,
                      decoration: const InputDecoration(
                        prefixIcon: Icon(Icons.mail_outline_rounded, size: 20),
                        hintText: 'nama@gmail.com',
                      ),
                    ),
                    const SizedBox(height: 14),

                    const Text('Kata Sandi',
                        style: TextStyle(
                            fontSize: 12.5, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 6),
                    TextField(
                      key: const Key('input_auth_password'),
                      controller: _passCtrl,
                      obscureText: _obscurePassword,
                      decoration: InputDecoration(
                        prefixIcon:
                            const Icon(Icons.lock_outline_rounded, size: 20),
                        hintText: 'Minimal 6 karakter',
                        suffixIcon: IconButton(
                          icon: Icon(
                            _obscurePassword
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                            size: 19,
                          ),
                          onPressed: () => setState(
                              () => _obscurePassword = !_obscurePassword),
                        ),
                      ),
                    ),

                    if (_isSignUp) ...[
                      const SizedBox(height: 10),
                      const Row(
                        children: [
                          Icon(Icons.verified_outlined,
                              size: 14, color: NbColors.tertiary),
                          SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              'Link verifikasi otomatis dikirim ke email/Gmail Anda.',
                              style: TextStyle(
                                fontSize: 11.5,
                                color: NbColors.tertiary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],

                    if (_errorMsg != null) ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color:
                              NbColors.statusAttention.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                              color: NbColors.statusAttention
                                  .withValues(alpha: 0.45)),
                        ),
                        child: Text(
                          _errorMsg!,
                          style: const TextStyle(
                            fontSize: 12,
                            color: NbColors.statusAttention,
                          ),
                        ),
                      ),
                    ],

                    const SizedBox(height: 20),
                    Semantics(
                      identifier: 'btn_auth_submit',
                      child: FilledButton.icon(
                        key: const Key('btn_auth_submit'),
                        onPressed: _loading ? null : _submit,
                        icon: _loading
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: NbColors.onPrimary,
                                ),
                              )
                            : const Icon(Icons.arrow_forward_rounded, size: 18),
                        iconAlignment: IconAlignment.end,
                        label: Text(
                          _isSignUp
                              ? 'Daftar & Kirim Verifikasi'
                              : 'Masuk ke Akun',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Tombol Mode Tamu (Fitur Terbatas)
              Semantics(
                identifier: 'btn_guest_mode',
                child: OutlinedButton.icon(
                  key: const Key('btn_guest_mode'),
                  onPressed: _loading ? null : _enterGuest,
                  icon: const Icon(Icons.explore_outlined,
                      size: 18, color: NbColors.tertiary),
                  label: const Text('Lanjutkan sebagai Tamu (Fitur Terbatas)'),
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Mode Tamu dapat mengakses Suara Bumi, Latihan Napas, Alarm Pintar, & pratinjau laporan tanpa email.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 11.5,
                  color: NbColors.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 16),
              const MedicalDisclaimerBanner(),
            ],
          ),
        ),
      ),
    );
  }
}
