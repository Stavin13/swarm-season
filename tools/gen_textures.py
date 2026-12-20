from __future__ import annotations

"""Generate the original SWARM SEASON texture set with Pillow."""

from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parents[1]
SCALE = 4


def canvas(size: int, opaque: bool = False, bg=(0, 0, 0, 0)):
    mode = "RGBA"
    im = Image.new(mode, (size * SCALE, size * SCALE), bg if opaque else (0, 0, 0, 0))
    return im, ImageDraw.Draw(im)


def xy(points):
    return [(int(x * SCALE), int(y * SCALE)) for x, y in points]


def poly(d, points, fill, outline=None, width=1):
    d.polygon(xy(points), fill=fill)
    if outline:
        d.line(xy(points + [points[0]]), fill=outline, width=max(1, int(width * SCALE)), joint="curve")


def line(d, points, fill, width=1, joint="curve"):
    d.line(xy(points), fill=fill, width=max(1, int(width * SCALE)), joint=joint)


def ellipse(d, box, fill, outline=None, width=1):
    b = tuple(int(v * SCALE) for v in box)
    d.ellipse(b, fill=fill, outline=outline, width=max(1, int(width * SCALE)))


def rect(d, box, fill, outline=None, width=1):
    b = tuple(int(v * SCALE) for v in box)
    d.rectangle(b, fill=fill, outline=outline, width=max(1, int(width * SCALE)))


def rounded(d, box, radius, fill, outline=None, width=1):
    b = tuple(int(v * SCALE) for v in box)
    d.rounded_rectangle(b, radius=int(radius * SCALE), fill=fill, outline=outline, width=max(1, int(width * SCALE)))


def arc(d, box, start, end, fill, width=1):
    b = tuple(int(v * SCALE) for v in box)
    d.arc(b, start, end, fill=fill, width=max(1, int(width * SCALE)))


def save_shape(rel, size, painter, glow=(0, 220, 255, 150), opaque=False, bg=(0, 0, 0, 255), glow_radius=3):
    im, d = canvas(size, opaque, bg)
    painter(d, size)
    if not opaque and glow:
        haze = im.getchannel("A").filter(ImageFilter.GaussianBlur(glow_radius * SCALE))
        glow_layer = Image.new("RGBA", im.size, glow)
        glow_layer.putalpha(haze.point(lambda a: min(255, int(a * glow[3] / 180))))
        im = Image.alpha_composite(glow_layer, im)
    im = im.resize((size, size), Image.Resampling.LANCZOS)
    path = ROOT / rel
    path.parent.mkdir(parents=True, exist_ok=True)
    im.save(path)


def save_tower_icon(rel, painter, glow):
    # Keep the same full tower composition, then reduce it to the icon size.
    im, d = canvas(64)
    painter(d, 64)
    haze = im.getchannel("A").filter(ImageFilter.GaussianBlur(3 * SCALE))
    glow_layer = Image.new("RGBA", im.size, glow)
    glow_layer.putalpha(haze.point(lambda a: min(255, int(a * glow[3] / 180))))
    im = Image.alpha_composite(glow_layer, im).resize((48, 48), Image.Resampling.LANCZOS)
    path = ROOT / rel
    path.parent.mkdir(parents=True, exist_ok=True)
    im.save(path)


def tower_firewall(d, s):
    # Flames rise behind a compact, segmented shield.
    poly(d, [(13, 23), (17, 13), (20, 20), (25, 8), (28, 20), (34, 12), (36, 23), (43, 19), (47, 29), (44, 36)], (255, 119, 30, 240))
    poly(d, [(19, 24), (24, 17), (27, 25), (33, 18), (37, 27), (41, 24), (42, 32), (36, 36), (22, 35)], (255, 205, 71, 255))
    poly(d, [(10, 24), (32, 18), (54, 24), (50, 46), (32, 57), (14, 46)], (185, 73, 26, 255), (255, 167, 62, 255), 2)
    for y in (31, 39, 47):
        line(d, [(15, y), (49, y)], (255, 184, 72, 180), 1)
    for x, y in [(20, 28), (35, 28), (44, 35), (27, 36), (18, 43), (37, 44), (29, 51)]:
        rect(d, (x, y, x + 5, y + 3), (255, 191, 80, 220))


