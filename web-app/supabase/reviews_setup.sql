-- Run in the Supabase SQL Editor after creating public.resenas,
-- public.usuarios_admin, and public.puntos_interes.

alter table public.resenas
  add column if not exists nombre_autor varchar(80);

update public.resenas
set nombre_autor = 'Visitante'
where nombre_autor is null
   or char_length(btrim(nombre_autor)) = 0;

alter table public.resenas
  alter column nombre_autor set default 'Visitante',
  alter column nombre_autor set not null;

create or replace function public.traveltac_is_active_admin()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.usuarios_admin as admin
    where lower(admin.correo) = lower((select auth.jwt() ->> 'email'))
      and admin.estado = 'activo'
  );
$$;

revoke all on function public.traveltac_is_active_admin() from public;
grant execute on function public.traveltac_is_active_admin() to authenticated;

grant usage on schema public to anon, authenticated;
alter table public.resenas enable row level security;

revoke all on table public.resenas from public, anon, authenticated;

grant select (
  poi_id,
  nombre_autor,
  calificacion,
  comentario,
  estado_moderacion,
  fecha_creacion
)
on table public.resenas to anon;
grant insert (poi_id, dispositivo_id, nombre_autor, calificacion, comentario)
on table public.resenas to anon;

grant select (
  id,
  poi_id,
  nombre_autor,
  calificacion,
  comentario,
  estado_moderacion,
  moderado_por,
  fecha_creacion
)
on table public.resenas to authenticated;
grant update (estado_moderacion, moderado_por)
on table public.resenas to authenticated;
grant delete on table public.resenas to authenticated;

do $$
declare
  review_id_sequence regclass;
begin
  review_id_sequence :=
    pg_get_serial_sequence('public.resenas', 'id')::regclass;
  if review_id_sequence is not null then
    execute format(
      'grant usage, select on sequence %s to anon',
      review_id_sequence
    );
  end if;
end;
$$;

drop policy if exists "traveltac_anon_read_approved_reviews"
on public.resenas;
create policy "traveltac_anon_read_approved_reviews"
on public.resenas
as permissive
for select
to anon
using (estado_moderacion = 'aprobada');

drop policy if exists "traveltac_anon_read_approved_reviews_guard"
on public.resenas;
create policy "traveltac_anon_read_approved_reviews_guard"
on public.resenas
as restrictive
for select
to anon
using (estado_moderacion = 'aprobada');

drop policy if exists "traveltac_anon_submit_pending_reviews"
on public.resenas;
create policy "traveltac_anon_submit_pending_reviews"
on public.resenas
as permissive
for insert
to anon
with check (
  estado_moderacion = 'pendiente'
  and moderado_por is null
  and poi_id is not null
  and dispositivo_id is not null
  and char_length(btrim(nombre_autor)) between 1 and 80
  and calificacion between 1 and 5
  and char_length(btrim(comentario)) between 1 and 500
);

drop policy if exists "traveltac_anon_submit_pending_reviews_guard"
on public.resenas;
create policy "traveltac_anon_submit_pending_reviews_guard"
on public.resenas
as restrictive
for insert
to anon
with check (
  estado_moderacion = 'pendiente'
  and moderado_por is null
  and poi_id is not null
  and dispositivo_id is not null
  and char_length(btrim(nombre_autor)) between 1 and 80
  and calificacion between 1 and 5
  and char_length(btrim(comentario)) between 1 and 500
);

drop policy if exists "traveltac_active_admin_read_reviews"
on public.resenas;
create policy "traveltac_active_admin_read_reviews"
on public.resenas
as permissive
for select
to authenticated
using (public.traveltac_is_active_admin());

drop policy if exists "traveltac_active_admin_read_reviews_guard"
on public.resenas;
create policy "traveltac_active_admin_read_reviews_guard"
on public.resenas
as restrictive
for select
to authenticated
using (public.traveltac_is_active_admin());

drop policy if exists "traveltac_active_admin_moderate_reviews"
on public.resenas;
create policy "traveltac_active_admin_moderate_reviews"
on public.resenas
as permissive
for update
to authenticated
using (public.traveltac_is_active_admin())
with check (
  public.traveltac_is_active_admin()
  and estado_moderacion in ('aprobada', 'rechazada')
  and moderado_por is not null
);

drop policy if exists "traveltac_active_admin_moderate_reviews_guard"
on public.resenas;
create policy "traveltac_active_admin_moderate_reviews_guard"
on public.resenas
as restrictive
for update
to authenticated
using (public.traveltac_is_active_admin())
with check (
  public.traveltac_is_active_admin()
  and estado_moderacion in ('aprobada', 'rechazada')
  and moderado_por is not null
);

drop policy if exists "traveltac_active_admin_delete_reviews"
on public.resenas;
create policy "traveltac_active_admin_delete_reviews"
on public.resenas
as permissive
for delete
to authenticated
using (public.traveltac_is_active_admin());

drop policy if exists "traveltac_active_admin_delete_reviews_guard"
on public.resenas;
create policy "traveltac_active_admin_delete_reviews_guard"
on public.resenas
as restrictive
for delete
to authenticated
using (public.traveltac_is_active_admin());
