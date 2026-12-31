-- Veyra 0.11.0: cargos, painel da equipe, avisos da Veyra, mensagens da moderacao, conversas abertas pela equipe,
-- registro do que a equipe faz, esconder que se esta na app, e apagar da nuvem os arquivos do que foi removido.

-- ---------------------------------------------------------------- cargos
-- Quem manda e esta tabela. `perfis.cargos` e so uma copia para se ver no perfil, e nenhuma decisao olha para ela.
create table privado.cargos (
  usuario uuid not null references public.perfis(id) on delete cascade,
  cargo text not null check (cargo in ('fundador', 'adm', 'moderador', 'criador', 'testador')),
  por uuid,
  em timestamptz not null default now(),
  primary key (usuario, cargo)
);
alter table privado.cargos enable row level security;
alter table public.perfis add column cargos text[] not null default '{}';

create or replace function privado.apagada_fixa() returns trigger language plpgsql set search_path to '' as $$
begin
  if current_user in ('anon', 'authenticated') then
    new.apagada := case when tg_op = 'INSERT' then false else old.apagada end;
    new.cargos := case when tg_op = 'INSERT' then '{}' else old.cargos end;
  end if;
  return new;
end $$;

create function privado.copiar_cargos() returns trigger language plpgsql security definer set search_path to '' as $$
declare q uuid := case when tg_op = 'DELETE' then old.usuario else new.usuario end;
begin
  update public.perfis p set cargos = coalesce((select array_agg(c.cargo order by array_position(array['fundador', 'adm', 'moderador', 'criador', 'testador'], c.cargo)) from privado.cargos c where c.usuario = q), '{}') where p.id = q;
  return null;
end $$;
create trigger t_copiar_cargos after insert or update or delete on privado.cargos for each row execute function privado.copiar_cargos();

create function privado.oficial(u uuid) returns boolean language sql stable security definer set search_path to '' as
$$ select exists (select 1 from privado.oficiais o where o.usuario = u) $$;
create function privado.conta_veyra() returns uuid language sql stable security definer set search_path to '' as
$$ select coalesce((select o.usuario from privado.oficiais o limit 1), (select auth.uid())) $$;

-- 3 fundador, 2 ADM (e a conta Veyra, para os avisos), 1 moderador, 0 os outros. Suspenso nao manda.
create function privado.nivel(u uuid default auth.uid()) returns integer language sql stable security definer set search_path to '' as $$
  select case when u is null or exists (select 1 from privado.suspensos s where s.usuario = u and s.ate > now()) then 0
    when exists (select 1 from privado.cargos c where c.usuario = u and c.cargo = 'fundador') then 3
    when exists (select 1 from privado.cargos c where c.usuario = u and c.cargo = 'adm') or privado.oficial(u) then 2
    when exists (select 1 from privado.cargos c where c.usuario = u and c.cargo = 'moderador') then 1 else 0 end
$$;
create function privado.cargo_de(u uuid) returns text language sql stable security definer set search_path to '' as
$$ select case privado.nivel(u) when 3 then 'fundador' when 2 then 'adm' when 1 then 'moderador' end $$;

-- ---------------------------------------------------------------- registro: so cresce
create table privado.registro (
  id bigint generated always as identity primary key,
  por uuid, por_nome text, acao text not null, sobre uuid, sobre_nome text,
  detalhe text not null default '', em timestamptz not null default now()
);
alter table privado.registro enable row level security;
create function privado.registro_fixo() returns trigger language plpgsql set search_path to '' as $$
begin raise exception 'O registro não se muda nem se apaga.' using errcode = 'P0001'; end $$;
create trigger t_registro_fixo before update or delete on privado.registro for each row execute function privado.registro_fixo();
create trigger t_registro_fixo_todo before truncate on privado.registro for each statement execute function privado.registro_fixo();
create function privado.anotar(acao_ text, sobre_ uuid, detalhe_ text) returns void language sql security definer set search_path to '' as $$
  insert into privado.registro (por, por_nome, acao, sobre, sobre_nome, detalhe)
  values (auth.uid(), (select p.usuario from public.perfis p where p.id = auth.uid()), acao_, sobre_, (select p.usuario from public.perfis p where p.id = sobre_), left(coalesce(detalhe_, ''), 300))
$$;

-- ---------------------------------------------------------------- mensagens da moderacao: nao se respondem, contestam-se uma vez
create table privado.recados (
  id uuid primary key default gen_random_uuid(),
  para uuid not null references public.perfis(id) on delete cascade,
  por uuid,
  tipo text not null check (tipo in ('mensagem', 'aviso', 'removido', 'suspenso', 'banido', 'livre')),
  sobre text, motivo text, texto text not null default '', trecho text not null default '', ate timestamptz,
  em timestamptz not null default now(), lido boolean not null default false, contestado timestamptz
);
create index recados_para on privado.recados (para, em desc);
alter table privado.recados enable row level security;

create function privado.meus_recados(ler_ boolean) returns jsonb language plpgsql security definer set search_path to '' as $$
declare l jsonb;
begin
  select coalesce(jsonb_agg(to_jsonb(x) order by x.em desc), '[]'::jsonb) into l from (
    select r.id, r.tipo, r.sobre, r.motivo, r.texto, r.trecho, nullif(r.ate, 'infinity') as ate, r.em, r.lido, r.contestado is not null as contestado
    from privado.recados r where r.para = auth.uid() order by r.em desc limit 50) x;
  if ler_ then update privado.recados r set lido = true where r.para = auth.uid() and not r.lido; end if;
  return l;
end $$;