def tower_rate(d, s):
    ellipse(d, (6, 6, 58, 58), (0, 0, 0, 0), (51, 224, 255, 230), 2)
    ellipse(d, (11, 11, 53, 53), (0, 0, 0, 0), (38, 129, 163, 180), 1)
    for x, y in [(31, 8), (31, 54), (8, 31), (54, 31)]: ellipse(d, (x-1, y-1, x+1, y+1), (135, 244, 255, 255))
    poly(d, [(20, 18), (44, 18), (38, 27), (34, 31), (38, 36), (44, 46), (20, 46), (26, 36), (30, 31), (26, 27)], (35, 189, 222, 255), (176, 251, 255, 255), 1)
    line(d, [(24, 22), (40, 22)], (208, 255, 255, 255), 2)
    line(d, [(24, 42), (40, 42)], (208, 255, 255, 255), 2)
    ellipse(d, (29, 29, 35, 35), (174, 255, 245, 255))


def tower_sandbox(d, s):
    # Isometric wire cage with a visible open top and lower volume.
    top = [(32, 7), (54, 18), (32, 30), (10, 18)]
    poly(d, top, (76, 38, 115, 100), (194, 117, 255, 255), 2)
    line(d, [(10, 18), (10, 45), (32, 57), (54, 45), (54, 18)], (194, 117, 255, 255), 2)
    line(d, [(32, 30), (32, 57)], (194, 117, 255, 255), 2)
    line(d, [(10, 45), (32, 18), (54, 45)], (139, 75, 221, 220), 1)
    line(d, [(21, 24), (21, 51)], (167, 99, 243, 200), 1)
    line(d, [(43, 24), (43, 51)], (167, 99, 243, 200), 1)


def tower_base(d, s):
    poly(d, [(32, 5), (53, 16), (59, 32), (53, 48), (32, 59), (11, 48), (5, 32), (11, 16)], (31, 43, 58, 255), (49, 235, 255, 230), 1)
    poly(d, [(32, 12), (48, 21), (52, 32), (48, 43), (32, 52), (16, 43), (12, 32), (16, 21)], (12, 21, 34, 255), (74, 125, 145, 255), 1)
    ellipse(d, (26, 26, 38, 38), (24, 77, 90, 255), (69, 218, 230, 255), 1)
    for x,y in [(32,8),(55,32),(32,56),(9,32)]: ellipse(d,(x-1,y-1,x+1,y+1),(65,233,255,255))


def bug(d, s):
    # Facing right; three paired legs are individually visible.
    for y, dy in [(12,-5),(16,0),(20,5)]:
        line(d, [(15,y),(10,y+dy),(6,y+dy-1)], (111,220,77,255), 2)
        line(d, [(18,y),(21,y+dy),(25,y+dy-1)], (111,220,77,255), 2)
    ellipse(d, (8, 9, 24, 23), (45, 132, 49, 255), (155, 255, 96, 255), 1)
    line(d, [(11, 12), (17, 10), (22, 13), (23, 17), (18, 21), (12, 20), (9, 16), (11,12)], (171, 255, 112, 255), 1)
    ellipse(d, (22, 11, 30, 19), (113, 210, 51, 255), (205, 255, 105, 255), 1)
    ellipse(d, (27, 12, 29, 14), (13, 26, 16, 255))
    line(d, [(26, 11), (28, 8), (30, 8)], (191,255,112,255), 1)


def regression(d, s):
    # Sleek right-facing dart with a curled undo loop at its rear.
    line(d, [(9,20),(5,16),(6,11),(11,8),(16,10),(18,14)], (255,201,56,255), 2)
    poly(d, [(12,16),(22,11),(34,15),(38,20),(34,25),(22,29),(12,24)], (207,157,24,255), (255,226,91,255), 1)
    poly(d, [(34,15),(39,18),(40,20),(39,22),(34,25),(30,20)], (255,221,77,255))
    line(d, [(17,20),(31,20)], (255,247,177,255), 1)
    poly(d, [(21,14),(16,8),(25,14)], (255,197,40,255))
    poly(d, [(21,26),(16,32),(26,26)], (255,197,40,255))
    ellipse(d, (31,18,33,20), (255,255,206,255))


def vampire(d, s):
    # Bat wing silhouette; cubic feel from angled, scalloped membranes and boxed thorax.
    poly(d, [(24,28),(8,9),(9,21),(3,17),(8,34),(16,42),(27,37)], (157,25,49,255), (255,70,92,255), 1)
    poly(d, [(31,28),(48,8),(47,20),(54,14),(50,32),(42,42),(31,38)], (157,25,49,255), (255,70,92,255), 1)
    line(d, [(29,31),(12,18),(16,34),(25,37)], (255,110,119,255), 1)
    line(d, [(34,31),(49,19),(44,35),(36,38)], (255,110,119,255), 1)
    rect(d, (25, 25, 37, 36), (194, 38, 62, 255), (255, 121, 125, 255), 1)
    rect(d, (28, 20, 35, 27), (225, 55, 73, 255), (255, 132, 133, 255), 1)
    rect(d, (29, 36, 34, 42), (137, 26, 52, 255))
    poly(d, [(31,20),(33,14),(36,21)], (225,55,73,255))
    ellipse(d, (34,22,37,25), (255,242,174,255))


