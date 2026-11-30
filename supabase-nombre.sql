-- Calendario de Adviento · entrar con nombre y contraseña
-- Pégalo en SQL Editor → New query → Run (después de los otros).
-- Los nombres pasan a ser únicos (sin distinguir mayúsculas). Para entrar, la web pregunta
-- a Supabase por el correo de ese nombre, y Supabase solo lo da si la contraseña es correcta:
-- así nadie puede averiguar correos ni nombres probando.

create extension if not exists pgcrypto with schema extensions;

-- 1. Nombres únicos (si falla, es que hay dos personas con el mismo nombre en "miembros": cambia uno)
create unique index if not exists miembros_nombre_unico on public.miembros (lower(btrim(nombre)));

-- 2. Unirse con el código: igual que antes, pero avisando si el nombre ya está cogido
create or replace function public.unirse(codigo text, nombre text) returns boolean
language plpgsql security definer set search_path = public as $$
declare
  correo text := lower(auth.jwt() ->> 'email');
  limpio text := left(btrim(nombre), 40);
  maximo int  := 50;
begin
  if auth.uid() is null or correo is null then return false; end if;
  if limpio = '' then raise exception 'Falta el nombre'; end if;
  if not exists (select 1 from public.ajustes
                 where clave = 'codigo_invitacion'
                   and lower(btrim(valor)) = lower(btrim(codigo))) then
    perform pg_sleep(1);
    return false;
  end if;
  perform pg_advisory_xact_lock(4242);
  if not exists (select 1 from public.miembros where email = correo)
     and (select count(*) from public.miembros) >= maximo then
    raise exception 'El calendario está completo';
  end if;
  if exists (select 1 from public.miembros m
             where lower(btrim(m.nombre)) = lower(limpio) and m.email <> correo) then
    raise exception 'Ese nombre ya lo usa otra persona. Prueba con otro (por ejemplo, añade tu apellido)';
  end if;
  insert into public.miembros (email, nombre, user_id) values (correo, limpio, auth.uid())
  on conflict (email) do update set nombre = excluded.nombre, user_id = excluded.user_id;
  return true;
end $$;
revoke all on function public.unirse(text, text) from public, anon;
grant execute on function public.unirse(text, text) to authenticated;

-- 3. Correo para entrar: solo si nombre y contraseña coinciden
create or replace function public.correo_para_entrar(nombre text, clave text) returns text
language plpgsql security definer set search_path = public, extensions as $$
declare r record;
begin
  select u.email, u.encrypted_password into r
  from public.miembros m join auth.users u on u.id = m.user_id
  where lower(btrim(m.nombre)) = lower(btrim(correo_para_entrar.nombre));
  if found and r.encrypted_password is not null
     and r.encrypted_password = extensions.crypt(clave, r.encrypted_password) then
    return r.email;
  end if;
  perform pg_sleep(1);  -- frena a quien pruebe contraseñas
  return null;
end $$;
revoke all on function public.correo_para_entrar(text, text) from public;
grant execute on function public.correo_para_entrar(text, text) to anon, authenticated;
