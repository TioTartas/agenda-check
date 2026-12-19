-- rls_auto_enable() la trae Supabase (activa RLS en tablas nuevas) y solo la usa
-- un disparador del sistema. No debe poder llamarse desde la API pública.
revoke execute on function public.rls_auto_enable() from public, anon, authenticated;
