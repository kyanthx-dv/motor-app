-- Veyra 0.6.0: jogos publicados. So acrescentos. Aplicado no Supabase em 30/12/2026 (v060_jogos).
-- O texto de um jogo e uma linha de `publicacoes` (tipo 'jogo'): curtidas, comentarios, avisos e bloqueios ja valem para ele.
-- O resto fica em `jogos`, que so as funcoes daqui escrevem.

create function privado.codigo_novo() returns text language sql volatile set search_path to '' as $$
  select string_agg(substr('ABCDEFGHJKLMNPQRSTUVWXYZ23456789', 1 + (get_byte(b, i) & 31), 1), '')
  from (select extensions.gen_random_bytes(8) as b) x, generate_series(0, 7) i
$$;

create table public.jogos (
  id uuid primary key references public.publicacoes(id) on delete cascade,
  autor uuid not null references public.perfis(id) on delete cascade,
  codigo text not null unique default privado.codigo_novo(),
  publico boolean not null,
  modelo boolean not null default false,
  base uuid references public.jogos(id) on delete set null,
  arquivo text not null check (arquivo ~ '^[0-9a-f-]{36}/[0-9a-f]{64}\.motor$'),
  tamanho integer not null check (tamanho between 20 and 20971520),
  orientacao text not null check (orientacao in ('horizontal','vertical')),
  versao integer not null default 1,
  jogadas bigint not null default 0,
  retirado boolean not null default false,  -- so quem cuida da Veyra muda isto, no painel do Supabase
  atualizado_em timestamptz not null default now()
);
create index jogos_autor on public.jogos (autor);
create index jogos_base on public.jogos (base);
create index jogos_publicos on public.jogos (atualizado_em desc) where publico and not retirado;
alter table public.jogos enable row level security;
revoke all on public.jogos from anon, authenticated;
grant select on public.jogos to anon, authenticated;
create policy "jogos publicos ou meus" on public.jogos for select to anon, authenticated
  using ((publico and not retirado) or autor = (select auth.uid()));

-- O titulo e a descricao de um jogo que nao e publico tambem nao aparecem.
create function privado.jogo_escondido(id_ uuid) returns boolean language sql stable security definer set search_path to '' as
$$ select exists (select 1 from public.jogos j where j.id = id_ and (not j.publico or j.retirado) and j.autor is distinct from (select auth.uid())) $$;
revoke all on function privado.jogo_escondido(uuid) from public;
grant usage on schema privado to anon;
grant execute on function privado.jogo_escondido(uuid) to anon, authenticated;
create policy "jogos escondidos so para o dono" on public.publicacoes as restrictive for select to public
  using (tipo <> 'jogo' or not privado.jogo_escondido(id));

create view public.jogos_feed with (security_invoker = on) as
  select f.id, f.autor, f.tipo, f.titulo, f.descricao, f.video, f.extras, f.criado_em, f.autor_usuario, f.autor_nome, f.curtidas, f.favoritos, f.comentarios,
    j.codigo, j.publico, j.modelo, j.base, j.arquivo, j.tamanho, j.orientacao, j.versao, j.jogadas, j.retirado, j.atualizado_em,
    b.titulo as base_titulo, pb.usuario as base_autor, (select count(*) from public.jogos u where u.base = j.id) as usos
  from public.publicacoes_feed f
  join public.jogos j on j.id = f.id
  left join public.publicacoes b on b.id = j.base
  left join public.perfis pb on pb.id = b.autor;
revoke all on public.jogos_feed from anon, authenticated;
grant select on public.jogos_feed to anon, authenticated;
revoke insert, update, delete, truncate, references, trigger on public.publicacoes_feed from anon, authenticated;

-- ---------------------------------------------------------------- arquivos
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
  values ('jogos', 'jogos', true, 20971520, array['application/octet-stream']);

-- O nome do arquivo e a soma SHA-256 do que tem dentro. Limites: 40 arquivos e 100 MB por pessoa, 900 MB no total.
create function privado.pode_enviar_jogo(nome text) returns boolean language sql stable security definer set search_path to '' as $$
  select nome ~ ('^' || coalesce((select auth.uid())::text, 'x') || '/[0-9a-f]{64}\.motor$')
    and (select count(*) < 40 and coalesce(sum((o.metadata->>'size')::bigint), 0) < 104857600 from storage.objects o
         where o.bucket_id = 'jogos' and (storage.foldername(o.name))[1] = (select auth.uid())::text)
    and (select coalesce(sum((o.metadata->>'size')::bigint), 0) < 943718400 from storage.objects o where o.bucket_id = 'jogos')
