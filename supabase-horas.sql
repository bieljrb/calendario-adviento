-- Calendario de Adviento · hora de registro y última entrada en "miembros"
-- Pégalo en SQL Editor → New query → Run.
-- Añade dos columnas en hora de España y las mantiene al día solas.

alter table public.miembros add column if not exists registrado timestamp;
alter table public.miembros add column if not exists ultima_entrada timestamp;

-- Rellenar las que ya existen
update public.miembros m
set registrado = u.created_at at time zone 'Europe/Madrid',
    ultima_entrada = u.last_sign_in_at at time zone 'Europe/Madrid'
from auth.users u where u.id = m.user_id;

-- Al unirse (o cambiar de cuenta), copiar la hora de registro
create or replace function public.copia_horas_miembro() returns trigger
language plpgsql security definer set search_path = public, auth as $$
begin
  if new.user_id is not null then
    select u.created_at at time zone 'Europe/Madrid', u.last_sign_in_at at time zone 'Europe/Madrid'
      into new.registrado, new.ultima_entrada
    from auth.users u where u.id = new.user_id;
  end if;
  return new;
end $$;
drop trigger if exists copia_horas_miembro on public.miembros;
create trigger copia_horas_miembro before insert or update of user_id on public.miembros
  for each row execute function public.copia_horas_miembro();

-- Cada vez que alguien entra, actualizar su última entrada
create or replace function public.copia_ultima_entrada() returns trigger
language plpgsql security definer set search_path = public, auth as $$
begin
  update public.miembros set ultima_entrada = new.last_sign_in_at at time zone 'Europe/Madrid'
  where user_id = new.id;
  return new;
end $$;
drop trigger if exists copia_ultima_entrada on auth.users;
create trigger copia_ultima_entrada after update of last_sign_in_at on auth.users
  for each row execute function public.copia_ultima_entrada();

revoke all on function public.copia_horas_miembro(), public.copia_ultima_entrada() from public, anon, authenticated;
