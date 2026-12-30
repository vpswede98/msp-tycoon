shader_type spatial;
render_mode cull_disabled;

// For a sheet torn from a pad, or two that hang side by side: what is not paper is cut away.
#define CUT_OUT
#include "res://game/materials/shaders/wall_paper.gdshaderinc"
