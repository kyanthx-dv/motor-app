-- Veyra 0.6.1. So acrescentos. Aplicado no Supabase em 30/12/2026 (v061_comentarios_e_avisos).

-- Quem publicou apaga qualquer comentario do seu post ou jogo (quem o escreveu ja podia).
create function privado.sou_dono(tipo_ text, id_ text) returns boolean language sql stable security definer set search_path to '' as
$$ select exists (select 1 from public.publicacoes p where p.id::text = id_ and p.tipo = tipo_ and p.autor = (select auth.uid())) $$;
revoke all on function privado.sou_dono(text, text) from public, anon;
grant execute on function privado.sou_dono(text, text) to authenticated;
create policy "o dono da publicacao apaga comentarios" on public.comentarios for delete to authenticated
  using (privado.sou_dono(alvo_tipo, alvo_id));

-- Avisos na hora: o servidor manda cada notificacao nova a quem ela e (as regras de leitura da tabela tambem valem aqui).
do $$ begin
  if not exists (select 1 from pg_publication where pubname = 'supabase_realtime') then create publication supabase_realtime; end if;
end $$;
alter publication supabase_realtime add table public.notificacoes;
