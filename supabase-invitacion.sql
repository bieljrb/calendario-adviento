-- Calendario de Adviento · código de invitación
-- Pégalo en SQL Editor → New query → Run (después de supabase.sql).
-- Cambia MI-CODIGO-SECRETO por el código que quieras y pásaselo a la familia.
-- Para cambiarlo más adelante, vuelve a ejecutar solo la línea del "insert ... on conflict".

create table if not exists public.ajustes (
  clave text primary key,
  valor text not null
);
alter table public.ajustes enable row level security;
revoke all on public.ajustes from anon, authenticated;   -- nadie lo puede leer desde la web

insert into public.ajustes (clave, valor) values ('codigo_invitacion', 'MI-CODIGO-SECRETO')
on conflict (clave) do update set valor = excluded.valor;

-- La web llama a esta función con el código y el nombre. Si el código es correcto,
-- añade (o actualiza) a esa persona en "miembros" con el correo de su cuenta.
create or replace function public.unirse(codigo text, nombre text) returns boolean
language plpgsql security definer set search_path = public as $$
declare
  correo text := lower(auth.jwt() ->> 'email');
  limpio text := left(btrim(nombre), 40);
begin
  if auth.uid() is null or correo is null then return false; end if;
  if limpio = '' then raise exception 'Falta el nombre'; end if;
  if not exists (select 1 from public.ajustes
                 where clave = 'codigo_invitacion'
                   and lower(btrim(valor)) = lower(btrim(codigo))) then
    perform pg_sleep(1);  -- frena a quien intente adivinarlo
    return false;
  end if;
  insert into public.miembros (email, nombre) values (correo, limpio)
  on conflict (email) do update set nombre = excluded.nombre;
  return true;
end $$;

revoke all on function public.unirse(text, text) from public, anon;
grant execute on function public.unirse(text, text) to authenticated;
