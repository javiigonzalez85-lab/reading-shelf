-- Private shelves: each signed-in person can read and change only their own shelf.
-- Paste all of this into Supabase: SQL Editor > New query > Run. It's safe to run more than once
-- and it doesn't change or delete anyone's books.
create table if not exists public.shelf (
  user_id uuid primary key references auth.users(id) on delete cascade,
  data jsonb not null default '{}'::jsonb,
  updated_at timestamptz not null default now()
);
alter table public.shelf enable row level security;

-- remove any older rules on this table, then add owner-only ones
do $$ declare p record; begin
  for p in select policyname from pg_policies where schemaname = 'public' and tablename = 'shelf' loop
    execute format('drop policy %I on public.shelf', p.policyname);
  end loop;
end $$;
create policy shelf_select_own on public.shelf for select to authenticated using (auth.uid()::text = user_id::text);
create policy shelf_insert_own on public.shelf for insert to authenticated with check (auth.uid()::text = user_id::text);
create policy shelf_update_own on public.shelf for update to authenticated using (auth.uid()::text = user_id::text) with check (auth.uid()::text = user_id::text);
create policy shelf_delete_own on public.shelf for delete to authenticated using (auth.uid()::text = user_id::text);

revoke all on public.shelf from anon;
grant select, insert, update, delete on public.shelf to authenticated;

-- check: this should list the four rules above and say true for row security
select (select relrowsecurity from pg_class where oid = 'public.shelf'::regclass) as row_security_on,
       string_agg(policyname, ', ') as rules
from pg_policies where schemaname = 'public' and tablename = 'shelf';
