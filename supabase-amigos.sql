-- Calendario de Adviento · amigos
-- Pégalo en SQL Editor → New query → Run (después de supabase-seguridad.sql).
-- Cada persona puede enviar una solicitud de amistad a otra por su nombre. Si la otra la acepta,
-- las dos ven las entradas y fotos de la otra. Se puede quitar en cualquier momento.
-- Enviar una solicitud a un nombre que no existe responde igual que si existiera: no se puede
-- averiguar quién está dentro probando nombres.

create table if not exists public.conexiones (
  id            bigint generated always as identity primary key,
  de            uuid not null references auth.users(id) on delete cascade,
  para          uuid references auth.users(id) on delete cascade,   -- null si el nombre no existe
  nombre_pedido text not null,
  aceptada      boolean not null default false,
  created_at    timestamptz not null default now(),
  unique (de, nombre_pedido)
);
create unique index if not exists conexiones_par on public.conexiones (least(de, para), greatest(de, para)) where para is not null;
alter table public.conexiones enable row level security;
revoke all on public.conexiones from anon, authenticated;   -- solo mediante las funciones

-- Ver: uno mismo, el admin, el grupo (si se usa) y los amigos aceptados
create or replace function public.puede_ver(autor uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select autor = auth.uid()
      or public.es_admin()
      or exists (select 1 from public.conexiones c
                 where c.aceptada and ((c.de = auth.uid() and c.para = autor) or (c.para = auth.uid() and c.de = autor)))
      or exists (select 1 from public.miembros yo join public.miembros otro on otro.grupo = yo.grupo
                 where yo.user_id = auth.uid() and otro.user_id = autor and yo.grupo is not null);
$$;

-- Enviar solicitud (siempre responde lo mismo)
create or replace function public.pedir_amistad(nombre text) returns text
language plpgsql security definer set search_path = public as $$
declare n text := lower(btrim(pedir_amistad.nombre)); otro uuid;
begin
  if not public.es_miembro() then raise exception 'Necesitas entrar con tu código de invitación'; end if;
  if n = '' or char_length(n) > 40 then raise exception 'Escribe un nombre'; end if;
  if (select count(*) from public.conexiones where de = auth.uid() and not aceptada) >= 20 then
    raise exception 'Tienes demasiadas solicitudes sin respuesta. Cancela alguna antes de enviar más';
  end if;
  if (select count(*) from public.conexiones where de = auth.uid() and created_at > now() - interval '1 day') >= 30 then
    raise exception 'Has enviado muchas solicitudes hoy. Prueba mañana';
  end if;
  select m.user_id into otro from public.miembros m where lower(btrim(m.nombre)) = n;
  if otro = auth.uid() then raise exception 'Ese nombre es el tuyo'; end if;
  -- si la otra persona ya me lo había pedido, quedamos conectados
  if otro is not null and exists (select 1 from public.conexiones where de = otro and para = auth.uid()) then
    update public.conexiones set aceptada = true where de = otro and para = auth.uid();
    return 'ok';
  end if;
  if otro is not null and exists (select 1 from public.conexiones where de = auth.uid() and para = otro) then
    return 'ok';
  end if;
  insert into public.conexiones (de, para, nombre_pedido) values (auth.uid(), otro, n)
  on conflict (de, nombre_pedido) do nothing;
  return 'ok';
end $$;

-- Mis amigos y solicitudes
create or replace function public.mis_amigos()
returns table (id bigint, nombre text, tipo text)
language sql stable security definer set search_path = public as $$
  select c.id,
         case when c.de = auth.uid() then coalesce(m2.nombre, c.nombre_pedido) else coalesce(m1.nombre, '¿?') end,
         case when c.aceptada then 'amigo' when c.de = auth.uid() then 'enviada' else 'recibida' end
  from public.conexiones c
  left join public.miembros m1 on m1.user_id = c.de
  left join public.miembros m2 on m2.user_id = c.para
  where public.es_miembro() and (c.de = auth.uid() or c.para = auth.uid())
  order by c.aceptada desc, c.created_at;
$$;
-- (las enviadas muestran el nombre que escribiste, exista o no, y siempre como «pendiente»)

-- Aceptar o rechazar una solicitud recibida
create or replace function public.responder_amistad(cid bigint, aceptar boolean) returns void
language plpgsql security definer set search_path = public as $$
begin
  if aceptar then
    update public.conexiones set aceptada = true where id = cid and para = auth.uid();
  else
    delete from public.conexiones where id = cid and para = auth.uid() and not aceptada;
  end if;
end $$;

-- Quitar un amigo o cancelar una solicitud enviada
create or replace function public.quitar_amistad(cid bigint) returns void
language sql security definer set search_path = public as $$
  delete from public.conexiones where id = cid and (de = auth.uid() or (para = auth.uid() and aceptada));
$$;

revoke all on function public.pedir_amistad(text), public.mis_amigos(), public.responder_amistad(bigint, boolean),
  public.quitar_amistad(bigint) from public, anon;
grant execute on function public.pedir_amistad(text), public.mis_amigos(), public.responder_amistad(bigint, boolean),
  public.quitar_amistad(bigint), public.puede_ver(uuid) to authenticated;
