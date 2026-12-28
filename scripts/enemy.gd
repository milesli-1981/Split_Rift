extends Area2D

enum MovementType { STRAIGHT, SINE, ZIGZAG, CIRCLE, RAVEN }

@export var speed: float = 120.0
@export var health: int = 5
@export var movement_type: MovementType = MovementType.STRAIGHT
@export var amplitude: float = 120.0
@export var frequency: float = 4.0
@export var explosion_scene: PackedScene = preload("res://scenes/Explosion.tscn")
@export var death_vfx_scene: PackedScene = preload("res://scenes/EnemyDeathVFX.tscn")
@export var shield_scene: PackedScene = preload("res://shield/shield.tscn")

var time_passed: float = 0.0
var spawn_offset: float = 0.0
var start_x: float = 0.0
var start_y: float = 0.0
var initial_camera_y: float = 0.0

# Raven specific
var raven_state: int = 0 # 0: Dive, 1: Side-step, 2: Second Charge
var raven_target_pos: Vector2 = Vector2.ZERO
var raven_direction: Vector2 = Vector2.ZERO # Added for directional movement
var raven_sidestep_dir: float = 1.0
var raven_timer: float = 0.0

# TSS Mechanics
var initial_scale: Vector2 = Vector2.ONE
var max_health: int = 5
var player_lane: int = 1 # 1 for P1's side, 2 for P2's side
var is_fever_ball: bool = false
var is_bubble: bool = false # NEW: Is wrapped in a bubble
var is_death: bool = false # NEW: Is the Grim Reaper
var is_dying: bool = false # NEW: Is playing destroy animation
var death_source_player_id: int = 0
var death_current_combo: int = 0

var has_shield: bool = false
var shield_instance: Node2D = null

func _ready():
	add_to_group("enemies")
	# Hide the placeholder ColorRect
	if has_node("ColorRect"):
		$ColorRect.visible = false
	
	# Initial setup
	start_x = position.x
	start_y = position.y
	initial_scale = scale * 1.5 # Overall scale increase by 50%
	max_health = health
	
	if movement_type == MovementType.RAVEN:
		_update_raven_target()
		raven_direction = (raven_target_pos - position).normalized()
		var lane_center = 400.0 if position.x < 800 else 1200.0
		raven_sidestep_dir = 1.0 if position.x < lane_center else -1.0
	
	# Ensure all potential animated sprites are connected to the death logic
	for sprite_name in ["niaoren", "yuren", "body", "AnimatedSprite2D"]:
		if has_node(sprite_name):
			var s = get_node(sprite_name)
			if s is AnimatedSprite2D and not s.animation_finished.is_connected(_on_animation_finished):
				s.animation_finished.connect(_on_animation_finished)
	
	# Ensure correct sprite is active and playing
	update_visuals()
	var active_sprite = _get_active_sprite()
	if active_sprite is AnimatedSprite2D:
		active_sprite.play("default")

	# Determine lane based on position
	player_lane = 1 if position.x < 800 else 2

	# Randomly give shield to some enemies (e.g., 20% chance)
	if randf() < 0.2:
		apply_shield()

func apply_shield():
	if not shield_scene or has_shield: return

	has_shield = true
	shield_instance = shield_scene.instantiate()
	add_child(shield_instance)

	# Adjust shield size to match enemy
	var sprite = _get_active_sprite()
	if sprite:
		# Calculate the size of the sprite
		var sprite_size = Vector2.ZERO
		if sprite is AnimatedSprite2D:
			var frames = sprite.sprite_frames
			if frames:
				var tex = frames.get_frame_texture(sprite.animation, sprite.frame)
				if tex:
					sprite_size = tex.get_size() * sprite.scale
		elif sprite is Sprite2D:
			if sprite.texture:
				sprite_size = sprite.texture.get_size() * sprite.scale

		if sprite_size != Vector2.ZERO:
			# Shield.tscn seems to be around 256x256 or based on a texture
			# We want the shield to be slightly larger than the sprite
			var max_dim = max(sprite_size.x, sprite_size.y)
			# Assuming the shield's visual part is roughly 256 pixels in its own scene
			var target_shield_scale = (max_dim * 1.2) / 256.0
			shield_instance.scale = Vector2.ONE * target_shield_scale

			# Center the shield on the sprite's position
			shield_instance.position = sprite.position
		else:
			shield_instance.scale = Vector2.ONE * 0.5
	else:
		shield_instance.scale = Vector2.ONE * 0.5

	shield_instance.z_index = 1 # Show in front of enemy

