"""Draw the A–Z sorting labels on one transparent period-print plate."""
from PIL import Image, ImageDraw
from build_interior_craft_prints import OUT, text


if __name__ == '__main__':
    plate = Image.new('RGBA', (768, 768))
    draw = ImageDraw.Draw(plate)
    for i in range(26):
        x, y = 64 + i % 6 * 128, 38 + i // 6 * 154
        draw.rounded_rectangle((x-25,y-17,x+25,y+17),radius=3,fill='#bd9862',outline='#63452d',width=2)
        text(draw,(x-8,y+1),chr(65+i),21,'bold',anchor='mm')
        text(draw,(x+13,y+2),str(i+1),13,'roman',anchor='mm')
    plate.save(OUT/'miller_post_cells.png',optimize=True)
