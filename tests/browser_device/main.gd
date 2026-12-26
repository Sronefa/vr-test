extends Node3D
## Runs on an Android emulator, see .github/workflows/browser.yml. It opens pages with the
## game's own browser and shader, uses them, and looks at the pixels of what comes out.

const PAGE := """<html><head><meta name=viewport content='width=device-width'><title>start</title><script>var red=false</script></head>
<body style='margin:0;background:#00c000;height:3000px'>
<input id=i style='position:absolute;left:40px;top:40px;width:300px;height:60px;font-size:30px' oninput='document.title=this.value'>
<div style='position:absolute;left:0;top:200px;width:50%%;height:200px;background:#0000ff' onclick="red=!red;document.body.style.background=red?'#ff0000':'#00c000'"></div>
<form action='https://example.com/' style='position:absolute;top:120px'><input id=f name=q></form>
</body></html>"""

var web := Browser.get_one()
var glass := ShaderMaterial.new()
var frames := 0
var pictures := 0
var failed := 0


func _ready() -> void:
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.keep_aspect = Camera3D.KEEP_HEIGHT
	camera.size = 3.0
	camera.position.z = 2.0
	add_child(camera)
	glass.shader = load("res://web.gdshader")
	var quad := MeshInstance3D.new()
	quad.mesh = QuadMesh.new()
	# As wide as the window, whatever shape that has.
	var window := get_viewport().get_visible_rect().size
	quad.mesh.size = Vector2(3.0 * window.x / window.y, 3)
	quad.material_override = glass
	add_child(quad)
	_run()


func _process(_dt: float) -> void:
	frames += 1
	if web.show_on(glass):
		pictures += 1
		glass.set_shader_parameter("pages", true)


func check(ok: bool, what: String) -> void:
	failed += int(not ok)
	print("BROWSER %s %s" % ["ok" if ok else "FAIL", what])


func wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func until(what: Callable, seconds: float) -> bool:
	var end := Time.get_ticks_msec() + int(seconds * 1000)
	while Time.get_ticks_msec() < end:
		if what.call():
			return true
		await get_tree().process_frame
	return false


func picture() -> Image:
	await RenderingServer.frame_post_draw
	return get_viewport().get_texture().get_image()


func pixel(at: Vector2) -> Color:
	var image := await picture()
	return image.get_pixelv(Vector2i(at * Vector2(image.get_size())))


## The emulator is slow, and an old one shows a page seconds after it changed.
func becomes(at: Vector2, color: Color) -> Color:
	var seen := await pixel(at)
	var end := Time.get_ticks_msec() + 30000
	while not like(seen, color) and Time.get_ticks_msec() < end:
		await wait(0.5)
		seen = await pixel(at)
	print("BROWSER the picture took %.1f s more" % ((Time.get_ticks_msec() - end + 30000) / 1000.0))
	return seen


func like(a: Color, b: Color) -> bool:
	return absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b) < 0.25


## Into the log, a line at a time.
func send(what: String) -> void:
	var image := await picture()
	image.resize(640, 640 * image.get_height() / image.get_width())
	var text := Marshalls.raw_to_base64(image.save_jpg_to_buffer(0.6))
	for i in range(0, text.length(), 900):
		print("PICTURE %s %05d %s" % [what, i / 900, text.substr(i, 900)])
		if i % 9000 == 0:
			await get_tree().process_frame


func tap(at: Vector2) -> void:
	web.touch(0, at)
	await wait(0.1)
	web.touch(2, at)
	await wait(1.0)


