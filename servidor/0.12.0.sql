-- Veyra 0.12.0: o Ninho (loja) com molduras, temas e efeitos de perfil, pagos com plumas. So acrescentos.
-- O preco vem sempre daqui: a app diz so o que quer. O que se compra fica para sempre e nao se desfaz.

create table privado.loja (
  id text primary key check (id ~ '^[a-z_]{2,24}$'),
  tipo text not null check (tipo in ('moldura', 'tema', 'efeito', 'nome', 'fonte', 'pack')),
  preco integer not null check (preco > 0),
  ordem integer not null,
  a_venda boolean not null default true,
  -- Os feitos no Painel da equipe trazem o nome e a receita do desenho; os outros ja vem desenhados na app.
  nome text check (char_length(nome) between 2 and 24),
  dados jsonb check (jsonb_typeof(dados) = 'object' and char_length(dados::text) <= 1000),
  limite integer check (limite between 1 and 1000000),
  ate timestamptz,
  em timestamptz not null default now()
);
create table privado.itens (
  usuario uuid not null references public.perfis(id) on delete cascade,
  item text not null references privado.loja(id),
  preco integer not null,
  em timestamptz not null default now(),
  primary key (usuario, item)
);
create index itens_item on privado.itens (item);
alter table privado.loja enable row level security;
alter table privado.itens enable row level security;
revoke all on table privado.loja, privado.itens from public, anon, authenticated;

insert into privado.loja (id, tipo, preco, ordem) values
  ('m_blocos', 'moldura', 300, 1), ('m_outono', 'moldura', 400, 2), ('m_vagalumes', 'moldura', 500, 3), ('m_cometa', 'moldura', 500, 4),
  ('m_asas', 'moldura', 600, 5), ('m_lua', 'moldura', 700, 6), ('m_plumas', 'moldura', 800, 7), ('m_cristais', 'moldura', 900, 8),
  ('t_floresta', 'tema', 400, 1), ('t_oceano', 'tema', 400, 2), ('t_doce', 'tema', 500, 3), ('t_brasa', 'tema', 500, 4), ('t_poente', 'tema', 600, 5), ('t_galaxia', 'tema', 800, 6),
  ('e_outono', 'efeito', 500, 1), ('e_estrelas', 'efeito', 600, 2), ('e_plumas', 'efeito', 700, 3),
  ('e_bolhas', 'efeito', 500, 4), ('e_fogos', 'efeito', 600, 5), ('e_aurora', 'efeito', 700, 6), ('e_chamas', 'efeito', 800, 7), ('e_asas', 'efeito', 900, 8),
  ('n_onda', 'nome', 300, 1), ('n_escrito', 'nome', 300, 2), ('n_gelo', 'nome', 400, 3), ('n_ouro', 'nome', 500, 4), ('n_neon', 'nome', 500, 5), ('n_fogo', 'nome', 600, 6), ('n_arcoiris', 'nome', 700, 7),
  ('f_pincel', 'fonte', 300, 1), ('f_quadrinhos', 'fonte', 300, 2), ('f_manuscrita', 'fonte', 300, 3), ('f_pixel', 'fonte', 400, 4), ('f_futuro', 'fonte', 400, 5), ('f_terror', 'fonte', 400, 6);
-- Um pack tem em `dados` o que traz.
insert into privado.loja (id, tipo, preco, ordem, dados) values
  ('p_outono', 'pack', 1100, 1, '{"itens": ["m_outono", "t_brasa", "e_outono"]}'),
  ('p_veyra', 'pack', 1500, 2, '{"itens": ["m_plumas", "t_floresta", "e_plumas"]}'),
  ('p_noite', 'pack', 1600, 3, '{"itens": ["m_lua", "t_galaxia", "e_estrelas"]}');

