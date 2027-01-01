-- Veyra 0.12.4: categorias, hashtags, curtir comentarios, presentear um amigo, aviso de outro aparelho e o jogo em que cada amigo esta.
-- So acrescentos: nao apaga nem muda dados que ja existem.

-- ------------------------------------------------------------ categorias e hashtags
alter table public.jogos add column categoria text check (categoria in ('aventura', 'terror', 'acao', 'plataforma', 'puzzle', 'corrida', 'esporte', 'simulacao', 'historia', 'outro'));
alter table public.publicacoes add column etiquetas text[] not null default '{}';
create index publicacoes_etiquetas on public.publicacoes using gin (etiquetas);

-- As cinco primeiras, sem repetir, em minusculas.
create function privado.etiquetas_de(t text) returns text[] language sql immutable set search_path to '' as $$
  select coalesce(array_agg(x.e order by x.n), '{}') from (
    select lower(m.a[1]) as e, min(m.n) as n from regexp_matches(coalesce(t, ''), '#([[:alnum:]_]{2,24})', 'g') with ordinality as m(a, n) group by 1 order by 2 limit 5) x
$$;
-- Saem sempre do texto: o que a app mandar nesta coluna nao conta.
create function privado.por_etiquetas() returns trigger language plpgsql set search_path to '' as $$
begin new.etiquetas := privado.etiquetas_de(new.titulo || ' ' || new.descricao); return new; end $$;
create trigger t_etiquetas before insert or update on public.publicacoes for each row execute function privado.por_etiquetas();
update public.publicacoes p set etiquetas = privado.etiquetas_de(p.titulo || ' ' || p.descricao) where p.titulo || p.descricao like '%#%';

create or replace view public.publicacoes_feed with (security_invoker = on) as
  select p.id, p.autor, p.tipo, p.titulo, p.descricao, p.video, p.extras, p.criado_em, pf.usuario as autor_usuario, pf.nome as autor_nome,
    (select count(*) from public.curtidas c where c.alvo_tipo = p.tipo and c.alvo_id = p.id::text and c.tipo = 'curtida') as curtidas,
    (select count(*) from public.curtidas c where c.alvo_tipo = p.tipo and c.alvo_id = p.id::text and c.tipo = 'favorito') as favoritos,
    (select count(*) from public.comentarios m where m.alvo_tipo = p.tipo and m.alvo_id = p.id::text) as comentarios,
    p.etiquetas
  from public.publicacoes p join public.perfis pf on pf.id = p.autor;
create or replace view public.jogos_feed with (security_invoker = on) as
  select f.id, f.autor, f.tipo, f.titulo, f.descricao, f.video, f.extras, f.criado_em, f.autor_usuario, f.autor_nome, f.curtidas, f.favoritos, f.comentarios,
    j.codigo, j.publico, j.modelo, j.base, j.arquivo, j.tamanho, j.orientacao, j.versao, j.jogadas, j.retirado, j.atualizado_em,
    b.titulo as base_titulo, pb.usuario as base_autor, (select count(*) from public.jogos u where u.base = j.id) as usos, j.no_ar, j.novidades, j.visitas,
    j.categoria, f.etiquetas
  from public.publicacoes_feed f join public.jogos j on j.id = f.id
  left join public.publicacoes b on b.id = j.base left join public.perfis pb on pb.id = b.autor;

create function privado.por_categoria(id_ uuid, categoria_ text) returns void language plpgsql security definer set search_path to '' as $$
begin
  update public.jogos j set categoria = categoria_ where j.id = id_ and j.autor = auth.uid() and not j.retirado;
  if not found then raise exception 'Este jogo não é seu ou foi retirado.' using errcode = 'P0001'; end if;
end $$;
-- As mais usadas, para se escolher uma que ja existe. Corre com as regras de quem pede: nunca mostra a de um jogo escondido.
create function public.etiquetas_usadas() returns jsonb language sql stable security invoker set search_path to '' as $$
  select coalesce(jsonb_agg(x.e order by x.n desc, x.e), '[]'::jsonb) from (
    select e, count(distinct p.autor) as n from public.publicacoes p, unnest(p.etiquetas) e group by e order by 2 desc, 1 limit 60) x
