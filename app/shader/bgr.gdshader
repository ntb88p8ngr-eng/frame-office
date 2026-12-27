shader_type canvas_item;
// Fensterbilder kommen als BGRX an

void fragment() {
	COLOR = vec4(texture(TEXTURE, UV).bgr, 1.0);
}
