-- La Edge Function "invitar-negocio" usa la clave de servicio (service_role)
-- para dar de alta un negocio y a su dueño. El proyecto no da permisos
-- automáticos, así que se los damos aquí, solo los necesarios.
grant select, insert, delete on table public.negocios to service_role;
grant select, insert, delete on table public.miembros to service_role;