create function privado.contestar(id_ uuid, texto_ text) returns void language plpgsql security definer set search_path to '' as $$
declare r privado.recados;
begin
  if char_length(btrim(coalesce(texto_, ''))) not between 3 and 800 then raise exception 'Explique o que aconteceu, em 800 letras no máximo.' using errcode = 'P0001'; end if;
  select * into r from privado.recados x where x.id = id_ and x.para = auth.uid() for update;
  if not found then raise exception 'Este pedido não serve.' using errcode = 'P0001'; end if;
  if r.contestado is not null then raise exception 'Você já contestou. A equipe vai responder.' using errcode = 'P0001'; end if;
  update privado.recados x set contestado = now() where x.id = id_;
  insert into public.denuncias (autor, alvo_tipo, alvo_id, motivo, texto)
    values (auth.uid(), 'ajuda', 'app', 'contestar', left('[' || r.tipo || ', ' || to_char(r.em, 'DD/MM') || coalesce(': ' || nullif(r.trecho, ''), '') || '] ' || btrim(texto_), 1000));
end $$;

-- ---------------------------------------------------------------- conversas que a equipe abre com quem nao e amigo
create table privado.abertas (
  equipe uuid not null references public.perfis(id) on delete cascade,
  pessoa uuid not null references public.perfis(id) on delete cascade,
  em timestamptz not null default now(),
  primary key (equipe, pessoa)
);
alter table privado.abertas enable row level security;
-- Vale enquanto quem abriu for da equipe, e se nenhum dos dois bloqueou o outro.
create function privado.falam_por_equipe(a uuid, b uuid) returns boolean language sql stable security definer set search_path to '' as $$
  select exists (select 1 from privado.abertas x where ((x.equipe = a and x.pessoa = b) or (x.equipe = b and x.pessoa = a)) and privado.nivel(x.equipe) >= 1)
    and not exists (select 1 from public.bloqueios x where (x.usuario = a and x.bloqueado = b) or (x.usuario = b and x.bloqueado = a))
$$;
create function privado.podem_falar(a uuid, b uuid) returns boolean language sql stable security definer set search_path to '' as
$$ select privado.amigos(a, b) or privado.falam_por_equipe(a, b) $$;
create function privado.abrir_com(quem_ uuid) returns void language plpgsql security definer set search_path to '' as $$
begin
  if privado.nivel() < 1 then raise exception 'Isto é só para a equipe da Veyra.' using errcode = 'P0001'; end if;
  if privado.oficial(auth.uid()) then raise exception 'A conta Veyra não conversa. Fale com alguém da equipe.' using errcode = 'P0001'; end if;
  if quem_ = auth.uid() or privado.oficial(quem_) or not exists (select 1 from public.perfis p where p.id = quem_ and not p.apagada) then raise exception 'Este pedido não serve.' using errcode = 'P0001'; end if;
  insert into privado.abertas (equipe, pessoa) values (auth.uid(), quem_) on conflict do nothing;
  if found then perform privado.anotar('conversa', quem_, ''); end if;
end $$;

create or replace function privado.ler_conversa(outro_ uuid, antes_ timestamptz) returns jsonb language plpgsql security definer set search_path to '' as $$
declare eu uuid := auth.uid(); c privado.conversas; l jsonb;
begin
  if eu is null or not exists (select 1 from public.perfis p where p.id = outro_) then return null; end if;
  if antes_ is null then
    insert into privado.conversas as x (usuario, outro, lida) values (eu, outro_, clock_timestamp()) on conflict (usuario, outro) do update set lida = clock_timestamp();
  end if;
  select * into c from privado.conversas x where x.usuario = eu and x.outro = outro_;
  select coalesce(jsonb_agg(jsonb_build_object('id', m.id, 'minha', m.de = eu, 'texto', m.texto, 'em', m.em, 'tem_jogo', m.tem_jogo,
      'jogo', case when b.id is not null and j.no_ar and not j.retirado then jsonb_build_object('codigo', j.codigo, 'titulo', b.titulo, 'capa', b.extras ->> 'm', 'autor', a.usuario) end) order by m.em), '[]'::jsonb) into l
  from (select * from public.mensagens m where least(m.de, m.para) = least(eu, outro_) and greatest(m.de, m.para) = greatest(eu, outro_)
          and m.em > coalesce(c.apagada, '-infinity') and (antes_ is null or m.em < antes_) order by m.em desc limit 50) m
  left join public.jogos j on j.id = m.jogo left join public.publicacoes b on b.id = m.jogo left join public.perfis a on a.id = b.autor;
  return jsonb_build_object('mensagens', l, 'amigos', privado.podem_falar(eu, outro_), 'sao_amigos', privado.amigos(eu, outro_), 'cargo', privado.cargo_de(outro_), 'por_equipe', privado.falam_por_equipe(eu, outro_), 'apagada', (select p.apagada from public.perfis p where p.id = outro_), 'silenciada', coalesce(c.silenciada, false),
    'na_app', privado.amigos(eu, outro_) and privado.na_app(outro_),
    'vista', (select nullif(x.lida, '-infinity') from privado.conversas x where x.usuario = outro_ and x.outro = eu));
end $$;

