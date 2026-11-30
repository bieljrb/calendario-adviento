-- Calendario de Adviento · máximo de personas
-- Pégalo en SQL Editor → New query → Run (después de los otros).
-- Cambia el 50 si algún día quieres más o menos. Quien ya está dentro puede seguir entrando
-- y cambiar su nombre aunque se haya llegado al máximo.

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
  perform pg_advisory_xact_lock(4242);  -- evita que dos altas a la vez se salten el límite
  if not exists (select 1 from public.miembros where email = correo)
     and (select count(*) from public.miembros) >= maximo then
    raise exception 'El calendario está completo';
  end if;
  insert into public.miembros (email, nombre, user_id) values (correo, limpio, auth.uid())
  on conflict (email) do update set nombre = excluded.nombre, user_id = excluded.user_id;
  return true;
end $$;
revoke all on function public.unirse(text, text) from public, anon;
grant execute on function public.unirse(text, text) to authenticated;
