extends SceneTree
func _init():
 call_deferred("capture")
func capture():
 root.size=Vector2i(640,360)
 var proof=load("res://tools/combat/proof.tscn").instantiate()
 root.add_child(proof)
 var sheets={}
 var overview=Image.create_empty(1280,3600,false,Image.FORMAT_RGBA8)
 for n in 20:
  var g=proof.cards[n][0]
  if !sheets.has(g): sheets[g]=Image.create_empty(1280,720*proof.Keys[g].size(),false,Image.FORMAT_RGBA8)
  for b in 2:
   proof.index=n
   proof.snow=b==1
   proof.side=1 if b==0 else -1
   proof.queue_redraw()
   await process_frame
   await RenderingServer.frame_post_draw
   var pic=root.get_texture().get_image()
   pic.convert(Image.FORMAT_RGBA8)
   var row=proof.Keys[g].keys().find(proof.cards[n][1])
   sheets[g].blit_rect(pic,Rect2i(0,0,640,360),Vector2i(n%2*640,(2*row+b)*360))
   if n%2==b:
    overview.blit_rect(pic,Rect2i(0,0,640,360),Vector2i(b*640,n/2*360))
 for g in sheets:
  sheets[g].save_png("res://qa/previews/combat/"+g+".png")
 overview.resize(960,2700,0)
 overview.save_png("res://qa/previews/combat/overview.png")
 quit()