-- O que cada um esta a usar, para os outros verem. Copia para mostrar: quem tem o que esta em `itens`.
alter table public.perfis add column visual jsonb not null default '{}';
create or replace function privado.apagada_fixa() returns trigger language plpgsql set search_path to '' as $$
begin
  if current_user in ('anon', 'authenticated') then
    new.apagada := case when tg_op = 'INSERT' then false else old.apagada end;
    new.cargos := case when tg_op = 'INSERT' then '{}' else old.cargos end;
    new.visual := case when tg_op = 'INSERT' then '{}' else old.visual end;
  end if;
  return new;
end $$;
-- Uma conta apagada fica sem enfeites.
create function privado.apagada_sem_visual() returns trigger language plpgsql set search_path to '' as $$
begin new.visual := '{}'; return new; end $$;
create trigger t_apagada_sem_visual before update on public.perfis for each row when (new.apagada and not old.apagada) execute function privado.apagada_sem_visual();

alter table privado.movimentos drop constraint movimentos_motivo_check;
alter table privado.movimentos add constraint movimentos_motivo_check check (motivo in ('doou', 'recebeu', 'presente', 'deu', 'comprou'));

create function privado.vende(l privado.loja) returns boolean language sql stable set search_path to '' as
$$ select l.a_venda and (l.ate is null or l.ate > now()) $$;

-- Quanto custa a esta pessoa. Num pack, o que ela ja tem desconta-se na mesma proporcao.
create function privado.preco_para(l privado.loja, u uuid) returns integer language sql stable security definer set search_path to '' as $$
  select case when l.tipo <> 'pack' then l.preco else coalesce((
    select ceil(l.preco::numeric * coalesce(sum(x.preco) filter (where i.usuario is null), 0) / nullif(sum(x.preco), 0))::integer
    from privado.loja x left join privado.itens i on i.item = x.id and i.usuario = u where l.dados -> 'itens' ? x.id), l.preco) end
$$;
-- Entrega um item; de um pack, tambem o que ele traz.
create function privado.entregar(u uuid, id_ text, preco_ integer) returns void language sql security definer set search_path to '' as $$
  insert into privado.itens (usuario, item, preco) select u, x.id, case when x.id = id_ then preco_ else 0 end
  from privado.loja l join privado.loja x on x.id = l.id or (l.tipo = 'pack' and l.dados -> 'itens' ? x.id) where l.id = id_ on conflict do nothing
$$;

create function privado.ver_loja() returns jsonb language sql stable security definer set search_path to '' as $$
  select case when (select auth.uid()) is not null then jsonb_build_object(
    'itens', (select coalesce(jsonb_agg(jsonb_build_object('id', l.id, 'tipo', l.tipo, 'preco', privado.preco_para(l, (select auth.uid())), 'cheio', l.preco, 'nome', l.nome, 'dados', l.dados, 'meu', i.usuario is not null,
        'vende', privado.vende(l), 'ate', l.ate, 'limite', l.limite, 'restam', case when l.limite is not null then greatest(0, l.limite - (select count(*) from privado.itens y where y.item = l.id)) end) order by l.tipo, l.dados is null, l.ordem, l.em desc), '[]'::jsonb)
      from privado.loja l left join privado.itens i on i.item = l.id and i.usuario = (select auth.uid()) where privado.vende(l) or i.usuario is not null),
    'usando', (select p.visual from public.perfis p where p.id = (select auth.uid())),
    'total', (select coalesce(sum(c.saldo), 0) from privado.carteiras c where c.usuario = (select auth.uid())),
    'oficial', privado.sou_oficial()) end
$$;