$$;

-- ------------------------------------------------------------ curtir comentarios
alter table public.curtidas drop constraint curtidas_alvo_tipo_check;
alter table public.curtidas add constraint curtidas_alvo_tipo_check check (alvo_tipo in ('jogo', 'post', 'asset', 'comentario') and (alvo_tipo <> 'comentario' or tipo = 'curtida'));
alter table public.notificacoes drop constraint notificacoes_tipo_check;
alter table public.notificacoes add constraint notificacoes_tipo_check check (tipo in ('seguir', 'curtida', 'comentario', 'resposta', 'doacao', 'plumas', 'removido', 'suspenso', 'item', 'coracao'));
create or replace function privado.dono_me_bloqueou(tipo_ text, id_ text) returns boolean language sql stable security definer set search_path to '' as $$
  select exists (select 1 from public.publicacoes p join public.bloqueios b on b.usuario = p.autor and b.bloqueado = (select auth.uid()) where p.id::text = id_ and p.tipo = tipo_)
    or (tipo_ = 'comentario' and exists (select 1 from public.comentarios c join public.bloqueios b on b.usuario = c.autor and b.bloqueado = (select auth.uid()) where c.id::text = id_))
$$;
-- Um comentario so avisa quando quem curte e o dono do post ou do jogo: o coracao do criador. Uma vez por comentario.
create or replace function public.notif_curtida() returns trigger language plpgsql security definer set search_path to '' as $$
declare dono uuid; c public.comentarios;
begin
  if new.tipo <> 'curtida' then return new; end if;
  if new.alvo_tipo = 'comentario' then
    select * into c from public.comentarios x where x.id::text = new.alvo_id;
    if not found then raise exception 'Este comentário já não existe.' using errcode = 'P0001'; end if;
    select p.autor into dono from public.publicacoes p where p.id::text = c.alvo_id and p.tipo = c.alvo_tipo;
    if dono = new.usuario and c.autor <> new.usuario and not exists (select 1 from public.notificacoes n where n.destino = c.autor and n.origem = new.usuario and n.tipo = 'coracao' and n.alvo_id = c.alvo_id and n.criado_em > now() - interval '1 day') then
      insert into public.notificacoes (destino, origem, tipo, alvo_tipo, alvo_id) values (c.autor, new.usuario, 'coracao', c.alvo_tipo, c.alvo_id);
    end if;
    return new;
  end if;
  select p.autor into dono from public.publicacoes p where p.id::text = new.alvo_id and p.tipo = new.alvo_tipo;
  if dono is not null and dono <> new.usuario then
    insert into public.notificacoes (destino, origem, tipo, alvo_tipo, alvo_id) values (dono, new.usuario, 'curtida', new.alvo_tipo, new.alvo_id);
  end if;
  return new;
end $$;
create function privado.comentario_saiu() returns trigger language plpgsql security definer set search_path to '' as $$
begin delete from public.curtidas c where c.alvo_tipo = 'comentario' and c.alvo_id = old.id::text; return null; end $$;
create trigger t_comentario_saiu after delete on public.comentarios for each row execute function privado.comentario_saiu();
-- De cada comentario: quantas curtidas, se a minha esta la e se a do dono esta.
create function public.curtidas_dos_comentarios(tipo_ text, id_ text) returns jsonb language sql stable security invoker set search_path to '' as $$
  select coalesce(jsonb_object_agg(x.id, jsonb_build_object('n', x.n, 'eu', x.eu, 'dono', x.dono)), '{}'::jsonb) from (
    select c.id, count(*) as n, coalesce(bool_or(k.usuario = (select auth.uid())), false) as eu, bool_or(k.usuario = p.autor) as dono
    from public.comentarios c join public.curtidas k on k.alvo_tipo = 'comentario' and k.alvo_id = c.id::text and k.tipo = 'curtida'
    join public.publicacoes p on p.id::text = c.alvo_id where c.alvo_tipo = tipo_ and c.alvo_id = id_ group by c.id) x
