#include <metal_stdlib>
using namespace metal;
[[ stitchable ]] float2 clockRefraction(float2 p, float strength, float scale) {
    float a = max(scale, 0.1);
    float2 q = p / a;
    float2 delta = float2(sin(q.y * 0.075) * 5.0 + cos(q.x * 0.037) * 3.0, cos(q.x * 0.065) * 5.0 + sin(q.y * 0.033) * 3.0);
    return p + delta * strength * a;
}
