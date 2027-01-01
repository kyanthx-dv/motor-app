-- Veyra 0.8.1: ID de 8 numeros, conversas entre quem se segue, moderacao e suspensao. So acrescentos.

-- ---------------------------------------------------------------- ID: ao acaso, unico, e nunca muda
alter table public.perfis add column numero integer;
create function privado.numero_novo() returns integer language plpgsql volatile security definer set search_path to '' as $$
declare n integer;
begin
  loop
    n := 10000000 + floor(random() * 90000000)::integer;
    exit when not exists (select 1 from public.perfis p where p.numero = n);
  end loop;
  return n;
end $$;
do $$ declare r record; begin
  for r in select id from public.perfis where numero is null loop update public.perfis set numero = privado.numero_novo() where id = r.id; end loop;
end $$;
alter table public.perfis alter column numero set not null;
alter table public.perfis add constraint perfis_numero_unico unique (numero);
create function privado.numero_fixo() returns trigger language plpgsql security definer set search_path to '' as $$
begin
  new.numero := case when tg_op = 'INSERT' then privado.numero_novo() else old.numero end;
  return new;
end $$;
create trigger t_numero_fixo before insert or update of numero on public.perfis for each row execute function privado.numero_fixo();

-- ---------------------------------------------------------------- suspensao
create table privado.suspensos (
  usuario uuid primary key references public.perfis(id) on delete cascade,
  ate timestamptz not null,
  em timestamptz not null default now()
);
alter table privado.suspensos enable row level security;
create function privado.nao_suspenso() returns trigger language plpgsql security definer set search_path to '' as $$
begin
  if auth.uid() is not null and exists (select 1 from privado.suspensos s where s.usuario = auth.uid() and s.ate > now()) then
    raise exception 'A sua conta está suspensa. Se acha que foi engano, conteste em Ajuda.' using errcode = 'P0001';
  end if;
  return new;
end $$;

-- ---------------------------------------------------------------- conversas
create table public.mensagens (
  id uuid primary key,                       -- vem da app: repetir o envio nao manda duas vezes
  de uuid not null references public.perfis(id) on delete cascade,
  para uuid not null references public.perfis(id) on delete cascade,
  texto text not null default '' check (char_length(texto) <= 1000),
  jogo uuid references public.jogos(id) on delete set null,
  tem_jogo boolean not null default false,
  em timestamptz not null default clock_timestamp(),
  check (de <> para)
);
create index mensagens_par on public.mensagens (least(de, para), greatest(de, para), em desc);
create index mensagens_para on public.mensagens (para, em);
create index mensagens_de on public.mensagens (de, em);
create index mensagens_jogo on public.mensagens (jogo) where jogo is not null;
alter table public.mensagens enable row level security;
revoke all on public.mensagens from public, anon, authenticated;
-- Ler direto serve so para o aviso na hora (Realtime). Escrever, so por `mandar`.
grant select on public.mensagens to authenticated;
create policy "ver o que me mandam" on public.mensagens for select to authenticated using ((select auth.uid()) = para);
alter publication supabase_realtime add table public.mensagens;

create table privado.conversas (
  usuario uuid not null references public.perfis(id) on delete cascade,
  outro uuid not null references public.perfis(id) on delete cascade,
  lida timestamptz not null default '-infinity',
  apagada timestamptz not null default '-infinity',   -- antes disto, esta pessoa ja nao ve
  silenciada boolean not null default false,
  primary key (usuario, outro)
);
create index conversas_outro on privado.conversas (outro);
create table privado.presenca (usuario uuid primary key references public.perfis(id) on delete cascade, visto timestamptz not null default now());
alter table privado.conversas enable row level security;
alter table privado.presenca enable row level security;

create function privado.amigos(a uuid, b uuid) returns boolean language sql stable security definer set search_path to '' as $$
  select exists (select 1 from public.seguidores s where s.seguidor = a and s.seguido = b) and exists (select 1 from public.seguidores s where s.seguidor = b and s.seguido = a)
    and not exists (select 1 from public.bloqueios x where (x.usuario = a and x.bloqueado = b) or (x.usuario = b and x.bloqueado = a))
$$;
create function privado.na_app(u uuid) returns boolean language sql stable security definer set search_path to '' as
$$ select exists (select 1 from privado.presenca p where p.usuario = u and p.visto > now() - interval '75 seconds') $$;

create function privado.por_ler(eu uuid) returns integer language sql stable security definer set search_path to '' as $$
  select count(*)::integer from public.mensagens m left join privado.conversas c on c.usuario = eu and c.outro = m.de
  where m.para = eu and m.em > coalesce(greatest(c.lida, c.apagada), '-infinity') and not coalesce(c.silenciada, false)
    and not exists (select 1 from public.bloqueios b where b.usuario = eu and b.bloqueado = m.de)
