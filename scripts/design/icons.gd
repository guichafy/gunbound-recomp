extends RefCounted
## Interface icons: one 24x24 path each, rasterized on demand in the asked
## colour. No image file and no text inside the drawing.

const PATHS := {
	"voltar": "<path d='M14.5 4 6.5 12l8 8' {s}/>",
	"seta-esq": "<path d='M15 4 7 12l8 8' {s}/>",
	"seta-dir": "<path d='M9 4l8 8-8 8' {s}/>",
	"seta-baixo": "<path d='M5 9l7 7 7-7' {s}/>",
	"seta-cima": "<path d='M5 15l7-7 7 7' {s}/>",
	"fechar": "<path d='M5 5l14 14M19 5 5 19' {s}/>",
	"mais": "<path d='M12 4v16M4 12h16' {s}/>",
	"ajustes": "<path d='M4 7h9M18 7h2M4 17h3M12 17h8' {s}/><circle cx='15.5' cy='7' r='2.6' {s}/><circle cx='9.5' cy='17' r='2.6' {s}/>",
	"loja": "<path d='M5 9h14l-1.2 11H6.2z' {f}/><path d='M8.5 9V7a3.5 3.5 0 0 1 7 0v2' {s}/>",
	"jogar": "<path d='M7 4.5v15l12.5-7.5z' {f}/>",
	"vida": "<path d='M12 20.5 4 12.6a5 5 0 0 1 8-5.8 5 5 0 0 1 8 5.8z' {f}/>",
	"mover": "<path d='M3 12h18M7 8l-4 4 4 4M17 8l4 4-4 4' {s}/>",
	"relogio": "<circle cx='12' cy='12' r='8.5' {s}/><path d='M12 7v5l3.5 2' {s}/>",
	"aleatorio": "<path d='M8.6 8.8a3.5 3.5 0 1 1 5 3.2c-1.1.6-1.6 1.2-1.6 2.6' {s}/><circle cx='12' cy='19' r='1.6' {f}/>",
	"chave": "<circle cx='8' cy='12' r='4' {s}/><path d='M12 12h9M18 12v4' {s}/>",
	"pronto": "<path d='M4.5 12.5l5 5L19.5 7' {s}/>",
	"passar": "<path d='M5 5l8 7-8 7zM17.5 5v14' {f}/><path d='M18 5v14' {s}/>",
	"virar": "<path d='M4 9h12a4 4 0 0 1 0 8h-5' {s}/><path d='M8 5 4 9l4 4' {s}/>",
	"camera": "<path d='M12 3v18M3 12h18M12 3l-3 3M12 3l3 3M12 21l-3-3M12 21l3-3M3 12l3-3M3 12l3 3M21 12l-3-3M21 12l-3 3' {s}/>",
	"mira": "<circle cx='12' cy='12' r='6.5' {s}/><path d='M12 2v6M12 16v6M2 12h6M16 12h6' {s}/>",
	"canal": "<path d='M4 5h16v11H11l-5 4v-4H4z' {f}/>",
	"moeda": "<circle cx='12' cy='12' r='8.5' {f}/>",
	"cadeado": "<path d='M5.5 11h13v9.5h-13z' {f}/><path d='M8 11V8a4 4 0 0 1 8 0v3' {s}/>",
	"sair": "<path d='M10 4H5v16h5M9 12h11M16 8l4 4-4 4' {s}/>",
	"ajuda": "<circle cx='12' cy='12' r='9' {s}/><path d='M9.6 9.6a2.5 2.5 0 1 1 3.6 2.3c-.9.5-1.2.9-1.2 1.8' {s}/><circle cx='12' cy='16.8' r='1.1' {f}/>",
	"vestir": "<path d='M8 4 3 7.5l2 4 2-1V20h10v-9.5l2 1 2-4L16 4c-.8 1.8-2.2 2.6-4 2.6S8.8 5.8 8 4z' {f}/>",
	"piloto": "<circle cx='12' cy='8' r='4.2' {f}/><path d='M4 20.5c.6-4.6 3.6-7 8-7s7.4 2.4 8 7z' {f}/>",
}
static var _cache: Dictionary = {}

static func texture(name: String, side: int, color: Color) -> ImageTexture:
	var key := "%s:%d:%s" % [name, side, color.to_html()]
	if _cache.has(key):
		return _cache[key]
	assert(PATHS.has(name), "Unknown icon: " + name)
	var ink := "#" + color.to_html(false)
	var stroke := "fill='none' stroke='%s' stroke-width='2.6' stroke-linecap='round' stroke-linejoin='round'" % ink
	var fill := "fill='%s' stroke='%s' stroke-width='1' stroke-linejoin='round'" % [ink, ink]
	var svg := "<svg xmlns='http://www.w3.org/2000/svg' width='24' height='24' viewBox='0 0 24 24'>" + str(PATHS[name]).replace("{s}", stroke).replace("{f}", fill) + "</svg>"
	var image := Image.new()
	image.load_svg_from_string(svg, side / 24.0 * 3.0)
	var result := ImageTexture.create_from_image(image)
	result.set_size_override(Vector2i(side, side))
	_cache[key] = result
	return result
