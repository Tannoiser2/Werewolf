# Prepara le carte dei ruoli dal modulo TTS (One Night Ultimate Werewolf + Daybreak HD):
# cancella il nome inglese in alto (inpainting) e scrive il nome italiano con un carattere simile.
# Uso: python3 tools/prepara_carte.py <cartella Mods/Images del modulo>
import sys, os, json
import numpy as np, cv2
from PIL import Image, ImageDraw, ImageFont

SRC = sys.argv[1] if len(sys.argv) > 1 else '/tmp/onuw/Mods/Images'
QUI = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(QUI, '..', 'assets', 'carte')
os.makedirs(OUT, exist_ok=True)
os.makedirs(os.path.join(QUI, '..', 'assets', 'artefatti'), exist_ok=True)
NOMI = {r['id']: r['nome'] for r in json.load(open(os.path.join(QUI, '..', 'data', 'ruoli.json')))['ruoli']}
# immagine del modulo -> carta (il nome del file è l'indirizzo imgur)
CARTE = {
 '0VYBRtD': 'robber', 'BrSqoRQ': 'villager', 'HX2ZOWq': 'werewolf', 'JgNyync': 'doppelganger', 'KfESyxe': 'drunk',
 'L12F40r': 'tanner_2', 'TfkAs4X': 'minion', 'g0UNyHb': 'mason', 'jjePexj': 'insomniac', 'lXcpmP9': 'tanner',
 'mNNBKwB': 'seer', 'nEJYPUO': 'hunter', 'w1gfdub': 'werewolf_2', 'yjQutHj': 'troublemaker', 'zlENheW': 'werewolf_3',
 '0VqtHet': 'dream_wolf', '2IyVwmc': 'alpha_wolf', 'Bz2MBJQ': 'cursed', 'Ch9lEi0': 'curator', 'JMOSkNw': 'aura_seer',
 'K6nhDG8': 'sentinel', 'KKV84xa': 'revealer', 'TnkpTSO': 'apprentice_seer', 'eE5pUBt': 'witch',
 'hvA1zaL': 'paranormal_investigator', 'pgFznQq': 'mystic_wolf', 'q16WBrf': 'village_idiot', 'qbaV7mI': 'bodyguard',
 'qjvikWh': 'prince',
}
ARTEFATTI = {'4sDZzhJ': 'mask', 'DsWTl9a': 'cloak', 'IBchbBc': 'claw', 'KcZxkJU': 'cudgel', 'KsPVUzU': 'sword',
             'V605Dpt': 'brand', 'bcLuwx1': 'void', 'iE9fzMB': 'shroud', 'qZt8um3': 'bow'}
FONT = os.path.join(QUI, '..', 'assets', 'font', 'LilitaOne.ttf')

def trova(k):
    for f in os.listdir(SRC):
        if k in f:
            return os.path.join(SRC, f)
    raise SystemExit('manca ' + k)

def titolo(img, testo):
    a = np.array(img.convert('RGB'))
    h, w = a.shape[:2]
    banda = int(h * 0.17)
    hsv = cv2.cvtColor(a, cv2.COLOR_RGB2HSV)
    m = ((hsv[..., 2] > 170) & (hsv[..., 1] < 70)).astype(np.uint8) * 255
    m[banda:] = 0
    m = cv2.dilate(m, np.ones((7, 7), np.uint8), iterations=2)
    a = cv2.inpaint(a, m, 9, cv2.INPAINT_TELEA)
    # leggera sfumatura scura in alto, perché il nome italiano si legga sempre
    sf = np.linspace(0.55, 0.0, banda)[:, None, None]
    a[:banda] = (a[:banda] * (1 - sf)).astype(np.uint8)
    out = Image.fromarray(a)
    d = ImageDraw.Draw(out)
    t = testo.upper()
    righe = [t]
    dim = 40
    def larg(s, f):
        b = d.textbbox((0, 0), s, font=f, stroke_width=3)
        return b[2] - b[0]
    f = ImageFont.truetype(FONT, dim)
    while larg(t, f) > w - 24 and dim > 30:
        dim -= 1
        f = ImageFont.truetype(FONT, dim)
    if larg(t, f) > w - 24:
        p = t.split(' ')
        best = None
        for k in range(1, len(p)):
            r = [' '.join(p[:k]), ' '.join(p[k:])]
            m2 = max(larg(x, f) for x in r)
            if best is None or m2 < best[0]:
                best = (m2, r)
        righe = best[1]
        while max(larg(x, f) for x in righe) > w - 24:
            dim -= 1
            f = ImageFont.truetype(FONT, dim)
    y = 8
    for r in righe:
        x = (w - larg(r, f)) // 2
        d.text((x + 2, y + 3), r, font=f, fill=(0, 0, 0), stroke_width=3, stroke_fill=(0, 0, 0))
        d.text((x, y), r, font=f, fill=(255, 255, 255), stroke_width=3, stroke_fill=(25, 20, 30))
        y += int(dim * 1.02)
    return out

for k, cid in CARTE.items():
    base = cid.split('_2')[0].split('_3')[0] if cid.endswith(('_2', '_3')) else cid
    img = Image.open(trova(k))
    titolo(img, NOMI[base]).save(os.path.join(OUT, cid + '.webp'), quality=88)
# carte di Lupus in Tabula: stesse illustrazioni, nomi del gioco italiano
LUPUS = {'lt_lupo': ('HX2ZOWq', 'Lupo Mannaro'), 'lt_villico': ('BrSqoRQ', 'Villico'), 'lt_veggente': ('mNNBKwB', 'Veggente'),
         'lt_medium': ('JMOSkNw', 'Medium'), 'lt_indemoniato': ('TfkAs4X', 'Indemoniato'), 'lt_guardia': ('qbaV7mI', 'Guardia del Corpo'),
         'lt_gufo': ('KKV84xa', 'Gufo'), 'lt_massone': ('g0UNyHb', 'Massone'), 'lt_criceto': ('0VqtHet', 'Criceto Mannaro'),
         'lt_mitomane': ('JgNyync', 'Mitomane')}
for cid, (k, nome) in LUPUS.items():
    titolo(Image.open(trova(k)), nome).save(os.path.join(OUT, cid + '.webp'), quality=88)
Image.open(trova('BVncEWw')).convert('RGB').save(os.path.join(OUT, '_retro.webp'), quality=88)
# gettoni: due cerchi affiancati (dorso e faccia) su sfondo bianco
def cerchio(img, box, dst):
    c = img.crop(box).convert('RGBA').resize((256, 256), Image.LANCZOS)
    msk = Image.new('L', (256, 256), 0)
    ImageDraw.Draw(msk).ellipse((3, 3, 253, 253), fill=255)
    c.putalpha(msk)
    c.save(dst, quality=90)
sc = Image.open(trova('TtTQDXI'))
cerchio(sc, (32, 12, 288, 268), os.path.join(OUT, '_scudo.webp'))
for k, aid in ARTEFATTI.items():
    im = Image.open(trova(k))
    # solo l'interno del cerchio: la scritta inglese sul bordo resta fuori (il nome italiano lo scrive il gioco)
    cerchio(im, (430 - 80, 140 - 80, 430 + 80, 140 + 80), os.path.join(QUI, '..', 'assets', 'artefatti', aid + '.webp'))
    if aid == 'mask':
        cerchio(im, (160 - 122, 140 - 122, 160 + 122, 140 + 122), os.path.join(QUI, '..', 'assets', 'artefatti', '_forziere.webp'))
print('carte pronte:', len(CARTE))
