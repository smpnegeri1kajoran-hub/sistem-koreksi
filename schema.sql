-- Jalankan seluruh isi berkas ini sekali di Supabase > SQL Editor

create table public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  nama text,
  role text not null default 'guru' check (role in ('admin','guru','viewer'))
);

create table public.mapel_data (
  id uuid primary key default gen_random_uuid(),
  owner uuid not null default auth.uid() references public.profiles(id) on delete cascade,
  mapel text not null,
  tahun text,
  payload jsonb not null default '{}'::jsonb,
  updated_at timestamptz not null default now(),
  unique (owner, mapel, tahun)
);

-- profil otomatis dibuat saat admin menambah user
create function public.handle_new_user() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  insert into public.profiles (id, nama) values (new.id, coalesce(new.raw_user_meta_data->>'nama', new.email));
  return new;
end $$;
create trigger on_auth_user_created after insert on auth.users
  for each row execute function public.handle_new_user();

create function public.my_role() returns text
language sql stable security definer set search_path = public as $$
  select role from public.profiles where id = auth.uid()
$$;

alter table public.profiles enable row level security;
alter table public.mapel_data enable row level security;

-- profiles: lihat milik sendiri; admin dan viewer lihat semua; hanya admin boleh ubah
create policy "profil: lihat" on public.profiles for select
  using (id = auth.uid() or public.my_role() in ('admin','viewer'));
create policy "profil: admin ubah" on public.profiles for all
  using (public.my_role() = 'admin') with check (public.my_role() = 'admin');

-- mapel_data: guru hanya mengelola miliknya; admin kelola semua; viewer hanya membaca
create policy "data: milik sendiri" on public.mapel_data for all
  using (owner = auth.uid()) with check (owner = auth.uid());
create policy "data: admin" on public.mapel_data for all
  using (public.my_role() = 'admin') with check (public.my_role() = 'admin');
create policy "data: viewer baca" on public.mapel_data for select
  using (public.my_role() = 'viewer');

-- Setelah membuat akun admin pertama (lihat README), jalankan:
-- update public.profiles set role='admin' where id = (select id from auth.users where email='EMAIL-ADMIN');
