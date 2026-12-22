@tool
class_name ToyMaterial
extends RefCounted
## Makes the handmade toy material (common/shaders/toy.gdshader): one colour,
## darker and cooler at the bottom, lighter and warmer at the top.
##
## Its shader parameters are [code]base_color[/code],
## [code]gradient_bottom[/code], [code]gradient_top[/code],
## [code]shade[/code] and [code]variation[/code].

const SHADER := preload("res://common/shaders/toy.gdshader")
## The most an object's brightness changes for where it stands, as a share
## either way.
const VARIATION := 0.08


## A new toy material in [param color]. Its gradient runs from the height
## [param bottom] to [param top] (m, in the mesh's own space), and the bottom
## is darker by the share [param shade]. With [param vary], each object (or
## MultiMesh instance) is slightly brighter or darker for where it stands, so a
## row of them isn't uniform: turn it off where the colour means something.
static func make(color: Color, bottom: float, top: float, shade := 0.34, vary := true) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = SHADER
	material.set_shader_parameter(&"base_color", color)
	material.set_shader_parameter(&"gradient_bottom", bottom)
	material.set_shader_parameter(&"gradient_top", top)
	material.set_shader_parameter(&"shade", shade)
	material.set_shader_parameter(&"variation", VARIATION if vary else 0.0)
	return material