$$;
revoke all on function privado.pode_enviar_jogo(text) from public, anon;
grant execute on function privado.pode_enviar_jogo(text) to authenticated;
create policy "jogos: enviar na propria pasta" on storage.objects for insert to authenticated
  with check (bucket_id = 'jogos' and privado.pode_enviar_jogo(name));
create policy "jogos: ver a propria pasta" on storage.objects for select to authenticated
  using (bucket_id = 'jogos' and (storage.foldername(name))[1] = (select auth.uid())::text);
create policy "jogos: apagar da propria pasta" on storage.objects for delete to authenticated
  using (bucket_id = 'jogos' and (storage.foldername(name))[1] = (select auth.uid())::text);

-- ---------------------------------------------------------------- publicar
-- `id_` nulo = jogo novo. Devolve o id e o codigo.
create function privado.publicar_jogo(id_ uuid, titulo_ text, descricao_ text, capa_ text, arquivo_ text, orientacao_ text, publico_ boolean, modelo_ boolean, base_ uuid)
returns jsonb language plpgsql security definer set search_path to '' as $$
declare eu uuid := auth.uid(); tam integer; antigo public.jogos; novo public.jogos; ex jsonb;
begin
  if eu is null then raise exception 'Entre na sua conta para publicar.' using errcode = 'P0001'; end if;
  perform pg_advisory_xact_lock(hashtextextended(eu::text, 60));
  if char_length(btrim(coalesce(titulo_, ''))) not between 1 and 60 then raise exception 'Nome do jogo: 1 a 60 letras.' using errcode = 'P0001'; end if;
  if char_length(coalesce(descricao_, '')) > 1000 then raise exception 'Descrição: no máximo 1000 letras.' using errcode = 'P0001'; end if;
  if capa_ is null or char_length(capa_) > 300 or capa_ not like 'https://lzydscfeqzifxtvcpnmz.supabase.co/storage/v1/object/public/midia/' || eu || '/%' then
    raise exception 'Escolha uma capa para o jogo.' using errcode = 'P0001';
  end if;
  select (o.metadata->>'size')::integer into tam from storage.objects o where o.bucket_id = 'jogos' and o.name = arquivo_ and split_part(o.name, '/', 1) = eu::text;
  if tam is null then raise exception 'O arquivo do jogo não chegou. Tente de novo.' using errcode = 'P0001'; end if;
  ex := jsonb_build_object('m', capa_);
  if id_ is null then
    if (select count(*) from public.jogos j where j.autor = eu) >= 30 then raise exception 'Você já tem 30 jogos. Apague um para publicar outro.' using errcode = 'P0001'; end if;
    if (select count(*) from public.publicacoes p where p.autor = eu and p.tipo = 'jogo' and p.criado_em > now() - interval '1 day') >= 5 then
      raise exception 'No máximo 5 jogos novos por dia.' using errcode = 'P0001';
    end if;
    if base_ is not null and not exists (select 1 from public.jogos j where j.id = base_ and ((j.modelo and j.publico and not j.retirado) or j.autor = eu)) then
      raise exception 'O modelo deste jogo já não está disponível.' using errcode = 'P0001';
    end if;
    insert into public.publicacoes (autor, tipo, titulo, descricao, video, extras) values (eu, 'jogo', btrim(titulo_), btrim(coalesce(descricao_, '')), false, ex) returning id into id_;
    insert into public.jogos (id, autor, publico, modelo, base, arquivo, tamanho, orientacao)
      values (id_, eu, publico_, modelo_, base_, arquivo_, tam, orientacao_) returning * into novo;
  else
    select * into antigo from public.jogos j where j.id = id_ and j.autor = eu for update;
    if not found then raise exception 'Este jogo não é seu ou já não existe.' using errcode = 'P0001'; end if;
    if antigo.retirado then raise exception 'Este jogo foi retirado por quem cuida da Veyra. Peça ajuda para contestar.' using errcode = 'P0001'; end if;
    update public.publicacoes p set titulo = btrim(titulo_), descricao = btrim(coalesce(descricao_, '')), extras = ex where p.id = id_;
    -- O modelo de onde veio fica para sempre: o credito nao se apaga numa versao nova.
    update public.jogos j set publico = publico_, modelo = modelo_, arquivo = arquivo_, tamanho = tam, orientacao = orientacao_,
      versao = j.versao + (case when j.arquivo <> arquivo_ then 1 else 0 end),
      atualizado_em = case when j.arquivo <> arquivo_ then now() else j.atualizado_em end
      where j.id = id_ returning * into novo;
  end if;
  return jsonb_build_object('id', novo.id, 'codigo', novo.codigo, 'versao', novo.versao);
