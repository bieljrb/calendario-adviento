-- Calendario de Adviento · ver y desbloquear cuentas (solo admin)
-- Antes, vuelve a ejecutar supabase-seguridad.sql (ahora con límites por hora).
-- Después pega esto en SQL Editor → New query → Run.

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

-- Desbloquear: borra los intentos fallidos de esa persona
create or replace function public.desbloquear(tipo text, clave text) returns void
language plpgsql security definer set search_path = public as $$
begin
  if not public.es_admin() then raise exception 'Solo quien organiza puede desbloquear'; end if;
  delete from public.intentos i where i.tipo = desbloquear.tipo and i.clave = desbloquear.clave;
end $$;

revoke all on function public.bloqueos(), public.desbloquear(text, text) from public, anon;
grant execute on function public.bloqueos(), public.desbloquear(text, text) to authenticated;
