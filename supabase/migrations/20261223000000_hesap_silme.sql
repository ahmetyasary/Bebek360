-- Hesap silinince auth.users -> created_by "on delete set null" çalışır, ama
-- stamp_update eski değeri geri yazıyordu: silinen kullanıcının kimliği
-- kayıtlarda kalıyordu. Yabancı anahtarın kendi güncellemesi iç içe
-- tetikleyici olarak gelir (derinlik > 1); yalnız orada boşaltmaya izin ver.
-- İstemciden gelen doğrudan güncelleme (derinlik 1) sahibi yine değiştiremez.
create or replace function public.stamp_update()
returns trigger language plpgsql as $$
begin
  if not (new.created_by is null and pg_trigger_depth() > 1) then
    new.created_by := old.created_by;
  end if;
  new.created_by_role := old.created_by_role;
  new.created_at := old.created_at;
  new.updated_at := now();
  if tg_table_name = 'babies' then
    new.family_id := old.family_id;
  else
    new.baby_id := old.baby_id;
  end if;
  return new;
end $$;