$$;

-- De meio em meio minuto: digo que estou aqui e recebo quantas mensagens ha por ler.
create function privado.estou_aqui() returns jsonb language plpgsql security definer set search_path to '' as $$
declare eu uuid := auth.uid();
begin
  if eu is null then return null; end if;
  insert into privado.presenca as p (usuario) values (eu) on conflict (usuario) do update set visto = now();
  return jsonb_build_object('mensagens', privado.por_ler(eu), 'oficial', privado.sou_oficial(),
    'denuncias', case when privado.sou_oficial() then (select count(*) from public.denuncias d where d.estado = 'aberta') else 0 end);
end $$;

-- As minhas conversas, da mais nova para a mais antiga, e os amigos com quem ainda nao falei.
create function privado.ver_conversas() returns jsonb language sql stable security definer set search_path to '' as $$
  with eu as (select (select auth.uid()) as id),
  u as (
    select distinct on (x.outro) x.outro, m.texto, m.tem_jogo, m.em, m.de = eu.id as minha
    from eu cross join public.mensagens m cross join lateral (select case when m.de = eu.id then m.para else m.de end as outro) x
    left join privado.conversas c on c.usuario = eu.id and c.outro = x.outro
    where (m.de = eu.id or m.para = eu.id) and m.em > coalesce(c.apagada, '-infinity')
    order by x.outro, m.em desc),
  todos as (
    select outro from u union
    select s.seguido from eu, public.seguidores s where s.seguidor = eu.id and exists (select 1 from public.seguidores r where r.seguidor = s.seguido and r.seguido = eu.id))
  select case when eu.id is not null then coalesce((select jsonb_agg(jsonb_build_object(
      'id', p.id, 'usuario', p.usuario, 'avatar', p.avatar, 'texto', u.texto, 'jogo', coalesce(u.tem_jogo, false), 'em', u.em, 'minha', coalesce(u.minha, false),
      'na_app', privado.amigos(eu.id, p.id) and privado.na_app(p.id), 'silenciada', coalesce(c.silenciada, false),
      'novas', (select count(*) from public.mensagens m where m.para = eu.id and m.de = p.id and m.em > coalesce(greatest(c.lida, c.apagada), '-infinity'))
    ) order by u.em desc nulls last, p.usuario)
    from todos t join public.perfis p on p.id = t.outro left join u on u.outro = t.outro left join privado.conversas c on c.usuario = eu.id and c.outro = t.outro
    where not exists (select 1 from public.bloqueios b where b.usuario = eu.id and b.bloqueado = t.outro)), '[]'::jsonb) end
  from eu
$$;

-- Ate 50 mensagens, da mais antiga para a mais nova. Sem [antes], conta como lida.
create function privado.ler_conversa(outro_ uuid, antes_ timestamptz) returns jsonb language plpgsql security definer set search_path to '' as $$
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
  return jsonb_build_object('mensagens', l, 'amigos', privado.amigos(eu, outro_), 'silenciada', coalesce(c.silenciada, false),
    'na_app', privado.amigos(eu, outro_) and privado.na_app(outro_),
    'vista', (select nullif(x.lida, '-infinity') from privado.conversas x where x.usuario = outro_ and x.outro = eu));
end $$;

create function privado.mandar(id_ uuid, para_ uuid, texto_ text, jogo_ uuid) returns jsonb language plpgsql security definer set search_path to '' as $$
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
  if not privado.amigos(eu, para_) then raise exception 'Só dá para conversar quando vocês se seguem um ao outro.' using errcode = 'P0001'; end if;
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

-- O que for nulo fica como esta. Apagar e so para mim.
create function privado.mudar_conversa(outro_ uuid, silenciar_ boolean, apagar_ boolean) returns void language plpgsql security definer set search_path to '' as $$
begin
  if auth.uid() is null then return; end if;
  insert into privado.conversas as x (usuario, outro, silenciada, apagada) values (auth.uid(), outro_, coalesce(silenciar_, false), case when apagar_ then clock_timestamp() else '-infinity' end)
    on conflict (usuario, outro) do update set silenciada = coalesce(silenciar_, x.silenciada), apagada = case when apagar_ then clock_timestamp() else x.apagada end;
end $$;