-- [preco_]: o que a pessoa viu. Se mudou entretanto, nao se cobra outro sem ela saber.
create function privado.comprar(item_ text, preco_ integer) returns jsonb language plpgsql security definer set search_path to '' as $$
declare eu uuid := auth.uid(); l privado.loja; falta integer; custa integer; n integer; s bigint; t text; saem jsonb := '{}';
begin
  if eu is null then raise exception 'Entre na sua conta para comprar.' using errcode = 'P0001'; end if;
  -- A mesma tranca do doar: gastar em dois aparelhos ao mesmo tempo nao passa o saldo.
  perform pg_advisory_xact_lock(hashtextextended(eu::text, 80));
  -- Repetir (a internet caiu a meio) nao cobra duas vezes.
  if exists (select 1 from privado.itens i where i.usuario = eu and i.item = item_) then return privado.ver_loja(); end if;
  select * into l from privado.loja x where x.id = item_ for update;
  if not found then raise exception 'Isto já não está no Ninho.' using errcode = 'P0001'; end if;
  if not privado.vende(l) then raise exception 'Isto já não está à venda.' using errcode = 'P0001'; end if;
  -- Com a linha presa, dois ao mesmo tempo nao levam o mesmo ultimo.
  if l.limite is not null and (select count(*) from privado.itens i where i.item = item_) >= l.limite then raise exception 'Esgotou.' using errcode = 'P0001'; end if;
  if l.tipo = 'pack' and exists (select 1 from privado.loja x where l.dados -> 'itens' ? x.id and x.limite is not null and not exists (select 1 from privado.itens i where i.usuario = eu and i.item = x.id)
      and (select count(*) from privado.itens i where i.item = x.id) >= x.limite) then raise exception 'Esgotou.' using errcode = 'P0001'; end if;
  custa := privado.preco_para(l, eu);
  if custa = 0 then raise exception 'Você já tem tudo o que vem neste pack.' using errcode = 'P0001'; end if;
  if preco_ is distinct from custa then raise exception 'O preço mudou. Abra o Ninho de novo.' using errcode = 'P0001'; end if;
  if not privado.sou_oficial() then
    falta := custa;
    -- Primeiro as que so servem para gastar; por ultimo as que um dia podem virar dinheiro.
    foreach t in array array['gastar', 'oferecida', 'comprada', 'ganha'] loop
      select c.saldo into s from privado.carteiras c where c.usuario = eu and c.tipo = t for update;
      n := least(falta, coalesce(s, 0));
      if n > 0 then saem := saem || jsonb_build_object(t, n); falta := falta - n; end if;
      s := null;
    end loop;
    if falta > 0 then raise exception 'Faltam % plumas.', falta using errcode = 'P0001'; end if;
    perform privado.somar_plumas(eu, saem, -1);
    insert into privado.movimentos (usuario, motivo, quanto, partes, texto) values (eu, 'comprou', -custa, saem, item_);
  end if;
  perform privado.entregar(eu, item_, case when privado.sou_oficial() then 0 else custa end);
  return privado.ver_loja();
end $$;

-- [item_] nulo tira o que estiver.
create function privado.usar_item(tipo_ text, item_ text) returns jsonb language plpgsql security definer set search_path to '' as $$
declare eu uuid := auth.uid(); v jsonb; x jsonb;
begin
  if eu is null then raise exception 'Entre na sua conta.' using errcode = 'P0001'; end if;
  if tipo_ is null or tipo_ not in ('moldura', 'tema', 'efeito', 'nome', 'fonte') then raise exception 'Este pedido não serve.' using errcode = 'P0001'; end if;
  if item_ is not null and not exists (select 1 from privado.itens i join privado.loja l on l.id = i.item where i.usuario = eu and i.item = item_ and l.tipo = tipo_) then
    raise exception 'Isto ainda não é seu.' using errcode = 'P0001';
  end if;
  -- A receita vai junto: quem ve o perfil desenha-o sem perguntar mais nada.
  select coalesce(l.dados || jsonb_build_object('id', l.id, 'nome', l.nome), to_jsonb(l.id)) into x from privado.loja l where l.id = item_;
  update public.perfis p set visual = case when item_ is null then p.visual - tipo_ else p.visual || jsonb_build_object(tipo_, x) end where p.id = eu returning p.visual into v;
  return v;
end $$;

