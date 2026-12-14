-- Permissões de tabela (as políticas de segurança por linha continuam decidindo o que cada um vê)
grant usage on schema public to anon, authenticated, service_role;
grant select on public.generos, public.musicas, public.faixas to anon, authenticated;
grant insert, update, delete on public.generos, public.musicas, public.faixas to authenticated;
grant select on public.assinaturas, public.admins, public.hotmart_eventos to authenticated;
grant all on all tables in schema public to service_role;
grant usage, select on all sequences in schema public to service_role, authenticated;
grant execute on function public.e_admin(), public.tem_acesso() to anon, authenticated, service_role;