-- ---------------------------------------------------------------- denunciar uma conversa
alter table public.denuncias drop constraint denuncias_alvo_tipo_check;
alter table public.denuncias add constraint denuncias_alvo_tipo_check check (alvo_tipo in ('post', 'comentario', 'perfil', 'ajuda', 'jogo', 'conversa'));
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
  elsif new.alvo_tipo = 'conversa' then
    -- As ultimas 20, dos dois lados: sem as respostas nao se percebe o que se passou.
    select jsonb_build_object('dono', new.alvo_id, 'mensagens', jsonb_agg(jsonb_build_object('id', m.id, 'dono', m.de::text = new.alvo_id, 'texto', m.texto, 'jogo', m.jogo, 'em', m.em) order by m.em)) into new.copia
      from (select * from public.mensagens m where (m.de = new.autor and m.para::text = new.alvo_id) or (m.para = new.autor and m.de::text = new.alvo_id) order by m.em desc limit 20) m having count(*) > 0;
  else
    select jsonb_build_object('dono', f.id, 'usuario', f.usuario, 'nome', f.nome, 'bio', f.bio, 'avatar', f.avatar, 'banner', f.banner, 'redes', f.redes, 'agradecimento', privado.agradecimento_de(f.id) ->> 'texto') into new.copia from public.perfis f where f.id::text = new.alvo_id;
  end if;
  if new.copia is null then raise exception 'Isto já não existe.' using errcode = 'P0001'; end if;
  return new;
end $$;

-- ---------------------------------------------------------------- moderacao, so a conta oficial
create table privado.moderacao (
  id uuid primary key default gen_random_uuid(),
  denuncia uuid, por uuid, dono uuid, acao text not null, em timestamptz not null default now()
);
alter table privado.moderacao enable row level security;
alter table public.notificacoes drop constraint notificacoes_tipo_check;
alter table public.notificacoes add constraint notificacoes_tipo_check check (tipo in ('seguir', 'curtida', 'comentario', 'resposta', 'doacao', 'plumas', 'removido', 'suspenso'));

create or replace function privado.foto_nao_volta() returns trigger language plpgsql security definer set search_path to '' as $$
begin
  if auth.uid() is not null and old.avatar is not null and new.avatar is null and not (old.id <> auth.uid() and privado.sou_oficial()) then
    raise exception 'Escolha outra foto: a do começo não volta.' using errcode = 'P0001';
  end if;
  return new;
end $$;

create function privado.ver_denuncias(abertas_ boolean) returns jsonb language sql stable security definer set search_path to '' as $$
  select case when privado.sou_oficial() then coalesce((select jsonb_agg(to_jsonb(x) order by x.criado_em desc) from (
    select d.id, d.alvo_tipo, d.alvo_id, d.motivo, d.texto, d.copia, d.estado, d.criado_em, a.usuario as autor, p.id as dono, p.usuario as dono_nome, p.avatar as dono_avatar,
      (select s.ate from privado.suspensos s where s.usuario = p.id and s.ate > now()) as suspenso_ate,
      (select count(*) from privado.moderacao m where m.dono = p.id and m.acao <> 'bem') as antes
    from public.denuncias d left join public.perfis a on a.id = d.autor left join public.perfis p on p.id::text = d.copia ->> 'dono'
    where (d.estado = 'aberta') = abertas_ order by d.criado_em desc limit 60) x), '[]'::jsonb) end
$$;

-- remover: tira o que foi denunciado e avisa a pessoa. suspender: o mesmo, e 7 dias sem publicar nem conversar. bem: nada a fazer.
create function privado.moderar(id_ uuid, acao_ text) returns void language plpgsql security definer set search_path to '' as $$
declare d public.denuncias; quem uuid;
begin
  if not privado.sou_oficial() then raise exception 'Só a conta oficial da Veyra pode moderar.' using errcode = 'P0001'; end if;
  if acao_ not in ('remover', 'suspender', 'bem') then raise exception 'Este pedido não serve.' using errcode = 'P0001'; end if;
  select * into d from public.denuncias x where x.id = id_ for update;
  if not found or d.estado <> 'aberta' then raise exception 'Esta denúncia já foi tratada.' using errcode = 'P0001'; end if;
  select p.id into quem from public.perfis p where p.id::text = d.copia ->> 'dono';
  if d.alvo_tipo = 'ajuda' and acao_ <> 'bem' then raise exception 'Este pedido não serve.' using errcode = 'P0001'; end if;
  if acao_ <> 'bem' then
    if quem = auth.uid() or exists (select 1 from privado.oficiais o where o.usuario = quem) then raise exception 'Não dá para moderar a conta oficial.' using errcode = 'P0001'; end if;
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
      insert into privado.suspensos as s (usuario, ate) values (quem, now() + interval '7 days') on conflict (usuario) do update set ate = excluded.ate, em = now();
    end if;
    if quem is not null then
      insert into public.notificacoes (destino, origem, tipo, alvo_tipo) values (quem, auth.uid(), case when acao_ = 'suspender' then 'suspenso' else 'removido' end, d.alvo_tipo);
    end if;
  end if;
  update public.denuncias x set estado = case when acao_ = 'bem' then 'recusada' else 'aceite' end where x.id = id_ or (d.alvo_tipo <> 'ajuda' and x.alvo_tipo = d.alvo_tipo and x.alvo_id = d.alvo_id and x.estado = 'aberta');
  insert into privado.moderacao (denuncia, por, dono, acao) values (id_, auth.uid(), quem, acao_);
