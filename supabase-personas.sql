-- Calendario de Adviento · lista de personas (solo admin)
-- Pégalo en SQL Editor → New query → Run.
-- Devuelve quién se ha unido, para verlo en la web (botón «Cuentas») y enviarles solicitud.
-- Nadie más que el admin puede llamarla.

create or replace function public.admin_personas()
returns table (nombre text, registrado text, ultima_visita text)
language sql stable security definer set search_path = public as $$
  select m.nombre,
         to_jsonb(m) ->> 'registrado',
         to_jsonb(m) ->> 'ultima_visita'
  from public.miembros m
  where public.es_admin() and m.user_id is not null and m.user_id <> auth.uid()
  order by lower(m.nombre);
$$;
revoke all on function public.admin_personas() from public, anon;
grant execute on function public.admin_personas() to authenticated;