-- ------------------------------------------------------------ cuidar do Ninho (so o Fundador)
alter table public.notificacoes drop constraint notificacoes_tipo_check;
alter table public.notificacoes add constraint notificacoes_tipo_check check (tipo in ('seguir', 'curtida', 'comentario', 'resposta', 'doacao', 'plumas', 'removido', 'suspenso', 'item'));

create function privado.criar_item(id_ text, tipo_ text, nome_ text, preco_ integer, dados_ jsonb, a_venda_ boolean, limite_ integer, ate_ timestamptz) returns void language plpgsql security definer set search_path to '' as $$
begin
  if privado.nivel() < 3 then raise exception 'Só o Fundador cuida do Ninho.' using errcode = 'P0001'; end if;
  if id_ is null or id_ !~ '^x_[a-z]{12}$' or dados_ is null or jsonb_typeof(dados_) <> 'object' or char_length(dados_::text) > 1000 or tipo_ not in ('moldura', 'tema', 'efeito', 'nome', 'pack') then raise exception 'Este pedido não serve.' using errcode = 'P0001'; end if;
  if tipo_ = 'pack' and (jsonb_typeof(dados_ -> 'itens') is distinct from 'array' or jsonb_array_length(dados_ -> 'itens') not between 2 and 6
      or (select count(*) from privado.loja x where dados_ -> 'itens' ? x.id and x.tipo <> 'pack') <> jsonb_array_length(dados_ -> 'itens')) then raise exception 'Um pack junta de 2 a 6 itens.' using errcode = 'P0001'; end if;
  if char_length(btrim(coalesce(nome_, ''))) not between 2 and 24 then raise exception 'O nome tem de 2 a 24 letras.' using errcode = 'P0001'; end if;
  if preco_ is null or preco_ not between 1 and 100000 then raise exception 'O preço vai de 1 a 100000 plumas.' using errcode = 'P0001'; end if;
  if limite_ is not null and limite_ not between 1 and 1000000 then raise exception 'O limite vai de 1 a 1000000.' using errcode = 'P0001'; end if;
  if ate_ is not null and ate_ <= now() then raise exception 'Essa data já passou.' using errcode = 'P0001'; end if;
  insert into privado.loja (id, tipo, preco, ordem, a_venda, nome, dados, limite, ate) values (id_, tipo_, preco_, 0, coalesce(a_venda_, false), btrim(nome_), dados_, limite_, ate_) on conflict (id) do nothing;
  if found then perform privado.anotar('item_criou', null, btrim(nome_)); end if;
end $$;

-- O desenho e o nome nao mudam: quem comprou fica com o que comprou.
create function privado.mudar_item(id_ text, preco_ integer, a_venda_ boolean, limite_ integer, ate_ timestamptz) returns void language plpgsql security definer set search_path to '' as $$
declare tem integer;
begin
  if privado.nivel() < 3 then raise exception 'Só o Fundador cuida do Ninho.' using errcode = 'P0001'; end if;
  if preco_ is null or preco_ not between 1 and 100000 then raise exception 'O preço vai de 1 a 100000 plumas.' using errcode = 'P0001'; end if;
  perform 1 from privado.loja l where l.id = id_ for update;
  if not found then raise exception 'Este pedido não serve.' using errcode = 'P0001'; end if;
  select count(*) into tem from privado.itens i where i.item = id_;
  if limite_ is not null and (limite_ < greatest(tem, 1) or limite_ > 1000000) then raise exception 'Já há % com este item. O limite não pode ser menor.', tem using errcode = 'P0001'; end if;
  update privado.loja l set preco = preco_, a_venda = coalesce(a_venda_, false), limite = limite_, ate = ate_ where l.id = id_;
  perform privado.anotar('item_mudou', null, coalesce((select l.nome from privado.loja l where l.id = id_), id_));
end $$;

