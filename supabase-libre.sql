-- Calendario de Adviento · sexta opción «a mi manera»
-- Pégalo en SQL Editor → New query → Run.
-- Permite guardar como actividad del día una propia (opción 6), de hasta 200 caracteres.
-- Se ve igual que el resto de entradas: tú, tus amigos y quien organiza.

alter table public.entradas add column if not exists actividad_libre text check (char_length(actividad_libre) <= 200);
alter table public.entradas drop constraint if exists entradas_actividad_check;
alter table public.entradas add constraint entradas_actividad_check check (actividad between 0 and 5);

-- Si no se elige la opción 6, el texto libre se borra
create or replace function public.limpia_libre() returns trigger
language plpgsql as $$
begin
  if new.actividad is distinct from 5 then new.actividad_libre := null;
  else new.actividad_libre := nullif(left(btrim(new.actividad_libre), 200), ''); end if;
  return new;
end $$;
drop trigger if exists limpia_libre on public.entradas;
create trigger limpia_libre before insert or update on public.entradas
  for each row execute function public.limpia_libre();
