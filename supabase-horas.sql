-- Calendario de Adviento · horas útiles en "miembros"
-- Pégalo en SQL Editor → New query → Run (se puede ejecutar aunque ya pegaras la versión anterior).
-- Columnas, en hora de España:
--   registrado        cuándo creó la cuenta
--   ultima_visita     la última vez que abrió la web con su cuenta (se apunta como mucho cada 10 min)
--   ultima_actividad  la última vez que guardó algo en un día (actividad, nota o foto)

alter table public.miembros add column if not exists registrado timestamp;
alter table public.miembros add column if not exists ultima_visita timestamp;
alter table public.miembros add column if not exists ultima_actividad timestamp;

-- Quitar lo de la versión anterior (la "última entrada" de Supabase casi nunca cambia)
drop trigger if exists copia_ultima_entrada on auth.users;
drop function if exists public.copia_ultima_entrada();
alter table public.miembros drop column if exists ultima_entrada;

-- Rellenar las que ya existen
update public.miembros m set registrado = u.created_at at time zone 'Europe/Madrid'
from auth.users u where u.id = m.user_id;
update public.miembros m set ultima_actividad = x.ult
from (select user_id, max(updated_at) at time zone 'Europe/Madrid' as ult from public.entradas group by user_id) x
where x.user_id = m.user_id;

-- Al unirse, copiar la hora de registro
create or replace function public.copia_horas_miembro() returns trigger
language plpgsql security definer set search_path = public, auth as $$
begin
  if new.user_id is not null then
    select u.created_at at time zone 'Europe/Madrid' into new.registrado from auth.users u where u.id = new.user_id;
  end if;
  return new;
end $$;
drop trigger if exists copia_horas_miembro on public.miembros;
create trigger copia_horas_miembro before insert or update of user_id on public.miembros
  for each row execute function public.copia_horas_miembro();

-- Al guardar un día, apuntar la última actividad
create or replace function public.apunta_actividad() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  update public.miembros set ultima_actividad = now() at time zone 'Europe/Madrid' where user_id = new.user_id;
  return new;
end $$;
drop trigger if exists apunta_actividad on public.entradas;
create trigger apunta_actividad after insert or update on public.entradas
  for each row execute function public.apunta_actividad();

-- La web llama a esto al abrirse con sesión
create or replace function public.he_entrado() returns void
language sql security definer set search_path = public as $$
  update public.miembros set ultima_visita = now() at time zone 'Europe/Madrid'
  where user_id = auth.uid()
    and (ultima_visita is null or ultima_visita < (now() at time zone 'Europe/Madrid') - interval '10 minutes');
$$;

revoke all on function public.copia_horas_miembro(), public.apunta_actividad(), public.he_entrado() from public, anon, authenticated;
grant execute on function public.he_entrado() to authenticated;
