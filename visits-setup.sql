-- Visitor counter: counts each phone or computer once a day. It keeps no names, emails or locations,
-- only the day, a random number the app makes for that device, and whether someone was signed in.
-- Paste all of this into Supabase: SQL Editor > New query > Run. It's safe to run more than once.
create table if not exists public.visits (
  day date not null default current_date,
  device text not null,
  signed_in boolean not null default false,
  primary key (day, device)
);
alter table public.visits enable row level security;

do $$ declare p record; begin
  for p in select policyname from pg_policies where schemaname = 'public' and tablename = 'visits' loop
    execute format('drop policy %I on public.visits', p.policyname);
  end loop;
end $$;
-- the app may only add today's visit; nobody using the app can read the list
create policy visits_add_today on public.visits for insert to anon, authenticated
  with check (day = current_date and char_length(device) between 8 and 40);
revoke all on public.visits from anon, authenticated;
grant insert on public.visits to anon, authenticated;

-- daily totals, only for you in Supabase (Table Editor > visit_counts)
create or replace view public.visit_counts with (security_invoker = true) as
  select day, count(*) as visitors, count(*) filter (where signed_in) as signed_in
  from public.visits group by day order by day desc;
revoke all on public.visit_counts from anon, authenticated;

-- check: shows today's count (0 until someone opens the app)
select count(*) as visitors_today from public.visits where day = current_date;