-- Premio de um evento. Conta para o limite: um limitado e limitado para todos.
create function privado.dar_item(id_ text, grupo_ text, para_ uuid[]) returns integer language plpgsql security definer set search_path to '' as $$
declare l privado.loja; n integer; quem uuid[];
begin
  if privado.nivel() < 3 then raise exception 'Só o Fundador cuida do Ninho.' using errcode = 'P0001'; end if;
  if grupo_ is null or grupo_ not in ('todos', 'testador', 'criador', 'escolher') then raise exception 'Este pedido não serve.' using errcode = 'P0001'; end if;
  select * into l from privado.loja x where x.id = id_ for update;
  if not found then raise exception 'Este pedido não serve.' using errcode = 'P0001'; end if;
  select coalesce(array_agg(p.id), '{}') into quem from public.perfis p where not p.apagada and not privado.oficial(p.id)
    and case grupo_ when 'todos' then true when 'escolher' then p.id = any (para_) else exists (select 1 from privado.cargos c where c.usuario = p.id and c.cargo = grupo_) end
    and not exists (select 1 from privado.itens i where i.usuario = p.id and i.item = id_);
  n := cardinality(quem);
  if n = 0 then raise exception 'Todas essas pessoas já têm este item.' using errcode = 'P0001'; end if;
  if l.limite is not null and (select count(*) from privado.itens i where i.item = id_) + n > l.limite then raise exception 'Não chega para todos: o item é limitado.' using errcode = 'P0001'; end if;
  perform privado.entregar(u, id_, 0) from unnest(quem) u;
  insert into public.notificacoes (destino, origem, tipo, alvo_id) select u, privado.conta_veyra(), 'item', id_ from unnest(quem) u;
  perform privado.anotar('item_deu', case when n = 1 then quem[1] end, n || ' ' || coalesce(l.nome, l.id));
  return n;
end $$;

create function privado.itens_da_equipe() returns jsonb language sql stable security definer set search_path to '' as $$
  select case when privado.nivel() >= 3 then coalesce((select jsonb_agg(jsonb_build_object('id', l.id, 'tipo', l.tipo, 'preco', l.preco, 'nome', l.nome, 'dados', l.dados, 'vende', privado.vende(l), 'a_venda', l.a_venda, 'ate', l.ate, 'limite', l.limite,
    'tem', (select count(*) from privado.itens i where i.item = l.id)) order by l.dados is null, l.em desc, l.tipo, l.ordem) from privado.loja l), '[]'::jsonb) end
$$;

-- ------------------------------------------------------------ verificado, e escolher o que se mostra
alter table privado.cargos drop constraint cargos_cargo_check;
alter table privado.cargos add constraint cargos_cargo_check check (cargo in ('fundador', 'adm', 'moderador', 'criador', 'testador', 'verificado'));
alter table privado.cargos add column mostra boolean not null default true;
create or replace function privado.copiar_cargos() returns trigger language plpgsql security definer set search_path to '' as $$
declare q uuid := case when tg_op = 'DELETE' then old.usuario else new.usuario end;
begin
  update public.perfis p set cargos = coalesce((select array_agg(c.cargo order by array_position(array['fundador', 'adm', 'moderador', 'criador', 'testador', 'verificado'], c.cargo)) from privado.cargos c where c.usuario = q and c.mostra), '{}') where p.id = q;
  return null;
end $$;
create function privado.meus_cargos() returns jsonb language sql stable security definer set search_path to '' as
$$ select coalesce(jsonb_agg(jsonb_build_object('cargo', c.cargo, 'mostra', c.mostra) order by c.em), '[]'::jsonb) from privado.cargos c where c.usuario = (select auth.uid()) $$;
-- So esconde do perfil. Numa conversa, quem e da equipe diz sempre que e (ler_conversa usa cargo_de).
create function privado.mostrar_cargo(cargo_ text, mostrar_ boolean) returns void language sql security definer set search_path to '' as
$$ update privado.cargos c set mostra = coalesce(mostrar_, true) where c.usuario = (select auth.uid()) and c.cargo = cargo_ $$;
create function privado.quem_tem_cargo() returns jsonb language sql stable security definer set search_path to '' as $$
  select case when privado.nivel() >= 1 then coalesce((select jsonb_agg(to_jsonb(x) order by x.usuario) from (
    select p.id, p.usuario, p.nome, p.avatar, (select jsonb_agg(c.cargo) from privado.cargos c where c.usuario = p.id) as cargos
    from public.perfis p where not p.apagada and exists (select 1 from privado.cargos c where c.usuario = p.id) order by p.usuario limit 200) x), '[]'::jsonb) end