end $$;

create trigger t_nao_suspenso before insert or update on public.publicacoes for each row execute function privado.nao_suspenso();
create trigger t_nao_suspenso before insert on public.comentarios for each row execute function privado.nao_suspenso();

-- Ver os meus dados: tambem as mensagens que mandei e recebi.
create function privado.as_minhas_mensagens() returns jsonb language sql stable security definer set search_path to '' as $$
  select coalesce(jsonb_agg(jsonb_build_object('de', a.usuario, 'para', b.usuario, 'texto', m.texto, 'jogo', m.jogo, 'em', m.em) order by m.em), '[]'::jsonb)
  from (select * from public.mensagens x where x.de = (select auth.uid()) or x.para = (select auth.uid()) order by x.em desc limit 5000) m
  join public.perfis a on a.id = m.de join public.perfis b on b.id = m.para
$$;

-- ---------------------------------------------------------------- portas
revoke all on function privado.numero_novo(), privado.numero_fixo(), privado.nao_suspenso(), privado.amigos(uuid,uuid), privado.na_app(uuid), privado.por_ler(uuid), privado.foto_nao_volta() from public, anon, authenticated;
revoke all on function privado.estou_aqui(), privado.ver_conversas(), privado.ler_conversa(uuid,timestamptz), privado.mandar(uuid,uuid,text,uuid), privado.mudar_conversa(uuid,boolean,boolean),
  privado.ver_denuncias(boolean), privado.moderar(uuid,text), privado.as_minhas_mensagens() from public, anon;
grant execute on function privado.estou_aqui(), privado.ver_conversas(), privado.ler_conversa(uuid,timestamptz), privado.mandar(uuid,uuid,text,uuid), privado.mudar_conversa(uuid,boolean,boolean),
  privado.ver_denuncias(boolean), privado.moderar(uuid,text), privado.as_minhas_mensagens() to authenticated;
create function public.estou_aqui() returns jsonb language sql security invoker set search_path to '' as $$ select privado.estou_aqui() $$;
create function public.ver_conversas() returns jsonb language sql stable security invoker set search_path to '' as $$ select privado.ver_conversas() $$;
create function public.ler_conversa(outro_ uuid, antes_ timestamptz) returns jsonb language sql security invoker set search_path to '' as $$ select privado.ler_conversa(outro_, antes_) $$;
create function public.mandar(id_ uuid, para_ uuid, texto_ text, jogo_ uuid) returns jsonb language sql security invoker set search_path to '' as $$ select privado.mandar(id_, para_, texto_, jogo_) $$;
create function public.mudar_conversa(outro_ uuid, silenciar_ boolean, apagar_ boolean) returns void language sql security invoker set search_path to '' as $$ select privado.mudar_conversa(outro_, silenciar_, apagar_) $$;
create function public.ver_denuncias(abertas_ boolean) returns jsonb language sql stable security invoker set search_path to '' as $$ select privado.ver_denuncias(abertas_) $$;
create function public.moderar(id_ uuid, acao_ text) returns void language sql security invoker set search_path to '' as $$ select privado.moderar(id_, acao_) $$;
create function public.as_minhas_mensagens() returns jsonb language sql stable security invoker set search_path to '' as $$ select privado.as_minhas_mensagens() $$;
revoke all on function public.estou_aqui(), public.ver_conversas(), public.ler_conversa(uuid,timestamptz), public.mandar(uuid,uuid,text,uuid), public.mudar_conversa(uuid,boolean,boolean),
  public.ver_denuncias(boolean), public.moderar(uuid,text), public.as_minhas_mensagens() from public, anon;
grant execute on function public.estou_aqui(), public.ver_conversas(), public.ler_conversa(uuid,timestamptz), public.mandar(uuid,uuid,text,uuid), public.mudar_conversa(uuid,boolean,boolean),
  public.ver_denuncias(boolean), public.moderar(uuid,text), public.as_minhas_mensagens() to authenticated;

-- ---------------------------------------------------------------- perfil: o jogo em destaque e ate 3 de que gosto
alter table public.perfis add column destaque uuid references public.jogos(id) on delete set null;
alter table public.perfis add column favoritos uuid[] not null default '{}' check (cardinality(favoritos) <= 3);
create index perfis_destaque on public.perfis (destaque) where destaque is not null;
