class_name Browser
extends RefCounted
## A real web page as a texture, for the computer in the dollhouse and for the smartphone.
## Android's own WebView draws it, through addons/house_browser. Nothing else has one, so
## there `missing()` says why and everything else does nothing.

const SEARCH := "https://duckduckgo.com/?q="
const HOME := "https://duckduckgo.com/"
const BACKSPACE := 67  # Android's numbers
const ENTER := 66

static var only: Browser  # one page at a time is all that a headset should have to draw

var texture: Texture2D
var size := Vector2i.ZERO
var user: Object  # whose screen it is on
var visited: Array[String] = []  # the sites, for whoever reads along. It is kept nowhere.
var _android: Object
var _shown := {}  # materials that show it
var _last := ""


static func get_one() -> Browser:
	if only == null:
		only = Browser.new()
		if Engine.has_singleton("HouseBrowser"):
			only._android = Engine.get_singleton("HouseBrowser")
	return only


## Why there is no browser here, or nothing.
func missing() -> String:
	if _android == null:
		return "This device has no browser."
	return "" if _android.engine() != "" else "This headset has no WebView."


## `css` is how many of its own pixels the page is wide: fewer make everything larger.
func open(by: Object, pixels: Vector2i, css: int, url: String) -> void:
	user = by
	if _android == null:
		return
	if texture == null:
		texture = ExternalTexture.new()
	texture.size = Vector2(pixels)
	size = pixels
	_shown.clear()
	_android.open(texture.get_external_texture_id(), pixels.x, pixels.y, roundi(160.0 * pixels.x / css), url)


func close() -> void:
	user = null
	if _android != null:
		_android.close()


## After a crash the next one who looks at the page opens it anew.
func forget(by: Object) -> void:
	if user == by and not is_open(by):
		user = null


func is_open(by: Object) -> bool:
	return user == by and _android != null and _android.is_open()


## Once a frame, for whoever has it. True once there is something to see.
func show_on(material: ShaderMaterial) -> bool:
	if _android == null or not _android.is_open():
		return false
	var reading: PackedFloat32Array = _android.update()
	if reading.size() == 4:
		material.set_shader_parameter("reading", Vector4(reading[0], reading[1], reading[2], reading[3]))
		if not _shown.has(material):
			_shown[material] = true
			material.set_shader_parameter("page", texture)
	var now := site(address())
	if now != _last:
		_last = now
		if now != "" and now not in visited:
			visited.append(now)
	return _shown.has(material)


## What someone typed as an address, or as something to look for.
static func meant(text: String) -> String:
	text = text.strip_edges()
	if text == "":
		return HOME
	if text.begins_with("https://"):
		return text
	if text.begins_with("http://"):
		return "https://" + text.substr(7)
	var host := text.get_slice("/", 0)
	if " " not in text and "." in host and not host.begins_with(".") and not host.ends_with("."):
		return "https://" + text
	return SEARCH + text.uri_encode()


static func site(url: String) -> String:
	return url.get_slice("://", 1).get_slice("/", 0).get_slice("?", 0).trim_prefix("www.") if url.begins_with("http") else ""


func address() -> String: return _android.address() if _android != null else ""
func title() -> String: return _android.title() if _android != null else ""
func trouble() -> String: return _android.trouble() if _android != null else missing()
func progress() -> int: return _android.progress() if _android != null else 0
func writable() -> bool: return _android != null and _android.writable()
func can_back() -> bool: return _android != null and _android.can_back()


func go(text: String) -> void:
	if _android != null:
		_android.go(meant(text))


func back() -> void:
	if _android != null:
		_android.back()


func rest(on: bool) -> void:
	if _android != null:
		_android.rest(on)


## `at` is from 0 to 1 over the page. 0 is down, 1 is moved, 2 is up.
func touch(what: int, at: Vector2) -> void:
	if _android != null:
		_android.touch(what, at.x * size.x, at.y * size.y)


func hover(at: Vector2) -> void:
	if _android != null:
		_android.hover(at.x * size.x, at.y * size.y)


func scroll(at: Vector2, clicks: float) -> void:
	if _android != null:
		_android.scroll(at.x * size.x, at.y * size.y, clicks)


func type(text: String) -> void:
	if _android == null:
		return
	match text:
		"\b": _android.key(BACKSPACE)
		"\n": _android.key(ENTER)
		_: _android.type(text)
