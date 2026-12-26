class_name Buehne
extends SubViewport
## Kleine Bühne für den Shop: zeigt den Piloten mit den gewählten Teilen, drehbar.

var pilot: Flieger; var kamera: Camera3D; var dreh := 0.6; var _art := ""; var _zeit := 0.0; var gezogen := 0.0
var _ziel := Vector3.ZERO; var _fern := 3.0; var _hoch := 0.9; var _sicht := 34.0

func baue(mat: ShaderMaterial) -> void:
	own_world_3d = true; transparent_bg = true; size = Vector2i(620, 560); msaa_3d = Viewport.MSAA_2X; render_target_update_mode = SubViewport.UPDATE_DISABLED; positional_shadow_atlas_size = 0
	var e := Environment.new(); e.background_mode = Environment.BG_CLEAR_COLOR; e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.78, 0.82, 1.0); e.ambient_light_energy = 0.75; e.tonemap_mode = Environment.TONE_MAPPER_FILMIC; e.tonemap_white = 2.6; e.tonemap_exposure = 1.15
	kamera = Camera3D.new(); kamera.environment = e; add_child(kamera); kamera.make_current()
	var l := DirectionalLight3D.new(); l.rotation = Vector3(-0.85, 0.6, 0); l.light_energy = 1.7; l.light_color = Color(1.0, 0.95, 0.88); add_child(l)
	var g := DirectionalLight3D.new(); g.rotation = Vector3(0.3, 2.9, 0); g.light_energy = 0.7; g.light_color = Color(1.0, 0.55, 0.30); add_child(g)
	pilot = Flieger.new(); add_child(pilot); pilot.baue(mat, self)

func zieh_an(helm: int, anzug: int, rauch: int, schirm: int) -> void:
	var a: Dictionary = Laden.ANZUEGE[anzug]; pilot.faerbe(a.farbe, a.akzent, a.design); pilot.setze_helm(helm); pilot.setze_schirm(schirm)
	if pilot.rauch != rauch: pilot.rauch = rauch; pilot._punkte.clear()

## Kameraeinstellung je Abteilung
func zeige(art: String, sofort := false) -> void:
	_art = art; dreh = {helm = 2.55, anzug = 0.5, rauch = 0.55, schirm = 2.6}[art]; gezogen = 0.0
	pilot.oeffne_schirm(art == "schirm"); if art == "schirm": pilot._schirm.scale = Vector3.ONE * 0.3
	var w: Array = {helm = [Vector3(0, 0.16, -0.72), 1.55, 0.22, 27.0], anzug = [Vector3(0, 0.02, 0.10), 4.0, 2.1, 38.0], rauch = [Vector3(0, 0, 1.3), 5.4, 2.3, 40.0], schirm = [Vector3(0, 2.35, 0), 9.6, -2.6, 42.0]}[art]
	_ziel = w[0]; _fern = w[1]; _hoch = w[2]; _sicht = w[3]
	if sofort: _setze_kamera()

func _setze_kamera() -> void:
	kamera.position = _ziel + Vector3(sin(dreh) * _fern, _hoch, cos(dreh) * _fern); kamera.look_at(_ziel); kamera.fov = _sicht

func bewege(dt: float) -> void:
	_zeit += dt; dreh += dt * (0.35 if absf(gezogen) < 0.01 else 0.0) + gezogen; gezogen *= exp(-dt * 6.0)
	pilot.animiere(dt, 46.0, 0.35 * sin(_zeit * 0.9) if _art != "helm" else 0.0, 0.25 * sin(_zeit * 0.6) if _art == "anzug" else 0.0)
	if _art == "helm": pilot._kopf.rotation = Vector3(0.05, 0.12 * sin(_zeit * 0.8), 0)
	if _art != "schirm": pilot.spur(dt, Color(0.95, 0.12, 0.04, 0.6), Vector3(0, 0, 13.0))
	pilot._spur.visible = _art == "rauch" or _art == "anzug"; _setze_kamera()
