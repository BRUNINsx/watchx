extends Node3D
func _ready():
	var o:=OS.get_cmdline_user_args()[0]
	var m:=Mundo.new(); add_child(m); m.qualidade(2)
	var c:=Camera3D.new(); add_child(c); c.fov=58; c.far=1200; c.near=.3; c.make_current()
	var dados:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/armas.json"))
	for i in 6:
		var k:=Corpo.new(); add_child(k); k.vestir(Boneco.sorteado()); k.armar(dados.armas[25+i*6],i%2==1); k.position=[Vector3(0,0,20),Vector3(7,0,10),Vector3(-6,0,4),Vector3(2,0,80),Vector3(-9,0,74),Vector3(9,0,-8)][i]; k.rotation.y=[PI,-1.,1.,PI,.5,0.][i]; for q in 30: k.atualizar(.016)
	var b:=MeshInstance3D.new(); b.mesh=load("res://assets/mundo/boneco_treino.res"); b.material_override=Corpo.material(); add_child(b); b.position=Vector3(7,0,88); b.rotation.y=PI
	var vis=[[Vector3(3,10,36),Vector3(0,3,0)],[Vector3(-4,9,100),Vector3(1,5,60)],[Vector3(-26,14,34),Vector3(20,4,-10)],[Vector3(0,60,95),Vector3(0,0,-20)]]
	for i in 4:
		c.look_at_from_position(vis[i][0],vis[i][1]); m.vivo(.1,vis[i][1])
		await get_tree().create_timer(.25).timeout; get_viewport().get_texture().get_image().save_png(o+str(i+1)+".png")
	print(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)," chamadas ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)," tris")
	get_tree().quit()
