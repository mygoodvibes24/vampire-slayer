shader_type spatial;
render_mode unshaded, cull_disabled;
// A vampire's hair: holes where the picture is empty, and it burns and thins with the rest of him.
#define HAIR
#define BURNING
#include "character_body.gdshaderinc"
