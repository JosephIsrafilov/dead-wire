"""Miller store only: meter-scale architectural shell and Cycles corner-color bake."""
from pathlib import Path
import sys

import bpy
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
from build_interior_hero_props import ROOT, MATERIALS, bake, box, joined

TOWN = ROOT / 'assets/textures/town_v2'
OUT = ROOT / 'assets/models/town/interiors/miller_mercantile_shell.glb'


def materials():
    for title, stem, tint, roughness in (
        ('Pine floor', 'plank', (.89,.76,.57), .85),
        ('Beadboard', 'surfaces/store_beadboard', (.95,.81,.65), .79),
        ('Oiled oak', 'mahogany', (.83,.54,.33), .48),
        ('Bulkhead boards', 'surfaces/store_beadboard', (.77,.57,.37), .69),
        ('Pressed tin', 'surfaces/pressed_tin', (.85,.78,.64), .64),
    ):
        mat = bpy.data.materials.new(title)
        mat.use_nodes = True
        tree = mat.node_tree
        shader = tree.nodes.get('Principled BSDF')
        shader.inputs['Roughness'].default_value = roughness
        for channel in ('albedo','normal','roughness'):
            tex = tree.nodes.new('ShaderNodeTexImage')
            tex.image = bpy.data.images.load(str(TOWN/f'{stem}_{channel}.png'), check_existing=False)
            tex.image.colorspace_settings.name = 'sRGB' if channel == 'albedo' else 'Non-Color'
            tex.image.pack()
            tex.interpolation = 'Closest'
            if channel == 'albedo':
                shader.inputs['Base Color'].default_value = (*tint,1)
                tree.links.new(tex.outputs['Color'], shader.inputs['Base Color'])
            elif channel == 'normal':
                normal = tree.nodes.new('ShaderNodeNormalMap')
                normal.inputs['Strength'].default_value = .43
                tree.links.new(tex.outputs['Color'], normal.inputs['Color'])
                tree.links.new(normal.outputs['Normal'], shader.inputs['Normal'])
            else:
                tree.links.new(tex.outputs['Color'], shader.inputs['Roughness'])
        MATERIALS[title] = mat,0


def timber(name, at, extents, mat, bevel=0, texel=1.2):
    obj = box(name,at,extents,mat,bevel)
    if not bevel and sum(v >= 1.0 for v in extents) >= 2:
        bpy.ops.object.mode_set(mode='EDIT')
        bpy.ops.mesh.select_all(action='SELECT')
        bpy.ops.mesh.subdivide(number_cuts=2)
        bpy.ops.object.mode_set(mode='OBJECT')
    for poly in obj.data.polygons:
        axis = max(range(3),key=lambda i:abs(poly.normal[i]))
        for index in poly.loop_indices:
            x,y,z = obj.data.vertices[obj.data.loops[index].vertex_index].co + obj.location
            u,v = ((y,z),(x,z),(x,y))[axis]
            obj.data.uv_layers.active.data[index].uv = (u*texel,v*texel)
    return obj


def panel(title, xa, xb, bottom, top, depth=-5.16):
    w, h = xb-xa, top-bottom
    x,y = (xa+xb)*.5,(bottom+top)*.5
    timber(title, (x,y,depth),(w,h,.26),'Bulkhead boards',.009)
    for q in (xa+.072,xb-.072):
        timber('Fielded panel stile',(q,y,depth+.145),(.13,h-.08,.048),'Oiled oak',.013)
    for q in (bottom+.094,top-.083):
        timber('Fielded panel rail',(x,q,depth+.148),(w-.10,.117,.053),'Oiled oak',.014)
    for q in (-.23,.23):
        timber('Raised field',(x+w*q,y,depth+.141),(w*.41,h-.255,.048),'Bulkhead boards',.031)


