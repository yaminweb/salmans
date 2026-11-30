-- Run ONCE in Supabase > SQL Editor, AFTER 001_init.sql
create or replace function create_restaurant(p_name text, p_slug text) returns uuid
language plpgsql security definer set search_path=public as $$
declare rid uuid;
begin
 if auth.uid() is null then raise exception 'not signed in'; end if;
 insert into restaurants(name,slug) values(p_name,p_slug) returning id into rid;
 insert into restaurant_memberships(user_id,restaurant_id,role) values(auth.uid(),rid,'admin');
 insert into service_types(restaurant_id,code,label) values
  (rid,'waiter','Call waiter'),(rid,'bill','Request bill'),(rid,'water','Request water'),
  (rid,'cutlery','Request cutlery'),(rid,'napkins','Request napkins'),(rid,'other','Other request');
 return rid;
end $$;

create or replace function add_member(p_restaurant uuid, p_email text, p_role text) returns void
language plpgsql security definer set search_path=public,auth as $$
declare uid uuid;
begin
 if not is_member(p_restaurant, array['admin']) then raise exception 'admins only'; end if;
 select id into uid from auth.users where lower(email)=lower(p_email);
 if uid is null then raise exception 'That person has not signed up yet'; end if;
 insert into restaurant_memberships(user_id,restaurant_id,role) values(uid,p_restaurant,p_role)
  on conflict (user_id,restaurant_id) do update set role=excluded.role;
end $$;

create or replace function list_members(p_restaurant uuid) returns table(user_id uuid, email text, role text)
language sql security definer set search_path=public,auth stable as $$
 select m.user_id,u.email::text,m.role from restaurant_memberships m join auth.users u on u.id=m.user_id
 where m.restaurant_id=p_restaurant and is_member(p_restaurant, array['admin']) $$;

revoke all on function create_restaurant, add_member, list_members from public;
grant execute on function create_restaurant, add_member, list_members to authenticated;
