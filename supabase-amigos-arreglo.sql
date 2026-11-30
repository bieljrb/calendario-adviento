-- Calendario de Adviento · arreglo de amigos
-- Pégalo en SQL Editor → New query → Run (después de supabase-amigos.sql).
-- Problema: si alguien enviaba una solicitud a un nombre que todavía no existía (la otra persona
-- aún no se había registrado, o tenía otro nombre), la solicitud se quedaba «pendiente» para siempre
-- y la otra persona nunca la veía. Ahora, en cuanto ese nombre existe, la solicitud le llega.

create or replace function public.resolver_solicitudes() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if new.user_id is null then return new; end if;
  -- si ya hay una relación entre las dos personas, la solicitud a ese nombre sobra
  delete from public.conexiones c
  where c.para is null and c.nombre_pedido = lower(btrim(new.nombre)) and c.de <> new.user_id
    and exists (select 1 from public.conexiones x
                where (x.de = c.de and x.para = new.user_id) or (x.de = new.user_id and x.para = c.de));
  -- el resto pasa a ser una solicitud normal para esta persona
  update public.conexiones c set para = new.user_id
  where c.para is null and c.nombre_pedido = lower(btrim(new.nombre)) and c.de <> new.user_id;
  return new;
end $$;
revoke all on function public.resolver_solicitudes() from public, anon, authenticated;

drop trigger if exists resolver_solicitudes on public.miembros;
create trigger resolver_solicitudes after insert or update of nombre, user_id on public.miembros
  for each row execute function public.resolver_solicitudes();

-- Arreglar las que ya están atascadas
update public.miembros set nombre = nombre where user_id is not null;

-- Para ver cómo queda (opcional):
-- select c.id, m1.nombre as de, coalesce(m2.nombre, c.nombre_pedido) as para,
--        c.para is null as nombre_no_encontrado, c.aceptada
-- from public.conexiones c
-- left join public.miembros m1 on m1.user_id = c.de
-- left join public.miembros m2 on m2.user_id = c.para
-- order by c.id;
