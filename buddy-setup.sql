-- Buddy reads for the reading shelf. Paste all of this into Supabase: SQL Editor > New query > Run.
-- It makes a private table that only these four functions can read or change.
create table if not exists public.buddy (
  code text primary key,
  data jsonb not null,
  updated_at timestamptz not null default now()
);
alter table public.buddy enable row level security;
revoke all on public.buddy from anon, authenticated;

create or replace function public.buddy_get(p_code text) returns jsonb
language sql security definer set search_path = public as $$
  select data from public.buddy where code = p_code
$$;

create or replace function public.buddy_create(p_code text, p_data jsonb) returns void
language plpgsql security definer set search_path = public as $$
begin
  if p_code !~ '^[A-Za-z0-9]{8,40}$' or octet_length(p_data::text) > 20000 then raise exception 'bad input'; end if;
  insert into public.buddy(code, data) values (p_code, p_data || '{"members":{},"notes":[]}'::jsonb) on conflict (code) do nothing;
end $$;

create or replace function public.buddy_member(p_code text, p_id text, p_member jsonb) returns void
language plpgsql security definer set search_path = public as $$
begin
  if p_id !~ '^[A-Za-z0-9]{6,20}$' or octet_length(p_member::text) > 1000 then raise exception 'bad input'; end if;
  update public.buddy set data = jsonb_set(data, array['members', p_id], p_member, true), updated_at = now()
  where code = p_code and (data->'members' ? p_id or (select count(*) from jsonb_object_keys(data->'members')) < 12);
end $$;

create or replace function public.buddy_note(p_code text, p_note jsonb) returns void
language plpgsql security definer set search_path = public as $$
begin
  if octet_length(p_note::text) > 2000 then raise exception 'too long'; end if;
  update public.buddy set data = jsonb_set(data, '{notes}', coalesce(data->'notes', '[]'::jsonb) || jsonb_build_array(p_note)), updated_at = now()
  where code = p_code and jsonb_array_length(coalesce(data->'notes', '[]'::jsonb)) < 500;
end $$;

grant execute on function public.buddy_get(text), public.buddy_create(text, jsonb), public.buddy_member(text, text, jsonb), public.buddy_note(text, jsonb) to anon, authenticated;
