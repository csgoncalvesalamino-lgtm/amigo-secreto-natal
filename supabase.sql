-- AMIGO SECRETO DE NATAL — Supabase SQL
-- Execute este arquivo no SQL Editor do seu projeto Supabase.
create extension if not exists pgcrypto with schema extensions;

create table if not exists public.secret_events (
  id uuid primary key default gen_random_uuid(),
  group_name text not null,
  event_date date,
  budget text,
  place text,
  organizer_hash text not null,
  drawn boolean not null default false,
  created_at timestamptz not null default now()
);

create table if not exists public.secret_participants (
  id uuid primary key default gen_random_uuid(),
  event_id uuid not null references public.secret_events(id) on delete cascade,
  name text not null,
  token_hash text not null unique,
  assigned_to uuid references public.secret_participants(id),
  created_at timestamptz not null default now()
);

-- As tabelas nunca são acessadas diretamente pelo navegador.
alter table public.secret_events enable row level security;
alter table public.secret_participants enable row level security;
revoke all on public.secret_events from anon, authenticated;
revoke all on public.secret_participants from anon, authenticated;

create or replace function public.create_secret_event(
  p_group_name text,
  p_event_date date,
  p_budget text,
  p_place text,
  p_names text[]
) returns jsonb
language plpgsql security definer
set search_path = public, extensions
as $$
declare
  v_event uuid;
  v_admin text;
  v_item record;
  v_token text;
  v_people jsonb := '[]'::jsonb;
begin
  if p_names is null or array_length(p_names,1) < 3 then
    raise exception 'Cadastre pelo menos 3 participantes.';
  end if;
  if array_length(p_names,1) > 100 then
    raise exception 'O limite é de 100 participantes.';
  end if;
  if exists (
    select 1 from unnest(p_names) n
    group by lower(trim(n)) having count(*) > 1
  ) then raise exception 'Existem nomes repetidos.'; end if;

  v_admin := encode(extensions.gen_random_bytes(24),'hex');
  insert into public.secret_events(group_name,event_date,budget,place,organizer_hash)
  values (coalesce(nullif(trim(p_group_name),''),'Amigo Secreto'),p_event_date,p_budget,p_place,
          encode(extensions.digest(v_admin,'sha256'),'hex'))
  returning id into v_event;

  for v_item in select n from unnest(p_names) as t(n)
  loop
    v_token := encode(extensions.gen_random_bytes(24),'hex');
    insert into public.secret_participants(event_id,name,token_hash)
    values(v_event,trim(v_item.n),encode(extensions.digest(v_token,'sha256'),'hex'));
    v_people := v_people || jsonb_build_array(jsonb_build_object('name',trim(v_item.n),'token',v_token));
  end loop;

  return jsonb_build_object('event_id',v_event,'organizer_token',v_admin,'participants',v_people);
end;
$$;

create or replace function public.draw_secret_event(p_event_id uuid,p_organizer_token text)
returns jsonb
language plpgsql security definer
set search_path = public, extensions
as $$
declare
  v_event public.secret_events%rowtype;
  v_ids uuid[];
  v_targets uuid[];
  v_n int;
  v_attempt int := 0;
  i int;
begin
  select * into v_event from public.secret_events where id=p_event_id for update;
  if not found then raise exception 'Grupo não encontrado.'; end if;
  if v_event.organizer_hash <> encode(extensions.digest(p_organizer_token,'sha256'),'hex') then
    raise exception 'Código do organizador inválido.';
  end if;
  if v_event.drawn then raise exception 'Este sorteio já foi realizado.'; end if;

  select array_agg(id order by created_at,id) into v_ids
  from public.secret_participants where event_id=p_event_id;
  v_n := coalesce(array_length(v_ids,1),0);
  if v_n < 3 then raise exception 'Participantes insuficientes.'; end if;

  -- Permutação aleatória sem auto-sorteio (derangement).
  loop
    select array_agg(id order by random()) into v_targets
    from unnest(v_ids) as x(id);
    exit when not exists (
      select 1 from generate_subscripts(v_ids,1) s where v_ids[s]=v_targets[s]
    );
    v_attempt := v_attempt+1;
    if v_attempt > 10000 then raise exception 'Não foi possível gerar o sorteio.'; end if;
  end loop;

  for i in 1..v_n loop
    update public.secret_participants set assigned_to=v_targets[i] where id=v_ids[i];
  end loop;
  update public.secret_events set drawn=true where id=p_event_id;
  return jsonb_build_object('success',true);
end;
$$;

create or replace function public.get_secret_result(p_token text)
returns jsonb
language plpgsql security definer
set search_path = public, extensions
as $$
declare
  v_person public.secret_participants%rowtype;
  v_friend text;
  v_drawn boolean;
begin
  select * into v_person
  from public.secret_participants
  where token_hash=encode(extensions.digest(p_token,'sha256'),'hex');
  if not found then raise exception 'Link inválido.'; end if;

  select drawn into v_drawn from public.secret_events where id=v_person.event_id;
  if not v_drawn or v_person.assigned_to is null then
    return jsonb_build_object('ready',false);
  end if;

  select name into v_friend from public.secret_participants where id=v_person.assigned_to;
  return jsonb_build_object('ready',true,'friend_name',v_friend);
end;
$$;

revoke all on function public.create_secret_event(text,date,text,text,text[]) from public;
revoke all on function public.draw_secret_event(uuid,text) from public;
revoke all on function public.get_secret_result(text) from public;
grant execute on function public.create_secret_event(text,date,text,text,text[]) to anon, authenticated;
grant execute on function public.draw_secret_event(uuid,text) to anon, authenticated;
grant execute on function public.get_secret_result(text) to anon, authenticated;
