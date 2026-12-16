-- Çanta eşyasını kimin işaretlediği, doğumdaki ilk ölçüm işareti.
alter table public.bag_items add column checked_by_role text check (checked_by_role in ('anne', 'baba'));
alter table public.growth add column at_birth boolean not null default false;

-- Kullanıcı kendi hesabını siler. Ailede tek kişiyse aile ve tüm kayıtları da silinir;
-- eşi varsa yalnız üyeliği kalkar, kayıtlar ailede kalır (kurucu eşe devredilir).
create function public.delete_my_account()
returns void language plpgsql security definer set search_path = '' as $$
declare
  v_uid uuid := auth.uid();
  v_family uuid := public.my_family_id();
begin
  if v_uid is null then raise exception 'Oturum bulunamadı'; end if;
  if v_family is not null then
    if (select count(*) from public.family_members where family_id = v_family) <= 1 then
      delete from public.families where id = v_family;
    else
      update public.families
        set created_by = (select user_id from public.family_members
                          where family_id = v_family and user_id <> v_uid limit 1)
        where id = v_family and created_by = v_uid;
      delete from public.family_members where user_id = v_uid;
    end if;
  end if;
  delete from auth.users where id = v_uid;
end $$;

revoke execute on function public.delete_my_account() from public, anon;
grant execute on function public.delete_my_account() to authenticated;
