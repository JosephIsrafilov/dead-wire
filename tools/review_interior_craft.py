"""Verify Phase 0 deliverables and compose the single owner review sheet."""
from io import BytesIO
import json
from pathlib import Path
import struct

import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageOps

ROOT = Path(__file__).resolve().parents[1]
BASE = ROOT / '.dream-loop/goal_overhaul'
TOWN = ROOT / 'assets/textures/town_v2'
MODELS = ROOT / 'assets/models/props/town_interiors'
PROPS = (
    ('open_ledger_1890', 'Гроссбух · выгнутые листы'),
    ('hanging_lamp_milkglass', 'Люстра-арфа · молочное стекло'),
    ('pendant_green_shade', 'Конторский подвес · зелёная эмаль'),
    ('glass_display_case', 'Дубовая витрина · наклонное стекло'),
    ('victorian_desk', 'Ореховый стол · ящики и надставка'),
    ('glazed_cabinet', 'Застеклённый шкаф · карниз и ящики'),
    ('barrel_and_crate', 'Клёпаная бочка и дощатый ящик'),
    ('privacy_screen', 'Трёхстворчатая тканевая ширма'),
    ('wooden_stool', 'Точёный табурет с проножками'),
)
SURFACES = (
    ('store_beadboard', 'Дощатая обшивка'), ('painted_wood', 'Крашеное дерево'),
    ('clinic_wallpaper', 'Обои врачебницы'), ('cast_iron', 'Чугун'),
    ('burlap_cloth', 'Пеньковина'), ('aged_brass', 'Старая латунь'),
    ('aged_paper', 'Бумага'), ('worn_enamel', 'Потёртая эмаль'), ('pressed_tin', 'Чеканное олово'),
)
PRINTS = ('open_ledger', 'tinned_labels', 'chronicle_posters', 'clinic_charts', 'parlor_rug')
BG, PANEL, FRAME, INK, GOLD = '#1b1816', '#27211b', '#604c34', '#e7dac0', '#d8aa6d'


def texture(path):
    with Image.open(path) as img:
        return img.convert('RGB')


def primitives(doc):
    return [p for mesh in doc['meshes'] for p in mesh['primitives']]


def read_glb(path):
    raw = path.read_bytes()
    tag, version, length, json_size, json_tag = struct.unpack_from('<4sIII4s', raw)
    assert (tag, version, length, json_tag) == (b'glTF', 2, len(raw), b'JSON')
    data_size, bin_tag = struct.unpack_from('<I4s', raw, 20 + json_size)
    blob = raw[28+json_size:]
    assert bin_tag == b'BIN\0' and len(blob) == data_size
    return json.loads(raw[20:20+json_size]), blob


def ao_values(doc, blob, index):
    acc = doc['accessors'][index]
    view = doc['bufferViews'][acc['bufferView']]
    dtype = np.dtype({5126:'<f4',5123:'<u2',5121:'u1'}[acc['componentType']])
    dims = {'VEC3':3,'VEC4':4}[acc['type']]
    offset = view.get('byteOffset',0) + acc.get('byteOffset',0)
    values = np.ndarray((acc['count'],dims), dtype=dtype, buffer=blob, offset=offset,
                        strides=(view.get('byteStride',dims*dtype.itemsize),dtype.itemsize))[:,0]
    return values / np.iinfo(dtype).max if acc.get('normalized',False) else values


def verify_prop(key):
    path = MODELS / ('kit_' + key + '.glb')
    doc, blob = read_glb(path)
    tri, ao, materials = 0, [], set()
    for primitive in primitives(doc):
        attrs = primitive['attributes']
        assert primitive.get('mode',4) == 4 and {'POSITION','TEXCOORD_0','COLOR_0'} <= attrs.keys(), path
        assert doc['accessors'][attrs['POSITION']]['count'] == doc['accessors'][attrs['COLOR_0']]['count'], path
        count = doc['accessors'][primitive['indices']]['count']
        assert count % 3 == 0
        tri += count//3
        material_id = primitive['material']
        mat = doc['materials'][material_id]
        if mat.get('alphaMode') == 'BLEND':
            continue
        ao.extend(ao_values(doc, blob, attrs['COLOR_0']))
        materials.add(material_id)
    assert 0 < tri <= 1200 and min(ao) < .94 and np.ptp(ao) > .07, (path, tri, min(ao), max(ao))
    for i in materials:
        tex = doc['textures'][doc['materials'][i]['pbrMetallicRoughness']['baseColorTexture']['index']]
        sampler = doc['samplers'][tex['sampler']]
        assert sampler['magFilter'] == 9728 and sampler['minFilter'] in (9728,9984), (path,sampler)
        view = doc['bufferViews'][doc['images'][tex['source']]['bufferView']]
        start = view.get('byteOffset',0)
        with Image.open(BytesIO(blob[start:start+view['byteLength']])) as image:
            assert image.size == (256,256), (path,image.size)
            image.load()
    print(f'PASS: {path.name}, {tri} triangles, embedded nearest 256², AO {min(ao):.2f}–{max(ao):.2f}')
    return tri


