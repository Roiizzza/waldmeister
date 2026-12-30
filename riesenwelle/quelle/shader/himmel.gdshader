shader_type sky;
#include "res://shader/gemeinsam.gdshaderinc"
void sky() {
	COLOR = EYEDIR.y < 0.0 ? horizont : himmel(EYEDIR, TIME);
}
