-- Calendario de Adviento · buzón de bugs y mejoras
-- Pégalo en SQL Editor → New query → Run (se puede repetir).
-- Cada persona puede enviar un bug o una idea y ver solo lo suyo. El admin lo ve todo,
-- le cambia el estado (nuevo / aceptado / hecho / descartado) y puede contestar.
--
-- Para leerlo desde aquí:
--   select id, creada at time zone 'Europe/Madrid' as cuando, nombre, tipo, estado, texto, respuesta
--   from public.sugerencias order by creada desc;

create table if not exists public.sugerencias (
  id          bigint generated always as identity primary key,
  user_id     uuid not null default auth.uid() references auth.users(id) on delete cascade,
  nombre      text,
  tipo        text not null check (tipo in ('bug', 'mejora')),
  texto       text not null check (char_length(texto) between 3 and 2000),
  estado      text not null default 'nuevo' check (estado in ('nuevo', 'aceptado', 'hecho', 'descartado')),
  respuesta   text check (char_length(respuesta) <= 1000),
  creada      timestamptz not null default now(),
  actualizada timestamptz not null default now()
);
alter table public.sugerencias enable row level security;
revoke all on public.sugerencias from anon, authenticated;
grant select on public.sugerencias to authenticated;

drop policy if exists "mis sugerencias o admin" on public.sugerencias;
create policy "mis sugerencias o admin" on public.sugerencias for select to authenticated
  using (user_id = auth.uid() or public.es_admin());

-- Enviar (como mucho 10 por hora y persona)
create or replace function public.enviar_sugerencia(t text, txt text) returns bigint
language plpgsql security definer set search_path = public as $$
declare nid bigint; limpio text := btrim(txt);
begin
  if auth.uid() is null or not public.es_miembro() then raise exception 'Tienes que entrar con tu cuenta'; end if;
  if t not in ('bug', 'mejora') then raise exception 'Tipo no válido'; end if;
  if char_length(limpio) < 3 then raise exception 'Escribe un poco más'; end if;
  if (select count(*) from public.sugerencias s
      where s.user_id = auth.uid() and s.creada > now() - interval '1 hour') >= 10 then
    raise exception 'Has enviado muchas en poco rato. Prueba dentro de un rato';
  end if;
  insert into public.sugerencias (user_id, nombre, tipo, texto)
  values (auth.uid(), (select m.nombre from public.miembros m where m.user_id = auth.uid()), t, left(limpio, 2000))
  returning id into nid;
  return nid;
end $$;

-- Revisar (solo admin)
create or replace function public.revisar_sugerencia(sid bigint, nuevo_estado text, resp text) returns void
language plpgsql security definer set search_path = public as $$
begin
  if not public.es_admin() then raise exception 'Solo quien organiza puede hacer esto'; end if;
  if nuevo_estado not in ('nuevo', 'aceptado', 'hecho', 'descartado') then raise exception 'Estado no válido'; end if;
  update public.sugerencias
  set estado = nuevo_estado, respuesta = nullif(left(btrim(resp), 1000), ''), actualizada = now()
  where id = sid;
end $$;

revoke all on function public.enviar_sugerencia(text, text), public.revisar_sugerencia(bigint, text, text) from public, anon;
grant execute on function public.enviar_sugerencia(text, text), public.revisar_sugerencia(bigint, text, text) to authenticated;
