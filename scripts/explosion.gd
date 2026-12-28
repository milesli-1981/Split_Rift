extends Area2D

@export var damage: int = 1
@export var lifetime: float = 0.5
@export var explosion_scale: float = 3.0

var source_player_id: int = 0
var combo_count: int = 0

func _ready():
	# Update particle visual scale
	var particles = get_node_or_null("ExplosionParticles")
	if particles:
		particles.process_material = particles.process_material.duplicate()
		particles.process_material.scale_min *= (explosion_scale * 0.5)
		particles.process_material.scale_max *= (explosion_scale * 0.5)
		particles.emitting = true
	
	# Match the collision shape radius * scale for immediate check
	_apply_damage()

	# Self-destruct after the particles finish
	get_tree().create_timer(0.5).timeout.connect(queue_free)

func _apply_damage():
	# Use a circle query to be more reliable than get_overlapping_areas
	# which can be finicky in the first few frames
	var space_state = get_world_2d().direct_space_state
	var query = PhysicsShapeQueryParameters2D.new()

	# Match the collision shape radius * scale
	var shape = CircleShape2D.new()
	shape.radius = 60.0 * explosion_scale

	query.shape = shape
	query.transform = global_transform
	query.collision_mask = 1 # Enemies should be on layer 1
	query.collide_with_areas = true
	query.collide_with_bodies = false

	var results = space_state.intersect_shape(query)
	for result in results:
		var collider = result.collider
		if collider.is_in_group("enemies"):
			if collider.has_method("take_damage"):
				collider.take_damage(damage, source_player_id, combo_count)