def structure():
    # Finish faces bound x ±3.8, z ±5.0 and y 0–3.4. Display recesses extend outward.
    for i in range(10):
        timber('Pine floor course',(0,-.065,-4.5+i),(7.6,.13,1.0),'Pine floor',texel=.83)
    for i in range(5):
        timber('Stamped ceiling bay',(0,3.45,-4+2*i),(7.6,.10,2.0),'Pressed tin',texel=2.65)
    for s in (-1,1):
        for i in range(5):
            timber('Sidewall stud panel',(s*3.885,1.70,-4+i*2),( .17,3.4,2),'Beadboard',texel=.94)
        timber('Side wall wainscot',(s*3.762,.49,0),(.069,.98,10),'Bulkhead boards')
        timber('Beaded chair rail',(s*3.726,1.004,0),(.102,.067,10),'Oiled oak',.018)
        for y,d,h in [(3.315,.115,.105),(3.251,.081,.038),(3.21,.058,.038)]:
            timber('Built-up crown',(s*(3.8-d*.43),y,0),(d,h,10),'Oiled oak',.011)
        timber('Rebated plinth',(s*3.767,.093,0),(.065,.186,10),'Oiled oak',.012)
    for i in range(4):
        timber('Rear beadboard',(i*1.90-2.85,1.70,5.088),(1.9,3.4,.176),'Beadboard',texel=.94)
    timber('Rear wainscot',(0,.49,4.966),(7.6,.98,.067),'Bulkhead boards')
    timber('Rear chair rail',(0,1.004,4.926),(7.6,.067,.095),'Oiled oak',.015)
    for s in (-1,1):
        for y,d,h in [(3.315,.115,.105),(3.251,.081,.038),(3.21,.058,.038)]:
            timber('End crown',(0,y,s*(5-d*.43)),(7.60,h,d),'Oiled oak',.011)
    for z in (-4.26,-1.62,.96,3.73):
        timber('Chamfered ceiling beam',(0,3.278,z),(7.60,.235,.225),'Oiled oak',.028)
        for s in (-1,1):
            timber('Bracket block',(s*3.64,3.09,z),(.30,.19,.25),'Oiled oak',.026)
    for center in (-2.128,2.128):
        a,b = center-1.10,center+1.10
        panel('Shopfront bulkhead',a,b,0,1.26)
        timber('Shopfront clerestory wall',(center,2.92,-5.16),(2.20,.96,.32),'Beadboard')
        timber('Deep polished sill',(center,1.257,-5.104),(2.32,.082,.49),'Oiled oak',.017)
        for x in (a,b):
            timber('Deep jamb return',(x,1.85,-5.15),(.084,1.19,.36),'Oiled oak',.012)
            timber('Shopfront casing',(x,1.85,-4.972),(.14,1.30,.083),'Oiled oak',.016)
        timber('Recess head',(center,2.444,-5.15),(2.27,.085,.37),'Oiled oak',.015)
        timber('Window cap',(center,2.464,-4.961),(2.36,.09,.095),'Oiled oak',.015)
        for offset in (-.55,0,.55):
            timber('Window vertical sash',(center+offset,1.85,-5.15),(.029,1.18,.072),'Oiled oak')
        timber('Window horizontal sash',(center,1.85,-5.15),(2.20,.034,.072),'Oiled oak')
    for s in (-1,1):
        for a,b in ((.61,1.028),(3.228,3.80)):
            timber('Blind front pier',(s*(a+b)/2,1.7,-5.15),(b-a,3.4,.30),'Beadboard')
        timber('Door casing',(s*.623,1.48,-4.958),(.12,2.96,.087),'Oiled oak',.016)
    panel('Entrance door',-.61,.61,0,2.30,depth=-5.14)
    timber('Closed door lintel',(0,2.322,-5.13),(1.23,.103,.29),'Oiled oak',.015)
    timber('Transom head',(0,2.897,-5.13),(1.23,.088,.29),'Oiled oak',.012)
    timber('Overdoor framing',(0,3.161,-5.15),(1.22,.48,.30),'Beadboard')
    for x in (-.302,0,.302):
        timber('Transom muntin',(x,2.615,-5.15),(.025,.50,.061),'Oiled oak')


def main():
    bpy.ops.object.select_all(action='SELECT')
    bpy.ops.object.delete(use_global=False)
    materials()
    structure()
    body = joined('Miller Mercantile Shell')
    bake(body)
    OUT.parent.mkdir(parents=True, exist_ok=True)
    result = bpy.ops.export_scene.gltf(filepath=str(OUT),use_selection=True,export_format='GLB',
                                       export_animations=False,export_vertex_color='ACTIVE')
    assert 'FINISHED' in result
    print(f'PASS: shell; {len(body.data.polygons)} triangles; Cycles corner AO')


if __name__ == '__main__':
    main()