func _update_raven_target():
	var main = get_tree().root.find_child("Main", true, false)
	if main:
		var target_player = main.get_player(player_lane)
		if target_player:
			raven_target_pos = target_player.global_position
		else:
			raven_target_pos = Vector2(400 if player_lane == 1 else 1200, 700)
	else:
		raven_target_pos = Vector2(400 if player_lane == 1 else 1200, 700)

func _process(delta):
	if is_dying:
		return
		
	time_passed += delta

	# Only move after spawn offset delay
	if time_passed < spawn_offset:
		return

	var t = time_passed - spawn_offset

	match movement_type:
		MovementType.STRAIGHT:
			# Apply significant acceleration for STRAIGHT type
			var current_speed = speed + (t * 200.0) 
			position.y += current_speed * delta
		MovementType.SINE:
			position.y += speed * delta
			position.x = start_x + sin(t * frequency) * amplitude
		MovementType.ZIGZAG:
			position.y += speed * delta
			# Smooth zigzag using a triangle wave
			var zigzag = abs(fmod(t * frequency, 4.0) - 2.0) - 1.0
			position.x = start_x + zigzag * amplitude
		MovementType.CIRCLE:
			# Circular motion around a moving center
			var moving_y = start_y + (t * speed)
			position.y = moving_y + sin(t * frequency) * amplitude
			position.x = start_x + cos(t * frequency) * amplitude
		MovementType.RAVEN:
			_process_raven_movement(delta)

	_apply_separation(delta)
	_enforce_boundaries()

func _apply_separation(delta):
	# Simple separation logic to prevent enemies from overlapping
	var enemies = get_tree().get_nodes_in_group("enemies")
	var push_vector = Vector2.ZERO
	var separation_dist = 80.0 # Increased from 60 to give more personal space
	var push_strength = 250.0 # Slightly increased
	
	for other in enemies:
		if other == self or not is_instance_valid(other):
			continue
			
		# Only separate within the same lane
		if other.player_lane != self.player_lane:
			continue
			
		var dist = global_position.distance_to(other.global_position)
		if dist < separation_dist and dist > 0:
			var diff = global_position - other.global_position
			var dir = diff.normalized()
			
			# Horizontal push is always active
			push_vector.x += dir.x * (1.0 - dist / separation_dist)
			
			# Vertical push is much weaker to prevent the "acceleration train" effect
			# but still exists to help minor overlaps
			push_vector.y += dir.y * (1.0 - dist / separation_dist) * 0.2
			
	if push_vector != Vector2.ZERO:
		position += push_vector * push_strength * delta

func _enforce_boundaries():
	# Lane 1: 0 - 800, Lane 2: 800 - 1600
	var min_x = 0.0 if player_lane == 1 else 800.0
	var max_x = 800.0 if player_lane == 1 else 1600.0
	
	# Special handling for Raven: allow it to fly out of outer boundaries in State 2
	if movement_type == MovementType.RAVEN and raven_state >= 1:
		# Still prevent crossing the middle divider (800)
		if player_lane == 1:
			position.x = min(position.x, 800.0 - 20)
		else:
			position.x = max(position.x, 800.0 + 20)
	else:
		# Normal clamping for all other cases
		position.x = clamp(position.x, min_x + 20, max_x - 20)
	
	# Cleanup if far off screen vertically
	var main = get_tree().root.find_child("Main", true, false)
	if main and main.world:
		var cam_y = main.world.camera_y
		if position.y > cam_y + 1000 or position.y < cam_y - 1000:
			queue_free()
		
		# Extra cleanup for Raven flying off sides
		if movement_type == MovementType.RAVEN:
			if position.x < -400 or position.x > 2000:
				queue_free()

func _process_raven_movement(delta):
	var main = get_tree().root.find_child("Main", true, false)
	var cam_y = 400.0
	if main and main.world:
		cam_y = main.world.camera_y

	match raven_state:
		0: # Dive
			# Use constant direction to fly through the target point
			position += raven_direction * speed * 2.0 * delta
			
			# Check if reached lower half
			if position.y > cam_y + 100:
				raven_state = 1
				raven_timer = 0.5 # Sidestep duration
		1: # Sidestep
			raven_timer -= delta
			position.x += raven_sidestep_dir * speed * delta
			position.y += speed * 0.5 * delta # Slight downward drift
			
			if raven_timer <= 0:
				raven_state = 2
				_update_raven_target() # Update target for second charge
				raven_direction = (raven_target_pos - position).normalized()
		2: # Second Charge
			# Use constant direction to fly through the second target
			position += raven_direction * speed * 2.5 * delta
			
			# Cleanup if flies off bottom or sides after second charge
			if position.y > cam_y + 600 or position.x < -300 or position.x > 1900:
				queue_free()

