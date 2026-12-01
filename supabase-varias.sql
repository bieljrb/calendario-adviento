-- Calendario de Adviento · varias actividades por día y días anteriores
-- Pégalo en SQL Editor → New query → Run (después de supabase-libre.sql).
-- Cada entrada guarda ahora una lista "elegidas" de {d: día de origen, i: actividad 0-5}.
-- Se puede elegir varias del día y también actividades de días anteriores ya abiertos.

alter table public.entradas add column if not exists elegidas jsonb not null default '[]'::jsonb;

-- (arreglo) el nombre y el autor solo los fija el servidor cuando escribe un usuario de la web;
-- desde el SQL Editor no hay usuario y se respetan los datos tal cual
create or replace function public.pon_nombre() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null then return new; end if;
  new.user_id := auth.uid();
  new.nombre := coalesce((select m.nombre from public.miembros m where m.user_id = auth.uid()), new.nombre);
  if new.foto is not null and split_part(new.foto, '/', 1) <> auth.uid()::text then new.foto := null; end if;
  return new;
end $$;

-- Migrar lo que ya estaba guardado
update public.entradas
set elegidas = jsonb_build_array(jsonb_build_object('d', dia, 'i', actividad))
where actividad is not null and elegidas = '[]'::jsonb;

-- Comprobar la lista: máximo 8, solo días ya abiertos y no posteriores al de la entrada,
-- y la opción libre (5) solo del propio día
create or replace function public.limpia_libre() returns trigger
language plpgsql as $$
declare x jsonb; dd int; ii int;
begin
  if jsonb_typeof(new.elegidas) <> 'array' then new.elegidas := '[]'::jsonb; end if;
  if jsonb_array_length(new.elegidas) > 8 then raise exception 'Como mucho 8 actividades por día'; end if;
  for x in select * from jsonb_array_elements(new.elegidas) loop
    if jsonb_typeof(x->'d') <> 'number' or jsonb_typeof(x->'i') <> 'number' then raise exception 'Actividad no válida'; end if;
    dd := (x->>'d')::int; ii := (x->>'i')::int;
    if dd < 1 or dd > new.dia or ii < 0 or ii > 5 or (ii = 5 and dd <> new.dia) then raise exception 'Actividad no válida'; end if;
  end loop;
  if new.elegidas @> jsonb_build_array(jsonb_build_object('d', new.dia, 'i', 5)) then
    new.actividad_libre := nullif(left(btrim(new.actividad_libre), 200), '');
  else
    new.actividad_libre := null;
  end if;
  return new;
end $$;
drop trigger if exists limpia_libre on public.entradas;
create trigger limpia_libre before insert or update on public.entradas
  for each row execute function public.limpia_libre();

-- Reserva: el día 11, la actividad larga es fija (no la puede sustituir ninguna propuesta)
insert into public.propuestas (user_id, texto, minutos, dia, hueco, aprobada)
select m.user_id, 'Ve a patinar sobre hielo o prueba algo divertido que no hagas nunca.', 120, 11, 4, true
from public.miembros m where m.admin and m.user_id is not null limit 1
on conflict (dia, hueco) do update set texto = excluded.texto, aprobada = true;
