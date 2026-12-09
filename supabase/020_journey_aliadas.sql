-- Aliadas/educadoras con fecha de vencimiento: al terminar el mes regalado sale solo el mail 'aliada' (mismo interruptor que la renovación).
create or replace function public.auto_tomar(p_id uuid) returns text language plpgsql security definer set search_path to 'public' as $f$
declare m text;
begin
  update public.envios set estado = 'enviando'
   where id = p_id and enviado_por = 'auto' and plantilla in ('listo','carrito','vence7','vence2','vencio','volve','aliada') and estado = 'pendiente'
     and creado > now() - interval '2 hours'
  returning email into m;
  return m;
end $f$;

create or replace function public.auto_datos(p_id uuid) returns jsonb language plpgsql security definer set search_path to 'public' as $f$
declare r jsonb; pl text; em text;
begin
  select e.plantilla, e.email into pl, em from public.envios e
   where e.id = p_id and e.enviado_por = 'auto' and e.estado = 'enviando';
  if pl is null then return null; end if;
  if pl in ('vence7','vence2','vencio','volve','aliada') then
    select jsonb_build_object('plantilla', pl, 'cupon', null, 'es_profesional', false,
             'nombre', nullif(initcap(split_part(btrim(coalesce(p.nombre, '')), ' ', 1)), '')) into r
      from (select 1) x left join public.perfiles p on lower(p.email) = lower(em);
  elsif pl = 'carrito' then
    select jsonb_build_object('plantilla', pl, 'cupon', (select p.cupon from public.pagos p where p.email = em and p.estado = 'pendiente' order by p.creado desc limit 1), 'es_profesional', false) into r;
  else
    select jsonb_build_object('plantilla', pl, 'cupon', w.cupon, 'es_profesional', w.es_profesional) into r
      from public.waitlist w where w.email = em;
  end if;
  return r;
end $f$;

create or replace function public.vencimiento_revisar() returns integer language plpgsql security definer set search_path to 'public','extensions' as $f$
declare c public.auto_config; r record; i uuid; n int; usados int := 0;
begin
  select * into c from public.auto_config where id;
  if not coalesce(c.activo, false) or not coalesce(c.vencimiento_activo, false) then return 0; end if;
  select count(*) into n from public.envios where enviado_por = 'auto' and creado > now() - interval '24 hours';
  for r in
    select a.email, s.plantilla
      from public.allowed_emails a
      cross join lateral (select case
          when a.rol = 'educador' then
            case when a.vence <= now() and a.vence > now() - interval '7 days' then 'aliada' end
          when a.vence >  now() + interval '2 days' and a.vence <= now() + interval '7 days'  then 'vence7'
          when a.vence >  now()                     and a.vence <= now() + interval '2 days'  then 'vence2'
          when a.vence <= now()                     and a.vence >  now() - interval '7 days'  then 'vencio'
          when a.vence <= now() - interval '7 days' and a.vence >  now() - interval '14 days' then 'volve'
        end as plantilla) s
     where a.vence is not null and a.rol in ('familia','educador') and s.plantilla is not null
       and not exists (select 1 from public.envios v where v.email = a.email and v.plantilla = s.plantilla and v.creado > a.vence - interval '20 days')
     order by a.vence
  loop
    exit when n + usados >= c.tope_diario;
    begin
      insert into public.envios (email, plantilla, enviado_por, estado) values (r.email, r.plantilla, 'auto', 'pendiente') returning id into i;
      perform net.http_post(url := 'https://pimpa.impactese.com/api/auto', headers := '{"Content-Type":"application/json"}'::jsonb, body := jsonb_build_object('e', i));
      usados := usados + 1;
    exception when others then null;
    end;
  end loop;
  return usados;
end $f$;
revoke all on function public.vencimiento_revisar() from public, anon, authenticated;
