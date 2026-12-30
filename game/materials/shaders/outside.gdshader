shader_type spatial;
render_mode cull_disabled, ambient_light_disabled, specular_disabled;
// Everything seen through the window or past the garage door. The colour is in the corners of
// the model (as its square root, so that dark ones keep their steps), UV.x is living grass and
// UV.y how long snow stays. Two
// numbers past 1 in UV.x are something else: 2 is a dry straw in the lawn, 3 is cloth, 4 is a leaf (UV.y says which come first and stay longest). See tools/blender/outside_kit.py.
#include "outside_body.gdshaderinc"
