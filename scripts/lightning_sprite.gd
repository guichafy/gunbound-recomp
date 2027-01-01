extends "res://scripts/aduka_sprite.gd"
## Shared original atlas/quantized heading pipeline, without Aduka's vertical
## Facing reversal. Lightning SS supplies only an additive bullet8pl layer.
func projectile_layers(projectile: Dictionary, weapon: int, offset: Vector2 = Vector2.ZERO) -> Array:
	var layers: Array=super.projectile_layers(projectile,weapon,offset)
	var heading:=Physics.velocity_angle(projectile.get("fp_velocity",Physics.velocity_fp(projectile.get("velocity",Vector2.RIGHT))))
	for layer in layers:
		layer.flip_y=false
		layer.additive=weapon==2 or str(layer.sheet).ends_with("Light.png")
		layer.transform=Transform2D(-deg_to_rad(heading),Vector2(projectile.get("hit_pos",projectile.pos))+offset)
	return layers
