-- Veyra 0.8.0: plumas (carteira, doar, quem doou, agradecimento). So acrescentos.
-- O saldo vive aqui e so estas funcoes lhe mexem. Cada pluma guarda de onde veio:
--   comprada  : paga com dinheiro (ainda nao se vende)
--   ganha     : um criador recebeu-a de plumas compradas. A unica que um dia pode virar dinheiro
--   oferecida : dada pela conta oficial, ou passada adiante. Doa-se, nunca vira dinheiro
--   gastar    : de anuncios (0.9.0). So serve para gastar: nao se doa nem vira dinheiro
-- Os pontos dos rankings nunca dao plumas: vem do aparelho de quem joga.

create table privado.oficiais (usuario uuid primary key references public.perfis(id) on delete cascade);
create table privado.carteiras (
  usuario uuid not null references public.perfis(id) on delete cascade,
  tipo text not null check (tipo in ('comprada', 'ganha', 'oferecida', 'gastar')),
  saldo bigint not null default 0 check (saldo >= 0),
  primary key (usuario, tipo)
);
create table privado.doacoes (
  id uuid primary key,                       -- vem da app: repetir o pedido nao doa duas vezes
  de uuid references public.perfis(id) on delete set null,
  para uuid references public.perfis(id) on delete set null,
  jogo uuid references public.jogos(id) on delete set null,
  quanto integer not null check (quanto > 0),
  taxa integer not null check (taxa >= 0),
  partes jsonb not null,                     -- o que saiu, por origem
  recebidas jsonb not null,                  -- o que entrou, por origem
  em timestamptz not null default now()
);
create index doacoes_de on privado.doacoes (de, em);
create index doacoes_para on privado.doacoes (para);
create index doacoes_jogo on privado.doacoes (jogo);
create table privado.movimentos (
  id uuid primary key default gen_random_uuid(),
  usuario uuid not null references public.perfis(id) on delete cascade,
  motivo text not null check (motivo in ('doou', 'recebeu', 'presente', 'deu')),
  quanto integer not null,                   -- negativo quando sai
  partes jsonb not null,
  outro uuid references public.perfis(id) on delete set null,
  jogo uuid references public.jogos(id) on delete set null,
  doacao uuid references privado.doacoes(id) on delete set null,
  pedido uuid,
  texto text not null default '' check (char_length(texto) <= 60),
  em timestamptz not null default now()
);
create index movimentos_usuario on privado.movimentos (usuario, em desc);
create index movimentos_outro on privado.movimentos (outro);
create index movimentos_jogo on privado.movimentos (jogo);
create index movimentos_doacao on privado.movimentos (doacao);
create unique index movimentos_pedido on privado.movimentos (pedido) where pedido is not null;
create table privado.agradecimentos (
  usuario uuid primary key references public.perfis(id) on delete cascade,
  texto text not null check (char_length(texto) <= 120),
  cor text not null check (cor in ('ouro', 'menta', 'azul', 'rosa', 'roxo')),
  efeito text not null check (efeito in ('plumas', 'confetes', 'coracoes', 'estrelas', 'nenhum'))
);
alter table privado.oficiais enable row level security;
alter table privado.carteiras enable row level security;
alter table privado.doacoes enable row level security;
alter table privado.movimentos enable row level security;
alter table privado.agradecimentos enable row level security;

alter table public.notificacoes add column quanto integer;
alter table public.notificacoes drop constraint notificacoes_tipo_check;
alter table public.notificacoes add constraint notificacoes_tipo_check check (tipo in ('seguir', 'curtida', 'comentario', 'resposta', 'doacao', 'plumas'));

-- Ninguem se faz passar pela Veyra. Sem sessao (quem cuida do servidor) nao ha limite.
create function privado.nome_reservado() returns trigger language plpgsql security definer set search_path to '' as $$
begin
  if auth.uid() is not null and (tg_op = 'INSERT' or new.usuario is distinct from old.usuario)
    and new.usuario ~ '^_*(veyra|admin|moderador|moderator|suporte|support|oficial|official)' then
    raise exception 'Esse nome é reservado. Escolha outro.' using errcode = 'P0001';
  end if;
  return new;
