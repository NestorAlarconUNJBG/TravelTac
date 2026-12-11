-- Run in the Supabase SQL Editor after creating the TravelTac tables and
-- public.traveltac_is_active_admin() from pois_setup.sql or auditoria_setup.sql.

create table if not exists public.estadisticas_multimedia_diarias (
  multimedia_id bigint not null
    references public.multimedia(id) on delete cascade,
  fecha date not null default current_date,
  total_reproducciones integer not null default 0
    check (total_reproducciones >= 0),
  primary key (multimedia_id, fecha)
);

grant usage on schema public to anon, authenticated;

alter table public.estadisticas_diarias enable row level security;
alter table public.estadisticas_multimedia_diarias enable row level security;

revoke all on table public.estadisticas_diarias
from public, anon, authenticated;
revoke all on table public.estadisticas_multimedia_diarias
from public, anon, authenticated;

create or replace function public.traveltac_registrar_vista_poi(p_poi_id bigint)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  daily_stats_id bigint;
begin
  if p_poi_id is null or not exists (
    select 1
    from public.puntos_interes as poi
    where poi.id = p_poi_id
      and poi.estado_publicacion = 'publicado'
  ) then
    raise exception using
      errcode = '22023',
      message = 'El atractivo no existe o no está publicado.';
  end if;

  perform pg_advisory_xact_lock(
    hashtextextended(
      'poi_daily:' || p_poi_id::text || ':' || current_date::text,
      0
    )
  );

  select stats.id
  into daily_stats_id
  from public.estadisticas_diarias as stats
  where stats.poi_id = p_poi_id
    and stats.fecha = current_date
  order by stats.id
  limit 1
  for update;

  if daily_stats_id is null then
    insert into public.estadisticas_diarias (
      poi_id,
      fecha,
      total_vistas_app
    )
    values (p_poi_id, current_date, 1);
  else
    update public.estadisticas_diarias
    set total_vistas_app = coalesce(total_vistas_app, 0) + 1
    where id = daily_stats_id;
  end if;
end;
$$;

create or replace function public.traveltac_registrar_reproduccion_audio(
  p_multimedia_id bigint
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  audio_poi_id bigint;
  daily_stats_id bigint;
begin
  select media.poi_id
  into audio_poi_id
  from public.multimedia as media
  join public.puntos_interes as poi on poi.id = media.poi_id
  where media.id = p_multimedia_id
    and lower(media.tipo) like '%audio%'
    and poi.estado_publicacion = 'publicado';

  if audio_poi_id is null then
    raise exception using
      errcode = '22023',
      message = 'La audioguía no existe o no pertenece a un atractivo publicado.';
  end if;

  perform pg_advisory_xact_lock(
    hashtextextended(
      'poi_daily:' || audio_poi_id::text || ':' || current_date::text,
      0
    )
  );

  select stats.id
  into daily_stats_id
  from public.estadisticas_diarias as stats
  where stats.poi_id = audio_poi_id
    and stats.fecha = current_date
  order by stats.id
  limit 1
  for update;

  if daily_stats_id is null then
    insert into public.estadisticas_diarias (
      poi_id,
      fecha,
      total_reproducciones_audio
    )
    values (audio_poi_id, current_date, 1);
  else
    update public.estadisticas_diarias
    set total_reproducciones_audio =
      coalesce(total_reproducciones_audio, 0) + 1
    where id = daily_stats_id;
  end if;

  insert into public.estadisticas_multimedia_diarias (
    multimedia_id,
    fecha,
    total_reproducciones
  )
  values (p_multimedia_id, current_date, 1)
  on conflict (multimedia_id, fecha)
  do update set total_reproducciones =
    public.estadisticas_multimedia_diarias.total_reproducciones + 1;
end;
$$;

create or replace function public.traveltac_reporte_uso(p_dias integer default 30)
returns table (
  tipo text,
  item_id bigint,
  poi_id bigint,
  item_name text,
  poi_name text,
  total_count bigint
)
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if not public.traveltac_is_active_admin() then
    raise exception using
      errcode = '42501',
      message = 'Solo administradores activos pueden consultar el reporte.';
  end if;
  if p_dias is null or p_dias < 1 or p_dias > 365 then
    raise exception using
      errcode = '22023',
      message = 'El período debe estar entre 1 y 365 días.';
  end if;

  return query
  select
    'vistas'::text,
    poi.id,
    poi.id,
    poi.nombre::text,
    poi.nombre::text,
    sum(coalesce(stats.total_vistas_app, 0))::bigint
  from public.estadisticas_diarias as stats
  join public.puntos_interes as poi on poi.id = stats.poi_id
  where stats.fecha >= current_date - (p_dias - 1)
  group by poi.id, poi.nombre
  having sum(coalesce(stats.total_vistas_app, 0)) > 0

  union all

  select
    'audioguias'::text,
    media.id,
    poi.id,
    coalesce(nullif(btrim(media.titulo), ''), 'Audioguía')::text,
    poi.nombre::text,
    sum(coalesce(stats.total_reproducciones, 0))::bigint
  from public.estadisticas_multimedia_diarias as stats
  join public.multimedia as media on media.id = stats.multimedia_id
  join public.puntos_interes as poi on poi.id = media.poi_id
  where stats.fecha >= current_date - (p_dias - 1)
  group by media.id, media.titulo, poi.id, poi.nombre;
end;
$$;

revoke all on function public.traveltac_registrar_vista_poi(bigint)
from public, anon, authenticated;
revoke all on function public.traveltac_registrar_reproduccion_audio(bigint)
from public, anon, authenticated;
revoke all on function public.traveltac_reporte_uso(integer)
from public, anon, authenticated;

grant execute on function public.traveltac_registrar_vista_poi(bigint)
to anon, authenticated;
grant execute on function public.traveltac_registrar_reproduccion_audio(bigint)
to anon, authenticated;
grant execute on function public.traveltac_reporte_uso(integer)
to authenticated;
