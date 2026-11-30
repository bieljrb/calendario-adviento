-- Calendario de Adviento · aprobar propuestas
-- Pégalo en SQL Editor → New query → Run (después de supabase-propuestas.sql).
-- Las propuestas nuevas quedan pendientes. Solo aparecen en el calendario cuando tú las apruebas,
-- desde el botón «Revisar propuestas» de la web. Rechazar una la borra.
-- Si apruebas una cuyo día ya se ha abierto, se mueve a otro día aún cerrado: lo ya visto no cambia.

alter table public.propuestas alter column aprobada set default false;
alter table public.propuestas add column if not exists aprobada_en timestamptz;
update public.propuestas set aprobada_en = coalesce(aprobada_en, created_at) where aprobada;

-- Si se aprueba desde Table Editor, apunta cuándo
create or replace function public.marca_aprobada() returns trigger
language plpgsql as $$
begin
  if new.aprobada and (tg_op = 'INSERT' or not old.aprobada) then new.aprobada_en := now(); end if;
  if not new.aprobada then new.aprobada_en := null; end if;
  return new;
end $$;
drop trigger if exists marca_aprobada on public.propuestas;
create trigger marca_aprobada before insert or update of aprobada on public.propuestas
  for each row execute function public.marca_aprobada();

-- Solo aparecen las aprobadas ANTES de que se abriera su día
create or replace function public.actividades_propuestas()
returns table (dia int, hueco int, texto text, minutos int)
language sql stable security definer set search_path = public as $$
  select p.dia, p.hueco, p.texto, p.minutos from public.propuestas p
  where p.aprobada and public.es_miembro()
    and (p.aprobada_en at time zone 'Europe/Madrid')::date < make_date(2026, 12, p.dia);
$$;

-- Lista para revisar (solo admin)
create or replace function public.propuestas_pendientes()
returns table (id bigint, texto text, dia int, dia_pedido int, minutos int, autor text, creada timestamptz)
language sql stable security definer set search_path = public as $$
  select p.id, p.texto, p.dia, p.dia_pedido, p.minutos, coalesce(m.nombre, '¿?'), p.created_at
  from public.propuestas p left join public.miembros m on m.user_id = p.user_id
  where not p.aprobada and public.es_admin()
  order by p.created_at;
$$;

-- Aprobar o rechazar (solo admin). Devuelve el día en que aparecerá, o null si se rechaza.
create or replace function public.revisar_propuesta(pid bigint, aprobar boolean) returns int
language plpgsql security definer set search_path = public as $$
#variable_conflict use_variable
declare
  hoy int := case when (now() at time zone 'Europe/Madrid')::date < date '2026-12-01' then 0
                  else least(extract(day from (now() at time zone 'Europe/Madrid'))::int, 25) end;
  r public.propuestas; nd int; nh int;
begin
  if not public.es_admin() then raise exception 'Solo quien organiza puede revisar propuestas'; end if;
  select * into r from public.propuestas where id = pid for update;
  if not found then raise exception 'Esa propuesta ya no existe'; end if;
  if not aprobar then delete from public.propuestas where id = pid; return null; end if;
  if (now() at time zone 'Europe/Madrid')::date >= make_date(2026, 12, r.dia) then
    -- su día ya se abrió: buscar otro día cerrado con hueco de duración parecida
    select x, g into nd, nh
      from generate_series(hoy + 1, 24) x cross join generate_series(0, 4) g
      where not exists (select 1 from public.propuestas p where p.dia = x and p.hueco = g)
      order by abs(g - r.hueco), random() limit 1;
    if nd is null then raise exception 'No quedan días cerrados con sitio para esta propuesta'; end if;
    update public.propuestas set dia = nd, hueco = nh, aprobada = true where id = pid;
    return nd;
  end if;
  update public.propuestas set aprobada = true where id = pid;
  return r.dia;
end $$;

revoke all on function public.propuestas_pendientes(), public.revisar_propuesta(bigint, boolean) from public, anon;
grant execute on function public.propuestas_pendientes(), public.revisar_propuesta(bigint, boolean) to authenticated;
