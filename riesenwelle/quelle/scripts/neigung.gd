class_name Neigung
## Handy-Neigung wie ein Lenkrad (Web). Liefert den Winkel in Radiant, NAN ohne Sensor.

const JS := """
if (!window.rwN) {
	window.rwN = {x: 0, ok: false};
	const h = function (e) {
		if (e.beta === null || e.gamma === null) return;
		const b = e.beta * Math.PI / 180, g = e.gamma * Math.PI / 180;
		const gx = Math.cos(b) * Math.sin(g), gy = -Math.sin(b);
		const a = (screen.orientation && typeof screen.orientation.angle === 'number') ? screen.orientation.angle : (window.orientation || 0);
		const rechts = a === 90 ? -gy : (a === 270 || a === -90) ? gy : a === 180 ? -gx : gx;
		window.rwN.x = Math.asin(Math.max(-1, Math.min(1, rechts)));
		window.rwN.ok = true;
	};
	// immer gleich zuhören: ohne Erlaubnis kommen einfach keine Werte
	window.addEventListener('deviceorientation', h);
	const D = window.DeviceOrientationEvent;
	if (D && typeof D.requestPermission === 'function') {
		// iPhone fragt nur direkt nach einem Fingertipp
		const frag = function () {
			D.requestPermission().then(function (r) {
				if (r !== 'prompt') window.removeEventListener('touchend', frag, true);
			}).catch(function () {});
		};
		window.addEventListener('touchend', frag, true);
	}
}
"""

static func start() -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval(JS, true)

static func winkel() -> float:
	if not OS.has_feature("web"):
		return NAN
	var w = JavaScriptBridge.eval("window.rwN && window.rwN.ok ? window.rwN.x : 99", true)
	return NAN if w == null or float(w) > 50.0 else float(w)
