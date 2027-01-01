-- Veyra 0.7.0: rankings, nuvem por jogador e quantos estao a jogar. So acrescentos.
-- Tudo fica em `privado`: a app so chega aqui pelas funcoes. Os pontos vem do aparelho de quem joga e podem ser
-- falsificados: um ranking nunca pode dar plumas nem nada que valha.

create table privado.rankings (
  id uuid primary key default gen_random_uuid(),
  jogo uuid not null references public.jogos(id) on delete cascade,
  nome text not null check (char_length(nome) between 1 and 30),
  maior boolean not null default true,       -- vem do editor, com o jogo
  limite numeric(18,3),                      -- o melhor resultado possivel; quem passa dele e recusado
  ativo boolean not null default true,       -- a versao publicada ainda o tem
  criado_em timestamptz not null default now(),
  unique (jogo, nome)
);
create table privado.pontos (
  ranking uuid not null references privado.rankings(id) on delete cascade,
  usuario uuid not null references public.perfis(id) on delete cascade,
  pontos numeric(18,3) not null,
  fora boolean not null default false,       -- o dono apagou: nao volta ate ele recomecar o ranking
  em timestamptz not null default now(),
  primary key (ranking, usuario)
);
create index pontos_ordem on privado.pontos (ranking, pontos, em) where not fora;
create index pontos_usuario on privado.pontos (usuario);
create table privado.nuvem (
  jogo uuid not null references public.jogos(id) on delete cascade,
  usuario uuid not null references public.perfis(id) on delete cascade,
  dados jsonb not null default '{}' check (jsonb_typeof(dados) = 'object' and octet_length(dados::text) <= 40000),
  em timestamptz not null default now(),
  primary key (jogo, usuario)
);
create index nuvem_usuario on privado.nuvem (usuario);
create table privado.jogando (
  usuario uuid primary key references public.perfis(id) on delete cascade,
  jogo uuid not null references public.jogos(id) on delete cascade,
  visto timestamptz not null default now()
);
create index jogando_jogo on privado.jogando (jogo, visto);
alter table privado.rankings enable row level security;
alter table privado.pontos enable row level security;
alter table privado.nuvem enable row level security;
alter table privado.jogando enable row level security;

-- Quem pode jogar: qualquer pessoa com conta, se o jogo estiver no ar; o dono, sempre.
create function privado.posso_jogar(id_ uuid) returns boolean language sql stable security definer set search_path to '' as $$
  select (select auth.uid()) is not null and exists (select 1 from public.jogos j where j.id = id_ and ((j.no_ar and not j.retirado) or j.autor = (select auth.uid())))
$$;

-- Os 100 primeiros de cada ranking e o meu lugar. Quem eu bloqueei (ou me bloqueou) nao aparece, mas conta para o lugar.
create function privado.quadros(id_ uuid) returns jsonb language sql stable security definer set search_path to '' as $$
  select coalesce(jsonb_agg(jsonb_build_object('id', r.id, 'nome', r.nome, 'maior', r.maior, 'limite', r.limite,
    'linhas', (
      select coalesce(jsonb_agg(jsonb_build_object('n', x.n, 'usuario', x.usuario, 'nome', p.usuario, 'avatar', p.avatar, 'pontos', x.pontos, 'eu', x.usuario = (select auth.uid())) order by x.n), '[]'::jsonb)
      from (select t.usuario, t.pontos, row_number() over (order by case when r.maior then -t.pontos else t.pontos end, t.em) as n
            from privado.pontos t where t.ranking = r.id and not t.fora order by n limit 100) x
      join public.perfis p on p.id = x.usuario
      where not exists (select 1 from public.bloqueios b where (b.usuario = x.usuario and b.bloqueado = (select auth.uid())) or (b.usuario = (select auth.uid()) and b.bloqueado = x.usuario))),
    'eu', (select jsonb_build_object('pontos', m.pontos, 'n', 1 + (select count(*) from privado.pontos t where t.ranking = r.id and not t.fora
             and (case when r.maior then t.pontos > m.pontos else t.pontos < m.pontos end or (t.pontos = m.pontos and t.em < m.em))))
           from privado.pontos m where m.ranking = r.id and m.usuario = (select auth.uid()) and not m.fora)
  ) order by r.criado_em, r.nome), '[]'::jsonb)
  from privado.rankings r where r.jogo = id_ and r.ativo
