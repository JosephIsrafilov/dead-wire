"""Original fictional 1885–90 paper goods over scanned paper and cloth grain."""
from pathlib import Path
import math
import random

from PIL import Image, ImageDraw, ImageFont, ImageOps, ImageChops

ROOT = Path(__file__).resolve().parents[1]
TOWN = ROOT / "assets/textures/town_v2"
OUT = TOWN / "print"
FONTS = ROOT / "assets/fonts"
FACE = {"roman": "oldstandard/OldStandardTT-Regular.ttf", "bold": "oldstandard/OldStandardTT-Bold.ttf",
        "fell": "imfell/IMFeENrm28P.ttf", "script": "cedarville/Cedarville-Cursive.ttf", "rye": "rye/Rye-Regular.ttf"}
INK, RED, GOLD = "#322c22", "#835044", "#a5824a"


def stock(size, dark="#a58b60", light="#e8d5a7", texture="aged_paper"):
    scan = Image.open(TOWN / "surfaces" / (texture + "_albedo.png"))
    grain = ImageOps.autocontrast(ImageOps.grayscale(scan), cutoff=1)
    grain = Image.blend(Image.new("L", grain.size, 146), grain, .64)
    return ImageOps.colorize(grain.resize(size, Image.Resampling.BICUBIC), dark, light)


def text(d, pos, value, size, face="roman", ink=INK, anchor="mt", width=None):
    while True:
        font = ImageFont.truetype(str(FONTS / FACE[face]), size)
        if width is None or font.getlength(value) <= width or size <= 8:
            break
        size -= 1
    d.text(pos, value, fill=ink, font=font, anchor=anchor)


def stamp(d, x, y, r, color=RED):
    d.ellipse((x-r, y-r, x+r, y+r), outline=color, width=2)
    d.ellipse((x-r+6, y-r+6, x+r-6, y+r-6), outline=color, width=1)
    for a in range(0, 360, 45):
        u, v = math.cos(math.radians(a)), math.sin(math.radians(a))
        d.line((x+u*3, y+v*3, x+u*(r-9), y+v*(r-9)), fill=color, width=2)
    d.ellipse((x-4,y-4,x+4,y+4), fill=color)


