-- El dueño solo puede cambiar el nombre y la zona horaria de su negocio.
revoke update on public.negocios from authenticated;
grant update (nombre, zona_horaria) on public.negocios to authenticated;