func _run() -> void:
	await wait(1.0)
	print("BROWSER engine: ", web._android.engine() if web._android != null else "no plugin")
	check(web.missing() == "", "there is a browser: " + web.missing())
	web.open(self, Vector2i(1024, 768), 640, "data:text/html;base64," + Marshalls.utf8_to_base64(PAGE.replace("%%", "%")))
	check(await until(func() -> bool: return pictures > 0 and web.title() == "start", 60.0), "the page is there (%s, %s)" % [web.title(), web.trouble()])
	await wait(2.0)
	# 640 by 480 of the page's own pixels.
	var body := await becomes(Vector2(0.9, 0.6), Color(0, 0.75, 0))
	if not like(body, Color(0, 0.75, 0)):
		for how in 7:
			var before := pictures
			web._android.nudge(how)
			body = await becomes(Vector2(0.9, 0.6), Color(0, 0.75, 0))
			print("BROWSER nudge %d: %s, %d pictures" % [how, body, pictures - before])
			if like(body, Color(0, 0.75, 0)):
				break
	var box := await becomes(Vector2(0.25, 0.6), Color(0, 0, 1))
	check(like(body, Color(0, 0.75, 0)), "its background is green: %s" % body)
	check(like(box, Color(0, 0, 1)), "its box is blue, on the left: %s" % box)
	check(not web.writable(), "nothing to write in yet")
	await tap(Vector2(0.25, 0.6))
	body = await becomes(Vector2(0.9, 0.6), Color(1, 0, 0))
	check(like(body, Color(1, 0, 0)), "touching the box turns it red: %s" % body)
	# The page stands still after each: the last picture of it must not be left waiting.
	var late := 0
	for i in 14:
		await tap(Vector2(0.25, 0.6))
		var wanted := Color(1, 0, 0) if i % 2 == 1 else Color(0, 0.75, 0)
		late += int(not like(await pixel(Vector2(0.9, 0.6)), wanted))
	body = await becomes(Vector2(0.9, 0.6), Color(1, 0, 0))
	check(like(body, Color(1, 0, 0)), "and back and forth, %d of 14 later than a second: %s" % [late, body])
	await tap(Vector2(0.3, 0.145))
	check(await until(web.writable, 5.0), "touching the field asks for text")
	web.type("Hi, you@")
	check(await until(func() -> bool: return web.title() == "Hi, you@", 30.0), "typing arrives: " + web.title())
	var typed := Time.get_ticks_msec()
	web.type("\b")
	web.type("é")
	check(await until(func() -> bool: return web.title() == "Hi, youé", 30.0), "so do backspace and accents: " + web.title())
	print("BROWSER that took %d ms" % (Time.get_ticks_msec() - typed))
	# Accents, letters and erasing in one go: nothing may overtake anything.
	for i in 12:
		for letter: String in ["a", "\b", "é", "\b", "ç", "b", "\b", "è"]:
			web.type(letter)
	var mixed := "Hi, youé" + "çè".repeat(12)
	check(await until(func() -> bool: return web.title() == mixed, 30.0), "fast typing stays in order: " + web.title())
	await send("typed")
	web.scroll(Vector2(0.7, 0.8), -3.0)
	await wait(1.5)
	body = await becomes(Vector2(0.25, 0.75), Color(1, 0, 0))
	check(like(body, Color(1, 0, 0)), "the wheel moves the page: %s" % body)
	var began := frames
	await wait(3.0)
	print("BROWSER frames a second: %.0f" % ((frames - began) / 3.0))
	web.go("example.com")
	check(await until(func() -> bool: return web.title() == "Example Domain", 120.0), "a page from the internet: %s, %s" % [web.title(), web.trouble()])
	await wait(0.5)
	check(web.visited == ["example.com"], "and it knows where you were: %s" % [web.visited])
	check(await until(web.can_back, 5.0), "you can go back")
	for site: String in ["en.wikipedia.org/wiki/Dollhouse", "how tall is a mouse", "m.youtube.com"]:
		web.go(site)
		await wait(1.0)
		await until(func() -> bool: return web.progress() == 100, 120.0)
		await wait(4.0)
		print("BROWSER %s: %s, %s, %s" % [site, web.title(), web.address(), web.trouble()])
		await send(site.validate_filename().replace(" ", "_").replace("/", "_"))
	web.go("nothing.invalid")
	check(await until(func() -> bool: return web.trouble() != "", 120.0), "a wrong address says so: " + web.trouble())
	# As on the smartphone, and the same thing again.
	web.open(self, Vector2i(512, 1024), 360, "https://example.com/")
	check(await until(func() -> bool: return web.title() == "Example Domain", 120.0), "it opens again in another size: " + web.trouble())
	await wait(2.0)
	await send("phone")
	web.close()
	await wait(1.0)
	check(not web.is_open(self), "it closes")
	print("BROWSER DONE failed=%d" % failed)
