extends Area2D

@export var speed: float = 800.0
@export var damage: int = 1
var player_id: int = 1
var bullet_index: int = 0

var bullet_type: String = "jx"

func _ready():
	_setup_shadow()
	_init_visuals()

	# 统一子弹根节点缩放为 1.0
	scale = Vector2(1.0, 1.0)

func _init_visuals():
	# 隐藏所有视觉节点
	if has_node("jx"): $jx.visible = false
	if has_node("ng"): $ng.visible = false

	# 根据 bullet_type 显示对应的节点
	if has_node(bullet_type):
		var node = get_node(bullet_type)
		node.visible = true
		if node is AnimatedSprite2D:
			node.play("default")
		elif node is Sprite2D and bullet_type == "jx":
			# 保持原来的 jx 子弹逻辑，如果需要的话
			if node.texture == null:
				node.texture = load("res://assets/characters/jianxiu/bullet.png")
				node.hframes = 8
				node.vframes = 4
				node.frame = bullet_index
	else:
		# 兜底显示 jx
		if has_node("jx"):
			$jx.visible = true

func _process(delta):
	position.y -= speed * delta

	# Get world reference to check camera position
	var world = get_tree().root.find_child("World", true, false)
	if world and "camera_y" in world:
		# Remove bullet if it goes far above the camera
		if position.y < world.camera_y - 400:
			queue_free()
	else:
		# Fallback cleanup
		if position.y < -10000:
			queue_free()

func _on_area_entered(area):
	if area.is_in_group("enemies") or area.is_in_group("fireballs"):
		if area.has_method("take_damage"):
			# First hit in a chain starts at combo 0
			area.take_damage(damage, player_id, 0)

		# 瀛愬脊纰版挒鍚庢秷澶?
		queue_free()

func _setup_shadow():
	# Visual effect: Simple elliptical shadow for the bullet
	var shadow = Polygon2D.new()
	shadow.name = "BulletShadow"
	
	# Create an ellipse shape
	var points = PackedVector2Array()
	var segments = 12
	var radius_x = 10.0
	var radius_y = 5.0
	for i in range(segments):
		var angle = (float(i) / segments) * TAU
		points.append(Vector2(cos(angle) * radius_x, sin(angle) * radius_y))
	
	shadow.polygon = points
	shadow.color = Color(0, 0, 0, 0.3) # Semi-transparent black
	shadow.z_index = -1 # Behind the bullet
	
	# Position the shadow slightly below the bullet
	shadow.position = Vector2(0, 15)
	
	add_child(shadow)