create or replace function privado.ver_conversas() returns jsonb language sql stable security definer set search_path to '' as $$
  with eu as (select (select auth.uid()) as id),
  u as (
    select distinct on (x.outro) x.outro, m.texto, m.tem_jogo, m.em, m.de = eu.id as minha
    from eu cross join public.mensagens m cross join lateral (select case when m.de = eu.id then m.para else m.de end as outro) x
    left join privado.conversas c on c.usuario = eu.id and c.outro = x.outro
    where (m.de = eu.id or m.para = eu.id) and m.em > coalesce(c.apagada, '-infinity')
    order by x.outro, m.em desc),
  todos as (
    select outro from u union
    select s.seguido from eu, public.seguidores s where s.seguidor = eu.id and exists (select 1 from public.seguidores r where r.seguidor = s.seguido and r.seguido = eu.id)
    union select a.pessoa from eu, privado.abertas a where a.equipe = eu.id and privado.falam_por_equipe(a.equipe, a.pessoa))
  select case when eu.id is not null then coalesce((select jsonb_agg(jsonb_build_object(
      'id', p.id, 'usuario', p.usuario, 'cargo', privado.cargo_de(p.id), 'amigos', privado.amigos(eu.id, p.id), 'avatar', p.avatar, 'texto', u.texto, 'jogo', coalesce(u.tem_jogo, false), 'em', u.em, 'minha', coalesce(u.minha, false),
      'na_app', privado.amigos(eu.id, p.id) and privado.na_app(p.id), 'silenciada', coalesce(c.silenciada, false),
      'novas', (select count(*) from public.mensagens m where m.para = eu.id and m.de = p.id and m.em > coalesce(greatest(c.lida, c.apagada), '-infinity'))
    ) order by u.em desc nulls last, p.usuario)
    from todos t join public.perfis p on p.id = t.outro left join u on u.outro = t.outro left join privado.conversas c on c.usuario = eu.id and c.outro = t.outro
    where not exists (select 1 from public.bloqueios b where b.usuario = eu.id and b.bloqueado = t.outro)
      -- A conta Veyra fala por avisos, que tem a sua propria linha.
      and not privado.oficial(t.outro) and not privado.oficial(eu.id)), '[]'::jsonb) end
  from eu
$$;

create or replace function privado.mandar(id_ uuid, para_ uuid, texto_ text, jogo_ uuid) returns jsonb language plpgsql security definer set search_path to '' as $$
declare eu uuid := auth.uid(); t text := btrim(coalesce(texto_, '')); m public.mensagens;
begin
  if eu is null then raise exception 'Entre na sua conta para conversar.' using errcode = 'P0001'; end if;
  if id_ is null or (t = '' and jogo_ is null) then raise exception 'Escreva uma mensagem.' using errcode = 'P0001'; end if;
  if char_length(t) > 1000 then raise exception 'A mensagem tem no máximo 1000 letras.' using errcode = 'P0001'; end if;
  perform pg_advisory_xact_lock(hashtextextended(eu::text, 81));
  select * into m from public.mensagens x where x.id = id_;
  if found then
    if m.de <> eu then raise exception 'Este pedido não serve.' using errcode = 'P0001'; end if;
    return jsonb_build_object('em', m.em);
  end if;
  if exists (select 1 from privado.suspensos s where s.usuario = eu and s.ate > now()) then raise exception 'A sua conta está suspensa. Se acha que foi engano, conteste em Ajuda.' using errcode = 'P0001'; end if;
  if privado.oficial(eu) or privado.oficial(para_) then raise exception 'A conta Veyra não conversa. Fale com alguém da equipe.' using errcode = 'P0001'; end if;
  if not privado.podem_falar(eu, para_) then raise exception 'Só dá para conversar quando vocês se seguem um ao outro.' using errcode = 'P0001'; end if;
  if t ~* '(https?:|www\.|[a-z0-9-]+\.(com|net|org|io|gg|tv|br|pt|cv|me|app|link|ly|xyz|site|be|co|dev|store|shop|online)\M)' then raise exception 'As mensagens não podem ter links.' using errcode = 'P0001'; end if;
  if jogo_ is not null and not exists (select 1 from public.jogos j where j.id = jogo_ and j.no_ar and not j.retirado and (j.publico or j.autor = eu)) then
    raise exception 'Este jogo já não está na Veyra.' using errcode = 'P0001';
  end if;
  if (select count(*) from public.mensagens x where x.de = eu and x.em > now() - interval '1 minute') >= 20 or (select count(*) from public.mensagens x where x.de = eu and x.em > now() - interval '1 day') >= 1000 then
    raise exception 'Calma! São muitas mensagens seguidas. Espere um pouco.' using errcode = 'P0001';
  end if;
  insert into public.mensagens (id, de, para, texto, jogo, tem_jogo) values (id_, eu, para_, t, jogo_, jogo_ is not null) returning * into m;
  insert into privado.conversas as x (usuario, outro, lida) values (eu, para_, m.em) on conflict (usuario, outro) do update set lida = m.em;
  return jsonb_build_object('em', m.em);
end $$;

-- O que a conta Veyra escreveu antes disto ja nao aparece nas conversas: nao pode contar como por ler.
create or replace function privado.por_ler(eu uuid) returns integer language sql stable security definer set search_path to '' as $$
  select count(*)::integer from public.mensagens m left join privado.conversas c on c.usuario = eu and c.outro = m.de
  where m.para = eu and m.em > coalesce(greatest(c.lida, c.apagada), '-infinity') and not coalesce(c.silenciada, false)
    and not privado.oficial(m.de) and not exists (select 1 from public.bloqueios b where b.usuario = eu and b.bloqueado = m.de)
$$;

