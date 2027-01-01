-- 0.12.8: palavroes fora dos nomes, da bio e do titulo dos jogos; 2 mudancas de nome a cada 14 dias.
create table privado.palavroes (p text primary key check (p = lower(p)));
alter table privado.palavroes enable row level security;
insert into privado.palavroes (p) select distinct unnest(string_to_array(
  'merda merdas bosta caralho caralhos karalho krl crl porra puta putas puto putos putinha putaria fdp vsf vtnc tnc pqp foder fodase foda fodido fodida cu cuzao cuzinho arrombado arrombada buceta bucetas boceta xoxota xereca piroca punheta punheteiro boquete siririca viado viados viadinho boiola traveco vagabunda cona estupro estuprador pedofilo pedofilia '
  || 'fuck fucks fucked fucker fucking motherfucker shit shitty bullshit bitch bitches asshole cunt dickhead pussy slut whore faggot fag nigger niggers nigga niggas rape rapist pedophile porn porno hentai xvideos '
  || 'mierda pendejo pendeja cabron cabrona gilipollas joder culero maricon maricones chingar chingada coño violador', ' '));

create table privado.nomes_mudados (usuario uuid not null references auth.users (id) on delete cascade, em timestamptz not null default now());
create index nomes_mudados_usuario on privado.nomes_mudados (usuario, em);
alter table privado.nomes_mudados enable row level security;

-- So a palavra inteira, para nao recusar nomes normais. Ve tambem acentos, numeros no lugar de letras e letras repetidas.
create function privado.tem_palavrao(t text) returns boolean language sql stable security definer set search_path to '' as $$
  with limpo as (select translate(regexp_replace(lower(coalesce(t, '')), '[\u00AD\u200B-\u200F\u2060\uFEFF]', '', 'g'), 'áàâãäéèêëíìîïóòôõöúùûüç@$', 'aaaaaeeeeiiiiooooouuuucas') x),
  juntas as (
    select translate(w, '013457', 'oieast') w from limpo, regexp_split_to_table(x, '[^a-z0-9ñ]+') w where w ~ '[a-zñ]'
    union select w from limpo, regexp_split_to_table(x, '[^a-zñ]+') w where w <> '')
  select exists (select 1 from juntas j join privado.palavroes p
    on p.p in (j.w, regexp_replace(j.w, '(.)\1{2,}', '\1', 'g'), regexp_replace(j.w, '(.)\1{2,}', '\1\1', 'g')));
$$;

create function privado.nome_limpo() returns trigger language plpgsql security definer set search_path to '' as $$
declare novo boolean := tg_op = 'INSERT';
begin
  if (novo or new.nome is distinct from old.nome) and privado.tem_palavrao(new.nome) then raise exception 'Esse nome tem um palavrão. Escolha outro.' using errcode = 'P0001'; end if;
  if (novo or new.usuario is distinct from old.usuario) and privado.tem_palavrao(new.usuario) then raise exception 'Esse nome tem um palavrão. Escolha outro.' using errcode = 'P0001'; end if;
  if (novo or new.bio is distinct from old.bio) and privado.tem_palavrao(new.bio) then raise exception 'A bio tem um palavrão. Mude e tente de novo.' using errcode = 'P0001'; end if;
  return new;
end $$;
create trigger t_nome_limpo before insert or update of nome, usuario, bio on public.perfis for each row execute function privado.nome_limpo();

-- O primeiro nome nao conta; tirar o nome tambem nao, e a equipe pode tirar o de outros.
create function privado.nome_com_limite() returns trigger language plpgsql security definer set search_path to '' as $$
begin
  if auth.uid() is distinct from old.id or new.nome is null or new.nome is not distinct from old.nome then return new; end if;
  perform pg_advisory_xact_lock(hashtextextended(old.id::text, 128));
  if old.nome is null and not exists (select 1 from privado.nomes_mudados m where m.usuario = old.id) then
    insert into privado.nomes_mudados (usuario, em) values (old.id, '-infinity');
    return new;
  end if;
  if (select count(*) from privado.nomes_mudados m where m.usuario = old.id and m.em > now() - interval '14 days') >= 2 then
    raise exception 'Você já mudou de nome 2 vezes em 14 dias. Tente mais tarde.' using errcode = 'P0001';
  end if;
  insert into privado.nomes_mudados (usuario) values (old.id);
  return new;
end $$;
create trigger t_nome_limite before update of nome on public.perfis for each row execute function privado.nome_com_limite();

create function privado.titulo_limpo() returns trigger language plpgsql security definer set search_path to '' as $$
begin
  if new.tipo = 'jogo' and (tg_op = 'INSERT' or new.titulo is distinct from old.titulo) and privado.tem_palavrao(new.titulo) then
    raise exception 'O nome do jogo tem um palavrão. Escolha outro.' using errcode = 'P0001';
  end if;
  return new;
end $$;
create trigger t_titulo_limpo before insert or update of titulo on public.publicacoes for each row execute function privado.titulo_limpo();

revoke all on function privado.tem_palavrao(text), privado.nome_limpo(), privado.nome_com_limite(), privado.titulo_limpo() from public, anon, authenticated;
revoke all on table privado.palavroes, privado.nomes_mudados from public, anon, authenticated;