func _get_active_sprite():
	# Explicitly map movement types to sprites
	var m_type = int(movement_type)
	
	if m_type == 0 or m_type == 1: # STRAIGHT (0) or SINE (1)
		if has_node("yuren"):
			return $yuren
	else: # All other types (ZIGZAG, CIRCLE, RAVEN)
		if has_node("niaoren"):
			return $niaoren
			
	# Fallback chain
	if has_node("niaoren"): return $niaoren
	if has_node("yuren"): return $yuren
	if has_node("body"): return $body
	if has_node("AnimatedSprite2D"): return $AnimatedSprite2D
		
	return null

func update_visuals():
	var sprite = _get_active_sprite()
	if not sprite:
		return
	
	# Reset all modulations to pure white to prevent blue stacking/tinting
	self.modulate = Color.WHITE
	self.self_modulate = Color.WHITE
	sprite.modulate = Color.WHITE
	sprite.self_modulate = Color.WHITE

	if is_dying:
		return
	
	# Hide all possible sprite nodes and extra visuals
	if has_node("yuren"): $yuren.visible = false
	if has_node("niaoren"): $niaoren.visible = false
	if has_node("body"): $body.visible = false
	if has_node("AnimatedSprite2D"): $AnimatedSprite2D.visible = false
	if has_node("Shadow"): $Shadow.visible = true # Restore shadow visibility
	
	# Show ONLY the active one
	sprite.visible = true
	
	# Ensure the active sprite is fully opaque
	sprite.modulate.a = 1.0
	
	# Ensure default animation is playing
	if sprite is AnimatedSprite2D and sprite.sprite_frames.has_animation("default"):
		if sprite.animation != "default":
			sprite.play("default")

	# Apply special status visuals
	if is_bubble:
		# Use self_modulate for bubble to avoid affecting child/parent stacking if any
		sprite.modulate = Color(0.7, 0.9, 1.0, 1.0) 
		# Don't return here! Continue to apply scaling logic below
	elif is_fever_ball:
		sprite.modulate = Color(0, 0.5, 1)

	# Visual feedback: scale down based on health (clamped to 0)
	var health_ratio = clamp(float(health) / float(max_health), 0.0, 1.0)
	var scale_factor = 0.5 + health_ratio * 0.5
	var final_scale = initial_scale * scale_factor
	
	if is_bubble:
		final_scale *= 1.3
		
	# Apply final scale
	if movement_type == MovementType.RAVEN:
		scale = initial_scale
	else:
		scale = final_scale

func take_damage(amount, source_player_id: int = 0, current_combo: int = 0):
	# Check if enemy is actually on screen before allowing damage
	var main = get_tree().root.find_child("Main", true, false)
	if main and main.world:
		var cam_y = main.world.camera_y
		# A generous buffer: only take damage if within 450 pixels of camera center
		# (Screen height is 800, so 400 is the edge, 450 allows just-entering enemies)
		if abs(global_position.y - cam_y) > 450:
			return

	if is_bubble:
		is_bubble = false
		update_visuals()
		# Flash bubble pop
		var pop_tween = create_tween()
		pop_tween.tween_property(self, "modulate:a", 1.0, 0.1)
		return

	if has_shield:
		# Shield absorbs one hit
		has_shield = false
		if shield_instance:
			# Play a small "shatter" effect or just fade out
			var shield_tween = create_tween()
			shield_tween.tween_property(shield_instance, "modulate:a", 0.0, 0.2)
			shield_tween.tween_callback(shield_instance.queue_free)

		# Optional: small flash on enemy but no health reduction
		var sprite = _get_active_sprite()
		if sprite:
			var flash_tween = create_tween()
			flash_tween.tween_property(sprite, "modulate", Color(2.0, 2.0, 5.0), 0.1) # Blue-ish flash
			flash_tween.chain().tween_callback(update_visuals)
		return

	health -= amount
	update_visuals()

	# Damage flash
	var sprite = _get_active_sprite()
	if not sprite: sprite = self
	
	var flash_tween = create_tween()
	flash_tween.tween_property(sprite, "modulate", Color(5.0, 5.0, 5.0), 0.05)
	flash_tween.chain().tween_callback(update_visuals)

	if health <= 0:
		is_dying = true
		death_source_player_id = source_player_id
		death_current_combo = current_combo
		
		# Stop any movement and collisions
		set_physics_process(false)
		collision_layer = 0
		collision_mask = 0
		
		# Stop any active damage flashes and tweens
		var anim_sprite = _get_active_sprite()
		if not anim_sprite: anim_sprite = self
		
		# Kill all active tweens on this object to stop the "glow" flash
		var tweens = get_tree().get_processed_tweens()
		for t in tweens:
			if t.is_valid() and t.is_running():
				# Unfortunately we can't easily check if a tween targets this specific object
				# without more complex logic, but we can reset the modulate manually
				pass
		
		# Force reset modulation and stop flash
		update_visuals() 
		
		# Play destroy animation
		if anim_sprite is AnimatedSprite2D:
			var anims = anim_sprite.sprite_frames
			if anims.has_animation("destroy"):
				anim_sprite.animation = "destroy"
				anim_sprite.sprite_frames.set_animation_loop("destroy", false)
				anim_sprite.play("destroy")
			elif anims.has_animation("destory"): # Support typo
				anim_sprite.animation = "destory"
				anim_sprite.sprite_frames.set_animation_loop("destory", false)
				anim_sprite.play("destory")
			else:
				_finalize_death(source_player_id, current_combo)
		else:
			_finalize_death(source_player_id, current_combo)