end $$;
create trigger t_nome_reservado before insert or update of usuario on public.perfis for each row execute function privado.nome_reservado();

create function privado.sou_oficial() returns boolean language sql stable security definer set search_path to '' as
$$ select exists (select 1 from privado.oficiais o where o.usuario = (select auth.uid())) $$;

-- Soma (ou tira, com sinal -1) as partes a uma carteira. Um saldo negativo e recusado pela propria tabela.
create function privado.somar_plumas(u uuid, partes_ jsonb, sinal integer) returns void language plpgsql security definer set search_path to '' as $$
declare k text; v text;
begin
  for k, v in select * from jsonb_each_text(partes_) loop
    insert into privado.carteiras as c (usuario, tipo, saldo) values (u, k, 0) on conflict do nothing;
    update privado.carteiras c set saldo = c.saldo + sinal * v::bigint where c.usuario = u and c.tipo = k;
  end loop;
end $$;

create function privado.hoje_doei(u uuid) returns integer language sql stable security definer set search_path to '' as
$$ select coalesce(sum(d.quanto), 0)::integer from privado.doacoes d where d.de = u and d.em > now() - interval '1 day' $$;

-- O que se pode doar: tudo menos as de anuncio.
create function privado.para_doar(u uuid) returns bigint language sql stable security definer set search_path to '' as
$$ select coalesce(sum(c.saldo), 0)::bigint from privado.carteiras c where c.usuario = u and c.tipo <> 'gastar' $$;

create function privado.agradecimento_de(u uuid) returns jsonb language sql stable security definer set search_path to '' as
$$ select coalesce((select jsonb_build_object('texto', a.texto, 'cor', a.cor, 'efeito', a.efeito) from privado.agradecimentos a where a.usuario = u), jsonb_build_object('texto', '', 'cor', 'ouro', 'efeito', 'plumas')) $$;

create function privado.carteira() returns jsonb language sql stable security definer set search_path to '' as $$
  select case when (select auth.uid()) is not null then jsonb_build_object(
    'total', (select coalesce(sum(c.saldo), 0) from privado.carteiras c where c.usuario = (select auth.uid())),
    'doar', privado.para_doar((select auth.uid())),
    'hoje', greatest(0, 1000 - privado.hoje_doei((select auth.uid()))),
    'doa_em', (select case when u.created_at > now() - interval '3 days' then u.created_at + interval '3 days' end from auth.users u where u.id = (select auth.uid())),
    'oficial', privado.sou_oficial(),
    'taxas', case when privado.sou_oficial() then (select coalesce(sum(d.taxa), 0) from privado.doacoes d) end,
    'agradecimento', privado.agradecimento_de((select auth.uid())),
    'movimentos', coalesce((select jsonb_agg(to_jsonb(x) order by x.em desc) from (
      select m.id, m.motivo, m.quanto, m.texto, m.em, p.usuario as nome, p.avatar, m.jogo, b.titulo as jogo_titulo
      from privado.movimentos m left join public.perfis p on p.id = m.outro left join public.publicacoes b on b.id = m.jogo
      where m.usuario = (select auth.uid()) order by m.em desc limit 60) x), '[]'::jsonb)) end
$$;

