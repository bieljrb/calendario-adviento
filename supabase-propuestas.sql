-- Calendario de Adviento · propuestas de actividades
-- Pégalo en SQL Editor → New query → Run (después de los otros).
-- Cada persona con cuenta puede proponer actividades. Entran en un día que aún no se ha abierto,
-- sustituyendo a la actividad de duración parecida. Los demás ven el texto, pero no quién la propuso
-- (eso solo lo ves tú en Table Editor → propuestas). Para retirar una, desmarca "aprobada".

create table if not exists public.propuestas (
  id         bigint generated always as identity primary key,
  user_id    uuid not null default auth.uid() references auth.users(id) on delete cascade,
  texto      text not null check (char_length(texto) between 3 and 200),
  dia_pedido int  check (dia_pedido between 1 and 24),
  minutos    int  not null check (minutos between 1 and 600),
  dia        int  not null check (dia between 1 and 24),
  hueco      int  not null check (hueco between 0 and 4),
  aprobada   boolean not null default true,
  created_at timestamptz not null default now(),
  unique (dia, hueco)
);
alter table public.propuestas enable row level security;
revoke all on public.propuestas from anon, authenticated;
grant select on public.propuestas to authenticated;

drop policy if exists "mis propuestas o admin" on public.propuestas;
create policy "mis propuestas o admin" on public.propuestas for select to authenticated
  using (user_id = auth.uid() or public.es_admin());

-- Proponer: elige el día (si lo pidió y aún no se ha abierto) o el día cerrado con más sitio.
create or replace function public.proponer(texto text, dia int, minutos int) returns int
language plpgsql security definer set search_path = public as $$
#variable_conflict use_variable
declare
  hoy   int := case when (now() at time zone 'Europe/Madrid')::date < date '2026-12-01' then 0
                    else extract(day from (now() at time zone 'Europe/Madrid'))::int end;
  nivel int := case when minutos <= 7 then 0 when minutos <= 15 then 1 when minutos <= 30 then 2
                    when minutos <= 60 then 3 else 4 end;
  limpio text := left(btrim(texto), 200);
  d int; h int;
begin
  if not public.es_miembro() then raise exception 'Necesitas entrar con tu código de invitación'; end if;
  if char_length(limpio) < 3 then raise exception 'Escribe la actividad'; end if;
  if (now() at time zone 'Europe/Madrid')::date >= date '2026-12-24' then raise exception 'Ya no quedan días por abrir'; end if;
  if (select count(*) from public.propuestas where user_id = auth.uid()) >= 10 then
    raise exception 'Ya has propuesto 10 actividades. ¡Gracias!';
  end if;
  if dia is not null then
    if dia <= hoy then raise exception 'Ese día ya se ha abierto. Elige uno que aún esté cerrado'; end if;
    -- el hueco libre de duración más parecida ese día
    select g into h from generate_series(0, 4) g
      where not exists (select 1 from public.propuestas p where p.dia = proponer.dia and p.hueco = g)
      order by abs(g - nivel), g limit 1;
    if h is null then raise exception 'Ese día ya está lleno de propuestas. Prueba con otro'; end if;
    d := dia;
  else
    -- el día cerrado (a partir de pasado mañana si se puede) con ese hueco libre y menos propuestas
    select x into d from generate_series(least(hoy + 2, 24), 24) x
      where not exists (select 1 from public.propuestas p where p.dia = x and p.hueco = nivel)
      order by (select count(*) from public.propuestas p where p.dia = x), random() limit 1;
    if d is null then
      select x into d from generate_series(hoy + 1, 24) x
        where not exists (select 1 from public.propuestas p where p.dia = x and p.hueco = nivel)
        order by random() limit 1;
    end if;
    if d is null then raise exception 'Ya no queda sitio para propuestas de esa duración'; end if;
    h := nivel;
  end if;
  insert into public.propuestas (user_id, texto, dia_pedido, minutos, dia, hueco)
  values (auth.uid(), limpio, proponer.dia, minutos, d, h);
  return d;
end $$;

-- Leer las propuestas como actividades, sin decir quién las propuso.
create or replace function public.actividades_propuestas()
returns table (dia int, hueco int, texto text, minutos int)
language sql stable security definer set search_path = public as $$
  select p.dia, p.hueco, p.texto, p.minutos from public.propuestas p
  where p.aprobada and public.es_miembro();
$$;

revoke all on function public.proponer(text, int, int), public.actividades_propuestas() from public, anon;
grant execute on function public.proponer(text, int, int), public.actividades_propuestas() to authenticated;
