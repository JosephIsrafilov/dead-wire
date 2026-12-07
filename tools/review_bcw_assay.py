"""Six-image BC&W Phase 2 sheet using the exact Phase 0 cameras."""
import json
from PIL import Image, ImageDraw
from review_interior_craft import BASE, BG, FRAME, GOLD, INK, label, texture

PAIRS = (
    ('04_assay_company_office', 'С порога: касса под кессонами', 'Известковая штукатурка и ореховая обшивка'),
    ('05_assay_balance_and_samples', 'Пробирная: весы и муфель', 'Кирпичная кладка, вытяжка и склянки'),
    ('06_assay_paymaster_and_auditor', 'За кассой: кабинет и сейф', 'Лампа аудитора и доступ к сейфу Холла'),
)


def main():
    before = json.loads((BASE/'before/capture.json').read_text('utf8'))
    after = json.loads((BASE/'after/capture-assay.json').read_text('utf8'))
    assert len(after) == 5 and after == [r for r in before if r['group'] == 'assay']
    canvas = Image.new('RGB',(1920,1080),BG)
    draw = ImageDraw.Draw(canvas)
    label(draw,30,18,'FORM 19   /   BLACK CREEK   /   1890',16,GOLD)
    label(draw,30,41,'Контора BC&W и пробирная',37,INK)
    label(draw,1890,42,'PHASE 2  /  02  /  ТЕ ЖЕ КАМЕРЫ',20,GOLD,'rt')
    draw.line((30,87,1890,87),fill=FRAME,width=2)
    for i,(stem,title,subtitle) in enumerate(PAIRS):
        y=99+i*322
        for x,phase,caption in ((30,'before','ДО'),(600,'after','ПОСЛЕ')):
            source=texture(BASE/phase/'assay'/f'{stem}.png')
            assert source.size == (1920,1080)
            canvas.paste(source.resize((528,297),Image.Resampling.LANCZOS),(x,y))
            draw.rectangle((x,y,x+528,y+297),outline=FRAME)
            draw.rectangle((x+9,y+10,x+77,y+33),fill=BG)
            label(draw,x+16,y+13,caption,15,GOLD)
        label(draw,1193,y+43,f'0{i+1}',19,GOLD)
        label(draw,1193,y+77,title,31,INK)
        label(draw,1193,y+121,subtitle,23,INK)
        draw.line((1193,y+159,1866,y+159),fill=FRAME)
    label(draw,1890,1049,'Полные исходные кадры 1920×1080  ·  Blender / Cycles Vertex AO',15,GOLD,'rt')
    path=BASE/'review/02_bcw_assay_overhaul.jpg'
    canvas.save(path,quality=95,subsampling=0)
    assert texture(path).size == (1920,1080)
    print('PASS: five exact camera matches and six-image review at 1920×1080')


if __name__ == '__main__':
    main()
