from pathlib import Path
from PIL import Image, ImageDraw
import math
ROOT=Path(__file__).resolve().parents[3]
P=ROOT/"art_source"/"characters"/"raymond"
PREVIEW=ROOT/"qa"/"previews"/"raymond"
PREVIEW.mkdir(parents=True, exist_ok=True)
W,H=128,144
base=Image.open(P/'source'/'mother.png').convert('RGBA')
assert base.size==(W,H) and base.getbbox()==(44,12,83,132)
# All frames derive from the same generated master: fixed head, waist, and feet.
def mask_polygon(points):
    m=Image.new('L',(W,H)); ImageDraw.Draw(m).polygon(points,fill=255)
    return m
# Locate the near hand and folded paper in the original silhouette.
paper=mask_polygon([(48,76),(49,75),(52,77),(55,79),(59,79),(60,80),(58,87),(57,94),(55,96),(52,95),(48,95),(44,93),(43,91),(45,82),(47,78)])
hand=mask_polygon([(49,72),(55,72),(57,74),(56,80),(56,82),(54,83),(51,82),(49,80)])
# Make the actual paper mask exclude the overlapping glove; both preserve the original alpha.
def intersect_alpha(m):
    from PIL import ImageChops
    return ImageChops.multiply(m,base.getchannel('A'))
paper=intersect_alpha(paper); hand=intersect_alpha(hand)
from PIL import ImageChops
paper=ImageChops.subtract(paper,hand)
sleeve=intersect_alpha(mask_polygon([(48,62),(55,62),(57,68),(56,72),(49,72),(48,69)]))
# Shirt/coat under the moving hand and paper. No new noise is generated between frames.
covered=ImageChops.lighter(paper,hand)
body=base.copy()
for y in range(72,97):
    for x in range(43,62):
        if covered.getpixel((x,y)):
            # Existing coat edge behind the dangling map; outside the coat is transparent.
            body.putpixel((x,y),(0,0,0,0) if x<49 and y>78 else base.getpixel((min(70,x+15),y)))
# Layer files are named for assembly. Source retains the underlying coat.
def layer(m):
    im=base.copy(); im.putalpha(m); return im
paper_im=layer(paper); hand_im=layer(hand); sleeve_im=layer(sleeve)
far=intersect_alpha(mask_polygon([(73,60),(78,61),(82,70),(82,77),(78,82),(74,81),(74,72)]))
far_im=layer(far)
body_layer=body.copy(); body_layer.putalpha(ImageChops.subtract(body_layer.getchannel('A'),ImageChops.lighter(sleeve,far)))
for name,im in [('far_limb',far_im),('body_head',body_layer),('near_sleeve',sleeve_im),('paper',paper_im),('near_fingers',hand_im)]:
    im.save(P/'source'/'layers'/f'{name}.png')
def composite_shift(target,im,dy):
    target.alpha_composite(im,(0,dy))
def chest_warp(im,shoulder,expand):
    # Local nearest-neighbor pixel remap. Only shoulder and chest between collar and belt.
    out=im.copy()
    for y in range(26,55):
        for x in range(45,85):
            # Shoulder lift ends before stable belt/neck.
            dy=-round(shoulder*max(0,min(1,(y-26)/5,(55-y)/10))) if x<79 else 0
            # Expanding chest front by one pixel; below belt and head are locked.
            dx=round(expand*max(0,min(1,(x-65)/7))*max(0,min(1,(y-33)/5,(54-y)/7)))
            out.putpixel((x,y),im.getpixel((x-dx,y-dy)))
    return out
# User brief: time/shoulder/map tracks are offsets relative to frame 00.
shoulders=[0,0,1,1,1,0,0,0]
expands=[0,1,1,1,1,0,0,0]
maps=[0,0,0,-1,-1,-1,0,0]
lag=[0,0,0,1,0,0,-1,0]
frames=[]
for i in range(8):
    if i==0:
        frame=base.copy()
    else:
        frame=chest_warp(body,shoulders[i],expands[i])
        p=paper_im.copy()
        # Paper bottom corners trail the grip by a single pixel only.
        if lag[i]:
            for y in range(91,97):
                for x in range(43,62):
                    p.putpixel((x,y),paper_im.getpixel((x,max(0,min(143,y-lag[i])))))
        composite_shift(frame,p,maps[i])
        composite_shift(frame,hand_im,maps[i])
        # Keep the shirt cuff attached when hand lifts, using the same existing pixels.
        if maps[i]<0:
            cuff=base.crop((48,69,57,73))
            frame.paste(cuff,(48,68),cuff)
        if i==7:
            # One subtle sleeve fold remains before looping.
            frame.putpixel((51,69),base.getpixel((51,68)))
    assert frame.size==(128,144) and frame.getbbox()[1]==12 and frame.getbbox()[3]==132
    assert frame.crop((0,0,W,25)).tobytes()==base.crop((0,0,W,25)).tobytes()
    assert frame.crop((0,97,W,H)).tobytes()==base.crop((0,97,W,H)).tobytes()
    frame.save(P/'source'/'frames'/f'raymond_idle_{i:02}.png')
    frames.append(frame)
atlas=Image.new('RGBA',(1024,144))
for i,fr in enumerate(frames):atlas.alpha_composite(fr,(i*128,0))
atlas.save(P/'legacy'/'raymond_idle.png')
# Silent animated preview: use original pixel grid, nearest scaled threefold.
for name,bg in [('office',(47,40,37,255)),('snow',(176,193,204,255))]:
    previews=[]
    for fr in frames:
        im=Image.new('RGBA',(128,144),bg); im.alpha_composite(fr); ImageDraw.Draw(im).line((12,132,116,132), fill=(90,105,113,255))
        previews.append(im.convert('RGB').resize((384,432),Image.Resampling.NEAREST))
    previews[0].save(PREVIEW/f'{name}_3x.gif', save_all=True,append_images=previews[1:],duration=250,loop=0,disposal=2)
proof=Image.new('RGBA',(128*3,144),(41,43,45,255))
for j,i in enumerate([0,3,5]):proof.alpha_composite(frames[i],(128*j,0))
proof.resize((1152,432),Image.Resampling.NEAREST).save(PREVIEW/'proof_00_03_05.png')
print('8 frames, 1024x144 atlas, fixed head and feet, 4fps 2s')
