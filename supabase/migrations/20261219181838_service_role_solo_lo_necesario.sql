-- service_role traía además truncate, references, trigger y maintain sobre estas
-- tablas. Se quitan: solo debe tener select, insert y delete.
revoke truncate, references, trigger, maintain on table public.negocios from service_role;
revoke truncate, references, trigger, maintain on table public.miembros from service_role;