-- ---------------------------------------------------------------- estar na app, e poder esconde-lo
alter table privado.presenca add column oculto boolean not null default false;
create or replace function privado.na_app(u uuid) returns boolean language sql stable security definer set search_path to '' as
$$ select exists (select 1 from privado.presenca p where p.usuario = u and not p.oculto and p.visto > now() - interval '75 seconds') $$;
create function privado.esconder_presenca(esconder_ boolean) returns void language sql security definer set search_path to '' as $$
  insert into privado.presenca as p (usuario, oculto) select auth.uid(), coalesce(esconder_, false) where auth.uid() is not null
  on conflict (usuario) do update set oculto = excluded.oculto
$$;

-- ---------------------------------------------------------------- avisos da Veyra
create table privado.avisos (
  id uuid primary key,
  por uuid, titulo text not null check (char_length(titulo) between 3 and 80), texto text not null default '' check (char_length(texto) <= 600),
  botoes jsonb not null, grupo text not null check (grupo in ('todos', 'testador', 'criador', 'escolher')), para uuid[] not null default '{}',
  em timestamptz not null default now(), ate timestamptz not null default now() + interval '30 days'
);
alter table privado.avisos enable row level security;
create table privado.avisos_vistos (
  aviso uuid not null references privado.avisos(id) on delete cascade,
  usuario uuid not null references public.perfis(id) on delete cascade,
  resposta text, em timestamptz not null default now(),
  primary key (aviso, usuario)
);
alter table privado.avisos_vistos enable row level security;
create index avisos_vistos_de on privado.avisos_vistos (usuario);

-- Quem recebe: so quem ja ca estava quando foi enviado.
create function privado.e_para(a privado.avisos, u uuid) returns boolean language sql stable security definer set search_path to '' as $$
  select exists (select 1 from public.perfis p where p.id = u and not p.apagada and p.criado_em <= a.em) and not privado.oficial(u)
    and case a.grupo when 'todos' then true when 'escolher' then u = any (a.para) else exists (select 1 from privado.cargos c where c.usuario = u and c.cargo = a.grupo) end
$$;
create function privado.contar_aviso(grupo_ text, para_ uuid[]) returns integer language sql stable security definer set search_path to '' as $$
  select case when privado.nivel() >= 2 then (select count(*)::integer from public.perfis p where not p.apagada and not privado.oficial(p.id)
    and case grupo_ when 'todos' then true when 'escolher' then p.id = any (para_) else exists (select 1 from privado.cargos c where c.usuario = p.id and c.cargo = grupo_) end) end
$$;
create function privado.mandar_aviso(id_ uuid, titulo_ text, texto_ text, botoes_ jsonb, grupo_ text, para_ uuid[]) returns integer language plpgsql security definer set search_path to '' as $$
declare n integer; b jsonb;
begin
  if privado.nivel() < 2 then raise exception 'Só um ADM pode enviar avisos.' using errcode = 'P0001'; end if;
  if id_ is null or grupo_ is null or grupo_ not in ('todos', 'testador', 'criador', 'escolher') then raise exception 'Este pedido não serve.' using errcode = 'P0001'; end if;
  perform pg_advisory_xact_lock(110);
  if exists (select 1 from privado.avisos a where a.id = id_) then return privado.contar_aviso(grupo_, para_); end if;
  if char_length(btrim(coalesce(titulo_, ''))) not between 3 and 80 then raise exception 'O título tem de 3 a 80 letras.' using errcode = 'P0001'; end if;
  if char_length(coalesce(texto_, '')) > 600 then raise exception 'O texto tem no máximo 600 letras.' using errcode = 'P0001'; end if;
  if jsonb_typeof(botoes_) is distinct from 'array' or jsonb_array_length(botoes_) not between 1 and 3 then raise exception 'Ponha de 1 a 3 botões.' using errcode = 'P0001'; end if;
  for b in select * from jsonb_array_elements(botoes_) loop
    if char_length(btrim(coalesce(b ->> 't', ''))) not between 1 and 24 or coalesce(b ->> 'a', '') not in ('fechar', 'criar', 'comunidade', 'conversas', 'discord', 'link')
      or (b ->> 'a' = 'link' and coalesce(b ->> 'v', '') !~ '^https://[a-zA-Z0-9.-]+\.[a-z]{2,}(/[^\s<>"]{0,250})?$') then
      raise exception 'Um dos botões não serve. Um link começa por https://' using errcode = 'P0001';
    end if;
  end loop;
  if (select count(*) from privado.avisos a where a.em > now() - interval '1 day' and a.grupo = 'todos') >= 3 and grupo_ = 'todos' then
    raise exception 'Já saíram 3 avisos para todos hoje. Espere até amanhã.' using errcode = 'P0001';
  end if;
  n := privado.contar_aviso(grupo_, para_);
  if n = 0 then raise exception 'Ninguém ia receber este aviso.' using errcode = 'P0001'; end if;
  insert into privado.avisos (id, por, titulo, texto, botoes, grupo, para) values (id_, auth.uid(), btrim(titulo_), btrim(coalesce(texto_, '')), botoes_, grupo_, case when grupo_ = 'escolher' then coalesce(para_, '{}') else '{}' end);
  perform privado.anotar('avisou', case when grupo_ = 'escolher' and cardinality(para_) = 1 then para_[1] end, grupo_ || ' ' || n || ': ' || btrim(titulo_));
  return n;
end $$;
create function privado.meus_avisos() returns jsonb language sql stable security definer set search_path to '' as $$
  select coalesce(jsonb_agg(to_jsonb(x) order by x.em desc), '[]'::jsonb) from (
    select a.id, a.titulo, a.texto, a.botoes, a.em, v.usuario is not null as visto, v.resposta
    from privado.avisos a left join privado.avisos_vistos v on v.aviso = a.id and v.usuario = (select auth.uid())
    where a.ate > now() and privado.e_para(a, (select auth.uid())) order by a.em desc limit 30) x
