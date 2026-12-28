-- ==============================================================================
-- BIOCOM INSTITUTE - SUPABASE DATABASE & STORAGE SCHEMA
-- Run this script in your Supabase Project's SQL Editor (https://supabase.com/dashboard)
-- Safe to re-run — drops existing policies before recreating them.
-- ==============================================================================


-- ─────────────────────────────────────────────────────────────────────────────
-- 0. ADMINS
-- ─────────────────────────────────────────────────────────────────────────────
-- To add an admin: create the user in Supabase (Authentication > Users > Add user),
-- then run this once in the SQL Editor with their email. Do not commit the email.
--   INSERT INTO public.admins (user_id)
--   SELECT id FROM auth.users WHERE email = 'YOUR_ADMIN_EMAIL';

CREATE TABLE IF NOT EXISTS public.admins (
    user_id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE
);

-- No policies on purpose: only the SQL Editor and is_admin() can read this table.
ALTER TABLE public.admins ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.admins FROM anon, authenticated;

CREATE OR REPLACE FUNCTION public.is_admin()
RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $$ SELECT EXISTS (SELECT 1 FROM public.admins WHERE user_id = auth.uid()) $$;

REVOKE ALL ON FUNCTION public.is_admin() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.is_admin() TO anon, authenticated;


-- ─────────────────────────────────────────────────────────────────────────────
-- 1. STUDENTS TABLE
-- ─────────────────────────────────────────────────────────────────────────────

-- Drop old table if schema changed (only needed once when migrating)
-- Uncomment the line below ONLY if you had the old students table without auth link:
-- DROP TABLE IF EXISTS public.students CASCADE;

CREATE TABLE IF NOT EXISTS public.students (
    id         UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
    name       TEXT NOT NULL,
    email      TEXT NOT NULL UNIQUE,
    created_at TIMESTAMPTZ DEFAULT timezone('utc'::text, now()) NOT NULL
);

ALTER TABLE public.students ENABLE ROW LEVEL SECURITY;

-- Drop existing policies before recreating
DROP POLICY IF EXISTS "Students can read own profile"    ON public.students;
DROP POLICY IF EXISTS "Allow anon read all students"     ON public.students;
DROP POLICY IF EXISTS "Students read own profile, admins read all" ON public.students;
DROP POLICY IF EXISTS "Allow public read students"       ON public.students;
DROP POLICY IF EXISTS "Students can insert own profile"  ON public.students;
DROP POLICY IF EXISTS "Allow public insert students"     ON public.students;
DROP POLICY IF EXISTS "Students can update own profile"  ON public.students;

-- Re-create policies
CREATE POLICY "Students read own profile, admins read all"
    ON public.students FOR SELECT TO authenticated
    USING (auth.uid() = id OR public.is_admin());

CREATE POLICY "Students can insert own profile"
    ON public.students FOR INSERT TO authenticated
    WITH CHECK (auth.uid() = id AND lower(email) = lower(auth.jwt() ->> 'email'));

CREATE POLICY "Students can update own profile"
    ON public.students FOR UPDATE TO authenticated
    USING (auth.uid() = id)
    WITH CHECK (auth.uid() = id AND lower(email) = lower(auth.jwt() ->> 'email'));


-- ─────────────────────────────────────────────────────────────────────────────
-- 2. ASSIGNMENTS TABLE
-- ─────────────────────────────────────────────────────────────────────────────

CREATE TABLE IF NOT EXISTS public.assignments (
    id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    title       TEXT NOT NULL,
    description TEXT NOT NULL,
    subject_id  TEXT NOT NULL,
    file_url    TEXT,
    file_name   TEXT,
    created_at  TIMESTAMPTZ DEFAULT timezone('utc'::text, now()) NOT NULL
);

ALTER TABLE public.assignments ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Allow public read assignments"           ON public.assignments;
DROP POLICY IF EXISTS "Allow read assignments"                   ON public.assignments;
DROP POLICY IF EXISTS "Authenticated users can read assignments" ON public.assignments;
DROP POLICY IF EXISTS "Allow public insert assignments"          ON public.assignments;
DROP POLICY IF EXISTS "Allow insert assignments"                 ON public.assignments;
DROP POLICY IF EXISTS "Allow public delete assignments"          ON public.assignments;
DROP POLICY IF EXISTS "Allow delete assignments"                 ON public.assignments;
DROP POLICY IF EXISTS "Admins can insert assignments"            ON public.assignments;
DROP POLICY IF EXISTS "Admins can delete assignments"            ON public.assignments;

CREATE POLICY "Allow read assignments"
    ON public.assignments FOR SELECT USING (true);

CREATE POLICY "Admins can insert assignments"
    ON public.assignments FOR INSERT TO authenticated WITH CHECK (public.is_admin());

CREATE POLICY "Admins can delete assignments"
    ON public.assignments FOR DELETE TO authenticated USING (public.is_admin());


-- ─────────────────────────────────────────────────────────────────────────────
-- 3. STORAGE BUCKET
-- ─────────────────────────────────────────────────────────────────────────────

INSERT INTO storage.buckets (id, name, public)
VALUES ('assignments', 'assignments', true)
ON CONFLICT (id) DO NOTHING;

-- Drop existing storage policies before recreating
DROP POLICY IF EXISTS "Allow public read assignment files"   ON storage.objects;
DROP POLICY IF EXISTS "Allow public upload assignment files" ON storage.objects;
DROP POLICY IF EXISTS "Allow upload assignment files"        ON storage.objects;
DROP POLICY IF EXISTS "Allow public delete assignment files" ON storage.objects;
DROP POLICY IF EXISTS "Allow delete assignment files"        ON storage.objects;
DROP POLICY IF EXISTS "Admins can upload assignment files"   ON storage.objects;
DROP POLICY IF EXISTS "Admins can delete assignment files"   ON storage.objects;

CREATE POLICY "Allow public read assignment files"
    ON storage.objects FOR SELECT
    USING (bucket_id = 'assignments');

CREATE POLICY "Admins can upload assignment files"
    ON storage.objects FOR INSERT TO authenticated
    WITH CHECK (bucket_id = 'assignments' AND public.is_admin());

CREATE POLICY "Admins can delete assignment files"
    ON storage.objects FOR DELETE TO authenticated
    USING (bucket_id = 'assignments' AND public.is_admin());