def boss(d, s):
    # Heavy beetle cranium, segmented armor plates, horns and flared red carapace.
    poly(d, [(31,70),(14,48),(23,49),(14,28),(36,42),(49,19),(57,42),(76,20),(80,46),(102,33),(97,55),(112,61),(98,76),(108,92),(87,100),(78,117),(61,105),(44,117),(39,98),(21,97),(31,84),(18,75)], (151,22,67,255), (255,65,126,255), 3)
    poly(d, [(36,58),(56,43),(78,47),(94,61),(91,83),(78,101),(55,103),(38,88)], (88,18,49,255), (255,93,147,255), 2)
    poly(d, [(53,55),(69,47),(83,57),(79,73),(61,75),(49,67)], (191,34,84,255), (255,120,166,255), 2)
    poly(d, [(73,67),(89,64),(97,75),(89,90),(76,91),(68,81)], (177,27,70,255), (255,88,132,255), 2)
    # Right-facing jaw and mandibles
    poly(d, [(85,77),(107,73),(116,80),(104,86),(115,92),(103,101),(84,95)], (111,19,52,255), (255,83,120,255), 2)
    line(d, [(98,82),(111,80)], (255,192,203,255), 2)
    line(d, [(98,94),(109,92)], (255,192,203,255), 2)
    # Glowing eye and smaller socket
    ellipse(d, (83,67,94,78), (255,33,46,255), (255,222,120,255), 2)
    ellipse(d, (88,70,92,75), (255,255,204,255))
    ellipse(d, (64,72,70,78), (255,64,100,255))
    # Armor seams and legs
    for pts in [[(39,67),(26,61),(20,55)],[(44,89),(28,92),(22,103)],[(72,99),(69,113),(58,120)],[(83,57),(94,47),(101,45)]]:
        line(d, pts, (255,116,162,255), 3)
    for x,y in [(27,61),(29,91),(68,110),(92,50)]: ellipse(d,(x-3,y-3,x+3,y+3),(255,101,151,255))


def ground(d, s):
    # Opaque tile, with faint traces that continue through the opposite edge.
    # Duplicate boundary sections to preserve a seamless repeat.
    rect(d, (0,0,s,s), (7,11,22,255))
    faint=(20,39,57,255); pad=(22,55,72,255)
    routes=[[(0,13),(15,13),(15,23),(32,23),(32,0)],[(64,13),(49,13),(49,23),(32,23),(32,0)],[(0,48),(18,48),(18,39),(32,39),(32,64)],[(64,48),(46,48),(46,39),(32,39)]]
    for p in routes: line(d,p,faint,1)
    for x,y in [(15,13),(32,23),(49,13),(18,48),(32,39),(46,48)]:
        ellipse(d,(x-2,y-2,x+2,y+2),(7,11,22,255),pad,1)
    # Subtle grid specks and tiny contact pads.
    for x,y in [(7,31),(57,30),(8,57),(55,7),(39,57)]:
        rect(d,(x,y,x+2,y+1),(21,39,55,255))


def path_tile(d, s):
    rect(d,(0,0,s,s),(26,31,46,255))
    rect(d,(0,0,s,3),(41,60,77,255)); rect(d,(0,61,s,64),(41,60,77,255))
    line(d,[(0,8),(64,8)],(30,38,55,255),1)
    line(d,[(0,56),(64,56)],(30,38,55,255),1)
    for x in range(-4,68,12):
        line(d,[(x,18),(x+5,18)],(38,48,65,255),1)
        line(d,[(x+4,45),(x+10,45)],(38,48,65,255),1)
    # Horizontal bus lanes wrap cleanly left-to-right.
    line(d,[(0,29),(64,29)],(35,43,60,255),1)
    line(d,[(0,34),(64,34)],(22,27,41,255),1)


