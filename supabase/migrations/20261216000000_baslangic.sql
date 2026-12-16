-- Bebek360 başlangıç şeması (Firebase'den geçiş; plan: docs/supabase-gecis.md)
--
-- Model: bir kullanıcı en fazla bir aileye üyedir; aile en fazla iki üyelidir (Anne, Baba).
-- Bebekler aileye, tüm kayıtlar bebeğe bağlıdır. Bebek silinince kayıtları da silinir.
-- Her kayıtta kimin girdiği (created_by) ve rolü (created_by_role) sunucuda yazılır.

-- ---------------------------------------------------------------------------
-- Aile
-- ---------------------------------------------------------------------------

create table public.families (
  id          uuid primary key default gen_random_uuid(),
  created_by  uuid references auth.users (id) on delete set null,
  created_at  timestamptz not null default now()
);

create table public.family_members (
  family_id     uuid not null references public.families (id) on delete cascade,
  user_id       uuid not null unique references auth.users (id) on delete cascade,
  role          text not null check (role in ('anne', 'baba')),
  display_name  text not null check (char_length(display_name) between 1 and 60),
  joined_at     timestamptz not null default now(),
  primary key (family_id, user_id)
);

-- Ailenin tek geçerli davet kodu. Karakterler: karışmayan harf/rakamlar (InviteCode.alphabet).
create table public.invites (
  code        text primary key check (code ~ '^[ABCDEFGHJKMNPQRSTUVWXYZ2345679]{6}$'),
  family_id   uuid not null unique references public.families (id) on delete cascade,
  created_by  uuid references auth.users (id) on delete set null,
  created_at  timestamptz not null default now(),
  expires_at  timestamptz not null
);

-- ---------------------------------------------------------------------------
-- Bebek
-- ---------------------------------------------------------------------------

create table public.babies (
  id                uuid primary key default gen_random_uuid(),
  family_id         uuid not null references public.families (id) on delete cascade,
  name              text not null default '' check (char_length(name) <= 60),
  gender            text not null default 'unknown' check (gender in ('unknown', 'girl', 'boy')),
  status            text not null default 'expected' check (status in ('expected', 'born')),
  last_period_date  timestamptz,
  due_date          timestamptz,
  birth_date        timestamptz,
  birth             jsonb,          -- BirthInfo: doğum şekli, yer, ilk ölçümler
  photo_path        text,           -- Storage: photos/{family_id}/{baby_id}/...
  created_by        uuid references auth.users (id) on delete set null,
  created_by_role   text check (created_by_role in ('anne', 'baba')),
  created_at        timestamptz not null default now(),
  updated_at        timestamptz
);
create index on public.babies (family_id);

-- ---------------------------------------------------------------------------
-- Kayıt tabloları: hepsi aynı ortak sütunlarla başlar.
-- id istemcide üretilir (çevrimdışı kuyruk aynı kaydı iki kez yazmasın diye).
-- ---------------------------------------------------------------------------

create table public.feedings (
  id uuid primary key default gen_random_uuid(),
  baby_id uuid not null references public.babies (id) on delete cascade,
  created_by uuid references auth.users (id) on delete set null,
  created_by_role text check (created_by_role in ('anne', 'baba')),
  created_at timestamptz not null default now(),
  updated_at timestamptz,
  type        text not null check (type in ('breast', 'bottle', 'food')),
  start_time  timestamptz not null,
  end_time    timestamptz,
  amount      numeric,
  note        text,
  segments    jsonb not null default '[]'   -- [{side: sol|sag, start, end}]
);

create table public.diapers (
  id uuid primary key default gen_random_uuid(),
  baby_id uuid not null references public.babies (id) on delete cascade,
  created_by uuid references auth.users (id) on delete set null,
  created_by_role text check (created_by_role in ('anne', 'baba')),
  created_at timestamptz not null default now(),
  updated_at timestamptz,
  type  text not null check (type in ('wet', 'dirty', 'both')),
  time  timestamptz not null,
  note  text
);

create table public.sleeps (
  id uuid primary key default gen_random_uuid(),
  baby_id uuid not null references public.babies (id) on delete cascade,
  created_by uuid references auth.users (id) on delete set null,
  created_by_role text check (created_by_role in ('anne', 'baba')),
  created_at timestamptz not null default now(),
  updated_at timestamptz,
  start_time  timestamptz not null,
  end_time    timestamptz,
  note        text
);

create table public.growth (
  id uuid primary key default gen_random_uuid(),
  baby_id uuid not null references public.babies (id) on delete cascade,
  created_by uuid references auth.users (id) on delete set null,
  created_by_role text check (created_by_role in ('anne', 'baba')),
  created_at timestamptz not null default now(),
  updated_at timestamptz,
  date                timestamptz not null,
  weight              numeric,   -- kg
  height              numeric,   -- cm
  head_circumference  numeric    -- cm
);

create table public.moments (
  id uuid primary key default gen_random_uuid(),
  baby_id uuid not null references public.babies (id) on delete cascade,
  created_by uuid references auth.users (id) on delete set null,
  created_by_role text check (created_by_role in ('anne', 'baba')),
  created_at timestamptz not null default now(),
  updated_at timestamptz,
  time        timestamptz not null,
  photo_path  text,
  note        text
);

create table public.kicks (
  id uuid primary key default gen_random_uuid(),
  baby_id uuid not null references public.babies (id) on delete cascade,
  created_by uuid references auth.users (id) on delete set null,
  created_by_role text check (created_by_role in ('anne', 'baba')),
  created_at timestamptz not null default now(),
  updated_at timestamptz,
  started_at  timestamptz not null,
  ended_at    timestamptz not null,
  count       int not null check (count between 0 and 100),
  kicks       timestamptz[] not null default '{}'
);

-- Kasılma oturumu: her dokunuşta güncellenir, eş canlı görür.
create table public.contractions (
  id uuid primary key default gen_random_uuid(),
  baby_id uuid not null references public.babies (id) on delete cascade,
  created_by uuid references auth.users (id) on delete set null,
  created_by_role text check (created_by_role in ('anne', 'baba')),
  created_at timestamptz not null default now(),
  updated_at timestamptz,
  started_at    timestamptz not null,
  ended_at      timestamptz,
  contractions  jsonb not null default '[]'   -- [{start, end}]
);

create table public.mother_weights (
  id uuid primary key default gen_random_uuid(),
  baby_id uuid not null references public.babies (id) on delete cascade,
  created_by uuid references auth.users (id) on delete set null,
  created_by_role text check (created_by_role in ('anne', 'baba')),
  created_at timestamptz not null default now(),
  updated_at timestamptz,
  date              timestamptz not null,
  kg                numeric not null check (kg between 30 and 250),
  before_pregnancy  boolean not null default false
);

create table public.bag_items (
  id uuid primary key default gen_random_uuid(),
  baby_id uuid not null references public.babies (id) on delete cascade,
  created_by uuid references auth.users (id) on delete set null,
  created_by_role text check (created_by_role in ('anne', 'baba')),
  created_at timestamptz not null default now(),
  updated_at timestamptz,
  title       text not null check (char_length(title) between 1 and 120),
  category    text not null,
  checked     boolean not null default false,
  sort_order  int not null default 0
);

-- Bebek başına tek doğum planı.
create table public.birth_plans (
  baby_id uuid primary key references public.babies (id) on delete cascade,
  created_by uuid references auth.users (id) on delete set null,
  created_by_role text check (created_by_role in ('anne', 'baba')),
  created_at timestamptz not null default now(),
  updated_at timestamptz,
  hospital           text not null default '',
  companion          text not null default '',
  skin_to_skin       boolean not null default false,
  breastfeed_early   boolean not null default false,
  partner_cuts_cord  boolean not null default false,
  notes              text not null default ''
);

-- Yapılan aşı dozları; dose_id takvimdeki doz kimliği (models/vaccine_schedule.dart).
create table public.vaccine_doses (
  baby_id uuid not null references public.babies (id) on delete cascade,
  dose_id text not null,
  created_by uuid references auth.users (id) on delete set null,
  created_by_role text check (created_by_role in ('anne', 'baba')),
  created_at timestamptz not null default now(),
  updated_at timestamptz,
  done_date  timestamptz not null,
  note       text,
  reactions  text[] not null default '{}',
  primary key (baby_id, dose_id)
);

create table public.food_trials (
  id uuid primary key default gen_random_uuid(),
  baby_id uuid not null references public.babies (id) on delete cascade,
  created_by uuid references auth.users (id) on delete set null,
  created_by_role text check (created_by_role in ('anne', 'baba')),
  created_at timestamptz not null default now(),
  updated_at timestamptz,
  food      text not null check (char_length(food) between 1 and 60),
  food_key  text not null,
  time      timestamptz not null,
  stool     text[] not null default '{}',
  skin      text[] not null default '{}',
  mood      text,
  note      text
);

create table public.food_allergies (
  baby_id uuid not null references public.babies (id) on delete cascade,
  food_key text not null,
  created_by uuid references auth.users (id) on delete set null,
  created_by_role text check (created_by_role in ('anne', 'baba')),
  created_at timestamptz not null default now(),
  updated_at timestamptz,
  food text not null,
  primary key (baby_id, food_key)
);

create table public.health_logs (
  id uuid primary key default gen_random_uuid(),
  baby_id uuid not null references public.babies (id) on delete cascade,
  created_by uuid references auth.users (id) on delete set null,
  created_by_role text check (created_by_role in ('anne', 'baba')),
  created_at timestamptz not null default now(),
  updated_at timestamptz,
  kind      text not null check (kind in ('fever', 'medicine', 'doctor')),
  time      timestamptz not null,
  temp      numeric,
  site      text,
  medicine  text,
  dose      text,
  doctor    text,
  reason    text,
  note      text
);

-- Sorgularda kullanılan zaman sütunlarına indeks.
create index on public.feedings (baby_id, start_time desc);
create index on public.diapers (baby_id, time desc);
create index on public.sleeps (baby_id, start_time desc);
create index on public.growth (baby_id, date);
create index on public.moments (baby_id, time desc);
create index on public.kicks (baby_id, started_at desc);
create index on public.contractions (baby_id, started_at desc);
create index on public.mother_weights (baby_id, date);
create index on public.bag_items (baby_id);
create index on public.food_trials (baby_id, time desc);
create index on public.health_logs (baby_id, time desc);

-- ---------------------------------------------------------------------------
-- Hata bildirimi: yalnız eklenir, uygulamadan kimse okuyamaz (panelden bakılır).
-- ---------------------------------------------------------------------------

create table public.feedback (
  id           uuid primary key default gen_random_uuid(),
  created_by   uuid default auth.uid() references auth.users (id) on delete set null,
  family_id    uuid,
  kind         text not null check (kind in ('bug', 'idea')),
  text         text not null check (char_length(text) between 10 and 2000),
  app_version  text check (char_length(app_version) <= 40),
  device       text check (char_length(device) <= 200),
  created_at   timestamptz not null default now()
);

-- ---------------------------------------------------------------------------
-- Yardımcı fonksiyonlar (RLS içinde kullanılır; security definer: RLS döngüsü olmasın)
-- ---------------------------------------------------------------------------

create function public.my_family_id()
returns uuid language sql stable security definer set search_path = '' as $$
  select family_id from public.family_members where user_id = auth.uid()
$$;

create function public.can_access_baby(p_baby uuid)
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (
    select 1
    from public.babies b
    join public.family_members m on m.family_id = b.family_id
    where b.id = p_baby and m.user_id = auth.uid()
  )
$$;

-- Ekleyen kişi ve rolü sunucuda yazılır; güncellemede değişmez.
create function public.stamp_insert()
returns trigger language plpgsql security definer set search_path = '' as $$
declare
  v_family uuid;
begin
  if auth.uid() is not null then
    new.created_by := auth.uid();
    if tg_table_name = 'babies' then
      v_family := new.family_id;
    else
      select family_id into v_family from public.babies where id = new.baby_id;
    end if;
    select role into new.created_by_role
    from public.family_members
    where user_id = auth.uid() and family_id = v_family;
  end if;
  new.created_at := now();
  new.updated_at := null;
  return new;
end $$;

create function public.stamp_update()
returns trigger language plpgsql as $$
begin
  new.created_by := old.created_by;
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

-- ---------------------------------------------------------------------------
-- Satır güvenliği (RLS)
-- ---------------------------------------------------------------------------

alter table public.families enable row level security;
alter table public.family_members enable row level security;
alter table public.invites enable row level security;
alter table public.feedback enable row level security;

create policy "üye kendi ailesini okur" on public.families
  for select to authenticated using (id = public.my_family_id());
create policy "üye aile üyelerini okur" on public.family_members
  for select to authenticated using (family_id = public.my_family_id());
create policy "üye davet kodunu okur" on public.invites
  for select to authenticated using (family_id = public.my_family_id());
create policy "kullanıcı bildirim ekler" on public.feedback
  for insert to authenticated with check (
    created_by = auth.uid()
    and (family_id is null or family_id = public.my_family_id())
  );
-- Aile, üyelik ve davet yazmaları yalnız aşağıdaki RPC'lerle yapılır.

alter table public.babies enable row level security;
create policy "aile bebeği okur" on public.babies
  for select to authenticated using (family_id = public.my_family_id());
create policy "aile bebek ekler" on public.babies
  for insert to authenticated with check (family_id = public.my_family_id());
create policy "aile bebeği günceller" on public.babies
  for update to authenticated using (family_id = public.my_family_id())
  with check (family_id = public.my_family_id());
create policy "aile bebeği siler" on public.babies
  for delete to authenticated using (family_id = public.my_family_id());
create trigger stamp_insert before insert on public.babies
  for each row execute function public.stamp_insert();
create trigger stamp_update before update on public.babies
  for each row execute function public.stamp_update();

do $$
declare
  t text;
begin
  foreach t in array array[
    'feedings', 'diapers', 'sleeps', 'growth', 'moments', 'kicks', 'contractions',
    'mother_weights', 'bag_items', 'birth_plans', 'vaccine_doses', 'food_trials',
    'food_allergies', 'health_logs'
  ] loop
    execute format('alter table public.%I enable row level security', t);
    execute format(
      'create policy "aile okur" on public.%I for select to authenticated
         using (public.can_access_baby(baby_id))', t);
    execute format(
      'create policy "aile ekler" on public.%I for insert to authenticated
         with check (public.can_access_baby(baby_id))', t);
    execute format(
      'create policy "aile günceller" on public.%I for update to authenticated
         using (public.can_access_baby(baby_id))
         with check (public.can_access_baby(baby_id))', t);
    execute format(
      'create policy "aile siler" on public.%I for delete to authenticated
         using (public.can_access_baby(baby_id))', t);
    execute format(
      'create trigger stamp_insert before insert on public.%I
         for each row execute function public.stamp_insert()', t);
    execute format(
      'create trigger stamp_update before update on public.%I
         for each row execute function public.stamp_update()', t);
  end loop;
end $$;

-- ---------------------------------------------------------------------------
-- Aile işlemleri (RPC)
-- ---------------------------------------------------------------------------

create function public.create_family(p_role text, p_display_name text)
returns uuid language plpgsql security definer set search_path = '' as $$
declare
  v_uid uuid := auth.uid();
  v_family uuid;
begin
  if v_uid is null then raise exception 'Oturum bulunamadı'; end if;
  if exists (select 1 from public.family_members where user_id = v_uid) then
    raise exception 'Zaten bir aileye üyesin';
  end if;
  insert into public.families (created_by) values (v_uid) returning id into v_family;
  insert into public.family_members (family_id, user_id, role, display_name)
  values (v_family, v_uid, p_role, btrim(p_display_name));
  return v_family;
end $$;

-- Geçerli kodu döndürür; yoksa, süresi dolduysa ya da p_force ise yenisini üretir (7 gün).
create function public.ensure_invite(p_force boolean default false)
returns table (code text, expires_at timestamptz)
language plpgsql security definer set search_path = '' as $$
declare
  v_family uuid := public.my_family_id();
  v_alphabet constant text := 'ABCDEFGHJKMNPQRSTUVWXYZ2345679';
  v_code text;
  v_exp timestamptz := now() + interval '7 days';
begin
  if v_family is null then raise exception 'Önce bir aile kurulmalı'; end if;
  if not p_force then
    return query select i.code, i.expires_at from public.invites i
      where i.family_id = v_family and i.expires_at > now();
    if found then return; end if;
  end if;
  delete from public.invites i where i.family_id = v_family;
  for attempt in 1..10 loop
    v_code := '';
    for k in 1..6 loop
      v_code := v_code || substr(v_alphabet, 1 + floor(random() * length(v_alphabet))::int, 1);
    end loop;
    begin
      insert into public.invites (code, family_id, created_by, expires_at)
      values (v_code, v_family, auth.uid(), v_exp);
      return query select v_code, v_exp;
      return;
    exception when unique_violation then
      -- kod başka ailede kullanılıyor: yeniden dene
    end;
  end loop;
  raise exception 'Kod üretilemedi, tekrar deneyin';
end $$;

-- Davet koduyla katılır; kod kullanılınca silinir. Aile en fazla iki kişidir.
create function public.join_family(p_code text, p_role text, p_display_name text)
returns uuid language plpgsql security definer set search_path = '' as $$
declare
  v_uid uuid := auth.uid();
  v_inv public.invites;
begin
  if v_uid is null then raise exception 'Oturum bulunamadı'; end if;
  if exists (select 1 from public.family_members where user_id = v_uid) then
    raise exception 'Zaten bir aileye üyesin';
  end if;
  select * into v_inv from public.invites
    where code = upper(regexp_replace(p_code, '[^A-Za-z0-9]', '', 'g'))
    for update;
  if not found then raise exception 'Bu kod bulunamadı'; end if;
  if v_inv.expires_at <= now() then
    raise exception 'Bu kodun süresi dolmuş, eşinden yeni kod iste';
  end if;
  if (select count(*) from public.family_members where family_id = v_inv.family_id) >= 2 then
    raise exception 'Bu aile dolu';
  end if;
  insert into public.family_members (family_id, user_id, role, display_name)
  values (v_inv.family_id, v_uid, p_role, btrim(p_display_name));
  delete from public.invites where code = v_inv.code;
  return v_inv.family_id;
end $$;

-- Kurucu diğer üyeyi çıkarır ya da üye kendisi ayrılır; kurucu çıkarılamaz.
-- Aktif davet kodu da silinir. Kayıtlar aileye kalır.
create function public.remove_member(p_user uuid)
returns void language plpgsql security definer set search_path = '' as $$
declare
  v_uid uuid := auth.uid();
  v_family uuid := public.my_family_id();
  v_creator uuid;
begin
  if v_family is null then raise exception 'Aile bulunamadı'; end if;
  select created_by into v_creator from public.families where id = v_family;
  if p_user = v_creator then raise exception 'Aileyi kuran kişi çıkarılamaz'; end if;
  if v_uid <> p_user and v_uid is distinct from v_creator then
    raise exception 'Bu üyeyi yalnızca aileyi kuran kişi çıkarabilir';
  end if;
  delete from public.family_members where family_id = v_family and user_id = p_user;
  if not found then raise exception 'Üye bulunamadı'; end if;
  delete from public.invites where family_id = v_family;
end $$;

revoke execute on function
  public.create_family(text, text), public.ensure_invite(boolean),
  public.join_family(text, text, text), public.remove_member(uuid),
  public.my_family_id(), public.can_access_baby(uuid)
from public, anon;
grant execute on function
  public.create_family(text, text), public.ensure_invite(boolean),
  public.join_family(text, text, text), public.remove_member(uuid),
  public.my_family_id(), public.can_access_baby(uuid)
to authenticated;

-- ---------------------------------------------------------------------------
-- Canlı akış: eşin girdiği kayıt anında görünsün.
-- ---------------------------------------------------------------------------

alter publication supabase_realtime add table
  public.families, public.family_members, public.babies,
  public.feedings, public.diapers, public.sleeps, public.growth, public.moments,
  public.kicks, public.contractions, public.mother_weights, public.bag_items,
  public.birth_plans, public.vaccine_doses, public.food_trials, public.food_allergies,
  public.health_logs;

-- ---------------------------------------------------------------------------
-- Fotoğraflar: özel kova; yol {family_id}/{baby_id}/{dosya}. Yalnız aile üyeleri.
-- ---------------------------------------------------------------------------

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('photos', 'photos', false, 5242880, array['image/jpeg', 'image/png', 'image/heic', 'image/webp'])
on conflict (id) do nothing;

create policy "aile fotoğrafı okur" on storage.objects
  for select to authenticated
  using (bucket_id = 'photos' and (storage.foldername(name))[1] = public.my_family_id()::text);
create policy "aile fotoğraf yükler" on storage.objects
  for insert to authenticated
  with check (bucket_id = 'photos' and (storage.foldername(name))[1] = public.my_family_id()::text);
create policy "aile fotoğrafı siler" on storage.objects
  for delete to authenticated
  using (bucket_id = 'photos' and (storage.foldername(name))[1] = public.my_family_id()::text);
