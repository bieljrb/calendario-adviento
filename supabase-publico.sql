-- Calendario de Adviento · lo del organizador lo ven todos
-- Pégalo en SQL Editor → New query → Run (después de supabase-amigos.sql).
-- Añade la columna "publico" en miembros: lo que guarda una persona con publico = true
-- (días, notas y fotos) lo ven todos los que han entrado con el código.
-- Se marca para el admin. Si algún día quieres que alguien más sea visible para todos,
-- marca su casilla "publico" en Table Editor → miembros.

alter table public.miembros add column if not exists publico boolean not null default false;
update public.miembros set publico = true where admin;

create or replace function public.puede_ver(autor uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select autor = auth.uid()
      or public.es_admin()
      or exists (select 1 from public.miembros p where p.user_id = autor and p.publico)
      or exists (select 1 from public.conexiones c
                 where c.aceptada and ((c.de = auth.uid() and c.para = autor) or (c.para = auth.uid() and c.de = autor)))
      or exists (select 1 from public.miembros yo join public.miembros otro on otro.grupo = yo.grupo
                 where yo.user_id = auth.uid() and otro.user_id = autor and yo.grupo is not null);
$$;
revoke all on function public.puede_ver(uuid) from public, anon;
grant execute on function public.puede_ver(uuid) to authenticated;
