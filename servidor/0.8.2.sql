-- Veyra 0.8.2: conta apagada vira "user..." nos comentarios e nas mensagens que deixou, e jogos com gente a jogar.

-- O fantasma nao tem conta: por isso perfis deixa de depender de auth.users, e os gatilhos fazem esse trabalho.
alter table public.perfis add column apagada boolean not null default false;
alter table public.perfis drop constraint perfis_id_fkey;

create function privado.apagada_fixa() returns trigger language plpgsql set search_path to '' as $$
begin
  if current_user in ('anon', 'authenticated') then new.apagada := case when tg_op = 'INSERT' then false else old.apagada end; end if;
  return new;
end $$;
create trigger t_a_apagada_fixa before insert or update on public.perfis for each row execute function privado.apagada_fixa();

-- Um token ainda valido de uma conta apagada nao pode refazer o perfil.
create function privado.tem_conta() returns trigger language plpgsql security definer set search_path to '' as $$
begin
  if not new.apagada and not exists (select 1 from auth.users u where u.id = new.id) then raise exception 'Entre de novo.' using errcode = 'P0001'; end if;
  return new;
end $$;
create trigger t_b_tem_conta before insert or update of id on public.perfis for each row execute function privado.tem_conta();

create function privado.conta_apagada() returns trigger language plpgsql security definer set search_path to '' as $$
declare eu uuid := old.id; f uuid := gen_random_uuid(); n text;
begin
  -- Entre duas contas apagadas ja ninguem le.
  delete from public.mensagens m using public.perfis p where p.apagada and ((m.de = eu and p.id = m.para) or (m.para = eu and p.id = m.de));
  delete from public.comentarios c using public.publicacoes b where c.autor = eu and b.autor = eu and b.id::text = c.alvo_id;
  if exists (select 1 from public.comentarios c where c.autor = eu) or exists (select 1 from public.mensagens m where eu in (m.de, m.para)) then
    loop
      n := 'user' || lpad(floor(random() * 100000000)::bigint::text, 8, '0');
      exit when not exists (select 1 from public.perfis p where p.usuario = n);
    end loop;
    insert into public.perfis (id, usuario, apagada) values (f, n, true);
    update public.comentarios set autor = f where autor = eu;
    update public.mensagens set de = f where de = eu;
    update public.mensagens set para = f where para = eu;
    update privado.conversas set outro = f where outro = eu;
  end if;
  delete from public.perfis where id = eu;
  return old;
end $$;
create trigger t_conta_apagada before delete on auth.users for each row execute function privado.conta_apagada();

-- Uma conta apagada nao se segue nem recebe plumas.
create policy "nao seguir conta apagada" on public.seguidores as restrictive for insert to authenticated with check (exists (select 1 from public.perfis p where p.id = seguido and not p.apagada));
create function privado.doar_a_viva() returns trigger language plpgsql security definer set search_path to '' as $$
begin
  if exists (select 1 from public.perfis p where p.id = new.para and p.apagada) then raise exception 'Esta conta foi apagada.' using errcode = 'P0001'; end if;
  return new;
end $$;
create trigger t_doar_a_viva before insert on privado.doacoes for each row execute function privado.doar_a_viva();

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
  return jsonb_build_object('mensagens', l, 'amigos', privado.amigos(eu, outro_), 'apagada', (select p.apagada from public.perfis p where p.id = outro_), 'silenciada', coalesce(c.silenciada, false),
    'na_app', privado.amigos(eu, outro_) and privado.na_app(outro_),
    'vista', (select nullif(x.lida, '-infinity') from privado.conversas x where x.usuario = outro_ and x.outro = eu));
end $$;

-- Os jogos com gente a jogar agora, para a Busca.
create function privado.com_gente() returns jsonb language sql stable security definer set search_path to '' as $$
  select coalesce(jsonb_agg(jsonb_build_object('id', x.jogo, 'n', x.n) order by x.n desc), '[]'::jsonb) from (
    select g.jogo, count(*) n from privado.jogando g join public.jogos j on j.id = g.jogo
    where g.visto > now() - interval '100 seconds' and j.publico and j.no_ar and not j.retirado group by g.jogo order by count(*) desc limit 5) x
$$;
create function public.com_gente() returns jsonb language sql stable security invoker set search_path to '' as $$ select privado.com_gente() $$;

revoke all on function privado.apagada_fixa(), privado.tem_conta(), privado.conta_apagada(), privado.doar_a_viva(), privado.com_gente(), public.com_gente() from public, anon, authenticated;
grant execute on function privado.com_gente(), public.com_gente() to anon, authenticated;
