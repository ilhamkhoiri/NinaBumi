-- =============================================================================
-- SKEMA DATABASE SUPABASE UNTUK NINABUMI (Project: ninabumi)
-- Jalankan seluruh skrip ini di Dashboard Supabase -> SQL Editor -> Run
-- =============================================================================

-- 1. Tabel Profil Pengguna (terhubung ke auth.users)
CREATE TABLE IF NOT EXISTS public.profiles (
  id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  full_name TEXT NOT NULL DEFAULT 'Sahabat Bumi',
  email TEXT,
  bedtime_hour INT NOT NULL DEFAULT 23,
  bedtime_minute INT NOT NULL DEFAULT 0,
  wake_hour INT NOT NULL DEFAULT 7,
  wake_minute INT NOT NULL DEFAULT 0,
  target_duration_minutes INT NOT NULL DEFAULT 480,
  user_category TEXT NOT NULL DEFAULT 'Mahasiswa / Pelajar',
  favorite_sound TEXT NOT NULL DEFAULT 'rain',
  total_xp INT NOT NULL DEFAULT 120,
  current_streak INT NOT NULL DEFAULT 1,
  longest_streak INT NOT NULL DEFAULT 1,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 2. Tabel Sesi Tidur (hasil Smartwatch Health Connect, Sensor Latar, maupun Jurnal)
CREATE TABLE IF NOT EXISTS public.sleep_sessions (
  id TEXT PRIMARY KEY,
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  source_device TEXT NOT NULL DEFAULT 'Ninabumi Sensor',
  start_time TIMESTAMPTZ NOT NULL,
  end_time TIMESTAMPTZ NOT NULL,
  deep_minutes INT NOT NULL DEFAULT 0,
  rem_minutes INT NOT NULL DEFAULT 0,
  light_minutes INT NOT NULL DEFAULT 0,
  awake_minutes INT NOT NULL DEFAULT 0,
  sleep_efficiency DOUBLE PRECISION NOT NULL DEFAULT 0,
  sleep_latency_minutes INT NOT NULL DEFAULT 0,
  cycles_count INT NOT NULL DEFAULT 0,
  score INT NOT NULL DEFAULT 0,
  quality_rating INT,
  mood TEXT,
  energy_level INT,
  awakenings INT NOT NULL DEFAULT 0,
  smart_wake_triggered BOOLEAN NOT NULL DEFAULT FALSE,
  service_restarts INT NOT NULL DEFAULT 0,
  note TEXT,
  tags JSONB NOT NULL DEFAULT '[]'::jsonb,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 3. Tabel Tahapan Tidur (untuk Hipnogram detail dari Smartwatch / Health Connect)
CREATE TABLE IF NOT EXISTS public.sleep_stages (
  id BIGSERIAL PRIMARY KEY,
  session_id TEXT NOT NULL REFERENCES public.sleep_sessions(id) ON DELETE CASCADE,
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  stage TEXT NOT NULL CHECK (stage IN ('awake', 'rem', 'light', 'deep')),
  start_time TIMESTAMPTZ NOT NULL,
  end_time TIMESTAMPTZ NOT NULL
);

-- Indeks untuk query riwayat tidur cepat per akun
CREATE INDEX IF NOT EXISTS idx_sleep_sessions_user_start
  ON public.sleep_sessions(user_id, start_time DESC);
CREATE INDEX IF NOT EXISTS idx_sleep_stages_session
  ON public.sleep_stages(session_id, start_time ASC);

-- =============================================================================
-- ROW LEVEL SECURITY (RLS) - Isolasi Data Per Akun User
-- =============================================================================
ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.sleep_sessions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.sleep_stages ENABLE ROW LEVEL SECURITY;

-- Policy untuk profiles
DROP POLICY IF EXISTS "Users can view own profile" ON public.profiles;
CREATE POLICY "Users can view own profile"
  ON public.profiles FOR SELECT
  USING (auth.uid() = id);

DROP POLICY IF EXISTS "Users can insert own profile" ON public.profiles;
CREATE POLICY "Users can insert own profile"
  ON public.profiles FOR INSERT
  WITH CHECK (auth.uid() = id);

DROP POLICY IF EXISTS "Users can update own profile" ON public.profiles;
CREATE POLICY "Users can update own profile"
  ON public.profiles FOR UPDATE
  USING (auth.uid() = id);

-- Policy untuk sleep_sessions
DROP POLICY IF EXISTS "Users can manage own sleep sessions" ON public.sleep_sessions;
CREATE POLICY "Users can manage own sleep sessions"
  ON public.sleep_sessions FOR ALL
  USING (auth.uid() = user_id)
  WITH CHECK (auth.uid() = user_id);

-- Policy untuk sleep_stages
DROP POLICY IF EXISTS "Users can manage own sleep stages" ON public.sleep_stages;
CREATE POLICY "Users can manage own sleep stages"
  ON public.sleep_stages FOR ALL
  USING (auth.uid() = user_id)
  WITH CHECK (auth.uid() = user_id);

-- =============================================================================
-- TRIGGER OTOMATIS: Buat baris di public.profiles saat User baru daftar email
-- =============================================================================
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER AS $$
BEGIN
  INSERT INTO public.profiles (id, full_name, email)
  VALUES (
    NEW.id,
    COALESCE(NEW.raw_user_meta_data->>'full_name', 'Sahabat Bumi'),
    NEW.email
  )
  ON CONFLICT (id) DO NOTHING;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;
CREATE TRIGGER on_auth_user_created
  AFTER INSERT ON auth.users
  FOR EACH ROW EXECUTE FUNCTION public.handle_new_user();
