-- Calendario de Adviento · 10 intentos en vez de 5
-- Pégalo en SQL Editor → New query → Run (se puede repetir).
-- Entrar con nombre y poner el código de invitación: se bloquea al 10.º fallo en una hora (antes, al 5.º).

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

-- Lista de bloqueos y avisos de la última hora
create or replace function public.bloqueos()
returns table (tipo text, clave text, quien text, intentos int, bloqueado boolean, hasta timestamptz)
language sql stable security definer set search_path = public as $$
  with ult as (
    select i.tipo, i.clave, i.en,
           row_number() over (partition by i.tipo, i.clave order by i.en desc) as n,
           count(*) over (partition by i.tipo, i.clave) as total
    from public.intentos i
    where i.en > now() - interval '1 hour' and public.es_admin()
  )
  select u.tipo, u.clave,
         case when u.tipo = 'entrar' then u.clave
              else coalesce((select m.nombre from public.miembros m where m.user_id::text = u.clave),
                            (select au.email from auth.users au where au.id::text = u.clave), 'cuenta sin nombre') end,
         u.total::int, u.total >= 10,
         case when u.total >= 10 then u.en + interval '1 hour' end
  from ult u
  where u.n = least(u.total, 10)
  order by u.total desc;
$$;