func _on_animation_finished():
	if is_dying:
		var sprite = _get_active_sprite()
		if sprite is AnimatedSprite2D:
			var anim_name = sprite.animation
			if anim_name == "destroy" or anim_name == "destory":
				_finalize_death(death_source_player_id, death_current_combo)

func _finalize_death(source_player_id: int = 0, current_combo: int = 0):
	# Notify player for energy gain
	var main = get_tree().root.find_child("Main", true, false)
	if main:
		var player = main.get_player(source_player_id)
		if player and player.has_method("gain_energy"):
			var gain = 2.0 # Increased from 1.0 to 2.0 for faster testing
			if player.has_method("is_in_fever") and player.is_in_fever():
				gain *= 2.0
			player.gain_energy(gain)

			if is_fever_ball:
				player.fever_time = 10.0 # 10 seconds of fever

	# Update HUD combo display and trigger fireballs
	if main and main.has_method("update_player_combo"):
		main.update_player_combo(source_player_id, current_combo + 1, global_position)

	_spawn_death_vfx()
	explode(source_player_id, current_combo + 1)
	queue_free()

func _spawn_death_vfx():
	if not death_vfx_scene: return

	var vfx = death_vfx_scene.instantiate()
	vfx.global_position = global_position

	# Try to get the texture from active sprite to pass to particles
	var sprite = _get_active_sprite()
	if sprite:
		var tex: Texture2D = null
		if sprite is AnimatedSprite2D:
			var frames = sprite.sprite_frames
			if frames:
				tex = frames.get_frame_texture(sprite.animation, sprite.frame)
		elif sprite is Sprite2D:
			tex = sprite.texture

		if tex and vfx.process_material is ShaderMaterial:
			vfx.process_material.set_shader_parameter("sprite_texture", tex)
			# Scale emission box by sprite scale
			var base_size = 30.0
			if tex:
				base_size = max(tex.get_width(), tex.get_height()) * 0.2
			vfx.process_material.set_shader_parameter("emission_box_extents", base_size * scale.x)

	get_parent().add_child(vfx)

func explode(source_player_id: int, combo_count: int):
	if explosion_scene:
		var explosion = explosion_scene.instantiate()
		explosion.global_position = global_position
		explosion.source_player_id = source_player_id
		explosion.combo_count = combo_count

		# Explosion size increases slightly with combo
		var power = 3.0 + min(combo_count * 0.2, 3.0)

		if combo_count > 1: # Part of a chain
			explosion.damage = 1 # Chain damage is 1

		if explosion.has_method("set"):
			explosion.explosion_scale = power

		get_parent().add_child(explosion)

func _on_body_entered(body):
	if body.is_in_group("players"):
		if is_death:
			var main = get_tree().root.find_child("Main", true, false)
			if main: main.trigger_game_over("DEATH")
			return

		if body.has_method("take_damage"):
			body.take_damage(1)
		
		# Ravens don't get destroyed on contact with player
		if movement_type != MovementType.RAVEN:
			queue_free()
