"""Ekran görüntüleri için örnek veri sunucusu (yalnız bu bilgisayar)."""
import base64, json, sys, uuid
from datetime import datetime, timedelta, timezone
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import urlparse

MODE = sys.argv[1] if len(sys.argv) > 1 else 'bebek'
U1, U2, FAM, BABY = (str(uuid.UUID(int=i)) for i in (1, 2, 3, 4))
NOW = datetime.now(timezone.utc)
T = lambda **k: (NOW - timedelta(**k)).isoformat()
AT = lambda d, h, m=0: ((NOW.astimezone() - timedelta(days=d)).replace(
    hour=h, minute=m, second=0, microsecond=0)).astimezone(timezone.utc).isoformat()

def rec(role='anne', **k):
    return dict(id=str(uuid.uuid4()), baby_id=BABY, created_by=U1 if role == 'anne' else U2,
                created_by_role=role, created_at=T(), updated_at=None, **k)

born = MODE == 'bebek'
baby = dict(id=BABY, family_id=FAM, name='Defne', gender='girl', photo_path=None,
            status='born' if born else 'expected', birth=None,
            last_period_date=None if born else T(days=7 * 28 + 3),
            due_date=T(days=205) if born else T(days=7 * 28 + 3 - 280),
            birth_date=T(days=205) if born else None,
            created_by=U1, created_by_role='anne', created_at=T(days=300), updated_at=None)

DB = {k: [] for k in ('feedings diapers sleeps growth moments kicks contractions mother_weights '
                      'bag_items birth_plans vaccine_doses food_trials food_allergies health_logs').split()}
DB['babies'] = [baby]
DB['families'] = [dict(id=FAM, created_by=U1, created_at=T(days=300))]
DB['family_members'] = [
    dict(family_id=FAM, user_id=U1, role='anne', display_name='Elif', joined_at=T(days=300)),
    dict(family_id=FAM, user_id=U2, role='baba', display_name='Mert', joined_at=T(days=299))]

if born:
    for d in range(0, 14):
        for i, h in enumerate((2, 6, 9, 12, 15, 18, 21)):
            s = datetime.fromisoformat(AT(d, h, (d * 7 + i * 11) % 50))
            if s > NOW - timedelta(minutes=20): continue
            role = 'baba' if i in (1, 4) else 'anne'
            if i in (1, 4):
                DB['feedings'].append(rec(role, type='bottle', start_time=s.isoformat(), end_time=s.isoformat(),
                                          amount=120 + 10 * ((d + i) % 4), note=None, segments=[]))
            else:
                m = s + timedelta(minutes=8 + (d + i) % 4); e = m + timedelta(minutes=6 + i % 3)
                DB['feedings'].append(rec(role, type='breast', start_time=s.isoformat(), end_time=e.isoformat(),
                    amount=None, note=None, segments=[
                        dict(side='sol', start=s.isoformat(), end=m.isoformat()),
                        dict(side='sag', start=m.isoformat(), end=e.isoformat())]))
        for i, h in enumerate((1, 7, 10, 14, 17, 20)):
            t = AT(d, h, (d * 5 + i * 9) % 55)
            if t < T(minutes=5): DB['diapers'].append(rec('baba' if i % 2 else 'anne', type=('wet', 'dirty', 'both')[(i + d) % 3], time=t, note=None))
        for h, mins in ((3, 170), (10, 60 + d * 3), (13, 95), (16, 40)):
            s = datetime.fromisoformat(AT(d, h, 30)); e = s + timedelta(minutes=mins)
            if e < NOW: DB['sleeps'].append(rec('anne', start_time=s.isoformat(), end_time=e.isoformat(), note=None))
    live = NOW - timedelta(minutes=7, seconds=20)
    DB['feedings'].append(rec('anne', type='breast', start_time=live.isoformat(), end_time=None, amount=None, note=None,
        segments=[dict(side='sol', start=live.isoformat(), end=None)]))
    for days, w, h, c in ((205, 3.2, 49, 34), (175, 4.1, 53, 36.3), (145, 5.0, 56.6, 38), (113, 5.8, 59.6, 39.4),
                          (83, 6.4, 62, 40.5), (53, 6.8, 64, 41.4), (22, 7.2, 65.6, 42)):
        DB['growth'].append(rec(date=T(days=days), weight=w, height=h, head_circumference=c, at_birth=days == 205))
    for dose, days in (('hepb-1', 205), ('bcg-1', 143), ('kpa-1', 143), ('dabt6-1', 143), ('kpa-2', 82), ('dabt6-2', 82), ('dabt6-3', 20), ('opa-1', 20)):
        r = rec(dose_id=dose, done_date=T(days=days), note=None, reactions=[]); DB['vaccine_doses'].append(r)
    for food, key, d in (('Elma', 'elma', 1), ('Elma', 'elma', 2), ('Yoğurt', 'yogurt', 4), ('Yoğurt', 'yogurt', 5), ('Kabak', 'kabak', 8), ('Havuç', 'havuc', 11)):
        DB['food_trials'].append(rec('baba' if d % 2 else 'anne', food=food, food_key=key, time=AT(d, 11), stool=[], skin=[], mood=None, note=None))
