-- Execute este arquivo no SQL Editor do Supabase.
-- O acesso administrativo é baseado no e-mail autenticado; não use service_role no navegador.

create extension if not exists pgcrypto;

create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  email text unique not null,
  full_name text,
  created_at timestamptz not null default now()
);

create or replace function public.handle_new_user()
returns trigger language plpgsql security definer set search_path = public
as $$
begin
  insert into public.profiles(id,email,full_name)
  values(new.id, lower(new.email), new.raw_user_meta_data->>'full_name')
  on conflict(id) do update set email=excluded.email;
  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created after insert on auth.users
for each row execute procedure public.handle_new_user();

create or replace function public.is_platform_admin()
returns boolean language sql stable security definer set search_path = public
as $$
  select lower(coalesce(auth.jwt()->>'email','')) = 'jvdograujoana@gmail.com';
$$;

create table if not exists public.courses (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  slug text not null unique,
  subtitle text default '',
  description text default '',
  logo_url text default '',
  banner_url text default '',
  primary_color text default '#168cff',
  secondary_color text default '#36d7f5',
  status text not null default 'draft' check (status in ('draft','published')),
  created_by uuid references auth.users(id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.modules (
  id uuid primary key default gen_random_uuid(),
  course_id uuid not null references public.courses(id) on delete cascade,
  title text not null,
  description text default '',
  cover_url text default '',
  position integer not null default 0,
  created_at timestamptz not null default now()
);

create table if not exists public.lessons (
  id uuid primary key default gen_random_uuid(),
  module_id uuid not null references public.modules(id) on delete cascade,
  title text not null,
  description text default '',
  youtube_url text not null,
  position integer not null default 0,
  created_at timestamptz not null default now()
);

create table if not exists public.enrollments (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  course_id uuid not null references public.courses(id) on delete cascade,
  active boolean not null default true,
  created_at timestamptz not null default now(),
  unique(user_id,course_id)
);

create table if not exists public.lesson_progress (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  course_id uuid not null references public.courses(id) on delete cascade,
  lesson_id uuid not null references public.lessons(id) on delete cascade,
  completed boolean not null default false,
  completed_at timestamptz,
  updated_at timestamptz not null default now(),
  unique(user_id,lesson_id)
);

-- Helper: aluno tem matrícula ativa no curso.
create or replace function public.has_course_access(target_course uuid)
returns boolean language sql stable security definer set search_path = public
as $$
  select exists (
    select 1 from public.enrollments e
    where e.user_id = auth.uid() and e.course_id = target_course and e.active = true
  );
$$;

alter table public.profiles enable row level security;
alter table public.courses enable row level security;
alter table public.modules enable row level security;
alter table public.lessons enable row level security;
alter table public.enrollments enable row level security;
alter table public.lesson_progress enable row level security;

-- Perfis: cada aluno consulta o próprio; administrador consulta todos.
drop policy if exists "profile read own or admin" on public.profiles;
create policy "profile read own or admin" on public.profiles for select
using (id = auth.uid() or public.is_platform_admin());

drop policy if exists "profile update own" on public.profiles;
create policy "profile update own" on public.profiles for update
using (id = auth.uid() or public.is_platform_admin())
with check (id = auth.uid() or public.is_platform_admin());

-- Cursos: administrador tem CRUD; alunos veem apenas cursos publicados em que estão matriculados.
drop policy if exists "courses admin all" on public.courses;
create policy "courses admin all" on public.courses for all
using (public.is_platform_admin()) with check (public.is_platform_admin());

drop policy if exists "courses enrolled read" on public.courses;
create policy "courses enrolled read" on public.courses for select
using (status = 'published' and public.has_course_access(id));

-- Módulos: admin gerencia; aluno matriculado pode ler.
drop policy if exists "modules admin all" on public.modules;
create policy "modules admin all" on public.modules for all
using (public.is_platform_admin()) with check (public.is_platform_admin());

drop policy if exists "modules enrolled read" on public.modules;
create policy "modules enrolled read" on public.modules for select
using (exists (
  select 1 from public.courses c
  where c.id = modules.course_id and c.status = 'published'
  and public.has_course_access(c.id)
));

-- Aulas: admin gerencia; aluno matriculado no curso pai pode ler.
drop policy if exists "lessons admin all" on public.lessons;
create policy "lessons admin all" on public.lessons for all
using (public.is_platform_admin()) with check (public.is_platform_admin());

drop policy if exists "lessons enrolled read" on public.lessons;
create policy "lessons enrolled read" on public.lessons for select
using (exists (
  select 1 from public.modules m join public.courses c on c.id=m.course_id
  where m.id=lessons.module_id and c.status='published'
  and public.has_course_access(c.id)
));

-- Matrículas: somente administrador pode consultar/criar/alterar.
drop policy if exists "enrollments admin all" on public.enrollments;
create policy "enrollments admin all" on public.enrollments for all
using (public.is_platform_admin()) with check (public.is_platform_admin());

-- Progresso: aluno só lê e altera o próprio progresso; admin pode consultar.
drop policy if exists "progress own or admin select" on public.lesson_progress;
create policy "progress own or admin select" on public.lesson_progress for select
using (user_id = auth.uid() or public.is_platform_admin());

drop policy if exists "progress own insert" on public.lesson_progress;
create policy "progress own insert" on public.lesson_progress for insert
with check (user_id = auth.uid() and public.has_course_access(course_id));

drop policy if exists "progress own update" on public.lesson_progress;
create policy "progress own update" on public.lesson_progress for update
using (user_id = auth.uid() or public.is_platform_admin())
with check (user_id = auth.uid() or public.is_platform_admin());

-- Índices para consultas frequentes.
create index if not exists modules_course_position_idx on public.modules(course_id,position);
create index if not exists lessons_module_position_idx on public.lessons(module_id,position);
create index if not exists enrollments_user_course_idx on public.enrollments(user_id,course_id);
create index if not exists progress_user_course_idx on public.lesson_progress(user_id,course_id);

-- ===== Acréscimos da área de membros (mesmo conteúdo de migration_01.sql) =====
alter table public.courses
  add column if not exists allow_signup boolean not null default true;
alter table public.lesson_progress
  add column if not exists last_position_seconds integer not null default 0;
alter table public.lesson_progress
  add column if not exists last_accessed_at timestamptz;

-- Identidade pública de cursos publicados (tela de login personalizada).
create or replace function public.get_course_public(p_slug text)
returns table (
  id uuid, name text, slug text, subtitle text, description text,
  logo_url text, banner_url text, primary_color text, secondary_color text,
  allow_signup boolean
)
language sql stable security definer set search_path = public
as $$
  select c.id, c.name, c.slug, c.subtitle, c.description,
         c.logo_url, c.banner_url, c.primary_color, c.secondary_color, c.allow_signup
  from public.courses c
  where c.slug = lower(p_slug) and c.status = 'published'
  limit 1;
$$;
revoke all on function public.get_course_public(text) from public;
grant execute on function public.get_course_public(text) to anon, authenticated;

-- O aluno lê apenas a própria matrícula (necessário para verificar o acesso no app).
drop policy if exists "enrollments read own" on public.enrollments;
create policy "enrollments read own" on public.enrollments for select
using (user_id = auth.uid());

-- Observação: a primeira conta criada com o e-mail administrativo informado
-- será reconhecida como administradora automaticamente pelo JWT do Supabase.
