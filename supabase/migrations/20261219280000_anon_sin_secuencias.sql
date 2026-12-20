-- anon no necesita los contadores de los id. Las tablas ya se le quitaron en
-- reglas_acceso; una base nueva le da por defecto un permiso sobre cada secuencia.
revoke all on all sequences in schema public from anon;