$$;
create function privado.vi_aviso(id_ uuid, resposta_ text) returns void language sql security definer set search_path to '' as $$
  insert into privado.avisos_vistos as v (aviso, usuario, resposta)
  select a.id, auth.uid(), nullif(left(resposta_, 24), '') from privado.avisos a where a.id = id_ and privado.e_para(a, auth.uid())
  on conflict (aviso, usuario) do update set resposta = coalesce(v.resposta, excluded.resposta)
$$;
create function privado.ver_avisos() returns jsonb language sql stable security definer set search_path to '' as $$
  select case when privado.nivel() >= 2 then coalesce((select jsonb_agg(to_jsonb(x) order by x.em desc) from (
    select a.id, a.titulo, a.texto, a.botoes, a.grupo, a.em, p.usuario as por, (select count(*) from privado.avisos_vistos v where v.aviso = a.id) as vistos,
      (select coalesce(jsonb_object_agg(y.resposta, y.n), '{}'::jsonb) from (select v.resposta, count(*) n from privado.avisos_vistos v where v.aviso = a.id and v.resposta is not null group by v.resposta) y) as respostas
    from privado.avisos a left join public.perfis p on p.id = a.por order by a.em desc limit 30) x), '[]'::jsonb) end
$$;

-- ---------------------------------------------------------------- o que a equipe faz a uma pessoa
create table privado.banimentos (
  usuario uuid primary key references public.perfis(id) on delete cascade,
  por uuid not null, motivo text not null, em timestamptz not null default now()
);
alter table privado.banimentos enable row level security;

create function privado.procurar_gente(texto_ text) returns jsonb language sql stable security definer set search_path to '' as $$
  select case when privado.nivel() >= 1 then coalesce((select jsonb_agg(to_jsonb(x) order by x.exato desc, x.usuario) from (
    select p.id, p.usuario, p.nome, p.avatar, p.numero, p.criado_em, p.cargos, privado.nivel(p.id) as nivel, privado.oficial(p.id) as oficial, p.usuario = q.t or p.numero::text = q.t as exato,
      (select count(*) from privado.recados r where r.para = p.id and r.tipo in ('aviso', 'removido')) as avisos,
      (select count(*) from privado.recados r where r.para = p.id and r.tipo = 'suspenso') as suspensoes,
      (select nullif(s.ate, 'infinity') from privado.suspensos s where s.usuario = p.id and s.ate > now()) as suspenso_ate,
      exists (select 1 from privado.suspensos s where s.usuario = p.id and s.ate = 'infinity') as banido,
      (select jsonb_build_object('por', o.usuario, 'meu', b.por = (select auth.uid()), 'motivo', b.motivo) from privado.banimentos b left join public.perfis o on o.id = b.por where b.usuario = p.id) as pedido
    from (select replace(replace(lower(btrim(coalesce(texto_, ''), ' @')), '_', '\_'), '%', '') as l, lower(btrim(coalesce(texto_, ''), ' @')) as t) q, public.perfis p
    where not p.apagada and q.t <> '' and (p.numero::text = q.t or p.usuario like q.l || '%' or p.nome ilike q.l || '%') order by exato desc, p.usuario limit 12) x), '[]'::jsonb) end
$$;

-- Devolve o que aconteceu: feito, ou pedido (banir fica a espera de outro ADM).
create function privado.agir(quem_ uuid, acao_ text, dias_ integer, motivo_ text, texto_ text) returns text language plpgsql security definer set search_path to '' as $$
declare meu integer := privado.nivel(); m text := coalesce(nullif(btrim(motivo_), ''), 'outro'); x text := left(btrim(coalesce(texto_, '')), 600); b privado.banimentos; fim timestamptz;
begin
  if meu < 1 then raise exception 'Isto é só para a equipe da Veyra.' using errcode = 'P0001'; end if;
  if m not in ('sexual', 'odio', 'violencia', 'golpe', 'direitos', 'dados', 'spam', 'menor', 'outro') or not exists (select 1 from public.perfis p where p.id = quem_ and not p.apagada) then raise exception 'Este pedido não serve.' using errcode = 'P0001'; end if;
  perform pg_advisory_xact_lock(hashtextextended(quem_::text, 111));
  if quem_ = auth.uid() or (acao_ <> 'mensagem' and privado.nivel(quem_) >= meu) or privado.oficial(quem_) then raise exception 'Não dá para moderar alguém da equipe com o mesmo cargo ou maior.' using errcode = 'P0001'; end if;
  if acao_ in ('mensagem', 'aviso') then
    if char_length(x) < 3 then raise exception 'Escreva a mensagem.' using errcode = 'P0001'; end if;
    insert into privado.recados (para, por, tipo, motivo, texto) values (quem_, auth.uid(), acao_, case when acao_ = 'aviso' then m end, x);
  elsif acao_ = 'suspender' then
    if dias_ is null or dias_ not in (1, 7, 30) then raise exception 'Este pedido não serve.' using errcode = 'P0001'; end if;
    if dias_ > 7 and meu < 2 then raise exception 'Só um ADM pode suspender por 30 dias.' using errcode = 'P0001'; end if;
    fim := now() + make_interval(days => dias_);
    insert into privado.suspensos as s (usuario, ate) values (quem_, fim) on conflict (usuario) do update set ate = greatest(s.ate, excluded.ate), em = now();
    insert into privado.recados (para, por, tipo, motivo, texto, ate) values (quem_, auth.uid(), 'suspenso', m, x, fim);
  elsif acao_ = 'livrar' then
    if meu < 2 then raise exception 'Só um ADM pode tirar uma suspensão.' using errcode = 'P0001'; end if;
    delete from privado.banimentos y where y.usuario = quem_;
    delete from privado.suspensos s where s.usuario = quem_;
    insert into privado.recados (para, por, tipo, texto) values (quem_, auth.uid(), 'livre', x);
  elsif acao_ = 'banir' then
    if meu < 2 or privado.oficial(auth.uid()) then raise exception 'Só um ADM pode banir.' using errcode = 'P0001'; end if;
    select * into b from privado.banimentos y where y.usuario = quem_;
    if meu < 3 and (not found or b.por = auth.uid()) then
      insert into privado.banimentos (usuario, por, motivo) values (quem_, auth.uid(), m) on conflict (usuario) do nothing;
      perform privado.anotar('pediu_banir', quem_, m);
      return 'pedido';
    end if;
    delete from privado.banimentos y where y.usuario = quem_;
    insert into privado.suspensos as s (usuario, ate) values (quem_, 'infinity') on conflict (usuario) do update set ate = 'infinity', em = now();
    insert into privado.recados (para, por, tipo, motivo, texto, ate) values (quem_, auth.uid(), 'banido', m, x, 'infinity');
  else raise exception 'Este pedido não serve.' using errcode = 'P0001'; end if;
  perform privado.anotar(acao_, quem_, case when acao_ = 'suspender' then dias_ || ' ' || m when acao_ in ('mensagem', 'livrar') then x else m end);
  return 'feito';
