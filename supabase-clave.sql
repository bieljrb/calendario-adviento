-- Calendario de Adviento · contraseñas olvidadas
-- Pégalo en SQL Editor → New query → Run.
-- El admin puede poner una contraseña provisional a alguien por su nombre (desde la web,
-- en «Cuentas»). Luego esa persona entra y la cambia en «Cambiar contraseña».

create extension if not exists pgcrypto with schema extensions;

create or replace function public.admin_nueva_clave(nombre text, clave text) returns void
language plpgsql security definer set search_path = public, extensions, auth as $$
declare uid uuid;
begin
  if not public.es_admin() then raise exception 'Solo quien organiza puede hacer esto'; end if;
  if char_length(clave) < 8 or clave !~ '[a-z]' or clave !~ '[A-Z]' or clave !~ '[0-9]' or clave !~ '[^A-Za-z0-9]' then
    raise exception 'La contraseña necesita 8 caracteres o más, con minúscula, mayúscula, número y símbolo';
  end if;
  select m.user_id into uid from public.miembros m where lower(btrim(m.nombre)) = lower(btrim(admin_nueva_clave.nombre));
  if uid is null then raise exception 'No hay nadie registrado con ese nombre'; end if;
  update auth.users set encrypted_password = extensions.crypt(clave, extensions.gen_salt('bf')), updated_at = now()
  where id = uid;
  delete from public.intentos where tipo = 'entrar' and intentos.clave = lower(btrim(admin_nueva_clave.nombre));
end $$;
revoke all on function public.admin_nueva_clave(text, text) from public, anon;
grant execute on function public.admin_nueva_clave(text, text) to authenticated;
