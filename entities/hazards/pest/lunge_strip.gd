class_name LungeStrip
extends MeshInstance3D
## The red strip on the ground that shows where a pest's lunge will hit: as wide as
## it reaches to each side, with a rounded end, cut off flat at a safe zone's edge.
## It's faint with a stronger edge, and a stronger red fills it from the pest
## outwards.
##
## Its Pest makes it, calls lay() each frame of the wind-up, and shows and hides it.
## top_level, so it stays where it was last laid while the pest lunges along it, and
## never tilts or shakes with it.
##
## One flat square, scaled to size; its shader draws the shape, so laying it again
## builds nothing.

const SHADER_CODE := "
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;

uniform vec4 color : source_color = vec4(1.0);
// How far the pest goes, how far the strip is drawn, and half its width (m).
uniform float travel = 1.0;
uniform float reach = 1.0;
uniform float half_width = 0.5;
// How much of it is filled (0 to 1).
uniform float fill = 0.0;
uniform float faint_alpha = 0.25;
uniform float edge_alpha = 0.8;
uniform float fill_alpha = 0.6;
uniform float edge_width = 0.09;

void fragment() {
	// Metres to the side, and ahead of the pest.
	vec2 at = vec2((UV.x - 0.5) * 2.0 * half_width, (1.0 - UV.y) * reach);
	// How far inside the outline it is.
	float inside = min(half_width - length(vec2(at.x, max(at.y - travel, 0.0))), reach - at.y);
	float blur = max(0.6 * (fwidth(at.x) + fwidth(at.y)), 0.0001);
	float filled = fill >= 1.0 ? 1.0 : 1.0 - smoothstep(-blur, 0.0, at.y - fill * reach);
	float strength = mix(faint_alpha, fill_alpha, filled);
	strength = mix(max(edge_alpha, strength), strength, smoothstep(edge_width - blur, edge_width, inside));
	ALBEDO = color.rgb;
	ALPHA = strength * smoothstep(0.0, blur, inside);
}
"

## The square and the shader, the same for every strip.
static var _square: PlaneMesh
static var _shader: Shader

var _material := ShaderMaterial.new()


func _init() -> void:
	if _square == null:
		_square = PlaneMesh.new()
		# From the origin to 1 m ahead (-Z).
		_square.size = Vector2.ONE
		_square.center_offset = Vector3(0, 0, -0.5)
		_shader = Shader.new()
		_shader.code = SHADER_CODE
	mesh = _square
	_material.shader = _shader
	# Always over the sight circles, which are see-through too.
	_material.render_priority = 1
	material_override = _material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	top_level = true
	visible = false


## Its colour, and how opaque (0 to 1) it is where it isn't filled yet, along its
## edge, and where it's filled.
func set_look(color: Color, faint_alpha: float, edge_alpha: float, fill_alpha: float) -> void:
	_material.set_shader_parameter(&"color", color)
	_material.set_shader_parameter(&"faint_alpha", faint_alpha)
	_material.set_shader_parameter(&"edge_alpha", edge_alpha)
	_material.set_shader_parameter(&"fill_alpha", fill_alpha)


## Lays it from [param from] (world) along [param way] (flat, unit), for a pest that
## goes [param travel] m and hits [param half_width] m all round, drawn no further
## than [param reach] m. [param fill] is how much of it is filled (0 to 1).
func lay(from: Vector3, way: Vector3, travel: float, reach: float, half_width: float, fill: float) -> void:
	# Never quite nothing: a node can't be scaled to 0.
	reach = maxf(reach, 0.001)
	half_width = maxf(half_width, 0.001)
	global_transform = Transform3D(Basis(Vector3.UP, atan2(-way.x, -way.z))
			* Basis.from_scale(Vector3(half_width * 2.0, 1.0, reach)), from)
	_material.set_shader_parameter(&"travel", travel)
	_material.set_shader_parameter(&"reach", reach)
	_material.set_shader_parameter(&"half_width", half_width)
	_material.set_shader_parameter(&"fill", clampf(fill, 0.0, 1.0))


## How much of it is filled (0 to 1).
func filled() -> float:
	return _material.get_shader_parameter(&"fill")


## How opaque the filled part is (0 to 1).
func fill_alpha() -> float:
	return _material.get_shader_parameter(&"fill_alpha")
