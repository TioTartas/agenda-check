-- Fase 27b-2: versión del logo. El archivo siempre se llama logo.png, así que
-- el cambio se avisa con una fila de ajustes (que ya tiene Realtime). Sin la
-- fila, el negocio no tiene logo.
alter table public.ajustes drop constraint ajustes_clave_check;
alter table public.ajustes add constraint ajustes_clave_check check (
  clave in ('modo', 'color_principal', 'color_texto_claro', 'color_texto_oscuro',
            'logo_version')
);
-- La app la usa en el nombre de un archivo: solo dígitos.
alter table public.ajustes add constraint ajustes_logo_version_check check (
  clave <> 'logo_version' or valor ~ '^[0-9]{1,20}$'
);