-- A um jogo (vai para quem o fez) ou a uma pessoa. 10% ficam para a Veyra.
create function privado.doar(pedido_ uuid, jogo_ uuid, pessoa_ uuid, quanto_ integer) returns jsonb language plpgsql security definer set search_path to '' as $$
declare eu uuid := auth.uid(); quem uuid; oficial boolean; falta integer; n integer; t text; saem jsonb := '{}'; entram jsonb := '{}'; taxa_ integer; resto integer; s bigint; f privado.doacoes;
begin
  if eu is null then raise exception 'Entre na sua conta para doar.' using errcode = 'P0001'; end if;
  if pedido_ is null or (jogo_ is null) = (pessoa_ is null) then raise exception 'Este pedido não serve.' using errcode = 'P0001'; end if;
  if jogo_ is not null then
    select j.autor into quem from public.jogos j where j.id = jogo_ and j.no_ar and not j.retirado;
    if quem is null then raise exception 'Este jogo já não está na Veyra.' using errcode = 'P0001'; end if;
  else
    select p.id into quem from public.perfis p where p.id = pessoa_;
    if quem is null then raise exception 'Este perfil não existe mais.' using errcode = 'P0001'; end if;
  end if;
  if quem = eu then raise exception 'Não dá para doar a si mesmo.' using errcode = 'P0001'; end if;
  -- Sempre pela mesma ordem, para duas pessoas que doam uma a outra nao ficarem presas.
  perform pg_advisory_xact_lock(hashtextextended(least(eu, quem)::text, 80));
  perform pg_advisory_xact_lock(hashtextextended(greatest(eu, quem)::text, 80));
  select * into f from privado.doacoes d where d.id = pedido_;
  if found then
    if f.de is distinct from eu then raise exception 'Este pedido não serve.' using errcode = 'P0001'; end if;
    return jsonb_build_object('quanto', f.quanto, 'recebe', f.quanto - f.taxa, 'agradecimento', privado.agradecimento_de(f.para));
  end if;
  if exists (select 1 from public.bloqueios b where (b.usuario = quem and b.bloqueado = eu) or (b.usuario = eu and b.bloqueado = quem)) then
    raise exception 'Você não pode doar a esta pessoa.' using errcode = 'P0001';
  end if;
  oficial := privado.sou_oficial();
  if quanto_ is null or quanto_ < 10 or quanto_ > (case when oficial then 100000 else 1000 end) then
    raise exception 'Doe de 10 a 1000 plumas de cada vez.' using errcode = 'P0001';
  end if;
  if oficial then
    saem := jsonb_build_object('oferecida', quanto_);
  else
    if exists (select 1 from auth.users u where u.id = eu and u.created_at > now() - interval '3 days') then
      raise exception 'Contas novas podem doar depois de 3 dias.' using errcode = 'P0001';
    end if;
    if privado.hoje_doei(eu) + quanto_ > 1000 then raise exception 'Você chegou ao limite de 1000 plumas por dia. Volte amanhã.' using errcode = 'P0001'; end if;
    if privado.para_doar(eu) < quanto_ then raise exception 'Você não tem plumas suficientes para doar.' using errcode = 'P0001'; end if;
    falta := quanto_;
    foreach t in array array['oferecida', 'comprada', 'ganha'] loop
      select c.saldo into s from privado.carteiras c where c.usuario = eu and c.tipo = t for update;
      n := least(falta, coalesce(s, 0));
      if n > 0 then saem := saem || jsonb_build_object(t, n); falta := falta - n; end if;
    end loop;
    perform privado.somar_plumas(eu, saem, -1);
  end if;
  taxa_ := quanto_ / 10;
  resto := taxa_;
  foreach t in array array['oferecida', 'ganha', 'comprada'] loop
    n := coalesce((saem ->> t)::integer, 0);
    s := least(n, resto);
    resto := resto - s;
    n := n - s;
    if n > 0 then
      -- So o que alguem comprou passa a `ganha`. Passar plumas adiante nao as torna dinheiro.
      if t = 'comprada' then entram := entram || jsonb_build_object('ganha', n);
      else entram := entram || jsonb_build_object('oferecida', coalesce((entram ->> 'oferecida')::integer, 0) + n); end if;
    end if;
  end loop;
  perform privado.somar_plumas(quem, entram, 1);
  insert into privado.doacoes (id, de, para, jogo, quanto, taxa, partes, recebidas) values (pedido_, eu, quem, jogo_, quanto_, taxa_, saem, entram);
  insert into privado.movimentos (usuario, motivo, quanto, partes, outro, jogo, doacao) values
    (eu, 'doou', -quanto_, saem, quem, jogo_, pedido_), (quem, 'recebeu', quanto_ - taxa_, entram, eu, jogo_, pedido_);
  insert into public.notificacoes (destino, origem, tipo, alvo_tipo, alvo_id, quanto) values (quem, eu, 'doacao', case when jogo_ is not null then 'jogo' end, jogo_::text, quanto_);
  return jsonb_build_object('quanto', quanto_, 'recebe', quanto_ - taxa_, 'agradecimento', privado.agradecimento_de(quem));
