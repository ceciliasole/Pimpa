-- Regalo de un mes para inscriptas que nunca pagaron: plantilla 'regalo' (se manda al habilitarlas desde /socias).
alter table public.envios drop constraint if exists envios_plantilla_check;
alter table public.envios add constraint envios_plantilla_check
  check (plantilla in ('listo','confirmado','aviso','carrito','invitacion','vence7','vence2','vencio','volve','aliada','regalo'));