end $$;

create function privado.dar_cargo(quem_ uuid, cargo_ text, dar_ boolean) returns void language plpgsql security definer set search_path to '' as $$
begin
  if privado.nivel() < 3 then raise exception 'Só o Fundador dá e tira cargos.' using errcode = 'P0001'; end if;
  if cargo_ is null or cargo_ not in ('adm', 'moderador', 'criador', 'testador') or dar_ is null or privado.oficial(quem_) or not exists (select 1 from public.perfis p where p.id = quem_ and not p.apagada) then raise exception 'Este pedido não serve.' using errcode = 'P0001'; end if;
  if dar_ then insert into privado.cargos (usuario, cargo, por) values (quem_, cargo_, auth.uid()) on conflict do nothing;
  else delete from privado.cargos c where c.usuario = quem_ and c.cargo = cargo_; end if;
  if found then perform privado.anotar(case when dar_ then 'deu_cargo' else 'tirou_cargo' end, quem_, cargo_); end if;
end $$;

create function privado.ver_registro(antes_ bigint) returns jsonb language sql stable security definer set search_path to '' as $$
  select case when privado.nivel() >= 1 then coalesce((select jsonb_agg(to_jsonb(x) order by x.id desc) from (
    select r.id, r.por_nome as por, p.avatar, r.acao, r.sobre_nome as sobre, r.detalhe, r.em from privado.registro r left join public.perfis p on p.id = r.por
    where antes_ is null or r.id < antes_ order by r.id desc limit 40) x), '[]'::jsonb) end
$$;

-- ---------------------------------------------------------------- denuncias: agora toda a equipe
create or replace function privado.ver_denuncias(abertas_ boolean) returns jsonb language sql stable security definer set search_path to '' as $$
  select case when privado.nivel() >= 1 then coalesce((select jsonb_agg(to_jsonb(x) order by x.criado_em desc) from (
    select d.id, d.alvo_tipo, d.alvo_id, d.motivo, d.texto, d.copia, d.estado, d.criado_em, a.usuario as autor, p.id as dono, p.usuario as dono_nome, p.avatar as dono_avatar,
      (select s.ate from privado.suspensos s where s.usuario = p.id and s.ate > now()) as suspenso_ate,
      (select count(*) from privado.moderacao m where m.dono = p.id and m.acao <> 'bem') as antes
    from public.denuncias d left join public.perfis a on a.id = d.autor left join public.perfis p on p.id::text = d.copia ->> 'dono'
    where (d.estado = 'aberta') = abertas_ order by d.criado_em desc limit 60) x), '[]'::jsonb) end
$$;

