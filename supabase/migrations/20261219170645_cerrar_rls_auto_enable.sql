-- rls_auto_enable() la trae Supabase (activa RLS en tablas nuevas) y solo la usa
-- un disparador del sistema. No debe poder llamarse desde la API pública.
-- Solo existe si el proyecto se creó con esa opción: en una base local no está.
do $$
begin
  if to_regprocedure('public.rls_auto_enable()') is not null then
    revoke execute on function public.rls_auto_enable() from public, anon, authenticated;
  end if;
end;
$$;
