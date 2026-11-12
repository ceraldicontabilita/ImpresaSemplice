-- Lettura per gli ammessi delle tabelle 770 e cartelle (come le altre tabelle del gestionale). Scrittura solo dal lettore.
-- Applicata sul database il 12/11/2026.
create policy lettura_ammessi on public.dichiarazioni_770 for select to authenticated using ((select public.ammesso()));
create policy lettura_ammessi on public.d770_quadri for select to authenticated using ((select public.ammesso()));
create policy lettura_ammessi on public.d770_righi for select to authenticated using ((select public.ammesso()));
create policy lettura_ammessi on public.cartelle_drive for select to authenticated using ((select public.ammesso()));
create policy lettura_ammessi on public.cartelle_da_togliere for select to authenticated using ((select public.ammesso()));
