-- Veyra 0.5.0: so acrescentos. Aplicado no Supabase em 30/12/2026 (v050_redes_regras_bloqueios_denuncias_apagar_conta).

create schema if not exists privado;
revoke all on schema privado from public, anon;
grant usage on schema privado to authenticated;

-- ---------------------------------------------------------------- redes sociais
-- Guarda-se so o nome em cada rede; o endereco e montado pela app, e assim nao ha links para outros sitios.
alter table public.perfis add column redes jsonb not null default '{}'::jsonb;
alter table public.perfis add constraint perfis_redes_validas check (
  jsonb_typeof(redes) = 'object'
  and redes - array['youtube','tiktok','instagram','x','twitch','github'] = '{}'::jsonb
  and coalesce(redes->>'youtube','a') ~ '^[A-Za-z0-9._-]{1,40}$'
  and coalesce(redes->>'tiktok','a') ~ '^[A-Za-z0-9._-]{1,40}$'
  and coalesce(redes->>'instagram','a') ~ '^[A-Za-z0-9._-]{1,40}$'
  and coalesce(redes->>'x','a') ~ '^[A-Za-z0-9._-]{1,40}$'
  and coalesce(redes->>'twitch','a') ~ '^[A-Za-z0-9._-]{1,40}$'
  and coalesce(redes->>'github','a') ~ '^[A-Za-z0-9._-]{1,40}$');
alter table public.perfis add constraint perfis_sem_links check (
  concat_ws(' ', nome, bio) !~* '(https?:|www\.|[a-z0-9-]+\.(com|net|org|io|gg|tv|br|pt|cv|me|app|link|ly|xyz|site|be|co|dev|store|shop|online)\M)');

-- ---------------------------------------------------------------- aceitacao das regras
create table public.aceites (
  usuario uuid not null references public.perfis(id) on delete cascade,
  versao text not null check (versao ~ '^[0-9-]{4,12}$'),
  aceito_em timestamptz not null default now(),
  primary key (usuario, versao)
);
alter table public.aceites enable row level security;
revoke all on public.aceites from anon, authenticated;
grant select, insert (usuario, versao) on public.aceites to authenticated; -- a data e sempre a do servidor
create policy "aceitar por si mesmo" on public.aceites for insert to authenticated with check ((select auth.uid()) = usuario);
create policy "ver os proprios aceites" on public.aceites for select to authenticated using ((select auth.uid()) = usuario);

-- ---------------------------------------------------------------- bloqueios
create table public.bloqueios (
  usuario uuid not null references public.perfis(id) on delete cascade,
  bloqueado uuid not null references public.perfis(id) on delete cascade,
  criado_em timestamptz not null default now(),
  primary key (usuario, bloqueado),
  check (usuario <> bloqueado)
);
create index bloqueios_bloqueado on public.bloqueios (bloqueado);
alter table public.bloqueios enable row level security;
revoke all on public.bloqueios from anon, authenticated;
grant select, delete, insert (usuario, bloqueado) on public.bloqueios to authenticated;
create policy "bloquear por si mesmo" on public.bloqueios for insert to authenticated with check ((select auth.uid()) = usuario);
create policy "ver os proprios bloqueios" on public.bloqueios for select to authenticated using ((select auth.uid()) = usuario);
create policy "desbloquear" on public.bloqueios for delete to authenticated using ((select auth.uid()) = usuario);

-- Quem bloqueou e segredo: so estas funcoes sabem, e so respondem sobre quem pergunta.
create function privado.me_bloqueou(dono uuid) returns boolean language sql stable security definer set search_path to '' as
$$ select exists (select 1 from public.bloqueios b where b.usuario = dono and b.bloqueado = (select auth.uid())) $$;
create function privado.dono_me_bloqueou(tipo_ text, id_ text) returns boolean language sql stable security definer set search_path to '' as
$$ select exists (select 1 from public.publicacoes p join public.bloqueios b on b.usuario = p.autor and b.bloqueado = (select auth.uid()) where p.id::text = id_ and p.tipo = tipo_) $$;
revoke all on function privado.me_bloqueou(uuid), privado.dono_me_bloqueou(text, text) from public, anon;
grant execute on function privado.me_bloqueou(uuid), privado.dono_me_bloqueou(text, text) to authenticated;

create policy "sem o que e de quem bloqueei" on public.publicacoes as restrictive for select to authenticated
  using (not exists (select 1 from public.bloqueios b where b.usuario = (select auth.uid()) and b.bloqueado = autor));
create policy "sem comentarios de quem bloqueei" on public.comentarios as restrictive for select to authenticated
  using (not exists (select 1 from public.bloqueios b where b.usuario = (select auth.uid()) and b.bloqueado = autor));
create policy "quem me bloqueou nao recebe comentarios" on public.comentarios as restrictive for insert to authenticated
  with check (not privado.dono_me_bloqueou(alvo_tipo, alvo_id));
create policy "quem me bloqueou nao recebe curtidas" on public.curtidas as restrictive for insert to authenticated
  with check (not privado.dono_me_bloqueou(alvo_tipo, alvo_id));
create policy "nao seguir quem me bloqueou" on public.seguidores as restrictive for insert to authenticated
  with check (not privado.me_bloqueou(seguido));

