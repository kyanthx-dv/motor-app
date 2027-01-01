-- Veyra 0.6.0, segunda parte: tirar do ar, "o que ha de novo" e visitas. So acrescentos. Aplicado em 30/12/2026 (v060_jogos_b).

alter table public.jogos
  add column no_ar boolean not null default true,  -- o dono tira do ar e volta a por; `retirado` e da moderacao
  add column novidades text not null default '' check (char_length(novidades) <= 500),
  add column visitas bigint not null default 0;

drop policy "jogos publicos ou meus" on public.jogos;
create policy "jogos publicos ou meus" on public.jogos for select to anon, authenticated
  using ((publico and no_ar and not retirado) or autor = (select auth.uid()));
create or replace function privado.jogo_escondido(id_ uuid) returns boolean language sql stable security definer set search_path to '' as
$$ select exists (select 1 from public.jogos j where j.id = id_ and (not j.publico or not j.no_ar or j.retirado) and j.autor is distinct from (select auth.uid())) $$;

create or replace view public.jogos_feed with (security_invoker = on) as
  select f.id, f.autor, f.tipo, f.titulo, f.descricao, f.video, f.extras, f.criado_em, f.autor_usuario, f.autor_nome, f.curtidas, f.favoritos, f.comentarios,
    j.codigo, j.publico, j.modelo, j.base, j.arquivo, j.tamanho, j.orientacao, j.versao, j.jogadas, j.retirado, j.atualizado_em,
    b.titulo as base_titulo, pb.usuario as base_autor, (select count(*) from public.jogos u where u.base = j.id) as usos,
    j.no_ar, j.novidades, j.visitas
  from public.publicacoes_feed f
  join public.jogos j on j.id = f.id
  left join public.publicacoes b on b.id = j.base
  left join public.perfis pb on pb.id = b.autor;

create or replace function privado.jogo_por_codigo(codigo_ text) returns jsonb language sql stable security definer set search_path to '' as $$
  select to_jsonb(f) from public.jogos_feed f
  where f.codigo = upper(btrim(codigo_)) and ((f.no_ar and not f.retirado) or f.autor = (select auth.uid()))
    and not exists (select 1 from public.bloqueios b where (b.usuario = f.autor and b.bloqueado = (select auth.uid())) or (b.usuario = (select auth.uid()) and b.bloqueado = f.autor))
$$;

create or replace function privado.joguei(id_ uuid) returns void language plpgsql security definer set search_path to '' as $$
begin
  if auth.uid() is null then return; end if;
  if not exists (select 1 from public.jogos j where j.id = id_ and j.autor <> auth.uid() and j.no_ar and not j.retirado) then return; end if;
  insert into privado.jogaram (jogo, usuario) values (id_, auth.uid()) on conflict do nothing;
  if found then update public.jogos j set jogadas = j.jogadas + 1 where j.id = id_; end if;
end $$;

-- Cada conta conta uma visita por dia em cada jogo. Uma linha por pessoa e jogo, para a tabela nao crescer com os dias.
create table privado.visitaram (
  jogo uuid not null references public.jogos(id) on delete cascade,
  usuario uuid not null references public.perfis(id) on delete cascade,
  dia date not null default current_date,
  primary key (jogo, usuario)
);
create index visitaram_usuario on privado.visitaram (usuario);
alter table privado.visitaram enable row level security;
create function privado.visitei(id_ uuid) returns void language plpgsql security definer set search_path to '' as $$
begin
  if auth.uid() is null then return; end if;
  if not exists (select 1 from public.jogos j where j.id = id_ and j.autor <> auth.uid() and j.no_ar and not j.retirado) then return; end if;
  insert into privado.visitaram as v (jogo, usuario) values (id_, auth.uid())
    on conflict (jogo, usuario) do update set dia = current_date where v.dia < current_date;
  if found then update public.jogos j set visitas = j.visitas + 1 where j.id = id_; end if;
end $$;
revoke all on function privado.visitei(uuid) from public, anon;
grant execute on function privado.visitei(uuid) to authenticated;
create function public.visitei(id_ uuid) returns void language sql security invoker set search_path to '' as $$ select privado.visitei(id_) $$;
revoke all on function public.visitei(uuid) from public, anon;
grant execute on function public.visitei(uuid) to authenticated;

-- O dono tira do ar (ou volta a por) e escreve o que ha de novo. Nulo = fica como esta.
create function privado.mudar_jogo(id_ uuid, no_ar_ boolean, novidades_ text) returns void language plpgsql security definer set search_path to '' as $$
begin
  if auth.uid() is null then raise exception 'Entre na sua conta.' using errcode = 'P0001'; end if;
  if char_length(novidades_) > 500 then raise exception 'O que há de novo: no máximo 500 letras.' using errcode = 'P0001'; end if;
  update public.jogos j set no_ar = coalesce(no_ar_, j.no_ar), novidades = coalesce(btrim(novidades_), j.novidades)
    where j.id = id_ and j.autor = auth.uid() and not j.retirado;
  if not found then raise exception 'Este jogo não é seu ou foi retirado.' using errcode = 'P0001'; end if;
end $$;
revoke all on function privado.mudar_jogo(uuid, boolean, text) from public, anon;
grant execute on function privado.mudar_jogo(uuid, boolean, text) to authenticated;
create function public.mudar_jogo(id_ uuid, no_ar_ boolean default null, novidades_ text default null) returns void language sql security invoker set search_path to '' as $$ select privado.mudar_jogo(id_, no_ar_, novidades_) $$;
revoke all on function public.mudar_jogo(uuid, boolean, text) from public, anon;
grant execute on function public.mudar_jogo(uuid, boolean, text) to authenticated;

-- ---------------------------------------------------------------- ver os meus dados (v060_o_que_joguei)
create function privado.o_que_joguei() returns jsonb language sql stable security definer set search_path to '' as $$
  select jsonb_build_object(
    'jogou', coalesce((select jsonb_agg(j.jogo) from privado.jogaram j where j.usuario = (select auth.uid())), '[]'::jsonb),
    'visitou', coalesce((select jsonb_agg(jsonb_build_object('jogo', v.jogo, 'dia', v.dia)) from privado.visitaram v where v.usuario = (select auth.uid())), '[]'::jsonb))
$$;
revoke all on function privado.o_que_joguei() from public, anon;
grant execute on function privado.o_que_joguei() to authenticated;
create function public.o_que_joguei() returns jsonb language sql stable security invoker set search_path to '' as $$ select privado.o_que_joguei() $$;
revoke all on function public.o_que_joguei() from public, anon;
grant execute on function public.o_que_joguei() to authenticated;
