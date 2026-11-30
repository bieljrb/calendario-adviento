-- Calendario de Adviento · esquema de Supabase
-- Pégalo entero en SQL Editor → New query → Run. Se puede ejecutar más de una vez.
-- Privacidad: solo las personas de la tabla "miembros" pueden leer o escribir nada.
-- Las fotos van a un bucket privado y se ven con enlaces firmados que caducan.

-- 1. Lista de invitados (la gestionas tú desde Table Editor → miembros)
create table if not exists public.miembros (
  email  text primary key check (email = lower(email)),
  nombre text not null
);

-- 2. Lo que cada persona elige, hace y cuenta cada día
create table if not exists public.entradas (
  id         bigint generated always as identity primary key,
  user_id    uuid not null default auth.uid() references auth.users(id) on delete cascade,
  nombre     text not null,
  dia        int  not null check (dia between 1 and 24),
  actividad  int  check (actividad between 0 and 4),
  hecho      boolean not null default false,
  mensaje    text check (char_length(mensaje) <= 2000),
  foto       text,
  updated_at timestamptz not null default now(),
  unique (user_id, dia)
);

-- 3. Funciones de ayuda
create or replace function public.es_miembro() returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.miembros where email = lower(auth.jwt() ->> 'email'));
$$;

create or replace function public.dia_abierto(d int) returns boolean
language sql stable as $$
  select (now() at time zone 'Europe/Madrid')::date >= make_date(2026, 12, d);
$$;

-- 4. Seguridad a nivel de fila
alter table public.miembros enable row level security;
alter table public.entradas enable row level security;

drop policy if exists "ver mi ficha" on public.miembros;
create policy "ver mi ficha" on public.miembros for select to authenticated
  using (email = lower(auth.jwt() ->> 'email'));

drop policy if exists "miembros leen" on public.entradas;
create policy "miembros leen" on public.entradas for select to authenticated
  using (public.es_miembro());

drop policy if exists "escribo lo mio" on public.entradas;
create policy "escribo lo mio" on public.entradas for insert to authenticated
  with check (user_id = auth.uid() and public.es_miembro() and public.dia_abierto(dia));

drop policy if exists "edito lo mio" on public.entradas;
create policy "edito lo mio" on public.entradas for update to authenticated
  using (user_id = auth.uid())
  with check (user_id = auth.uid() and public.es_miembro() and public.dia_abierto(dia));

drop policy if exists "borro lo mio" on public.entradas;
create policy "borro lo mio" on public.entradas for delete to authenticated
  using (user_id = auth.uid());

-- 5. Permisos explícitos para la API (las tablas nuevas no se exponen solas)
revoke all on public.miembros, public.entradas from anon;
grant usage on schema public to authenticated;
grant select on public.miembros to authenticated;
grant select, insert, update, delete on public.entradas to authenticated;
grant execute on function public.es_miembro() to authenticated;
grant execute on function public.dia_abierto(int) to authenticated;

-- 6. Fotos: bucket privado, 5 MB por foto, solo imágenes
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('fotos', 'fotos', false, 5242880, array['image/jpeg','image/png','image/webp'])
on conflict (id) do update set public = false;

drop policy if exists "miembros ven fotos" on storage.objects;
create policy "miembros ven fotos" on storage.objects for select to authenticated
  using (bucket_id = 'fotos' and public.es_miembro());

drop policy if exists "subo mis fotos" on storage.objects;
create policy "subo mis fotos" on storage.objects for insert to authenticated
  with check (bucket_id = 'fotos' and public.es_miembro()
              and (storage.foldername(name))[1] = auth.uid()::text);

drop policy if exists "borro mis fotos" on storage.objects;
create policy "borro mis fotos" on storage.objects for delete to authenticated
  using (bucket_id = 'fotos' and (storage.foldername(name))[1] = auth.uid()::text);

-- 7. Añade aquí a tu familia y amigos (correo en minúsculas). Repite la línea por persona.
-- insert into public.miembros (email, nombre) values ('correo@ejemplo.com', 'Nombre');
