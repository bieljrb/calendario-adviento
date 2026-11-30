-- Calendario de Adviento · privacidad
-- Pégalo en SQL Editor → New query → Run (después de los otros dos).
-- Cada persona solo ve sus propias entradas y fotos. Quien sea admin lo ve todo.
-- Para el futuro: si pones el mismo texto en la columna "grupo" a varias personas,
-- se verán entre ellas (por ejemplo 'familia' o 'amigos').

-- 1. Columnas nuevas en miembros
alter table public.miembros add column if not exists user_id uuid unique references auth.users(id) on delete cascade;
alter table public.miembros add column if not exists admin boolean not null default false;
alter table public.miembros add column if not exists grupo text;

update public.miembros m set user_id = u.id
from auth.users u where lower(u.email) = m.email and m.user_id is null;

-- 2. TU correo como admin (cámbialo antes de ejecutar)
update public.miembros set admin = true where email = lower('TU-CORREO@ejemplo.com');

-- 3. Funciones de ayuda
create or replace function public.es_admin() returns boolean
language sql stable security definer set search_path = public as $$
  select coalesce((select admin from public.miembros where user_id = auth.uid()), false);
$$;

create or replace function public.puede_ver(autor uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select autor = auth.uid()
      or public.es_admin()
      or exists (select 1 from public.miembros yo join public.miembros otro on otro.grupo = yo.grupo
                 where yo.user_id = auth.uid() and otro.user_id = autor and yo.grupo is not null);
$$;

revoke all on function public.es_admin(), public.puede_ver(uuid) from public, anon;
grant execute on function public.es_admin(), public.puede_ver(uuid) to authenticated;

-- 4. Al unirse con el código, guardar también el user_id
create or replace function public.unirse(codigo text, nombre text) returns boolean
language plpgsql security definer set search_path = public as $$
declare
  correo text := lower(auth.jwt() ->> 'email');
  limpio text := left(btrim(nombre), 40);
begin
  if auth.uid() is null or correo is null then return false; end if;
  if limpio = '' then raise exception 'Falta el nombre'; end if;
  if not exists (select 1 from public.ajustes
                 where clave = 'codigo_invitacion'
                   and lower(btrim(valor)) = lower(btrim(codigo))) then
    perform pg_sleep(1);
    return false;
  end if;
  insert into public.miembros (email, nombre, user_id) values (correo, limpio, auth.uid())
  on conflict (email) do update set nombre = excluded.nombre, user_id = excluded.user_id;
  return true;
end $$;
revoke all on function public.unirse(text, text) from public, anon;
grant execute on function public.unirse(text, text) to authenticated;

-- 5. Reglas: cada uno lo suyo (más admin y, si lo usas, su grupo)
drop policy if exists "miembros leen" on public.entradas;
drop policy if exists "ver permitidas" on public.entradas;
create policy "ver permitidas" on public.entradas for select to authenticated
  using (public.es_miembro() and public.puede_ver(user_id));

drop policy if exists "miembros ven fotos" on storage.objects;
drop policy if exists "ver fotos permitidas" on storage.objects;
create policy "ver fotos permitidas" on storage.objects for select to authenticated
  using (bucket_id = 'fotos' and public.es_miembro()
         and public.puede_ver(((storage.foldername(name))[1])::uuid));
