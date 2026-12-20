// First Person Rolling's motion blur. Each pixel's view ray sweeps a path while the camera turns by omega (radians over
// the shutter, about the camera's own axes: x forward, y left, z up); the pixel averages the picture along that path,
// centered on itself, at most `most` of the screen long. Pinhole flow of a ray r = (1, -a, b) turned by omega:
// dr = omega x r, then the picture point moves by (-dr.y - a dr.x, dr.z - b dr.x) in tangent units.

const int TAPS = 15;

void main()
{
	vec2 uv = TexCoord;
	float a = (uv.x - 0.5) * 2.0 * proj.x * proj.y;
	float b = (uv.y - proj.z) * 2.0 * proj.x;
	vec3 r = vec3(1.0, -a, b);
	vec3 dr = cross(omega, r);
	vec2 flow = vec2((-dr.y - a * dr.x) / (2.0 * proj.x * proj.y), (dr.z - b * dr.x) / (2.0 * proj.x));

	float len = length(flow);
	if (len > most)
		flow *= most / len;

	// A tent of weights: the pixel's own place counts most, the ends of the path least.
	vec3 c = vec3(0.0);
	float w = 0.0;
	for (int i = 0; i < TAPS; i++)
	{
		float s = float(i) / float(TAPS - 1) - 0.5;
		float k = 1.0 - abs(s) * 1.5;
		c += texture(InputTexture, clamp(uv + flow * s, vec2(0.0), vec2(1.0))).rgb * k;
		w += k;
	}
	FragColor = vec4(c / w, 1.0);
}