end $$;

-- So a conta oficial: eventos e testes. Fica tudo registado, e nunca vira dinheiro.
create function privado.dar_plumas(pedido_ uuid, usuario_ text, quanto_ integer, texto_ text) returns void language plpgsql security definer set search_path to '' as $$
declare eu uuid := auth.uid(); quem uuid; p jsonb;
begin
  if not privado.sou_oficial() then raise exception 'Só a conta oficial da Veyra pode dar plumas.' using errcode = 'P0001'; end if;
  if quanto_ is null or quanto_ not between 1 and 100000 then raise exception 'Dê de 1 a 100000 plumas de cada vez.' using errcode = 'P0001'; end if;
  if pedido_ is null or char_length(coalesce(texto_, '')) > 60 then raise exception 'Este pedido não serve.' using errcode = 'P0001'; end if;
  select f.id into quem from public.perfis f where f.usuario = lower(btrim(usuario_, ' @'));
  if quem is null then raise exception 'Não há ninguém com esse nome.' using errcode = 'P0001'; end if;
  if quem = eu then raise exception 'A conta oficial não precisa de plumas.' using errcode = 'P0001'; end if;
  perform pg_advisory_xact_lock(hashtextextended(pedido_::text, 81));
  if exists (select 1 from privado.movimentos m where m.pedido = pedido_) then return; end if;
  p := jsonb_build_object('oferecida', quanto_);
  perform privado.somar_plumas(quem, p, 1);
  insert into privado.movimentos (usuario, motivo, quanto, partes, outro, texto, pedido) values
    (quem, 'presente', quanto_, p, eu, coalesce(btrim(texto_), ''), pedido_), (eu, 'deu', -quanto_, p, quem, coalesce(btrim(texto_), ''), null);
  insert into public.notificacoes (destino, origem, tipo, quanto) values (quem, eu, 'plumas', quanto_);
end $$;

create function privado.por_agradecimento(texto_ text, cor_ text, efeito_ text) returns void language plpgsql security definer set search_path to '' as $$
begin
  if auth.uid() is null then raise exception 'Entre na sua conta.' using errcode = 'P0001'; end if;
  if char_length(btrim(coalesce(texto_, ''))) > 120 then raise exception 'O agradecimento tem no máximo 120 letras.' using errcode = 'P0001'; end if;
  if texto_ ~* '(https?:|www\.|[a-z0-9-]+\.(com|net|org|io|gg|tv|br|pt|cv|me|app|link|ly|xyz|site|be|co|dev|store|shop|online)\M)' then raise exception 'O agradecimento não pode ter links.' using errcode = 'P0001'; end if;
  insert into privado.agradecimentos as a (usuario, texto, cor, efeito) values (auth.uid(), btrim(coalesce(texto_, '')), cor_, efeito_)
    on conflict (usuario) do update set texto = excluded.texto, cor = excluded.cor, efeito = excluded.efeito;
end $$;

