extends SceneTree
## Guard both sides of every UV cut on the beast tamer's back. Closing the
## rest mesh alone is insufficient when the rider's knees come forward.
const Study=preload("res://rift/presentation/study.gd")
const R=preload("res://rift/game/roster.gd")
const HEM=[
	[-411,967,-101],[-368,958,-180],[-286,950,-257],[-182,940,-285],
	[-90,946,-320],[1,941,-316],[90,947,-320],[182,941,-285],
	[289,951,-254],[378,955,-176],[428,961,-112]]
const YOKE=[
	[-398,920,-117],[-340,871,-148],[-272,804,-234],[-141,814,-296],
	[1,810,-204],[141,814,-296],[272,804,-234],[340,871,-148],[398,920,-117]]
var checks=0
var errors=0

func check(ok:bool,label:String):
	checks+=1
	if ok:return
	errors+=1
	if errors<9:printerr("FAIL ",label)

func posed(actor,skin,data,i:int)->Vector3:
	var pt:Vector3=data[Mesh.ARRAY_VERTEX][i]
	var v=Vector3.ZERO
	for j in 4:
		var w=data[Mesh.ARRAY_WEIGHTS][4*i+j]
		if w<.000001:continue
		var k=data[Mesh.ARRAY_BONES][4*i+j]
		var bone=actor.index[skin.get_bind_name(k)]
		v+=(actor.rig.get_bone_global_pose(bone)*(skin.get_bind_pose(k)*pt))*w
	return v

func _initialize():run.call_deferred()
func run():
	if not OS.get_cmdline_user_args().has("--test"):
		quit(2)
		return
	var studio=Study.new(0,R.BEAST)
	root.add_child(studio)
	studio.point(2)
	var actor=studio.actor
	var coat=actor.body.find_child("Costume0",true,false)
	var data=coat.mesh.surface_get_arrays(0)
	var points:PackedVector3Array=data[Mesh.ARRAY_VERTEX]
	var faces:PackedInt32Array=data[Mesh.ARRAY_INDEX]
	var landmarks=HEM+YOKE
	var found=[]
	var rail={}
	for slot in landmarks.size():
		var mm=landmarks[slot]
		var pt=Vector3(mm[0],mm[1],mm[2])*.001
		var members=[]
		for i in points.size():
			if points[i].distance_squared_to(pt)>.0015*.0015:continue
			rail[i]=slot
			members.append(i)
			var sum=0.
			for j in 4:
				var w=data[Mesh.ARRAY_WEIGHTS][4*i+j]
				sum+=w
				if w<.0001 or slot<1 or slot>9:continue
				var name=coat.skin.get_bind_name(data[Mesh.ARRAY_BONES][4*i+j])
				check(not str(name).ends_with("UpLeg"),"fold independent of thighs")
			check(absf(sum-1.)<.001,"normalised weights")
		check(not members.is_empty(),"missing landmark %s"%str(mm))
		found.append(members)
	var edge_count={}
	var panels=[]
	for t in range(0,faces.size(),3):
		var ids=[]
		for j in 3:
			var a=rail.get(faces[t+j],-1)
			var b=rail.get(faces[t+(j+1)%3],-1)
			ids.append(a)
			if a<0 or b<0:continue
			var edge=Vector2i(mini(a,b),maxi(a,b))
			edge_count[edge]=edge_count.get(edge,0)+1
		if ids.min()>=0 and ids.min()<HEM.size() and ids.max()>=HEM.size():panels.append(ids)
	check(panels.size()==18,"continuous strip beneath fur")
	for j in range(1,landmarks.size()):
		if j==HEM.size():continue
		check(edge_count.get(Vector2i(j-1,j),0)==2,"seam closed on edge %d"%j)
	if not errors:
		for take in 6:
			studio.select(take)
			for sample in 15:
				studio.seek(float(sample)*.14)
				var skin=[]
				for members in found:
					var position=posed(actor,coat.skin,data,members[0])
					skin.append(position)
					for i in members:
						check(position.distance_to(posed(actor,coat.skin,data,i))<.0003,"UV boundary stays sewn")
				for tri in panels:
					var a:Vector3=skin[tri[0]]
					check((skin[tri[1]]-a).cross(skin[tri[2]]-a).length()>.00001,"no collapsed panel")
			await process_frame
	studio.free()
	await process_frame
	print("Riding coat ",checks," checks, ",errors," failures. ",panels.size()," panels, ",rail.size()," vertices")
	quit(int(errors>0))
