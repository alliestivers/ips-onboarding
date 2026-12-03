-- Every table in public: RLS enabled, at least one policy, and a NOT NULL org_id.
begin;
select no_plan();

select ok(
  c.relrowsecurity,
  format('RLS enabled on public.%I', c.relname)
)
from pg_class c
join pg_namespace n on n.oid = c.relnamespace
where n.nspname = 'public' and c.relkind in ('r', 'p')
order by c.relname;

select ok(
  exists (select 1 from pg_policies p where p.schemaname = 'public' and p.tablename = c.relname),
  format('public.%I has at least one policy', c.relname)
)
from pg_class c
join pg_namespace n on n.oid = c.relnamespace
where n.nspname = 'public' and c.relkind in ('r', 'p')
order by c.relname;

select ok(
  exists (
    select 1 from information_schema.columns col
    where col.table_schema = 'public' and col.table_name = c.relname
      and col.column_name = 'org_id' and col.is_nullable = 'NO'
  ),
  format('public.%I has org_id not null', c.relname)
)
from pg_class c
join pg_namespace n on n.oid = c.relnamespace
where n.nspname = 'public' and c.relkind in ('r', 'p')
order by c.relname;

-- anon can read nothing in public.
select ok(
  not has_table_privilege('anon', format('public.%I', c.relname), 'select'),
  format('anon has no select on public.%I', c.relname)
)
from pg_class c
join pg_namespace n on n.oid = c.relnamespace
where n.nspname = 'public' and c.relkind in ('r', 'p')
order by c.relname;

select * from finish();
rollback;