-- Quem doou, do maior para o menor. De um jogo, ou de uma pessoa (jogos e perfil juntos).
create function privado.quem_doou(jogo_ uuid, pessoa_ uuid, quantos integer) returns jsonb language sql stable security definer set search_path to '' as $$
  with s as (
    select d.de, sum(d.quanto)::bigint as quanto, min(d.em) as em from privado.doacoes d
    where d.de is not null and case when jogo_ is not null then d.jogo = jogo_ else d.para = pessoa_ end group by d.de),
  o as (select s.*, row_number() over (order by s.quanto desc, s.em) as n from s)
  select jsonb_build_object(
    'pessoas', (select count(*) from s), 'total', (select coalesce(sum(s.quanto), 0) from s),
    'linhas', coalesce((select jsonb_agg(jsonb_build_object('n', o.n, 'usuario', o.de, 'nome', p.usuario, 'avatar', p.avatar, 'pontos', o.quanto, 'eu', o.de = (select auth.uid())) order by o.n)
      from o join public.perfis p on p.id = o.de where o.n <= quantos
        and not exists (select 1 from public.bloqueios b where (b.usuario = o.de and b.bloqueado = (select auth.uid())) or (b.usuario = (select auth.uid()) and b.bloqueado = o.de))), '[]'::jsonb),
    'eu', (select jsonb_build_object('n', o.n, 'pontos', o.quanto) from o where o.de = (select auth.uid())))
$$;
create function privado.doadores(jogo_ uuid, pessoa_ uuid) returns jsonb language sql stable security definer set search_path to '' as $$
  select case when jogo_ is null or exists (select 1 from public.jogos j where j.id = jogo_ and ((j.no_ar and not j.retirado) or j.autor = (select auth.uid())))
    then privado.quem_doou(jogo_, pessoa_, 100) end
$$;

create or replace function privado.ao_vivo_do_jogo(id_ uuid) returns jsonb language sql stable security definer set search_path to '' as $$
  select case when exists (select 1 from public.jogos j where j.id = id_ and ((j.no_ar and not j.retirado) or j.autor = (select auth.uid())))
    then jsonb_build_object('jogando', (select count(*) from privado.jogando g where g.jogo = id_ and g.visto > now() - interval '100 seconds'), 'rankings', privado.quadros(id_), 'doadores', privado.quem_doou(id_, null, 3)) end
$$;

-- Ver os meus dados: tambem as plumas.
create or replace function privado.o_que_joguei() returns jsonb language sql stable security definer set search_path to '' as $$
  select jsonb_build_object(
    'jogou', coalesce((select jsonb_agg(j.jogo) from privado.jogaram j where j.usuario = (select auth.uid())), '[]'::jsonb),
    'visitou', coalesce((select jsonb_agg(jsonb_build_object('jogo', v.jogo, 'dia', v.dia)) from privado.visitaram v where v.usuario = (select auth.uid())), '[]'::jsonb),
    'nuvem', coalesce((select jsonb_agg(jsonb_build_object('jogo', n.jogo, 'dados', n.dados, 'em', n.em)) from privado.nuvem n where n.usuario = (select auth.uid())), '[]'::jsonb),
    'pontos', coalesce((select jsonb_agg(jsonb_build_object('jogo', r.jogo, 'ranking', r.nome, 'pontos', t.pontos, 'em', t.em)) from privado.pontos t join privado.rankings r on r.id = t.ranking where t.usuario = (select auth.uid())), '[]'::jsonb),
    'plumas', coalesce((select jsonb_object_agg(c.tipo, c.saldo) from privado.carteiras c where c.usuario = (select auth.uid())), '{}'::jsonb),
    'movimentos', coalesce((select jsonb_agg(jsonb_build_object('motivo', m.motivo, 'quanto', m.quanto, 'partes', m.partes, 'outro', m.outro, 'jogo', m.jogo, 'texto', m.texto, 'em', m.em) order by m.em) from privado.movimentos m where m.usuario = (select auth.uid())), '[]'::jsonb),
    'agradecimento', privado.agradecimento_de((select auth.uid())))
$$;