def build_slot(d, s):
    # Dashed rounded-square outline, inset six pixels.
    segments=[[(18,6),(46,6)],[(52,12),(52,20)],[(52,27),(52,37)],[(52,44),(52,52)],[(46,58),(18,58)],[(12,52),(12,44)],[(12,37),(12,27)],[(12,20),(12,12)]]
    for p in segments: line(d,p,(33,225,255,240),2)
    for x,y in [(12,9),(52,9),(12,55),(52,55)]: ellipse(d,(x-1,y-1,x+1,y+1),(124,248,255,255))


def core(d, s):
    # Server-like crystal with a bright green central facet.
    poly(d,[(48,8),(73,17),(84,37),(80,67),(48,89),(17,69),(12,38),(25,17)],(10,54,45,255),(76,255,151,255),3)
    poly(d,[(48,17),(69,25),(72,57),(48,78),(25,58),(28,29)],(18,112,67,255),(149,255,167,255),2)
    poly(d,[(48,18),(48,76),(26,58),(29,30)],(41,211,102,255))
    poly(d,[(48,18),(69,27),(71,57),(48,76)],(24,159,89,255))
    line(d,[(28,31),(47,37),(69,28)],(183,255,197,255),2)
    line(d,[(27,58),(48,48),(71,57)],(125,255,164,255),2)
    rounded(d,(39,37,57,58),3,(7,37,33,255),(156,255,171,255),2)
    for y in [42,47,52]: line(d,[(43,y),(53,y)],(77,255,156,255),1)


def bullet(d, s):
    poly(d,[(2,8),(6,4),(12,5),(15,8),(12,11),(6,12)],(255,48,61,255),(255,179,126,255),1)
    line(d,[(4,8),(12,8)],(255,226,196,255),1)


def particle(d, s):
    # Pure white RGB; only alpha varies radially.
    ellipse(d,(1,1,15,15),(255,255,255,30))
    ellipse(d,(3,3,13,13),(255,255,255,90))
    ellipse(d,(5,5,11,11),(255,255,255,190))
    ellipse(d,(6,6,10,10),(255,255,255,255))


def ring(d, s):
    ellipse(d,(18,18,110,110),(0,0,0,0),(255,255,255,90),8)
    ellipse(d,(22,22,106,106),(0,0,0,0),(255,255,255,255),2)


def icon_authorize(d, s):
    poly(d,[(32,5),(54,13),(52,37),(46,48),(32,59),(18,48),(12,37),(10,13)],(166,112,20,255),(255,211,73,255),2)
    poly(d,[(32,11),(48,17),(46,36),(41,44),(32,52),(23,44),(18,36),(17,17)],(215,154,31,255))
    line(d,[(21,32),(29,40),(44,24)],(255,255,198,255),4)


def main():
    save_shape("assets/textures/towers/firewall.png",64,tower_firewall,(255,111,25,190))
    save_shape("assets/textures/towers/rate_limiter.png",64,tower_rate,(26,214,255,170))
    save_shape("assets/textures/towers/sandbox.png",64,tower_sandbox,(172,73,255,160))
    save_shape("assets/textures/towers/tower_base.png",64,tower_base,(31,225,255,100))
    save_shape("assets/textures/enemies/bug.png",32,bug,(98,241,69,150),glow_radius=2)
    save_shape("assets/textures/enemies/regression.png",40,regression,(255,196,36,155),glow_radius=2)
    save_shape("assets/textures/enemies/vampire.png",56,vampire,(255,38,74,155),glow_radius=3)
    save_shape("assets/textures/enemies/boss.png",128,boss,(255,30,103,190),glow_radius=5)
    save_shape("assets/textures/tiles/ground.png",64,ground,None,True,(7,11,22,255))
    save_shape("assets/textures/tiles/path.png",64,path_tile,None,True,(26,31,46,255))
    save_shape("assets/textures/tiles/build_slot.png",64,build_slot,(0,222,255,115))
    save_shape("assets/textures/base_core.png",96,core,(30,255,113,180),glow_radius=5)
    save_shape("assets/textures/bullet.png",16,bullet,(255,35,42,190),glow_radius=2)
    save_shape("assets/textures/particle.png",16,particle,None)
    save_shape("assets/textures/ring.png",128,ring,(255,255,255,125),glow_radius=5)
    save_shape("assets/textures/icon_authorize.png",64,icon_authorize,(255,190,20,150))
    for name, painter, glow in [("firewall",tower_firewall,(255,111,25,190)),("rate_limiter",tower_rate,(26,214,255,170)),("sandbox",tower_sandbox,(172,73,255,160))]:
        save_tower_icon(f"assets/textures/icon_{name}.png",painter,glow)


if __name__ == "__main__":
    main()
