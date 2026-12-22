shader_type spatial;
render_mode unshaded, cull_back;
// A vampire burning away to ash from his last cut (its own shader: `discard` is dear on a phone).
#define WOUNDS
#define PARTS
#define BURNING
#include "character_body.gdshaderinc"
