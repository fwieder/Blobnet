extends Camera2D
## Verschieben und Zoomen: Maus, Trackpad und Tasten.

const ZOOM_MIN := 0.13
const ZOOM_MAX := 2.0
const TASTEN_TEMPO := 700.0

var ziel_zoom := 1.0
var rand := 1500.0        ## So weit darf die Kamera vom Kern weg
var aktiv := false        ## Beim Titelbild steht sie still
var _flug: Tween


func _process(delta: float) -> void:
	if not aktiv:
		return
	var richtung := Vector2(
		_taste(KEY_D, KEY_RIGHT) - _taste(KEY_A, KEY_LEFT),
		_taste(KEY_S, KEY_DOWN) - _taste(KEY_W, KEY_UP))
	verschieben(richtung.limit_length() * TASTEN_TEMPO * delta)
	if not is_equal_approx(zoom.x, ziel_zoom):
		# Der Punkt unter der Maus bleibt beim Zoomen stehen.
		var maus := get_viewport().get_mouse_position() - get_viewport_rect().size / 2.0
		var neu := lerpf(zoom.x, ziel_zoom, 1.0 - exp(-14.0 * delta))
		if absf(neu - ziel_zoom) < 0.001:
			neu = ziel_zoom
		position += maus / zoom.x - maus / neu
		zoom = Vector2(neu, neu)
		_begrenzen()


func _taste(a: Key, b: Key) -> float:
	return 1.0 if Input.is_physical_key_pressed(a) or Input.is_physical_key_pressed(b) else 0.0


## Verschiebung in Bildschirm-Pixeln
func verschieben(pixel: Vector2) -> void:
	if _flug and pixel != Vector2.ZERO:
		_flug.kill()
	position += pixel / zoom.x
	_begrenzen()


func _begrenzen() -> void:
	position = position.limit_length(rand)


## Gleitet in kurzer Zeit zu einer Stelle. Eigenes Verschieben oder Zoomen bricht das ab.
func fliegen(ort: Vector2, neuer_zoom: float) -> void:
	var von := position
	var zoom_von := zoom.x
	if _flug:
		_flug.kill()
	_flug = create_tween().set_trans(Tween.TRANS_SINE)
	_flug.tween_method(func(t: float) -> void: setzen(von.lerp(ort, t), lerpf(zoom_von, neuer_zoom, t)), 0.0, 1.0, 0.35)


func setzen(ort: Vector2, neuer_zoom: float) -> void:
	position = ort
	ziel_zoom = neuer_zoom
	zoom = Vector2(neuer_zoom, neuer_zoom)


func zoomen(faktor: float) -> void:
	if _flug:
		_flug.kill()
	ziel_zoom = clampf(ziel_zoom * faktor, ZOOM_MIN, ZOOM_MAX)


func _unhandled_input(event: InputEvent) -> void:
	if not aktiv:
		return
	# Rollen und Zoomen ueber einem Fenster gehoert dem Fenster, auch wenn es dort nichts mehr zu rollen gibt.
	var rollen: bool = event is InputEventGesture or (event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_LEFT, MOUSE_BUTTON_WHEEL_RIGHT])
	if rollen and get_viewport().gui_get_hovered_control() != null:
		return
	if event is InputEventMouseButton and event.pressed:
		var staerke: float = event.factor if event.factor > 0.0 else 1.0
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoomen(pow(1.12, staerke))
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoomen(pow(1.12, -staerke))
	elif event is InputEventMagnifyGesture:
		zoomen(event.factor)
	elif event is InputEventPanGesture:
		verschieben(event.delta * 18.0)
	elif event is InputEventMouseMotion:
		if event.button_mask & (MOUSE_BUTTON_MASK_RIGHT | MOUSE_BUTTON_MASK_MIDDLE):
			verschieben(-event.relative)
