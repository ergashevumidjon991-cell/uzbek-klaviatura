"""Leipzig korpus gaplaridan yangi alifbodagi so'z chastotasi va bigramlar lug'atini yasaydi.
Foydalanish: python build_lexicon.py <chiqish_papka> <sentences.txt> [...]"""
import sys, re, collections

APOS = "'‘’ʻʼ`"
CYR = {"а":"a","б":"b","в":"v","г":"g","д":"d","ё":"yo","ж":"j","з":"z","и":"i","й":"y","к":"k",
       "л":"l","м":"m","н":"n","о":"o","п":"p","р":"r","с":"s","т":"t","у":"u","ф":"f","х":"x",
       "ц":"s","ч":"ç","ш":"ş","щ":"ş","ъ":"'","ь":"","ы":"i","э":"e","ю":"yu","я":"ya","ў":"ö",
       "қ":"q","ғ":"ğ","ҳ":"h"}
VOW = set("аеёиоуэюяўъь")

def cyr2lat(t):
    out = []
    for i, c in enumerate(t):
        l = c.lower()
        if l == "е":
            p = t[i-1].lower() if i else ""
            out.append("ye" if (not p or not p.isalpha() or p in VOW) else "e")
        elif l in CYR:
            out.append(CYR[l])
        else:
            out.append(l)
    return "".join(out)

def lat2new(t):
    t = re.sub(f"o[{APOS}]", "ö", t)
    t = re.sub(f"g[{APOS}]", "ğ", t)
    t = t.replace("sh", "ş").replace("ch", "ç")
    return re.sub(f"[{APOS}]", "'", t)

WORD = re.compile(r"[a-zöğşç]+(?:'[a-zöğşç]+)*")
OK = re.compile(r"^[abdefghijklmnopqrstuvxyzöğşç']+$")

uni, bi = collections.Counter(), collections.Counter()
for path in sys.argv[2:]:
    for line in open(path, encoding="utf-8"):
        s = line.split("\t", 1)[-1]
        words = WORD.findall(lat2new(cyr2lat(s.lower())))
        words = [w for w in words if OK.match(w)]
        uni.update(words)
        bi.update(zip(words, words[1:]))

# Kundalik yozişmalar uçun so'zlar (korpus rasmiy matnlardan iborat)
CHAT = """salom assalomu alaykum rahmat qalaysiz yaxşi yaxşimisiz tinçmisiz soğmisiz xöp mayli ha yöq
nima nimaga nega qayerda qayerdasiz qaçon hozir keyin ertaga bugun kecha iltimos kerak kerakmi bilmadim
bilaman tuşundim tuşunmadim aka opa uka singlim akajon oyi dada uyda uyga ketyapman kelyapman keldim
ketdim boraman kelaman qilaman qilyapman kutaman kutib turing yozaman yuboraman yubordim yuboring
telefon qönğiroq xabar rasm video pul narxi qança neçta albatta balki zör juda bormi yöqmi omad
tabriklayman tuğilgan kuningiz muborak xayrli tun tong xayr körişguncha sizni seni menga sizga senga
biz siz sen men ular gaplaşamiz gaplaşaylik ok çiqdim yetib keldingizmi qildingizmi""".split()
for w in CHAT:
    uni[w] = max(uni[w], 3000)

out = sys.argv[1]
top = [(w, c) for w, c in uni.most_common(40000) if c >= 3]
keep = {w for w, _ in top}
with open(f"{out}/words.txt", "w", encoding="utf-8") as f:
    f.writelines(f"{w}\t{c}\n" for w, c in top)
bis = [(a, b, c) for (a, b), c in bi.most_common() if c >= 4 and a in keep and b in keep][:40000]
with open(f"{out}/bigrams.txt", "w", encoding="utf-8") as f:
    f.writelines(f"{a} {b}\t{c}\n" for a, b, c in bis)
print(len(top), "so'z,", len(bis), "bigram")
print("top:", " ".join(w for w, _ in top[:40]))