$$;

-- ------------------------------------------------------------ presentear um amigo
-- Paga quem da, pelo preco que o amigo pagaria (num pack, o que ele ja tem desconta-se).
create function privado.preco_do_presente(item_ text, para_ uuid) returns jsonb language sql stable security definer set search_path to '' as $$
  select case when privado.amigos((select auth.uid()), para_) then (select jsonb_build_object('tem', exists (select 1 from privado.itens i where i.usuario = para_ and i.item = l.id), 'preco', privado.preco_para(l, para_))
    from privado.loja l where l.id = item_ and privado.vende(l)) end
$$;
create function privado.presentear(item_ text, para_ uuid, preco_ integer) returns integer language plpgsql security definer set search_path to '' as $$
declare eu uuid := auth.uid(); l privado.loja; falta integer; custa integer; n integer; s bigint; t text; saem jsonb := '{}';
begin
  if eu is null then raise exception 'Entre na sua conta para dar um presente.' using errcode = 'P0001'; end if;
  if privado.sou_oficial() or para_ is null or para_ = eu or not privado.amigos(eu, para_) or privado.oficial(para_) then raise exception 'Só dá para presentear amigos.' using errcode = 'P0001'; end if;
  -- A mesma tranca do comprar e do doar.
  perform pg_advisory_xact_lock(hashtextextended(eu::text, 80));
  select * into l from privado.loja x where x.id = item_ for update;
  if not found or not privado.vende(l) then raise exception 'Isto já não está à venda.' using errcode = 'P0001'; end if;
  if exists (select 1 from privado.itens i where i.usuario = para_ and i.item = item_) then raise exception 'Este amigo já tem isto.' using errcode = 'P0001'; end if;
  if l.limite is not null and (select count(*) from privado.itens i where i.item = item_) >= l.limite then raise exception 'Esgotou.' using errcode = 'P0001'; end if;
  if l.tipo = 'pack' and exists (select 1 from privado.loja x where l.dados -> 'itens' ? x.id and x.limite is not null and not exists (select 1 from privado.itens i where i.usuario = para_ and i.item = x.id)
      and (select count(*) from privado.itens i where i.item = x.id) >= x.limite) then raise exception 'Esgotou.' using errcode = 'P0001'; end if;
  custa := privado.preco_para(l, para_);
  if custa = 0 then raise exception 'Este amigo já tem tudo o que vem neste pack.' using errcode = 'P0001'; end if;
  if preco_ is distinct from custa then raise exception 'O preço mudou. Abra o Ninho de novo.' using errcode = 'P0001'; end if;
  falta := custa;
  foreach t in array array['gastar', 'oferecida', 'comprada', 'ganha'] loop
    select c.saldo into s from privado.carteiras c where c.usuario = eu and c.tipo = t for update;
    n := least(falta, coalesce(s, 0));
    if n > 0 then saem := saem || jsonb_build_object(t, n); falta := falta - n; end if;
    s := null;
  end loop;
  if falta > 0 then raise exception 'Faltam % plumas.', falta using errcode = 'P0001'; end if;
  perform privado.somar_plumas(eu, saem, -1);
  insert into privado.movimentos (usuario, motivo, quanto, partes, outro, texto) values (eu, 'comprou', -custa, saem, para_, item_);
  perform privado.entregar(para_, item_, 0);
  insert into public.notificacoes (destino, origem, tipo, alvo_id) values (para_, eu, 'item', item_);
  return (select coalesce(sum(c.saldo), 0)::integer from privado.carteiras c where c.usuario = eu);
end $$;

