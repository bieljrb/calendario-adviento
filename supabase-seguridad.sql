-- Calendario de Adviento · refuerzo de seguridad
-- Pégalo en SQL Editor → New query → Run (es el último; se puede repetir).
-- 1) Frena a quien pruebe contraseñas o códigos a lo bruto, sin bloquear la base de datos.
-- 2) Limita las fotos por persona. 3) El nombre de cada entrada lo pone el servidor, no la web.
-- 4) Cierra a los visitantes sin sesión todas las funciones menos la de entrar.

-- Registro privado de intentos fallidos (nadie lo lee desde la web)
create table if not exists public.intentos (
  id    bigint generated always as identity primary key,
  tipo  text not null,          -- 'entrar' o 'codigo'
  clave text not null,          -- nombre (en minúsculas) o id de la cuenta
  en    timestamptz not null default now()
);
create index if not exists intentos_busqueda on public.intentos (tipo, clave, en);
alter table public.intentos enable row level security;
revoke all on public.intentos from anon, authenticated;

-- Entrar con nombre: máximo 10 fallos por nombre cada hora (y 200 en total)
create or replace function public.correo_para_entrar(nombre text, clave text) returns text
language plpgsql security definer set search_path = public, extensions as $$
declare r record; n text := lower(btrim(correo_para_entrar.nombre));
begin
  delete from public.intentos where en < now() - interval '1 day';
  if (select count(*) from public.intentos where tipo = 'entrar' and intentos.clave = n and en > now() - interval '1 hour') >= 10
     or (select count(*) from public.intentos where tipo = 'entrar' and en > now() - interval '1 hour') >= 200 then
    raise exception 'Demasiados intentos. Espera una hora o pide a quien organiza que te desbloquee';
  end if;
  select u.email, u.encrypted_password into r
  from public.miembros m join auth.users u on u.id = m.user_id
  where lower(btrim(m.nombre)) = n;
  if found and r.encrypted_password is not null
     and r.encrypted_password = extensions.crypt(correo_para_entrar.clave, r.encrypted_password) then
    return r.email;
  end if;
  insert into public.intentos (tipo, clave) values ('entrar', n);
  return null;
end $$;

-- Unirse con el código: máximo 10 fallos por cuenta y 30 en total cada hora
create or replace function public.unirse(codigo text, nombre text) returns boolean
language plpgsql security definer set search_path = public as $$
declare
  correo text := lower(auth.jwt() ->> 'email');
  limpio text := left(btrim(nombre), 40);
  maximo int  := 50;
begin
  if auth.uid() is null or correo is null then return false; end if;
  if limpio = '' then raise exception 'Falta el nombre'; end if;
  if (select count(*) from public.intentos where tipo = 'codigo' and clave = auth.uid()::text and en > now() - interval '1 hour') >= 10
     or (select count(*) from public.intentos where tipo = 'codigo' and en > now() - interval '1 hour') >= 30 then
    raise exception 'Demasiados intentos. Espera una hora o pide a quien organiza que te desbloquee';
  end if;
  if not exists (select 1 from public.ajustes
                 where ajustes.clave = 'codigo_invitacion'
                   and lower(btrim(valor)) = lower(btrim(codigo))) then
    insert into public.intentos (tipo, clave) values ('codigo', auth.uid()::text);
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

-- El nombre de cada entrada sale de "miembros" (nadie puede firmar con el nombre de otro)
create or replace function public.pon_nombre() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null then return new; end if;
  new.user_id := auth.uid();
  new.nombre := coalesce((select m.nombre from public.miembros m where m.user_id = auth.uid()), new.nombre);
  if new.foto is not null and split_part(new.foto, '/', 1) <> auth.uid()::text then new.foto := null; end if;
  return new;
end $$;
drop trigger if exists pon_nombre on public.entradas;
create trigger pon_nombre before insert or update on public.entradas
  for each row execute function public.pon_nombre();

-- Fotos: como mucho 30 por persona
create or replace function public.puedo_subir_foto() returns boolean
language sql stable security definer set search_path = public, storage as $$
  select count(*) < 30 from storage.objects
  where bucket_id = 'fotos' and (storage.foldername(name))[1] = auth.uid()::text;
$$;
drop policy if exists "subo mis fotos" on storage.objects;
create policy "subo mis fotos" on storage.objects for insert to authenticated
  with check (bucket_id = 'fotos' and public.es_miembro()
              and (storage.foldername(name))[1] = auth.uid()::text
              and public.puedo_subir_foto());

-- Permisos de funciones: sin sesión solo se puede usar la de entrar
revoke execute on all functions in schema public from public, anon;
grant execute on function public.correo_para_entrar(text, text) to anon, authenticated;
grant execute on function public.es_miembro(), public.dia_abierto(int), public.es_admin(), public.puede_ver(uuid),
  public.unirse(text, text), public.proponer(text, int, int), public.actividades_propuestas(),
  public.propuestas_pendientes(), public.revisar_propuesta(bigint, boolean), public.puedo_subir_foto()
  to authenticated;
alter default privileges in schema public revoke execute on functions from public, anon;
