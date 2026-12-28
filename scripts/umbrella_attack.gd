extends Area2D

@export var sender_player_id: int = 1
@export var speed: float = 600.0
@export var fly_time: float = 0.5
@export var hold_time: float = 2.0
@export var max_scale: float = 3.0

var time_passed: float = 0.0
var phase: int = 0 # 0: Flying, 1: Stopped/Expanding
var base_root_scale: Vector2 = Vector2.ONE
var direction: Vector2 = Vector2.UP

@onready var polygon = $Polygon2D
@onready var collision = $CollisionShape2D
@onready var animated_sprite = get_node_or_null("AnimatedSprite2D")

func _ready():
	base_root_scale = scale
	add_to_group("charge_attacks")
	area_entered.connect(_on_area_entered)

	# 移除之前的粉紫色调制，使用原始素材颜色
	modulate = Color.WHITE

	# 初始播放 move 动画
	if animated_sprite:
		animated_sprite.visible = true
		animated_sprite.play("move")
		if polygon:
			polygon.visible = false
	else:
		if polygon:
			polygon.visible = true

	if collision and collision.shape:
		collision.shape = collision.shape.duplicate()
		if collision.shape is CircleShape2D:
			collision.shape.radius = 30

func _process(delta):
	time_passed += delta

	if time_passed >= fly_time + hold_time:
		queue_free()
		return

	if time_passed < fly_time:
		# 第一阶段：飞行
		position += direction * speed * delta
		# 移除旋转逻辑，改为播放 move 动画（已在 ready 中启动）
	else:
		# 第二阶段：停顿并播放 boom 动画
		if phase == 0:
			phase = 1
			# 切换到 boom 动画
			if animated_sprite:
				animated_sprite.play("boom")

		# 移除放大和抵消背景滚动的逻辑，直接停在原地
		pass

func _physics_process(delta):
	if phase == 1:
		# 持续伤害判定
		var targets = get_overlapping_areas()
		for area in targets:
			if _should_hit_area(area):
				if area.has_method("take_damage"):
					area.take_damage(100, sender_player_id, 0)

func _on_area_entered(area):
	if _should_hit_area(area):
		if area.has_method("take_damage"):
			area.take_damage(100, sender_player_id, 0)

func _should_hit_area(area: Area2D) -> bool:
	if area.is_in_group("enemies"):
		return area.get("player_lane") == sender_player_id
	if area.is_in_group("fireballs"):
		return area.get("target_player_id") == sender_player_id
	return false

func _create_circle_polygon(radius: float, segments: int) -> PackedVector2Array:
	var points = PackedVector2Array()
	for i in range(segments):
		var angle = (i * 2.0 * PI) / segments
		points.append(Vector2(cos(angle) * radius, sin(angle) * radius))
	return points