create or replace function privado.moderar(id_ uuid, acao_ text) returns void language plpgsql security definer set search_path to '' as $$
declare d public.denuncias; quem uuid;
begin
  if privado.nivel() < 1 then raise exception 'Só a equipe da Veyra pode moderar.' using errcode = 'P0001'; end if;
  if acao_ not in ('remover', 'suspender', 'bem') then raise exception 'Este pedido não serve.' using errcode = 'P0001'; end if;
  select * into d from public.denuncias x where x.id = id_ for update;
  if not found or d.estado <> 'aberta' then raise exception 'Esta denúncia já foi tratada.' using errcode = 'P0001'; end if;
  select p.id into quem from public.perfis p where p.id::text = d.copia ->> 'dono';
  if d.alvo_tipo = 'ajuda' and acao_ <> 'bem' then raise exception 'Este pedido não serve.' using errcode = 'P0001'; end if;
  if acao_ <> 'bem' then
    if quem = auth.uid() or privado.nivel(quem) >= privado.nivel() then raise exception 'Não dá para moderar alguém da equipe com o mesmo cargo ou maior.' using errcode = 'P0001'; end if;
    if d.alvo_tipo = 'post' then delete from public.publicacoes p where p.id::text = d.alvo_id and p.tipo = 'post';
    elsif d.alvo_tipo = 'jogo' then update public.jogos j set retirado = true, no_ar = false where j.id::text = d.alvo_id;
    elsif d.alvo_tipo = 'comentario' then delete from public.comentarios c where c.id::text = d.alvo_id;
    elsif d.alvo_tipo = 'conversa' then
      delete from public.mensagens m where m.de = quem and m.id::text in (select x ->> 'id' from jsonb_array_elements(d.copia -> 'mensagens') x where (x ->> 'dono')::boolean);
    elsif d.alvo_tipo = 'perfil' then
      update public.perfis p set nome = null, bio = null, avatar = null, banner = null, redes = '{}' where p.id = quem;
      delete from privado.agradecimentos a where a.usuario = quem;
    end if;
    if acao_ = 'suspender' and quem is not null then
      insert into privado.suspensos as s (usuario, ate) values (quem, now() + interval '7 days') on conflict (usuario) do update set ate = greatest(s.ate, excluded.ate), em = now();
    end if;
    if quem is not null then
      insert into public.notificacoes (destino, origem, tipo, alvo_tipo) values (quem, privado.conta_veyra(), case when acao_ = 'suspender' then 'suspenso' else 'removido' end, d.alvo_tipo);
      insert into privado.recados (para, por, tipo, sobre, motivo, trecho, ate) values (quem, auth.uid(), case when acao_ = 'suspender' then 'suspenso' else 'removido' end, d.alvo_tipo, d.motivo,
        left(coalesce(d.copia ->> 'titulo', d.copia ->> 'texto', ''), 200), case when acao_ = 'suspender' then now() + interval '7 days' end);
    end if;
  end if;
  update public.denuncias x set estado = case when acao_ = 'bem' then 'recusada' else 'aceite' end where x.id = id_ or (d.alvo_tipo <> 'ajuda' and x.alvo_tipo = d.alvo_tipo and x.alvo_id = d.alvo_id and x.estado = 'aberta');
  insert into privado.moderacao (denuncia, por, dono, acao) values (id_, auth.uid(), quem, acao_);
  perform privado.anotar(case acao_ when 'bem' then 'fechou' else acao_ end, quem, d.alvo_tipo || ' ' || d.motivo);
end $$;

-- Quem modera um perfil pode tirar-lhe a foto.
create or replace function privado.foto_nao_volta() returns trigger language plpgsql security definer set search_path to '' as $$
begin
  if auth.uid() is not null and old.avatar is not null and new.avatar is null and not (old.id <> auth.uid() and privado.nivel() >= 1) then
    raise exception 'Escolha outra foto: a do começo não volta.' using errcode = 'P0001';
  end if;
  return new;
end $$;

-- ---------------------------------------------------------------- os arquivos do que foi removido saem da nuvem
-- So arquivos da pasta de quem publicou, que estavam numa denuncia aceite e que mais nada usa.
create function privado.pode_apagar_midia(nome_ text) returns boolean language sql stable security definer set search_path to '' as $$
  select privado.nivel() >= 1 and exists (select 1 from public.denuncias d where d.estado = 'aceite' and d.alvo_tipo in ('post', 'perfil') and split_part(nome_, '/', 1) = d.copia ->> 'dono'
      and nome_ in (split_part(d.copia -> 'extras' ->> 'm', '/public/midia/', 2), split_part(d.copia ->> 'avatar', '/public/midia/', 2), split_part(d.copia ->> 'banner', '/public/midia/', 2)))
    and not exists (select 1 from public.publicacoes p where split_part(p.extras ->> 'm', '/public/midia/', 2) = nome_)
    and not exists (select 1 from public.perfis p where nome_ in (split_part(p.avatar, '/public/midia/', 2), split_part(p.banner, '/public/midia/', 2)))
$$;
create function privado.midia_por_apagar() returns jsonb language sql stable security definer set search_path to '' as
$$ select coalesce(jsonb_agg(o.name), '[]'::jsonb) from storage.objects o where o.bucket_id = 'midia' and privado.pode_apagar_midia(o.name) $$;
create policy "midia: a equipe ve o que foi removido" on storage.objects for select to authenticated using (bucket_id = 'midia' and privado.pode_apagar_midia(name));
create policy "midia: a equipe apaga o que foi removido" on storage.objects for delete to authenticated using (bucket_id = 'midia' and privado.pode_apagar_midia(name));

-- ---------------------------------------------------------------- de meio em meio minuto
create or replace function privado.estou_aqui() returns jsonb language plpgsql security definer set search_path to '' as $$
declare eu uuid := auth.uid(); n integer := privado.nivel();
begin
  if eu is null then return null; end if;
  insert into privado.presenca as p (usuario) values (eu) on conflict (usuario) do update set visto = now();
  return jsonb_build_object('mensagens', case when privado.oficial(eu) then 0 else privado.por_ler(eu) end, 'oficial', privado.oficial(eu), 'nivel', n,
    'denuncias', case when n >= 1 then (select count(*) from public.denuncias d where d.estado = 'aberta') else 0 end,
    'banir', case when n >= 2 then (select count(*) from privado.banimentos b where b.por <> eu) else 0 end,
    'oculto', (select p.oculto from privado.presenca p where p.usuario = eu),
    'recados', (select count(*) from privado.recados r where r.para = eu and not r.lido),
    'avisos', (select count(*) from privado.avisos a where a.ate > now() and privado.e_para(a, eu) and not exists (select 1 from privado.avisos_vistos v where v.aviso = a.id and v.usuario = eu)));
end $$;

