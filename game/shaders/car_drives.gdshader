shader_type spatial;
render_mode unshaded, cull_back;
// The cars that drive (traffic.gd; one MultiMesh per model). INSTANCE_CUSTOM: see `now` in the body.
#define DRIVES
#include "car_body.gdshaderinc"
