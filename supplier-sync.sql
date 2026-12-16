-- CHANGE_THIS_CODE maatti ningalude swantham shop code koduthu Run cheyyuka
create table if not exists jj_suppliers(name text primary key, data jsonb not null);
alter table jj_suppliers enable row level security;

create or replace function jj_sync(p_code text, p_ops jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare o jsonb; was_empty boolean;
begin
  if p_code is distinct from 'CHANGE_THIS_CODE' then raise exception 'wrong shop code'; end if;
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

grant execute on function jj_sync(text, jsonb) to anon;
