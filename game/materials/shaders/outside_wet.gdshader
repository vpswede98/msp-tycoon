shader_type spatial;
render_mode cull_disabled, ambient_light_disabled, specular_disabled;
// outside.gdshader after rain: dark sand, and puddles in the ruts with the sky and the houses in them. The sawmill's yard
// has it for the days after the thunder (game/places/sawmill_room.gd).
#define WET
#include "outside_body.gdshaderinc"
