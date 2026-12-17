-- Thazhe CHANGE_THIS_CODE maatti ningalude shop code ezhuthuka (oridathu mathram)
create table if not exists jj_code(code text not null);
alter table jj_code enable row level security;
delete from jj_code where true;
insert into jj_code values ('CHANGE_THIS_CODE');

create table if not exists jj_suppliers(name text primary key, data jsonb not null);
alter table jj_suppliers enable row level security;
create table if not exists jj_bills(uid text primary key, type text not null, bill text not null,
  data jsonb not null, unique(type, bill));
alter table jj_bills enable row level security;

create or replace function jj_check(p_code text) returns void
language plpgsql security definer set search_path = public as $$
begin
  if not exists(select 1 from jj_code where code = p_code) then raise exception 'wrong shop code'; end if;
end $$;

create or replace function jj_sync(p_code text, p_ops jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare o jsonb; was_empty boolean;
begin
  perform jj_check(p_code);
  was_empty := not exists(select 1 from jj_suppliers);
  for o in select * from jsonb_array_elements(p_ops) loop
    if o->>'t' = 'del' then
      delete from jj_suppliers where name = o->>'name';
    elsif o->>'t' = 'put' then
      insert into jj_suppliers values (o->>'name', o->'data')
      on conflict (name) do update set data = excluded.data;
    elsif o->>'t' = 'add' or was_empty then
      insert into jj_suppliers values (o->>'name', o->'data') on conflict do nothing;
    end if;
  end loop;
  return (select coalesce(jsonb_agg(data order by name), '[]'::jsonb) from jj_suppliers);
end $$;

create or replace function jj_bill(p_code text, p_rec jsonb, p_new boolean) returns text
language plpgsql security definer set search_path = public as $$
declare u text := p_rec->>'uid'; t text := p_rec->>'type'; b text := p_rec->>'bill'; d text; n text;
begin
  perform jj_check(p_code);
  lock table jj_bills in exclusive mode;
  while exists(select 1 from jj_bills where type = t and bill = b and uid <> u) loop
    d := substring(b from '[0-9]+$');
    if p_new and d is not null then
      n := (d::bigint + 1)::text;
      b := left(b, length(b) - length(d)) || lpad(n, greatest(length(d), length(n)), '0');
    else
      b := b || '-' || coalesce(p_rec->>'dev', 'X');
    end if;
  end loop;
  insert into jj_bills values (u, t, b, jsonb_set(p_rec, '{bill}', to_jsonb(b)))
  on conflict (uid) do update set type = excluded.type, bill = excluded.bill, data = excluded.data;
  return b;
end $$;

create or replace function jj_bills(p_code text) returns jsonb
language plpgsql security definer set search_path = public as $$
begin
  perform jj_check(p_code);
  return (select coalesce(jsonb_agg(data), '[]'::jsonb) from jj_bills);
end $$;

grant execute on function jj_sync(text, jsonb), jj_bill(text, jsonb, boolean), jj_bills(text) to anon;