-- ---------------------------------------------------------------- portas
create function public.procurar_gente(texto_ text) returns jsonb language sql stable security invoker set search_path to '' as $$ select privado.procurar_gente(texto_) $$;
create function public.agir(quem_ uuid, acao_ text, dias_ integer, motivo_ text, texto_ text) returns text language sql  security invoker set search_path to '' as $$ select privado.agir(quem_, acao_, dias_, motivo_, texto_) $$;
create function public.dar_cargo(quem_ uuid, cargo_ text, dar_ boolean) returns void language sql  security invoker set search_path to '' as $$ select privado.dar_cargo(quem_, cargo_, dar_) $$;
create function public.abrir_com(quem_ uuid) returns void language sql  security invoker set search_path to '' as $$ select privado.abrir_com(quem_) $$;
create function public.ver_registro(antes_ bigint) returns jsonb language sql stable security invoker set search_path to '' as $$ select privado.ver_registro(antes_) $$;
create function public.mandar_aviso(id_ uuid, titulo_ text, texto_ text, botoes_ jsonb, grupo_ text, para_ uuid[]) returns integer language sql  security invoker set search_path to '' as $$ select privado.mandar_aviso(id_, titulo_, texto_, botoes_, grupo_, para_) $$;
create function public.contar_aviso(grupo_ text, para_ uuid[]) returns integer language sql stable security invoker set search_path to '' as $$ select privado.contar_aviso(grupo_, para_) $$;
create function public.ver_avisos() returns jsonb language sql stable security invoker set search_path to '' as $$ select privado.ver_avisos() $$;
create function public.meus_avisos() returns jsonb language sql stable security invoker set search_path to '' as $$ select privado.meus_avisos() $$;
create function public.vi_aviso(id_ uuid, resposta_ text) returns void language sql  security invoker set search_path to '' as $$ select privado.vi_aviso(id_, resposta_) $$;
create function public.meus_recados(ler_ boolean) returns jsonb language sql  security invoker set search_path to '' as $$ select privado.meus_recados(ler_) $$;
create function public.contestar(id_ uuid, texto_ text) returns void language sql  security invoker set search_path to '' as $$ select privado.contestar(id_, texto_) $$;
create function public.esconder_presenca(esconder_ boolean) returns void language sql  security invoker set search_path to '' as $$ select privado.esconder_presenca(esconder_) $$;
create function public.midia_por_apagar() returns jsonb language sql stable security invoker set search_path to '' as $$ select privado.midia_por_apagar() $$;
revoke all on table privado.cargos, privado.registro, privado.recados, privado.abertas, privado.avisos, privado.avisos_vistos, privado.banimentos from public, anon, authenticated;
revoke all on function privado.copiar_cargos(), privado.oficial(uuid), privado.conta_veyra(), privado.nivel(uuid), privado.cargo_de(uuid), privado.registro_fixo(), privado.anotar(text,uuid,text),
  privado.falam_por_equipe(uuid,uuid), privado.podem_falar(uuid,uuid), privado.e_para(privado.avisos,uuid), privado.pode_apagar_midia(text), privado.procurar_gente(text), privado.agir(uuid,text,integer,text,text), privado.dar_cargo(uuid,text,boolean), privado.abrir_com(uuid), privado.ver_registro(bigint), privado.mandar_aviso(uuid,text,text,jsonb,text,uuid[]), privado.contar_aviso(text,uuid[]), privado.ver_avisos(), privado.meus_avisos(), privado.vi_aviso(uuid,text), privado.meus_recados(boolean), privado.contestar(uuid,text), privado.esconder_presenca(boolean), privado.midia_por_apagar(), public.procurar_gente(text), public.agir(uuid,text,integer,text,text), public.dar_cargo(uuid,text,boolean), public.abrir_com(uuid), public.ver_registro(bigint), public.mandar_aviso(uuid,text,text,jsonb,text,uuid[]), public.contar_aviso(text,uuid[]), public.ver_avisos(), public.meus_avisos(), public.vi_aviso(uuid,text), public.meus_recados(boolean), public.contestar(uuid,text), public.esconder_presenca(boolean), public.midia_por_apagar()
  from public, anon, authenticated;
grant execute on function privado.pode_apagar_midia(text), privado.procurar_gente(text), privado.agir(uuid,text,integer,text,text), privado.dar_cargo(uuid,text,boolean), privado.abrir_com(uuid), privado.ver_registro(bigint), privado.mandar_aviso(uuid,text,text,jsonb,text,uuid[]), privado.contar_aviso(text,uuid[]), privado.ver_avisos(), privado.meus_avisos(), privado.vi_aviso(uuid,text), privado.meus_recados(boolean), privado.contestar(uuid,text), privado.esconder_presenca(boolean), privado.midia_por_apagar(), public.procurar_gente(text), public.agir(uuid,text,integer,text,text), public.dar_cargo(uuid,text,boolean), public.abrir_com(uuid), public.ver_registro(bigint), public.mandar_aviso(uuid,text,text,jsonb,text,uuid[]), public.contar_aviso(text,uuid[]), public.ver_avisos(), public.meus_avisos(), public.vi_aviso(uuid,text), public.meus_recados(boolean), public.contestar(uuid,text), public.esconder_presenca(boolean), public.midia_por_apagar()
  to authenticated;

-- O Fundador: a conta de quem fez a Veyra.
insert into privado.cargos (usuario, cargo) select p.id, 'fundador' from public.perfis p where p.usuario = 'kyandev';
insert into privado.registro (acao, sobre, sobre_nome, detalhe) select 'deu_cargo', p.id, p.usuario, 'fundador' from public.perfis p where p.usuario = 'kyandev';
