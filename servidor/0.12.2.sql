-- Veyra 0.12.2: na lista de amigos, o jogo publico em que cada um esta agora. So entre amigos, e nunca de quem esconde a presenca.
-- Troca uma so funcao: nao mexe em tabelas nem em dados.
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
