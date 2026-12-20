-- Fase 27a: espacios privados para las imágenes de las citas y los logos.
--   adjuntos: negocio_id/cita_id/nombre.jpg
--   logos:    negocio_id/logo.png
-- Los archivos se borran con la API de Storage, nunca desde SQL.

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types) values
  ('adjuntos', 'adjuntos', false, 5242880, array['image/jpeg', 'image/png', 'image/webp']),
  ('logos', 'logos', false, 5242880, array['image/jpeg', 'image/png', 'image/webp']);

-- ¿El usuario es miembro del negocio de la ruta? Una ruta mal formada da false
-- (no error): por eso se revisa con una expresión antes de convertir a número.
create function privado.puede_ver_archivo(p_bucket text, p_ruta text)
returns boolean
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if (p_bucket = 'adjuntos' and p_ruta ~ '^[1-9][0-9]{0,17}/[1-9][0-9]{0,17}/[A-Za-z0-9_-]{1,100}\.(jpg|jpeg|png|webp)$')
     or (p_bucket = 'logos' and p_ruta ~ '^[1-9][0-9]{0,17}/logo\.png$') then
    return privado.es_miembro(split_part(p_ruta, '/', 1)::bigint);
  end if;
  return false;
end;
$$;

-- Para subir, además, la cita de la ruta tiene que ser de ese negocio.
create function privado.puede_subir_archivo(p_bucket text, p_ruta text)
returns boolean
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if not privado.puede_ver_archivo(p_bucket, p_ruta) then
    return false;
  end if;
  return p_bucket = 'logos' or exists (
    select 1 from public.citas c
    where c.negocio_id = split_part(p_ruta, '/', 1)::bigint
      and c.id = split_part(p_ruta, '/', 2)::bigint
  );
end;
$$;

revoke execute on function privado.puede_ver_archivo(text, text) from public, anon;
revoke execute on function privado.puede_subir_archivo(text, text) from public, anon;
grant execute on function privado.puede_ver_archivo(text, text) to authenticated;
grant execute on function privado.puede_subir_archivo(text, text) to authenticated;

create policy imagenes_leer on storage.objects for select to authenticated
  using (bucket_id in ('adjuntos', 'logos') and privado.puede_ver_archivo(bucket_id, name));
create policy imagenes_subir on storage.objects for insert to authenticated
  with check (bucket_id in ('adjuntos', 'logos') and privado.puede_subir_archivo(bucket_id, name));
-- Solo el logo se reemplaza; las imágenes de las citas no cambian.
create policy logos_reemplazar on storage.objects for update to authenticated
  using (bucket_id = 'logos' and privado.puede_ver_archivo(bucket_id, name))
  with check (bucket_id = 'logos' and privado.puede_subir_archivo(bucket_id, name));
create policy imagenes_borrar on storage.objects for delete to authenticated
  using (bucket_id in ('adjuntos', 'logos') and privado.puede_ver_archivo(bucket_id, name));