$$;
create or replace function privado.procurar_gente(texto_ text) returns jsonb language sql stable security definer set search_path to '' as $$
  select case when privado.nivel() >= 1 then coalesce((select jsonb_agg(to_jsonb(x) order by x.exato desc, x.usuario) from (
    select p.id, p.usuario, p.nome, p.avatar, p.numero, p.criado_em, coalesce((select jsonb_agg(c.cargo) from privado.cargos c where c.usuario = p.id), '[]'::jsonb) as cargos, privado.nivel(p.id) as nivel, privado.oficial(p.id) as oficial, p.usuario = q.t or p.numero::text = q.t as exato,
      (select count(*) from privado.recados r where r.para = p.id and r.tipo in ('aviso', 'removido')) as avisos,
      (select count(*) from privado.recados r where r.para = p.id and r.tipo = 'suspenso') as suspensoes,
      (select nullif(s.ate, 'infinity') from privado.suspensos s where s.usuario = p.id and s.ate > now()) as suspenso_ate,
      exists (select 1 from privado.suspensos s where s.usuario = p.id and s.ate = 'infinity') as banido,
      (select jsonb_build_object('por', o.usuario, 'meu', b.por = (select auth.uid()), 'motivo', b.motivo) from privado.banimentos b left join public.perfis o on o.id = b.por where b.usuario = p.id) as pedido
    from (select replace(replace(lower(btrim(coalesce(texto_, ''), ' @')), '_', '\_'), '%', '') as l, lower(btrim(coalesce(texto_, ''), ' @')) as t) q, public.perfis p
    where not p.apagada and q.t <> '' and (p.numero::text = q.t or p.usuario like q.l || '%' or p.nome ilike q.l || '%') order by exato desc, p.usuario limit 12) x), '[]'::jsonb) end
$$;
create or replace function privado.dar_cargo(quem_ uuid, cargo_ text, dar_ boolean) returns void language plpgsql security definer set search_path to '' as $$
begin
  if privado.nivel() < 3 then raise exception 'Só o Fundador dá e tira cargos.' using errcode = 'P0001'; end if;
  if cargo_ is null or cargo_ not in ('adm', 'moderador', 'criador', 'testador', 'verificado') or dar_ is null or privado.oficial(quem_) or not exists (select 1 from public.perfis p where p.id = quem_ and not p.apagada) then raise exception 'Este pedido não serve.' using errcode = 'P0001'; end if;
  if dar_ then insert into privado.cargos (usuario, cargo, por) values (quem_, cargo_, auth.uid()) on conflict do nothing;
  else delete from privado.cargos c where c.usuario = quem_ and c.cargo = cargo_; end if;
  if found then perform privado.anotar(case when dar_ then 'deu_cargo' else 'tirou_cargo' end, quem_, cargo_); end if;
end $$;
-- O selo e so o da Veyra: ninguem escreve um parecido no nome.
create function privado.nome_sem_selo() returns trigger language plpgsql set search_path to '' as $$
begin
  if new.nome is distinct from (case when tg_op = 'UPDATE' then old.nome end) and new.nome ~ '[✓✔☑✅🗸🗹]' then raise exception 'O nome não pode ter o sinal de verificado.' using errcode = 'P0001'; end if;
  return new;
end $$;
create trigger t_nome_sem_selo before insert or update of nome on public.perfis for each row execute function privado.nome_sem_selo();