def ledger():
    im = stock((1024, 768))
    d = ImageDraw.Draw(im, "RGBA")
    for i in range(18):
        d.rectangle((i,i,1023-i,767-i), outline=(74,48,29,140 if i % 3 == 0 else 52))
    for i in range(-31, 32):
        d.line((512+i,20,512+i,747), fill=(57,30,10,int(119*(1-abs(i)/32)**2)), width=1)
    for page, start in enumerate((31, 537)):
        end = start + 454
        for x, c in ((start+66,RED), (end-84,"#777c72"), (end-43,"#777c72")):
            d.line((x,134,x,720), fill=c)
        text(d, ((start+end)//2,52), ("Miller & Sons" if page == 0 else "General Accounts"), 45, "fell")
        text(d, ((start+end)//2,99), ("DAY BOOK  •  APRIL 1890"), 19, "bold", RED)
        text(d, (end-6,30), str(24+page), 17, anchor="rt")
        entries = (("Kerosene, 1 gallon", "35"), ("Coffee, two sacks", "68"), ("Lamp wicks, dozen", "24"),
                   ("Tin peaches, case", "80"), ("Cash from depot", "25"), ("Paid for carriage", "40"),
                   ("Flour for Mr. Boone", "50"), ("Balance carried", "22"))
        for i, (desc, cents) in enumerate(entries if page == 0 else (*entries[3:], *entries[:3])):
            y = 149 + 52*i
            d.line((start,y+42,end,y+42), fill="#868379", width=1)
            text(d,(start+3,y+12),f"Apr {i+3}",21,"script",anchor="lt",width=60)
            text(d,(start+79,y+10+(i%3)),desc,27,"script",anchor="lt",width=280)
            text(d,(end-62,y+10),str((i+page)%4),24,"script")
            text(d,(end-19,y+10),cents,24,"script")
        text(d,(end-12,628),"Carried forward",29,"script",RED,anchor="rt")
        stamp(d,start+90,665,26)
    return im


def labels():
    im = Image.new("RGB", (1024, 768), "#534331")
    entries = [("HIGH PASS","WHEAT FLOUR","#66432a"),("HIGHLAND","ROAST COFFEE","#693c31"),
               ("ORCHARD BRAND","YELLOW PEACHES","#9a622a"),("CLEAR FLAME","KEROSENE","#354e49"),
               ("SUMMIT","BAKING POWDER","#684846"),("PINE RIDGE","CUT TOBACCO","#4a5140"),
               ("TIMBER LINE","SUGAR CORN","#7a6435"),("GOODWIN'S","LAMP WICKS","#5d514b")]
    for i,(brand,item,color) in enumerate(entries):
        tile = stock((256,384), "#95774f", "#efdaaa")
        d = ImageDraw.Draw(tile)
        d.rectangle((9,9,246,374),fill=color)
        d.rectangle((16,17,239,366),outline="#d8b778",width=2)
        d.rectangle((22,23,233,360),outline="#cfaa67")
        for x in (35,220):
            for y in (40,341):
                stamp(d,x,y,9,"#e2bc76")
        text(d,(128,47),brand,31,"rye","#f0d299",width=196)
        text(d,(128,91),"MILLER & SONS",21,"bold","#f5dfae")
        d.ellipse((67,126,188,240),fill="#d6b88a",outline="#3e3024",width=3)
        d.polygon(((76,202),(111,163),(123,180),(148,150),(180,202)),fill=color)
        d.line(((83,214),(168,214)),fill=RED,width=3)
        d.rectangle((24,255,231,309),fill="#d3b784",outline="#403223",width=2)
        text(d,(128,270),item,28,"fell",width=197)
        text(d,(128,325),"BLACK CREEK · COLO.",18,"bold","#ead5ab")
        im.paste(tile, (i%4*256,i//4*384))
    return im


def posters():
    im = Image.new("RGB", (1024, 768), "#554331")
    notices = [("THE CHRONICLE", "SATURDAY EDITION", "LOCAL NEWS AND RAILWAY INTELLIGENCE", "FIVE CENTS  ·  5 APRIL 1890"),
               ("AUCTION", "HOUSEHOLD GOODS", "Furniture, crockery and a sound cook-stove", "SATURDAY AT TWO  ·  MILLER'S YARD"),
               ("STAGE NOTICE", "SOUTH CREEK LINE", "Mail bags close one hour before departure", "NO COACH ON SUNDAY"),
               ("TYPE & INK", "JOB PRINTING", "Circulars, handbills, rules and trade cards", "BELLAMY  ·  CHRONICLE OFFICE")]
    for i,(major,minor,copy,date) in enumerate(notices):
        tile = stock((512,384), ("#ad9064","#ad8f65","#a39779","#8c7855")[i], "#e8d5ad")
        d = ImageDraw.Draw(tile)
        d.rectangle((17,15,494,368),outline=INK,width=3)
        d.rectangle((25,22,486,360),outline=INK)
        text(d,(256,40),major,53,"rye",width=437)
        d.line((44,116,468,116),fill=INK,width=3)
        text(d,(256,142),minor,32,"bold",RED,width=430)
        text(d,(256,204),copy,22,"fell",width=430)
        stamp(d,256,269,24)
        d.line((44,303,468,303),fill=INK)
        text(d,(256,322),date,21,"bold",width=430)
        im.paste(tile,(i%2*512,i//2*384))
    return im


def chart_base(title, subtitle):
    im = stock((340, 768), "#9e855f", "#e8d6a9")
    d = ImageDraw.Draw(im)
    d.rectangle((15,19,325,747),outline=INK,width=2)
    d.rectangle((21,25,319,741),outline=GOLD)
    text(d,(170,53),title,28,"fell",width=280)
    text(d,(170,91),subtitle,14,"bold",RED,width=270)
    d.line((35,116,305,116),fill=INK)
    return im,d


def charts():
    im = Image.new("RGB", (1024,768), "#644d37")
    panel,d = chart_base("Thorax & Vessels", "FIG. I  ·  ANTERIOR VIEW")
    # Original engraved plate: clavicles, paired ribs, lungs and descending vessels.
    d.line(((170,152),(170,443),(161,557)),fill="#704f3e",width=7)
    for side in (-1,1):
        d.line([(170,177),(170+side*38,155),(170+side*85,183)],fill=INK,width=3)
        lung = [(170+side*x,y) for x,y in ((18,192),(45,171),(72,212),(84,318),(81,401),(36,428),(15,384))]
        d.polygon(lung,fill="#aa8875",outline=INK,width=2)
        for i in range(9):
            y=200+i*22
            d.line([(170+side*x,y+dy) for x,dy in ((13,12),(32,3),(57,-4),(81,0),(91,13),(89,29),(73,40))],
                   fill="#59493b",width=2)
        d.line([(170,211),(170+side*22,252),(170+side*49,280),(170+side*69,294)],fill=RED,width=4)
    d.polygon(((165,316),(185,309),(203,325),(206,350),(184,392),(160,366),(148,340)),fill=RED,outline=INK,width=2)
    for y,label in ((217,"a. pulmonary trunk"),(334,"b. cardiac ventricle"),(430,"c. diaphragm")):
        d.line((180,y,260,y+33),fill=INK)
        text(d,(301,y+38),label,14,"roman",anchor="rt")
    text(d,(170,673),"LECTURE PLATE No. 1  ·  1885",17,"bold")
    im.paste(panel,(0,0))
    panel,d = chart_base("Materia Medica", "FIG. II  ·  DIGITALIS PURPUREA")
    d.line(((158,599),(173,494),(171,356),(178,261),(171,168)),fill="#494e36",width=5)
    for i in range(9):
        s = -1 if i%2 else 1
        y = 336 + i*26
        d.polygon([(172+s*x,y+dy) for x,dy in ((0,0),(28,-31),(65,-43),(84,-42),(62,-22),(22,-3))],
                  fill="#7a7d53",outline="#45472f",width=2)
        d.line((172,y,172+s*72,y-38),fill="#4e5037")
    for i in range(12):
        s = -1 if i%2 else 1
        y = 176+i*14
        d.line((175,y,175+s*25,y+4),fill=INK,width=2)
        d.ellipse((175+s*29-17,y-4,175+s*29+17,y+17),fill="#89616b",outline=INK,width=1)
    text(d,(170,667),"BOTANICAL SERIES  ·  1885",17,"bold")
    im.paste(panel,(342,0))
    panel,d = chart_base("Certificate", "COLORADO STATE MEDICAL SOCIETY")
    stamp(d,170,210,51)
    text(d,(170,316),"Arthur Crane",40,"script",width=282)
    for i,line in enumerate(("is hereby entered upon", "the register of physicians", "and permitted to practise", "within this State.")):
        text(d,(170,390+i*34),line,19,"fell")
    text(d,(170,565),"Attested April 1885",24,"script",RED)
    stamp(d,170,655,44)
    im.paste(panel,(684,0))
    return im


def rug():
    rng = random.Random(1890)
    im = Image.new("RGB", (768, 1024), "#524131")
    d = ImageDraw.Draw(im)
    def rosette(cx,cy,r,col):
        pts = [(cx + (r if i%2 == 0 else r*.42)*math.cos(i*math.pi/8),
                cy + (r if i%2 == 0 else r*.42)*math.sin(i*math.pi/8)) for i in range(16)]
        d.polygon(pts, fill=col, outline="#d0a463")
        d.ellipse((cx-r*.21,cy-r*.21,cx+r*.21,cy+r*.21),fill="#696847")
    for x in range(39,730,4):
        for y,s in ((31,-1),(993,1)):
            d.line((x,y,x+rng.randrange(-2,3),y+rng.randrange(10,24)*s),fill=rng.choice(["#b59360","#987852","#c8aa76"]),width=2)
    for inset, col in enumerate(("#886341","#3b3930","#a27b4b","#56382f","#b28654","#713e3a","#9c794f","#683a37")):
        x,y=38+inset*8,31+inset*8
        d.rectangle((x,y,767-x,1023-y),fill=col)
    for y in range(130,945,48):
        for x in range(133,652,56):
            if abs(x-384)+abs(y-512)/1.5<183:
                continue
            rosette(x+(14 if (y//48)%2 else 0),y,15,"#9a6747")
    d.polygon(((384,233),(579,512),(384,791),(189,512)),fill="#8d5a40",outline="#d4a666",width=7)
    d.polygon(((384,273),(548,512),(384,751),(220,512)),fill="#3d4940",outline="#bb935a",width=3)
    rosette(384,512,120,"#9d6948")
    rosette(384,512,56,"#6b3c35")
    for x in range(78,700,42):
        for y in (72,951):
            rosette(x,y,12,"#745344")
    for y in range(111,944,41):
        for x in (65,702):
            rosette(x,y,11,"#745344")
    cloth = stock(im.size,"#8b775e","#f2d1a0","burlap_cloth")
    return Image.blend(im, ImageChops.multiply(im,cloth), .56)


def kit_atlases():
    scratch = ROOT / ".dream-loop/goal_overhaul"
    scratch.mkdir(parents=True, exist_ok=True)
    ledger().resize((256, 256), Image.Resampling.LANCZOS).save(scratch / "ledger_256.png")
    atlas = Image.new("RGB", (256, 256), "#34291f")
    colors = [
        ("cast_iron", "#44433b", "#939085"), ("aged_brass", "#66411d", "#d0aa62"),
        ("burlap_cloth", "#675237", "#bd9b6d"), ("store_beadboard", "#4c2e19", "#b27c4d"),
        ("store_beadboard", "#352419", "#875739"), ("aged_paper", "#927343", "#dcc39a"),
        ("burlap_cloth", "#5a543c", "#b7a47a"), ("cast_iron", "#5b594c", "#a4a094"),
        ("aged_brass", "#58402d", "#aa754c"), ("worn_enamel", "#a19770", "#f5e9c1"),
        ("worn_enamel", "#19352b", "#577b55"), ("aged_paper", "#9d8254", "#daca9e"),
        ("burlap_cloth", "#32201a", "#785443"), ("aged_paper", "#715246", "#a58262"),
    ]
    for index, (source, dark, light) in enumerate(colors):
        tile = stock((64, 64), dark, light, source)
        if index in (3, 4):
            tile = tile.transpose(Image.Transpose.ROTATE_90)
        atlas.paste(tile, (index % 4 * 64, index // 4 * 64))
    atlas.save(scratch / "kit_atlas_256.png")

def main():
    OUT.mkdir(parents=True, exist_ok=True)
    for name, make in (("open_ledger",ledger),("tinned_labels",labels),("chronicle_posters",posters),
                       ("clinic_charts",charts),("parlor_rug",rug)):
        path = OUT / f"print_{name}.png"
        make().save(path, optimize=True)
        print(f"PASS: {path.name}")
    kit_atlases()


if __name__ == "__main__":
    main()
