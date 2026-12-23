shader_type spatial;
render_mode unshaded, cull_back;
// (its own shader: `discard` is dear on a phone)
#define BURNING
#include "burning.gdshaderinc"
#include "vamp.gdshaderinc"