create function public.meus_cargos() returns jsonb language sql stable security invoker set search_path to '' as $$ select privado.meus_cargos() $$;
create function public.mostrar_cargo(cargo_ text, mostrar_ boolean) returns void language sql security invoker set search_path to '' as $$ select privado.mostrar_cargo(cargo_, mostrar_) $$;
create function public.quem_tem_cargo() returns jsonb language sql stable security invoker set search_path to '' as $$ select privado.quem_tem_cargo() $$;
revoke all on function privado.nome_sem_selo(), privado.meus_cargos(), privado.mostrar_cargo(text,boolean), privado.quem_tem_cargo(), public.meus_cargos(), public.mostrar_cargo(text,boolean), public.quem_tem_cargo() from public, anon, authenticated;
grant execute on function privado.meus_cargos(), privado.mostrar_cargo(text,boolean), privado.quem_tem_cargo(), public.meus_cargos(), public.mostrar_cargo(text,boolean), public.quem_tem_cargo() to authenticated;

create function public.ver_loja() returns jsonb language sql stable security invoker set search_path to '' as $$ select privado.ver_loja() $$;
create function public.comprar(item_ text, preco_ integer) returns jsonb language sql security invoker set search_path to '' as $$ select privado.comprar(item_, preco_) $$;
create function public.usar_item(tipo_ text, item_ text) returns jsonb language sql security invoker set search_path to '' as $$ select privado.usar_item(tipo_, item_) $$;
create function public.criar_item(id_ text, tipo_ text, nome_ text, preco_ integer, dados_ jsonb, a_venda_ boolean, limite_ integer, ate_ timestamptz) returns void language sql security invoker set search_path to '' as $$ select privado.criar_item(id_, tipo_, nome_, preco_, dados_, a_venda_, limite_, ate_) $$;
create function public.mudar_item(id_ text, preco_ integer, a_venda_ boolean, limite_ integer, ate_ timestamptz) returns void language sql security invoker set search_path to '' as $$ select privado.mudar_item(id_, preco_, a_venda_, limite_, ate_) $$;
create function public.dar_item(id_ text, grupo_ text, para_ uuid[]) returns integer language sql security invoker set search_path to '' as $$ select privado.dar_item(id_, grupo_, para_) $$;
create function public.itens_da_equipe() returns jsonb language sql stable security invoker set search_path to '' as $$ select privado.itens_da_equipe() $$;
revoke all on function privado.vende(privado.loja), privado.preco_para(privado.loja,uuid), privado.entregar(uuid,text,integer), privado.apagada_sem_visual(), privado.ver_loja(), privado.comprar(text,integer), privado.usar_item(text,text), public.ver_loja(), public.comprar(text,integer), public.usar_item(text,text), privado.criar_item(text,text,text,integer,jsonb,boolean,integer,timestamptz), privado.mudar_item(text,integer,boolean,integer,timestamptz), privado.dar_item(text,text,uuid[]), privado.itens_da_equipe(), public.criar_item(text,text,text,integer,jsonb,boolean,integer,timestamptz), public.mudar_item(text,integer,boolean,integer,timestamptz), public.dar_item(text,text,uuid[]), public.itens_da_equipe() from public, anon, authenticated;
grant execute on function privado.ver_loja(), privado.comprar(text,integer), privado.usar_item(text,text), public.ver_loja(), public.comprar(text,integer), public.usar_item(text,text), privado.criar_item(text,text,text,integer,jsonb,boolean,integer,timestamptz), privado.mudar_item(text,integer,boolean,integer,timestamptz), privado.dar_item(text,text,uuid[]), privado.itens_da_equipe(), public.criar_item(text,text,text,integer,jsonb,boolean,integer,timestamptz), public.mudar_item(text,integer,boolean,integer,timestamptz), public.dar_item(text,text,uuid[]), public.itens_da_equipe() to authenticated;