$$;

-- A pagina do jogo: rankings e quantos jogam agora.
create function privado.ao_vivo_do_jogo(id_ uuid) returns jsonb language sql stable security definer set search_path to '' as $$
  select case when exists (select 1 from public.jogos j where j.id = id_ and ((j.no_ar and not j.retirado) or j.autor = (select auth.uid())))
    then jsonb_build_object('jogando', (select count(*) from privado.jogando g where g.jogo = id_ and g.visto > now() - interval '100 seconds'), 'rankings', privado.quadros(id_)) end
$$;

-- O que o jogo recebe ao abrir.
create function privado.abrir_jogo(id_ uuid) returns jsonb language plpgsql security definer set search_path to '' as $$
begin
  if not privado.posso_jogar(id_) then return null; end if;
  return jsonb_build_object('nuvem', coalesce((select n.dados from privado.nuvem n where n.jogo = id_ and n.usuario = auth.uid()), '{}'::jsonb), 'rankings', privado.quadros(id_));
end $$;

-- O que o jogo mandou: so as chaves que mudaram (nulo apaga) e o melhor de cada ranking.
create function privado.do_jogo(id_ uuid, nuvem_ jsonb, pontos_ jsonb) returns jsonb language plpgsql security definer set search_path to '' as $$
declare eu uuid := auth.uid(); novo jsonb; k text; v jsonb; n numeric; r privado.rankings;
begin
  if not privado.posso_jogar(id_) then return null; end if;
  if jsonb_typeof(coalesce(nuvem_, '{}')) <> 'object' or jsonb_typeof(coalesce(pontos_, '{}')) <> 'object' or octet_length(coalesce(nuvem_, '{}')::text) > 60000 or octet_length(coalesce(pontos_, '{}')::text) > 4000 then
    raise exception 'O jogo mandou dados que não servem.' using errcode = 'P0001';
  end if;
  perform pg_advisory_xact_lock(hashtextextended(id_::text || eu::text, 70));
  if coalesce(nuvem_, '{}') <> '{}'::jsonb then
    for k, v in select * from jsonb_each(nuvem_) loop
      if char_length(k) not between 1 and 40 or jsonb_typeof(v) not in ('null', 'boolean', 'number', 'string') or char_length(v #>> '{}') > 1000 then
        raise exception 'O jogo mandou dados que não servem.' using errcode = 'P0001';
      end if;
    end loop;
    select jsonb_strip_nulls(coalesce((select x.dados from privado.nuvem x where x.jogo = id_ and x.usuario = eu), '{}'::jsonb) || nuvem_) into novo;
    if (select count(*) from jsonb_object_keys(novo)) > 50 or octet_length(novo::text) > 40000 then
      raise exception 'Este jogo já guardou tudo o que podia na nuvem.' using errcode = 'P0001';
    end if;
    insert into privado.nuvem as x (jogo, usuario, dados) values (id_, eu, novo)
      on conflict (jogo, usuario) do update set dados = excluded.dados, em = now();
  end if;
  for k, v in select * from jsonb_each(coalesce(pontos_, '{}')) loop
    continue when jsonb_typeof(v) <> 'number';
    n := (v #>> '{}')::numeric;
    continue when abs(n) > 1e12;
    n := round(n, 3);
    select * into r from privado.rankings x where x.jogo = id_ and x.nome = k and x.ativo;
    continue when not found or (r.limite is not null and case when r.maior then n > r.limite else n < r.limite end);
    insert into privado.pontos as t (ranking, usuario, pontos) values (r.id, eu, n)
      on conflict (ranking, usuario) do update set pontos = excluded.pontos, em = now()
      where not t.fora and case when r.maior then excluded.pontos > t.pontos else excluded.pontos < t.pontos end;
  end loop;
  return privado.quadros(id_);
end $$;

create function privado.estou_jogando(id_ uuid) returns void language plpgsql security definer set search_path to '' as $$
begin
  if id_ is null then
    delete from privado.jogando g where g.usuario = auth.uid();
  elsif privado.posso_jogar(id_) then
    insert into privado.jogando as g (usuario, jogo) values (auth.uid(), id_) on conflict (usuario) do update set jogo = excluded.jogo, visto = now();
  end if;
end $$;

create function privado.apagar_nuvem(id_ uuid) returns void language sql security definer set search_path to '' as
$$ delete from privado.nuvem n where n.jogo = id_ and n.usuario = (select auth.uid()) $$;

-- Ao publicar: os rankings que o jogo traz. Os que sairam escondem-se e guardam os resultados; mudar quem ganha recomeca.
create function privado.por_rankings(id_ uuid, lista_ jsonb) returns void language plpgsql security definer set search_path to '' as $$
declare x record;
begin
  if not exists (select 1 from public.jogos j where j.id = id_ and j.autor = auth.uid()) then raise exception 'Este jogo não é seu ou já não existe.' using errcode = 'P0001'; end if;
  if jsonb_typeof(lista_) <> 'array' or jsonb_array_length(lista_) > 10 then raise exception 'No máximo 10 rankings por jogo.' using errcode = 'P0001'; end if;
  perform pg_advisory_xact_lock(hashtextextended(id_::text, 71));
  update privado.rankings r set ativo = false where r.jogo = id_;
  for x in select l->>'nome' as nome, coalesce((l->>'maior')::boolean, true) as maior from jsonb_array_elements(lista_) l loop
    if x.nome is null or char_length(x.nome) not between 1 and 30 then raise exception 'Nome do ranking: 1 a 30 letras.' using errcode = 'P0001'; end if;
    delete from privado.pontos t using privado.rankings r where t.ranking = r.id and r.jogo = id_ and r.nome = x.nome and r.maior <> x.maior;
    insert into privado.rankings as r (jogo, nome, maior) values (id_, x.nome, x.maior)
      on conflict (jogo, nome) do update set ativo = true, limite = case when r.maior = excluded.maior then r.limite end, maior = excluded.maior;
  end loop;
  -- Nomes trocados muitas vezes nao enchem a tabela.
  delete from privado.rankings r where r.jogo = id_ and not r.ativo
    and r.id not in (select o.id from privado.rankings o where o.jogo = id_ and not o.ativo order by o.criado_em desc limit 10);
end $$;

create function privado.meu_ranking(id_ uuid) returns boolean language sql stable security definer set search_path to '' as
$$ select exists (select 1 from privado.rankings r join public.jogos j on j.id = r.jogo where r.id = id_ and j.autor = (select auth.uid())) $$;
create function privado.limite_do_ranking(id_ uuid, limite_ numeric) returns void language plpgsql security definer set search_path to '' as $$
begin
  if not privado.meu_ranking(id_) then raise exception 'Este jogo não é seu ou já não existe.' using errcode = 'P0001'; end if;
  if abs(limite_) > 1e12 then raise exception 'Esse número é grande demais.' using errcode = 'P0001'; end if;
  update privado.rankings r set limite = limite_ where r.id = id_;
  delete from privado.pontos t using privado.rankings r where r.id = id_ and t.ranking = r.id and not t.fora and r.limite is not null
    and case when r.maior then t.pontos > r.limite else t.pontos < r.limite end;
end $$;
-- Sem pessoa: recomeca tudo.
create function privado.apagar_pontos(id_ uuid, usuario_ uuid) returns void language plpgsql security definer set search_path to '' as $$
begin
  if not privado.meu_ranking(id_) then raise exception 'Este jogo não é seu ou já não existe.' using errcode = 'P0001'; end if;
  if usuario_ is null then delete from privado.pontos t where t.ranking = id_;
  else update privado.pontos t set fora = true where t.ranking = id_ and t.usuario = usuario_; end if;
end $$;

-- Ver os meus dados: tambem a nuvem e os pontos.
create or replace function privado.o_que_joguei() returns jsonb language sql stable security definer set search_path to '' as $$
  select jsonb_build_object(
    'jogou', coalesce((select jsonb_agg(j.jogo) from privado.jogaram j where j.usuario = (select auth.uid())), '[]'::jsonb),
    'visitou', coalesce((select jsonb_agg(jsonb_build_object('jogo', v.jogo, 'dia', v.dia)) from privado.visitaram v where v.usuario = (select auth.uid())), '[]'::jsonb),
    'nuvem', coalesce((select jsonb_agg(jsonb_build_object('jogo', n.jogo, 'dados', n.dados, 'em', n.em)) from privado.nuvem n where n.usuario = (select auth.uid())), '[]'::jsonb),
    'pontos', coalesce((select jsonb_agg(jsonb_build_object('jogo', r.jogo, 'ranking', r.nome, 'pontos', t.pontos, 'em', t.em)) from privado.pontos t join privado.rankings r on r.id = t.ranking where t.usuario = (select auth.uid())), '[]'::jsonb))
$$;

-- ---------------------------------------------------------------- portas
revoke all on function privado.posso_jogar(uuid), privado.quadros(uuid), privado.meu_ranking(uuid) from public, anon, authenticated;
revoke all on function privado.ao_vivo_do_jogo(uuid), privado.abrir_jogo(uuid), privado.do_jogo(uuid,jsonb,jsonb), privado.estou_jogando(uuid), privado.apagar_nuvem(uuid),
  privado.por_rankings(uuid,jsonb), privado.limite_do_ranking(uuid,numeric), privado.apagar_pontos(uuid,uuid) from public, anon;
grant execute on function privado.abrir_jogo(uuid), privado.do_jogo(uuid,jsonb,jsonb), privado.estou_jogando(uuid), privado.apagar_nuvem(uuid),
  privado.por_rankings(uuid,jsonb), privado.limite_do_ranking(uuid,numeric), privado.apagar_pontos(uuid,uuid) to authenticated;
grant execute on function privado.ao_vivo_do_jogo(uuid) to anon, authenticated;

create function public.ao_vivo_do_jogo(id_ uuid) returns jsonb language sql stable security invoker set search_path to '' as $$ select privado.ao_vivo_do_jogo(id_) $$;
create function public.abrir_jogo(id_ uuid) returns jsonb language sql security invoker set search_path to '' as $$ select privado.abrir_jogo(id_) $$;
create function public.do_jogo(id_ uuid, nuvem_ jsonb, pontos_ jsonb) returns jsonb language sql security invoker set search_path to '' as $$ select privado.do_jogo(id_, nuvem_, pontos_) $$;
create function public.estou_jogando(id_ uuid) returns void language sql security invoker set search_path to '' as $$ select privado.estou_jogando(id_) $$;
create function public.apagar_nuvem(id_ uuid) returns void language sql security invoker set search_path to '' as $$ select privado.apagar_nuvem(id_) $$;
create function public.por_rankings(id_ uuid, lista_ jsonb) returns void language sql security invoker set search_path to '' as $$ select privado.por_rankings(id_, lista_) $$;
create function public.limite_do_ranking(id_ uuid, limite_ numeric) returns void language sql security invoker set search_path to '' as $$ select privado.limite_do_ranking(id_, limite_) $$;
create function public.apagar_pontos(id_ uuid, usuario_ uuid) returns void language sql security invoker set search_path to '' as $$ select privado.apagar_pontos(id_, usuario_) $$;
revoke all on function public.ao_vivo_do_jogo(uuid), public.abrir_jogo(uuid), public.do_jogo(uuid,jsonb,jsonb), public.estou_jogando(uuid), public.apagar_nuvem(uuid),
  public.por_rankings(uuid,jsonb), public.limite_do_ranking(uuid,numeric), public.apagar_pontos(uuid,uuid) from public, anon;
grant execute on function public.abrir_jogo(uuid), public.do_jogo(uuid,jsonb,jsonb), public.estou_jogando(uuid), public.apagar_nuvem(uuid),
  public.por_rankings(uuid,jsonb), public.limite_do_ranking(uuid,numeric), public.apagar_pontos(uuid,uuid) to authenticated;
grant execute on function public.ao_vivo_do_jogo(uuid) to anon, authenticated;
