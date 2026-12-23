-- Güvenlik (RLS) ve hesap silme testi. Supabase > SQL Editor'da çalıştır.
-- Sahte kullanıcılarla dener; sondaki bilinçli "SONUC:" hatası her şeyi geri alır.
-- Sonuçta "HATA" geçmemeli.
do $$
declare
  u1 uuid := gen_random_uuid();  -- anne, kurucu
  u2 uuid := gen_random_uuid();  -- baba
  u3 uuid := gen_random_uuid();  -- yabancı
  fam uuid; code text; code2 text; baby uuid; feed uuid := gen_random_uuid();
  n int; r text; out text := '';
  procedure_ok boolean;
begin
  insert into auth.users (id, email, aud, role) values
    (u1, 'rls1@test.invalid', 'authenticated', 'authenticated'),
    (u2, 'rls2@test.invalid', 'authenticated', 'authenticated'),
    (u3, 'rls3@test.invalid', 'authenticated', 'authenticated');

  -- U1 aile kurar, kod üretir, bebek ekler
  perform set_config('request.jwt.claims', json_build_object('sub', u1, 'role', 'authenticated')::text, true);
  set local role authenticated;
  fam := public.create_family('anne', 'Ayşe');
  select i.code into code from public.ensure_invite() i;
  insert into public.babies (family_id, name) values (fam, 'Deneme') returning id into baby;
  select created_by_role into r from public.babies where id = baby;
  out := out || format('1 bebek rolü=%s (anne bekleniyor) | ', r);
  begin
    perform public.create_family('anne', 'X');
    out := out || '2 HATA ikinci aile kuruldu | ';
  exception when others then out := out || '2 ikinci aile engellendi | '; end;

  -- U3 yabancı: göremez, yazamaz
  perform set_config('request.jwt.claims', json_build_object('sub', u3, 'role', 'authenticated')::text, true);
  select count(*) into n from public.babies;           out := out || format('3 yabancı bebek=%s | ', n);
  select count(*) into n from public.families;         out := out || format('4 yabancı aile=%s | ', n);
  select count(*) into n from public.invites;          out := out || format('5 yabancı davet=%s | ', n);
  begin
    insert into public.feedings (baby_id, type, start_time) values (baby, 'bottle', now());
    out := out || '6 HATA yabancı kayıt ekledi | ';
  exception when others then out := out || '6 yabancı kayıt engellendi | '; end;
  begin
    insert into public.babies (family_id, name) values (fam, 'Sızma');
    out := out || '7 HATA yabancı bebek ekledi | ';
  exception when others then out := out || '7 yabancı bebek engellendi | '; end;
  update public.babies set name = 'Değişti' where id = baby;
  get diagnostics n = row_count;                        out := out || format('8 yabancı güncelleme satır=%s | ', n);
  begin
    perform public.ensure_invite();
    out := out || '9 HATA ailesiz kod üretti | ';
  exception when others then out := out || '9 ailesiz kod engellendi | '; end;

  -- U2 katılır
  perform set_config('request.jwt.claims', json_build_object('sub', u2, 'role', 'authenticated')::text, true);
  begin
    perform public.join_family('ZZZZZZ', 'baba', 'Ali');
    out := out || '10 HATA yanlış kodla katıldı | ';
  exception when others then out := out || '10 yanlış kod reddedildi | '; end;
  perform public.join_family(lower(code), 'baba', 'Ali');
  select count(*) into n from public.babies;           out := out || format('11 baba bebek=%s | ', n);
  select count(*) into n from public.invites;          out := out || format('12 kullanılan kod silindi, davet=%s | ', n);
  insert into public.feedings (id, baby_id, type, start_time, created_by) values (feed, baby, 'bottle', now(), u1);
  select created_by::text || '/' || created_by_role into r from public.feedings where id = feed;
  out := out || format('13 kayıt sahibi baba mı=%s | ', r = u2::text || '/baba');
  update public.feedings set created_by = u1, created_by_role = 'anne', note = 'not' where id = feed;
  select created_by_role || '/' || coalesce(note, '') || '/' || (updated_at is not null) into r from public.feedings where id = feed;
  out := out || format('14 güncellemede sahip korunur=%s | ', r);

  -- Aile dolu: U1 yeni kod, U3 katılamaz
  perform set_config('request.jwt.claims', json_build_object('sub', u1, 'role', 'authenticated')::text, true);
  select i.code into code2 from public.ensure_invite() i;
  perform set_config('request.jwt.claims', json_build_object('sub', u3, 'role', 'authenticated')::text, true);
  begin
    perform public.join_family(code2, 'baba', 'Veli');
    out := out || '15 HATA dolu aileye katıldı | ';
  exception when others then out := out || '15 dolu aile: ' || sqlerrm || ' | '; end;
  -- hata bildirimi
  insert into public.feedback (kind, text) values ('bug', 'Deneme bildirimi metni');
  begin
    select count(*) into n from public.feedback;
    out := out || case when n = 0 then '16 bildirim okunamaz | ' else '16 HATA bildirim okundu | ' end;
  exception when insufficient_privilege then out := out || '16 bildirim okunamaz | '; end;
  begin
    insert into public.feedback (kind, text, created_by) values ('bug', 'Başkası adına bildirim', u1);
    out := out || '17 HATA başkası adına bildirim | ';
  exception when others then out := out || '17 başkası adına bildirim engellendi | '; end;

  -- Çıkarma
  perform set_config('request.jwt.claims', json_build_object('sub', u2, 'role', 'authenticated')::text, true);
  begin
    perform public.remove_member(u1);
    out := out || '18 HATA kurucu çıkarıldı | ';
  exception when others then out := out || '18 kurucu çıkarılamaz | '; end;
  perform public.remove_member(u2);
  select count(*) into n from public.babies;           out := out || format('19 ayrılan bebek=%s | ', n);

  perform set_config('request.jwt.claims', json_build_object('sub', u1, 'role', 'authenticated')::text, true);
  select count(*) into n from public.invites;          out := out || format('20 ayrılınca davet=%s | ', n);
  select count(*) into n from public.feedings;         out := out || format('21 babanın kaydı ailede kalır=%s | ', n);
  delete from public.babies where id = baby;
  reset role;
  select count(*) into n from public.feedings where baby_id = baby;
  out := out || format('22 bebek silinince kayıt=%s | ', n);

  -- Hesap silme: eş varken kayıtlar kalır, silinenin kimliği boşalır
  set local role authenticated;
  insert into public.babies (family_id, name) values (fam, 'Deneme 2') returning id into baby;
  insert into public.feedings (id, baby_id, type, start_time) values (feed, baby, 'bottle', now());
  select i.code into code from public.ensure_invite() i;
  perform set_config('request.jwt.claims', json_build_object('sub', u2, 'role', 'authenticated')::text, true);
  perform public.join_family(code, 'baba', 'Ali');
  perform set_config('request.jwt.claims', json_build_object('sub', u1, 'role', 'authenticated')::text, true);
  perform public.delete_my_account();
  reset role;
  select count(*) into n from auth.users where id = u1;
  out := out || format('23 silinen hesap=%s (0) | ', n);
  select count(*) into n from public.feedings where id = feed and created_by is null and created_by_role = 'anne';
  out := out || format('24 kayıt kaldı, kimlik boş=%s (1) | ', n);
  select count(*) into n from public.families where id = fam and created_by = u2;
  out := out || format('25 aile eşe geçti=%s (1) | ', n);

  -- Son üye de silinince aile ve kayıtlar gider
  perform set_config('request.jwt.claims', json_build_object('sub', u2, 'role', 'authenticated')::text, true);
  set local role authenticated;
  perform public.delete_my_account();
  reset role;
  select (select count(*) from public.families where id = fam)
       + (select count(*) from public.babies where id = baby)
       + (select count(*) from public.feedings where id = feed) into n;
  out := out || format('26 aile+bebek+kayıt=%s (0)', n);

  raise exception 'SONUC: %', out;   -- her şeyi geri alır
end $$;