def label(draw, x, y, copy, size=17, color=INK, anchor='lt'):
    font = ImageFont.truetype(str(ROOT/'assets/fonts/oldstandard/OldStandardTT-Regular.ttf'),size)
    draw.text((x,y),copy,font=font,fill=color,anchor=anchor)


def main():
    tris = [verify_prop(key) for key,_ in PROPS]
    for stem,_ in SURFACES:
        for channel in ('albedo','normal','roughness'):
            img = texture(TOWN/'surfaces'/f'{stem}_{channel}.png')
            assert img.size == (256,256) and any(lo != hi for lo,hi in img.getextrema()), (stem,channel)
    for name in ('miller','assay','chronicle','clinic'):
        frames = list((BASE/'before'/name).glob('*.png'))
        assert len(frames) == (3 if name == 'clinic' else 5)
        assert all(texture(p).size == (1920,1080) for p in frames)
    sheet = Image.new('RGB',(1920,1080),BG)
    draw = ImageDraw.Draw(sheet)
    label(draw,30,19,'FORM 19   /   BLACK CREEK   /   1890',16,GOLD)
    label(draw,30,46,'Фактуры, полиграфия и предметы',40)
    label(draw,1888,35,'PHASE 0     /     00',19,GOLD,'rt')
    label(draw,1888,64,'Blender 5.2.2 · Cycles Vertex AO',21,INK,'rt')
    draw.line((30,93,1890,93),fill=FRAME,width=2)
    for i,((key,title),n) in enumerate(zip(PROPS,tris)):
        x,y = 30+(i%3)*363,110+(i//3)*312
        draw.rectangle((x,y,x+346,y+295),fill=PANEL,outline=FRAME)
        img = texture(BASE/'kit-renders'/f'kit_{key}.png')
        assert img.size == (688,502)
        sheet.paste(img.resize((344,251),Image.Resampling.LANCZOS),(x+1,y+1))
        label(draw,x+8,y+260,title,16)
        label(draw,x+8,y+279,f'{n} трис  ·  256² NEAREST',13,GOLD)
    label(draw,1132,111,'АЛЬБЕДО 1:1  /  ФРАГМЕНТ 256 × 78 PX',16,GOLD)
    for i,(key,title) in enumerate(SURFACES):
        x,y = 1133+(i//5)*383,136+(i%5)*106
        img = texture(TOWN/'surfaces'/f'{key}_albedo.png')
        crop = img.crop((0,82,256,160))
        sheet.paste(crop,(x,y))
        draw.rectangle((x-1,y-1,x+256,y+78),outline=FRAME)
        label(draw,x,y+82,title,17)
    label(draw,1132,684,'ПОЛИГРАФИЯ  /  ОРИГИНАЛЬНЫЕ МАКЕТЫ',16,GOLD)
    # Three wide sheets on top, the narrow chart panels and rug below.
    for i,(key, position, size) in enumerate(zip(PRINTS,
            ((1133,712),(1385,712),(1637,712),(1133,879),(1629,859)),
            ((238,142),(238,142),(253,142),(473,149),(253,176)))):
        img = texture(TOWN/'print'/f'print_{key}.png')
        thumb = ImageOps.contain(img,size,Image.Resampling.LANCZOS)
        x,y = position
        draw.rectangle((x,y,x+size[0],y+size[1]),fill=PANEL,outline=FRAME)
        sheet.paste(thumb,(x+(size[0]-thumb.width)//2,y+(size[1]-thumb.height)//2))
    draw.line((30,1050,1890,1050),fill=FRAME)
    label(draw,30,1058,'Эталон комнат сохранён отдельно · новые GLB и полиграфия ещё не установлены в сцены.',14,GOLD)
    path = BASE/'review/00_cc0_surfaces_and_blender_kit.jpg'
    path.parent.mkdir(exist_ok=True)
    sheet.save(path,quality=95,subsampling=0)
    assert texture(path).size == (1920,1080)
    print(f'PASS: {path.name} 1920×1080; 18 baseline frames; 27 PBR maps; 5 prints; 9 props')


if __name__ == '__main__':
    main()