-- ------------------------------------------------------------ o mesmo jogo em dois aparelhos
alter table privado.jogando add column aparelho text check (char_length(aparelho) <= 40);
-- Verdadeiro = ja esta aberto noutro aparelho, e nada muda. Com [forcar_], passa a ser este.
create function privado.jogo_aqui(id_ uuid, aparelho_ text, forcar_ boolean) returns boolean language plpgsql security definer set search_path to '' as $$
begin
  if auth.uid() is null or aparelho_ is null or char_length(aparelho_) > 40 or not privado.posso_jogar(id_) then return false; end if;
  if not coalesce(forcar_, false) and exists (select 1 from privado.jogando g where g.usuario = auth.uid() and g.jogo = id_ and g.aparelho <> aparelho_ and g.visto > now() - interval '100 seconds') then return true; end if;
  insert into privado.jogando as g (usuario, jogo, aparelho) values (auth.uid(), id_, aparelho_) on conflict (usuario) do update set jogo = excluded.jogo, aparelho = excluded.aparelho, visto = now();
  return false;
end $$;

-- ------------------------------------------------------------ em que jogo publico cada amigo esta. Nunca de quem esconde a presenca.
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
      'na_app', privado.amigos(eu.id, p.id) and privado.na_app(p.id),
      'jogando', case when privado.amigos(eu.id, p.id) then (select jsonb_build_object('id', g.id, 'titulo', b.titulo) from privado.jogando x join public.jogos g on g.id = x.jogo join public.publicacoes b on b.id = g.id
        where x.usuario = p.id and x.visto > now() - interval '100 seconds' and g.publico and g.no_ar and not g.retirado and not exists (select 1 from privado.presenca s where s.usuario = p.id and s.oculto)) end, 'silenciada', coalesce(c.silenciada, false),
      'novas', (select count(*) from public.mensagens m where m.para = eu.id and m.de = p.id and m.em > coalesce(greatest(c.lida, c.apagada), '-infinity'))
    ) order by u.em desc nulls last, p.usuario)
    from todos t join public.perfis p on p.id = t.outro left join u on u.outro = t.outro left join privado.conversas c on c.usuario = eu.id and c.outro = t.outro
    where not exists (select 1 from public.bloqueios b where b.usuario = eu.id and b.bloqueado = t.outro)
      -- A conta Veyra fala por avisos, que tem a sua propria linha.
      and not privado.oficial(t.outro) and not privado.oficial(eu.id)), '[]'::jsonb) end
  from eu
$$;

-- ------------------------------------------------------------ portas
create function public.por_categoria(id_ uuid, categoria_ text) returns void language sql security invoker set search_path to '' as $$ select privado.por_categoria(id_, categoria_) $$;
create function public.preco_do_presente(item_ text, para_ uuid) returns jsonb language sql stable security invoker set search_path to '' as $$ select privado.preco_do_presente(item_, para_) $$;
create function public.presentear(item_ text, para_ uuid, preco_ integer) returns integer language sql security invoker set search_path to '' as $$ select privado.presentear(item_, para_, preco_) $$;
create function public.jogo_aqui(id_ uuid, aparelho_ text, forcar_ boolean) returns boolean language sql security invoker set search_path to '' as $$ select privado.jogo_aqui(id_, aparelho_, forcar_) $$;
revoke all on function privado.etiquetas_de(text), privado.por_etiquetas(), privado.comentario_saiu(), privado.por_categoria(uuid,text), privado.preco_do_presente(text,uuid), privado.presentear(text,uuid,integer), privado.jogo_aqui(uuid,text,boolean),
  public.por_categoria(uuid,text), public.preco_do_presente(text,uuid), public.presentear(text,uuid,integer), public.jogo_aqui(uuid,text,boolean), public.etiquetas_usadas(), public.curtidas_dos_comentarios(text,text) from public, anon, authenticated;
grant execute on function privado.etiquetas_de(text), privado.por_categoria(uuid,text), privado.preco_do_presente(text,uuid), privado.presentear(text,uuid,integer), privado.jogo_aqui(uuid,text,boolean),
  public.por_categoria(uuid,text), public.preco_do_presente(text,uuid), public.presentear(text,uuid,integer), public.jogo_aqui(uuid,text,boolean), public.etiquetas_usadas() to authenticated;
grant execute on function public.curtidas_dos_comentarios(text,text) to anon, authenticated;
