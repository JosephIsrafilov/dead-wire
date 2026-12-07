"""BC&W variants of the approved curved ledger kit's 256px spread layout."""
from PIL import ImageDraw, Image
from build_interior_craft_prints import INK, OUT, RED, stamp, stock, text

BOOKS = {
    'assay': ('ASSAY REGISTER', 'WATER SAMPLES · OCTOBER 1885', ('Upper flume', 'East settling tank', 'No. 4 drift',
              'Bottle received', 'Sediment retained', 'Report set aside')),
    'wages': ('PAYMASTER', 'BC&W WAGES · APRIL 1890', ('Night operator', 'Freight crew', 'Track repair',
              'Lamp supplies', 'Advance entered', 'Balance carried')),
}


def spread(title, subtitle, entries):
    image = stock((1024, 768))
    d = ImageDraw.Draw(image, 'RGBA')
    for i in range(17):
        d.rectangle((i,i,1023-i,767-i), outline=(80,50,25,139 if i%3 == 0 else 45))
    for i in range(-32,33):
        d.line((512+i,20,512+i,748), fill=(61,39,21,int(130*(1-abs(i)/33)**2)))
    for left, heading in ((39,title),(544,'BLACK CREEK & WESTERN')):
        right = left+438
        middle = (left+right)//2
        text(d,(middle,47),heading,41,'fell',width=426)
        text(d,(middle,108),subtitle,21,'bold',RED,width=412)
        for x,color in ((left+61,RED),(right-76,INK),(right-35,INK)):
            d.line((x,155,x,678),fill=color,width=3)
        for row,entry in enumerate(entries):
            y=178+72*row
            d.line((left,y+48,right,y+48),fill='#8b7764',width=3)
            text(d,(left+5,y+5),f'{row+14:02}',26,'script',anchor='lt')
            text(d,(left+76,y+3),entry,34,'script',anchor='lt',width=274)
            text(d,(right-17,y+4),f'{(row*13+20)%91:02}',24,'script')
        stamp(d,middle,658,34)
    return image.resize((256,256),Image.Resampling.LANCZOS)


if __name__ == '__main__':
    for name, options in BOOKS.items():
        spread(*options).save(OUT/f'bcw_{name}_spread.png',optimize=True)
