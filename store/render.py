"""Mağaza görselleri: store/raw -> store/ios (1320x2868; App Store 6.3" alanı için sonra: sips -z 2622 1206), store/play (1080x1920)."""
import subprocess, pathlib, sys
from concurrent.futures import ThreadPoolExecutor
S = pathlib.Path(__file__).parent; TMP = pathlib.Path(sys.argv[1])
CH = '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome'
SHOTS = [('preg', 'Gebeliğiniz hafta hafta', 'Kalan gün, kontroller ve testler tek ekranda'),
         ('today', 'Günün tamamı bir bakışta', 'Beslenme, bez ve uyku kayıtları'),
         ('family', 'Anne ve baba birlikte', 'Kayıtlar iki telefonda da görünür'),
         ('vaccine', 'Aşı takvimi hep yanınızda', 'Sağlık Bakanlığı takvimine göre'),
         ('growth', 'Büyümesini eğride görün', 'WHO büyüme standartlarıyla')]
FONT = '<link href="https://fonts.googleapis.com/css2?family=Nunito:wght@700;900&display=block" rel="stylesheet">'
def shot(html, out, w, h):
    f = TMP / (out.parent.name + out.stem + '.html'); f.write_text(html)
    subprocess.run([CH, '--headless=new', '--disable-gpu', '--hide-scrollbars', '--allow-file-access-from-files',
        f'--user-data-dir={TMP}/chr-{out.parent.name}{out.stem}', '--force-device-scale-factor=1', '--virtual-time-budget=8000',
        f'--window-size={w},{h}', f'--screenshot={out}', f.as_uri()], capture_output=True, timeout=60, check=True)
    subprocess.run(['sips', '-s', 'format', 'jpeg', '-s', 'formatOptions', '92', str(out), '--out', str(out.with_suffix('.jpg'))], capture_output=True, check=True)
    out.unlink()
def frame(img, t, sub, w, h, ios):
    k = w / 1320; pw = (1080 if ios else 1010) * k; ph = pw * 2868 / 1320; cut = 0 if ios else ph * .06
    return f'''<meta charset=utf-8>{FONT}<style>*{{margin:0;box-sizing:border-box}}body{{width:{w}px;height:{h}px;overflow:hidden;font-family:Nunito;text-align:center;
background:linear-gradient(170deg,#FBE3DB,#FAF6F0 55%,#DDEDE8)}}h1{{font-weight:900;font-size:{92*k}px;line-height:1.12;color:#26222E;padding:{130*k}px {70*k}px 0}}
p{{font-weight:700;font-size:{48*k}px;color:#5B5566;margin-top:{22*k}px;padding:0 {60*k}px}}
.d{{width:{pw+28*k}px;margin:{70*k}px auto 0;border:{14*k}px solid #26222E;border-radius:{120*k if ios else 70*k}px;overflow:hidden;box-shadow:0 {30*k}px {80*k}px #26222e33;background:#FAF6F0}}
.d img{{display:block;width:100%;margin-top:-{cut}px}}</style><h1>{t}</h1><p>{sub}</p><div class=d><img src="{(S/'raw'/(img+'.png')).resolve().as_uri()}"></div>'''
jobs = []
for i, (img, t, sub) in enumerate(SHOTS, 1):
    jobs.append((frame(img, t, sub, 1320, 2868, True), S/'ios'/f'{i}_{img}.png', 1320, 2868))
    jobs.append((frame(img, t, sub, 1080, 1920, False), S/'play'/f'{i}_{img}.png', 1080, 1920))
logo = (S/'raw/logo.png').resolve().as_uri()
jobs.append((f'''<meta charset=utf-8>{FONT}<style>*{{margin:0}}body{{width:1024px;height:500px;display:flex;align-items:center;gap:56px;padding:0 80px;box-sizing:border-box;font-family:Nunito;background:linear-gradient(120deg,#FBE3DB,#FAF6F0 55%,#DDEDE8)}}img{{width:300px;border-radius:56px}}h1{{font-weight:900;font-size:58px;line-height:1.12;color:#26222E}}p{{font-weight:700;font-size:28px;color:#5B5566;margin-top:16px}}</style><img src="{logo}"><div><h1>Gebelikten itibaren birlikte</h1><p>Anne ve baba için bebek takibi</p></div>''', S/'play'/'kapak.png', 1024, 500))
with ThreadPoolExecutor(3) as ex: list(ex.map(lambda j: shot(*j), jobs))