end $$;
revoke all on function privado.publicar_jogo(uuid,text,text,text,text,text,boolean,boolean,uuid) from public, anon;
grant execute on function privado.publicar_jogo(uuid,text,text,text,text,text,boolean,boolean,uuid) to authenticated;
create function public.publicar_jogo(id_ uuid, titulo_ text, descricao_ text, capa_ text, arquivo_ text, orientacao_ text, publico_ boolean, modelo_ boolean, base_ uuid)
returns jsonb language sql security invoker set search_path to '' as $$ select privado.publicar_jogo(id_, titulo_, descricao_, capa_, arquivo_, orientacao_, publico_, modelo_, base_) $$;
revoke all on function public.publicar_jogo(uuid,text,text,text,text,text,boolean,boolean,uuid) from public, anon;
grant execute on function public.publicar_jogo(uuid,text,text,text,text,text,boolean,boolean,uuid) to authenticated;

-- ---------------------------------------------------------------- abrir pelo codigo
create function privado.jogo_por_codigo(codigo_ text) returns jsonb language sql stable security definer set search_path to '' as $$
  select to_jsonb(f) from public.jogos_feed f
  where f.codigo = upper(btrim(codigo_)) and (not f.retirado or f.autor = (select auth.uid()))
    and not exists (select 1 from public.bloqueios b where (b.usuario = f.autor and b.bloqueado = (select auth.uid())) or (b.usuario = (select auth.uid()) and b.bloqueado = f.autor))
$$;
revoke all on function privado.jogo_por_codigo(text) from public;
grant execute on function privado.jogo_por_codigo(text) to anon, authenticated;
create function public.jogo_por_codigo(codigo_ text) returns jsonb language sql stable security invoker set search_path to '' as $$ select privado.jogo_por_codigo(codigo_) $$;
revoke all on function public.jogo_por_codigo(text) from public;
grant execute on function public.jogo_por_codigo(text) to anon, authenticated;

-- ---------------------------------------------------------------- quantas pessoas jogaram
-- Cada conta conta uma vez por jogo.
create table privado.jogaram (
  jogo uuid not null references public.jogos(id) on delete cascade,
  usuario uuid not null references public.perfis(id) on delete cascade,
  primary key (jogo, usuario)
);
create index jogaram_usuario on privado.jogaram (usuario);
alter table privado.jogaram enable row level security;
create function privado.joguei(id_ uuid) returns void language plpgsql security definer set search_path to '' as $$
begin
  if auth.uid() is null then return; end if;
  if not exists (select 1 from public.jogos j where j.id = id_ and j.autor <> auth.uid() and not j.retirado) then return; end if;
  insert into privado.jogaram (jogo, usuario) values (id_, auth.uid()) on conflict do nothing;
  if found then update public.jogos j set jogadas = j.jogadas + 1 where j.id = id_; end if;
end $$;
revoke all on function privado.joguei(uuid) from public, anon;
grant execute on function privado.joguei(uuid) to authenticated;
create function public.joguei(id_ uuid) returns void language sql security invoker set search_path to '' as $$ select privado.joguei(id_) $$;
revoke all on function public.joguei(uuid) from public, anon;
grant execute on function public.joguei(uuid) to authenticated;

-- ---------------------------------------------------------------- denunciar um jogo
alter table public.denuncias drop constraint denuncias_alvo_tipo_check;
alter table public.denuncias add constraint denuncias_alvo_tipo_check check (alvo_tipo in ('post','comentario','perfil','ajuda','jogo'));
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
    select jsonb_build_object('dono', f.id, 'usuario', f.usuario, 'nome', f.nome, 'bio', f.bio, 'avatar', f.avatar, 'banner', f.banner, 'redes', f.redes) into new.copia from public.perfis f where f.id::text = new.alvo_id;
  end if;
  if new.copia is null then raise exception 'Isto já não existe.' using errcode = 'P0001'; end if;
  return new;
end $$;

-- ---------------------------------------------------------------- a foto padrao nao volta
-- Quem cuida da Veyra (sem auth.uid) pode tirar uma foto denunciada; a propria pessoa so pode troca-la.
create function privado.foto_nao_volta() returns trigger language plpgsql set search_path to '' as $$
begin
  if auth.uid() is not null and old.avatar is not null and new.avatar is null then
    raise exception 'Escolha outra foto: a do começo não volta.' using errcode = 'P0001';
  end if;
  return new;
end $$;
revoke all on function privado.foto_nao_volta() from public, anon, authenticated;
create trigger t_foto_nao_volta before update of avatar on public.perfis for each row execute function privado.foto_nao_volta();
