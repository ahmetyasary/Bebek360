-- Bu projede tablolar Data API'ye kendiliğinden açılmıyor: oturum açmış kullanıcıya
-- (authenticated) tablo izinleri açıkça verilir. Hangi satırı görebileceğini RLS belirler.
-- Oturumsuz (anon) rol hiçbir tabloya erişemez.

grant usage on schema public to authenticated;

-- Aile, üyelik, davet: yalnız okuma; yazmalar RPC fonksiyonlarıyla.
grant select on public.families, public.family_members, public.invites to authenticated;

-- Hata bildirimi: yalnız ekleme.
grant insert on public.feedback to authenticated;

-- Bebek ve kayıt tabloları.
grant select, insert, update, delete on
  public.babies,
  public.feedings, public.diapers, public.sleeps, public.growth, public.moments,
  public.kicks, public.contractions, public.mother_weights, public.bag_items,
  public.birth_plans, public.vaccine_doses, public.food_trials, public.food_allergies,
  public.health_logs
to authenticated;