-- Uma denuncia de perfil leva tambem o agradecimento.
create or replace function privado.ao_denunciar() returns trigger language plpgsql security definer set search_path to '' as $$
begin
  if (select count(*) from public.denuncias d where d.autor = new.autor and d.criado_em > now() - interval '1 day') >= 30 then
    raise exception 'Muitas denúncias hoje. Tente amanhã.' using errcode = 'P0001';
  end if;
  if new.alvo_tipo = 'ajuda' then return new; end if;
  if exists (select 1 from public.denuncias d where d.autor = new.autor and d.alvo_tipo = new.alvo_tipo and d.alvo_id = new.alvo_id and d.estado = 'aberta') then return null; end if;
  if new.alvo_tipo = 'post' then
    select jsonb_build_object('dono', p.autor, 'titulo', p.titulo, 'texto', p.descricao, 'extras', p.extras) into new.copia from public.publicacoes p where p.id::text = new.alvo_id;
  elsif new.alvo_tipo = 'jogo' then
    select jsonb_build_object('dono', p.autor, 'titulo', p.titulo, 'texto', p.descricao, 'extras', p.extras, 'codigo', j.codigo, 'arquivo', j.arquivo, 'versao', j.versao)
      into new.copia from public.publicacoes p join public.jogos j on j.id = p.id where p.id::text = new.alvo_id;
  elsif new.alvo_tipo = 'comentario' then
    select jsonb_build_object('dono', c.autor, 'texto', c.texto) into new.copia from public.comentarios c where c.id::text = new.alvo_id;
  else
    select jsonb_build_object('dono', f.id, 'usuario', f.usuario, 'nome', f.nome, 'bio', f.bio, 'avatar', f.avatar, 'banner', f.banner, 'redes', f.redes, 'agradecimento', privado.agradecimento_de(f.id) ->> 'texto') into new.copia from public.perfis f where f.id::text = new.alvo_id;
  end if;
  if new.copia is null then raise exception 'Isto já não existe.' using errcode = 'P0001'; end if;
  return new;
end $$;

-- ---------------------------------------------------------------- portas
revoke all on function privado.nome_reservado(), privado.sou_oficial(), privado.somar_plumas(uuid,jsonb,integer), privado.hoje_doei(uuid), privado.para_doar(uuid), privado.agradecimento_de(uuid), privado.quem_doou(uuid,uuid,integer) from public, anon, authenticated;
revoke all on function privado.carteira(), privado.doar(uuid,uuid,uuid,integer), privado.dar_plumas(uuid,text,integer,text), privado.por_agradecimento(text,text,text), privado.doadores(uuid,uuid) from public, anon;
grant execute on function privado.carteira(), privado.doar(uuid,uuid,uuid,integer), privado.dar_plumas(uuid,text,integer,text), privado.por_agradecimento(text,text,text) to authenticated;
grant execute on function privado.doadores(uuid,uuid) to anon, authenticated;

create function public.carteira() returns jsonb language sql stable security invoker set search_path to '' as $$ select privado.carteira() $$;
create function public.doar(pedido_ uuid, jogo_ uuid, pessoa_ uuid, quanto_ integer) returns jsonb language sql security invoker set search_path to '' as $$ select privado.doar(pedido_, jogo_, pessoa_, quanto_) $$;
create function public.dar_plumas(pedido_ uuid, usuario_ text, quanto_ integer, texto_ text) returns void language sql security invoker set search_path to '' as $$ select privado.dar_plumas(pedido_, usuario_, quanto_, texto_) $$;
create function public.por_agradecimento(texto_ text, cor_ text, efeito_ text) returns void language sql security invoker set search_path to '' as $$ select privado.por_agradecimento(texto_, cor_, efeito_) $$;
create function public.doadores(jogo_ uuid, pessoa_ uuid) returns jsonb language sql stable security invoker set search_path to '' as $$ select privado.doadores(jogo_, pessoa_) $$;
revoke all on function public.carteira(), public.doar(uuid,uuid,uuid,integer), public.dar_plumas(uuid,text,integer,text), public.por_agradecimento(text,text,text), public.doadores(uuid,uuid) from public, anon;
grant execute on function public.carteira(), public.doar(uuid,uuid,uuid,integer), public.dar_plumas(uuid,text,integer,text), public.por_agradecimento(text,text,text) to authenticated;
grant execute on function public.doadores(uuid,uuid) to anon, authenticated;
