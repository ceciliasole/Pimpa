-- Mail para aliadas/educadoras cuando termina el mes regalado (se manda a mano desde /socias).
alter table public.envios drop constraint if exists envios_plantilla_check;
alter table public.envios add constraint envios_plantilla_check
  check (plantilla in ('listo','confirmado','aviso','carrito','invitacion','vence7','vence2','vencio','volve','aliada'));
