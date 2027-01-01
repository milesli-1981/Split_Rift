extends Node3D
## Cliffs, trees and rooftops in the pass occupy true survey positions.
## All their contact points use the same lens as the environment below.
const F=preload("res://rift/presentation/form.gd")
const C=preload("res://rift/stages/course.gd")
const INK=preload("res://rift/stages/highlands.gdshader")
const FIELD=preload("res://rift/stages/ridge_light.res")
const FORMS=[preload("res://rift/stages/cloud_court.res"),
	preload("res://rift/stages/brush_peak.res"),preload("res://rift/stages/sky_pagoda.res"),
	preload("res://rift/stages/old_laurel.res"),preload("res://rift/stages/cascade.res"),
	preload("res://rift/stages/bamboo.res"),preload("res://rift/stages/fire_watch.res"),
	preload("res://rift/stages/basalt_needle.res")]
enum { COURT, PEAK, PAGODA, LAUREL, FALL, BAMBOO, SHRINE, LAVA }
# Station, lateral position, mesh, size, yaw, elevation (survey units).
const LENGTH=4656.
# Two complete stone / crater cycles, including both iron spans.
const FIRE_RUN=4.*C.BASALT_RUN
const SKY=[
	[118,-283,PEAK,.913,18,-36],[411,210,COURT,.866,-9,-11],
	[824,-198,PAGODA,.719,8,-28],[886,429,PEAK,1.18,-12,-86],
	[1177,206,PEAK,.721,22,14],[1464,-306,COURT,1.17,-12,17],
	[1812,-199,PEAK,.441,31,-97],[1954,301,PAGODA,1.06,13,12],
	[2379,-227,PEAK,.948,35,19],[2637,302,PEAK,1.24,-41,-106],
	[2879,-308,PAGODA,1.07,-8,11],[3065,216,COURT,.61,26,-14],
	[3558,267,PEAK,.92,25,-37],[3798,-254,COURT,.739,11,-22],
	[4103,-368,PEAK,1.18,-29,-87],[4347,265,PAGODA,.977,26,-45],
	# A lower rank in the gaps, visible through and beyond the near crags.
	[502,-171,PEAK,.562,33,-124],[947,168,COURT,.453,11,-141],
	[1571,249,PEAK,.643,-43,-92],[2251,141,PEAK,.489,-13,-118],
	[2620,-186,PAGODA,.392,11,-154],[3215,-239,PEAK,.74,18,-102],
	[3882,173,PEAK,.614,-23,-124],[4579,-199,COURT,.51,23,-108]]
# Each of the six laurel trees carries a graft at the same elbow as
# the visible trunk. No independent branch speed or screen-space pin.
const TREES=[
	[179,-281,LAUREL,.858,-15,-11],[753,344,LAUREL,1.017,24,-33],
	[1678,-333,LAUREL,1.16,8,-48],[2066,249,LAUREL,.726,-18,-14],
	[2918,-271,LAUREL,.85,19,-2],[3874,285,LAUREL,.919,13,-29]]
const GROVE=[
	[73,272,FALL,.938,21,-27],[485,233,BAMBOO,.753,-24,-63],
	[672,-346,FALL,1.144,22,-6],[1068,192,FALL,.67,-24,13],
	[1218,-267,BAMBOO,1.017,18,-32],[1493,299,PEAK,.819,17,-49],
	[1933,-239,FALL,.816,-19,-11],[2518,274,BAMBOO,1.23,-21,-4],
	[2619,-211,PEAK,.749,11,-18],[3166,239,FALL,.92,-15,14],
	[3435,-273,BAMBOO,1.11,21,-8],[3707,-351,FALL,1.09,16,-27],
	[4198,247,PEAK,.708,-21,.0],[4313,-313,BAMBOO,.904,16,-37]]
const EMBERS=[
	[196,-215,SHRINE,.851,21,-21],[543,261,LAVA,.993,-15,-33],
	[976,-224,LAVA,.698,27,-29],[1214,238,SHRINE,1.07,-14,16],
	[1786,-315,LAVA,1.248,-8,-14],[2111,222,LAVA,.91,18,-8],
	[2531,-229,SHRINE,.933,-18,-23],[2992,262,LAVA,1.361,-31,-47],
	[3196,-235,LAVA,.721,27,-9],[3914,216,SHRINE,.824,12,-33],
	[4033,-303,LAVA,1.144,12,13],[4406,289,LAVA,.89,26,-28]]
var sites=[]
var groups=[]
var shaders=[]
var shapes=PackedVector4Array()
var footings=PackedVector4Array()

static func station(c:C,entry:Array)->Vector3:
	var travel=FIRE_RUN if c.level==3 else LENGTH
	var row=fposmod(c.view.x-entry[0]+.5*travel,travel)-.5*travel
	return Vector3(entry[1]+c.line(row),row,entry[5])

static func graft(site:Vector3,entry:Array)->Vector3:
	var p=Vector3(-.083,1.153,0.).rotated(Vector3.UP,deg_to_rad(entry[4]))*entry[3]
	return site+Vector3(p.x*100.*signf(entry[1]),p.z*70.710678,p.y*70.710678)

func _init(stage:int):
	sites=SKY if stage==0 else TREES+GROVE if stage==2 else EMBERS
	for entry in sites:
		var yaw=deg_to_rad(entry[4])
		shapes.append(Vector4(cos(yaw),sin(yaw),signf(entry[1]),entry[2]))
	if stage==3:footings.resize(2*sites.size())
	for lane in 2:
		var mat=ShaderMaterial.new()
		mat.shader=INK
		mat.set_shader_parameter("radiance",FIELD.volume())
		mat.set_shader_parameter("botany",preload("res://rift/stages/leaf.gd").tips())
		mat.set_shader_parameter("scene",float(stage))
		mat.render_priority=-14
		shaders.append(mat)
		var row=[]
		for i in sites.size():
			var obj=F.put(self,FORMS[sites[i][2]],mat,Vector3.ZERO)
			obj.set_instance_shader_parameter("build",shapes[i])
			obj.visible=false
			row.append(obj)
		groups.append(row)

func flow(c:C):
	var mat=shaders[c.side]
	mat.set_shader_parameter("lens",Vector4(c.pitch.x,c.pitch.y,c.view.z,c.bend.x))
	var exposure=1. if c.touring else (.82 if c.level==3 else .94)
	mat.set_shader_parameter("path",Vector4(c.clock,c.side,c.altitude,(1.-.68*(1.-c.gain))*exposure))
	for i in sites.size():
		var entry=sites[i]
		var n=groups[c.side][i]
		var site=station(c,entry)
		if c.level==3:
			var ground=C.Terrain.bank(site.x,c.section)
			site.x=ground.x
			site.z=ground.y*C.Terrain.COS45+.47*(61.+site.z)
		var s=entry[3]
		n.visible=absf(site.y)<1042. and not (c.touring and c.side==1)
		var base=Vector4(site.x,site.y,site.z,s)
		if c.level==3:footings[c.side*sites.size()+i]=base if n.visible else Vector4.ZERO
		if not n.visible:continue
		var wind=c.leaf_gust(Vector2(entry[1]-signf(entry[1])*104.*s,site.y-c.view.x))
		n.set_instance_shader_parameter("base",base)
		n.set_instance_shader_parameter("gust",wind)