else:
    for d in (1, 2, 4):
        s = datetime.fromisoformat(AT(d, 20, 10)); ks = [(s + timedelta(minutes=3 * i)).isoformat() for i in range(10)]
        DB['kicks'].append(rec(started_at=ks[0], ended_at=ks[-1], count=10, kicks=ks))
    for days, kg, b in ((205, 61.0, True), (120, 63.2, False), (60, 66.1, False), (7, 69.0, False)):
        DB['mother_weights'].append(rec(date=T(days=days), kg=kg, before_pregnancy=b))
    for i, (t, c, k) in enumerate((('Kimlik ve sağlık belgeleri', 'belgeler', 1), ('Gebelik takip dosyası', 'belgeler', 1), ('Gecelik', 'anne', 1),
            ('Terlik', 'anne', 0), ('Bebek battaniyesi', 'bebek', 1), ('Yenidoğan bezi', 'bebek', 1), ('Şarj aleti', 'refakatci', 0))):
        DB['bag_items'].append(rec('baba' if i % 2 else 'anne', title=t, category=c, checked=bool(k), sort_order=i, checked_by_role=('baba' if i % 2 else 'anne') if k else None))

b64 = lambda o: base64.urlsafe_b64encode(json.dumps(o).encode()).decode().rstrip('=')
exp = int(NOW.timestamp()) + 86400
USER = dict(id=U1, aud='authenticated', role='authenticated', email='demo@example.invalid', app_metadata={}, user_metadata={}, created_at=T(days=300))
SESSION = dict(access_token=f"{b64({'alg': 'none'})}.{b64({'sub': U1, 'exp': exp, 'role': 'authenticated'})}.x",
               token_type='bearer', expires_in=86400, expires_at=exp, refresh_token='demo', user=USER)

class H(BaseHTTPRequestHandler):
    def send(self, body, code=200):
        b = json.dumps(body).encode()
        self.send_response(code); self.send_header('Content-Type', 'application/json')
        self.send_header('Content-Length', str(len(b))); self.end_headers(); self.wfile.write(b)

    def handle_any(self):
        n = int(self.headers.get('Content-Length') or 0); self.rfile.read(n)
        p = urlparse(self.path).path
        if p.startswith('/auth/v1/token'): return self.send(SESSION)
        if p.startswith('/auth/v1/user'): return self.send(USER)
        if p.startswith('/rest/v1/rpc/'): return self.send([dict(code='K7M4PX', expires_at=(NOW + timedelta(days=7)).isoformat())])
        if p.startswith('/rest/v1/') and self.command == 'GET':
            t = p.rsplit('/', 1)[1]; rows = DB.get(t, [])
            for k in ('start_time', 'time'):
                if rows and k in rows[0]: rows = sorted(rows, key=lambda r: r[k], reverse=True)
            if 'user_id=eq' in self.path: rows = rows[:1]
            return self.send(rows[0] if 'vnd.pgrst.object' in (self.headers.get('Accept') or '') else rows)
        self.send([], 200 if p.startswith('/rest') else 404)

    do_GET = do_POST = do_PATCH = do_DELETE = handle_any
    def log_message(self, *a): pass

print('mod:', MODE, flush=True)
ThreadingHTTPServer(('127.0.0.1', 8765), H).serve_forever()