-- Bloquear desfaz o seguir dos dois lados e cala os avisos dessa pessoa.
create function privado.ao_bloquear() returns trigger language plpgsql security definer set search_path to '' as $$
begin
  delete from public.seguidores s where (s.seguidor = new.usuario and s.seguido = new.bloqueado) or (s.seguidor = new.bloqueado and s.seguido = new.usuario);
  delete from public.notificacoes n where n.destino = new.usuario and n.origem = new.bloqueado;
  return new;
end $$;
create trigger t_ao_bloquear after insert on public.bloqueios for each row execute function privado.ao_bloquear();
create function privado.aviso_de_bloqueado() returns trigger language plpgsql security definer set search_path to '' as $$
begin
  if exists (select 1 from public.bloqueios b where b.usuario = new.destino and b.bloqueado = new.origem) then return null; end if;
  return new;
end $$;
create trigger t_aviso_de_bloqueado before insert on public.notificacoes for each row execute function privado.aviso_de_bloqueado();

-- ---------------------------------------------------------------- denuncias e pedidos de ajuda
create table public.denuncias (
  id uuid primary key default gen_random_uuid(),
  autor uuid references public.perfis(id) on delete set null,
  alvo_tipo text not null check (alvo_tipo in ('post','comentario','perfil','ajuda')),
  alvo_id text not null check (char_length(alvo_id) between 1 and 64),
  motivo text not null check (motivo in ('sexual','odio','violencia','golpe','direitos','dados','spam','menor','contestar','erro','outro')),
  texto text not null default '' check (char_length(texto) <= 1000),
  copia jsonb,
  estado text not null default 'aberta' check (estado in ('aberta','aceite','recusada')),
  criado_em timestamptz not null default now()
);
create index denuncias_autor on public.denuncias (autor, criado_em);
alter table public.denuncias enable row level security;
revoke all on public.denuncias from anon, authenticated;
grant select, insert (autor, alvo_tipo, alvo_id, motivo, texto) on public.denuncias to authenticated;
create policy "denunciar por si mesmo" on public.denuncias for insert to authenticated with check ((select auth.uid()) = autor);
create policy "ver as proprias denuncias" on public.denuncias for select to authenticated using ((select auth.uid()) = autor);

-- Guarda uma copia do que foi denunciado: se for apagado, ainda se pode avaliar.
create function privado.ao_denunciar() returns trigger language plpgsql security definer set search_path to '' as $$
begin
  if (select count(*) from public.denuncias d where d.autor = new.autor and d.criado_em > now() - interval '1 day') >= 30 then
    raise exception 'Muitas denúncias hoje. Tente amanhã.' using errcode = 'P0001';
  end if;
  if new.alvo_tipo = 'ajuda' then return new; end if;
  if exists (select 1 from public.denuncias d where d.autor = new.autor and d.alvo_tipo = new.alvo_tipo and d.alvo_id = new.alvo_id and d.estado = 'aberta') then return null; end if;
  if new.alvo_tipo = 'post' then
    select jsonb_build_object('dono', p.autor, 'titulo', p.titulo, 'texto', p.descricao, 'extras', p.extras) into new.copia from public.publicacoes p where p.id::text = new.alvo_id;
  elsif new.alvo_tipo = 'comentario' then
    select jsonb_build_object('dono', c.autor, 'texto', c.texto) into new.copia from public.comentarios c where c.id::text = new.alvo_id;
  else
    select jsonb_build_object('dono', f.id, 'usuario', f.usuario, 'nome', f.nome, 'bio', f.bio, 'avatar', f.avatar, 'banner', f.banner, 'redes', f.redes) into new.copia from public.perfis f where f.id::text = new.alvo_id;
  end if;
  if new.copia is null then raise exception 'Isto já não existe.' using errcode = 'P0001'; end if;
  return new;
end $$;
create trigger t_ao_denunciar before insert on public.denuncias for each row execute function privado.ao_denunciar();
revoke all on function privado.ao_bloquear(), privado.aviso_de_bloqueado(), privado.ao_denunciar() from public, anon, authenticated;

-- ---------------------------------------------------------------- apagar a conta
create function privado.apagar_conta() returns void language plpgsql security definer set search_path to '' as $$
begin
  if auth.uid() is null then raise exception 'Entre de novo.' using errcode = 'P0001'; end if;
  delete from auth.users where id = auth.uid();
end $$;
revoke all on function privado.apagar_conta() from public, anon;
grant execute on function privado.apagar_conta() to authenticated;
create function public.apagar_conta() returns void language sql security invoker set search_path to '' as $$ select privado.apagar_conta() $$;
revoke all on function public.apagar_conta() from public, anon;
grant execute on function public.apagar_conta() to authenticated;

-- Sem poder ver a propria pasta, o Storage tambem nao deixa apagar os proprios arquivos.
create policy "midia: ver a propria pasta" on storage.objects for select to authenticated
  using (bucket_id = 'midia' and (storage.foldername(name))[1] = (select auth.uid())::text);

-- (v050_guardados_so_para_o_dono) A app diz "so voce ve esta lista": agora o servidor tambem garante.
create policy "guardados so para o dono" on public.curtidas as restrictive for select to public
  using (tipo = 'curtida' or (select auth.uid()) = usuario);
