"""Three same-camera pairs for the Miller-only Phase 1 checkpoint."""
import json

from PIL import Image, ImageDraw
from review_interior_craft import BASE, BG, FRAME, GOLD, INK, label, texture

PAIRS = (
    ('01_miller_general_store', 'С порога: торговый остров и верхние полки'),
    ('02_miller_us_post_office', 'Почта: латунная решётка и ячейки A–Z'),
    ('05_miller_scales_and_till', 'Прилавок: дуб, гроссбух, весы и витрина'),
)


def main():
    before = json.loads((BASE/'before/capture.json').read_text('utf8'))
    after = json.loads((BASE/'after/capture.json').read_text('utf8'))
    assert len(after) == 5 and after == [row for row in before if row['group'] == 'miller']
    canvas = Image.new('RGB', (1920,1080), BG)
    draw = ImageDraw.Draw(canvas)
    label(draw,30,18,'FORM 19   /   BLACK CREEK   /   1890',16,GOLD)
    label(draw,30,40,'Лавка и почта Miller & Sons',37,INK)
    label(draw,1890,42,'PHASE 1  /  01  /  ТЕ ЖЕ КАМЕРЫ',20,GOLD,'rt')
    draw.line((30,87,1890,87),fill=FRAME,width=2)
    for i,(name,title) in enumerate(PAIRS):
        y = 99+i*322
        for x, phase, cap in ((30,'before','ДО'),(600,'after','ПОСЛЕ')):
            source = texture(BASE/phase/'miller'/f'{name}.png')
            assert source.size == (1920,1080)
            canvas.paste(source.resize((528,297), Image.Resampling.LANCZOS), (x,y))
            draw.rectangle((x,y,x+528,y+297),outline=FRAME)
            draw.rectangle((x+9,y+10,x+77,y+33),fill=BG)
            label(draw,x+16,y+13,cap,15,GOLD)
        label(draw,1246,y+42,f'0{i+1}',19,GOLD)
        parts = title.split(': ',1)
        label(draw,1246,y+75,parts[0],31,INK)
        label(draw,1246,y+118,parts[1],24,INK)
        draw.line((1246,y+153,1866,y+153),fill=FRAME)
    label(draw,1890,1049,'Парные кадры 1920×1080  ·  Оболочка Blender / Cycles Vertex AO',15,GOLD,'rt')
    path = BASE/'review/01_miller_mercantile_overhaul.jpg'
    canvas.save(path,quality=95,subsampling=0)
    assert texture(path).size == (1920,1080)
    print(f'PASS: 5 exact camera matches; 6-image 1920x1080 review: {path.name}')


if __name__ == '__main__':
    main()
