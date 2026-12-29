// Two strips per key, positions then normals. The CPU supplies live joint frames.
uniform sampler2D corrections : filter_nearest, repeat_disable;
uniform ivec4 keys;
uniform vec4 weights;
uniform vec4 frames[57];
uniform int rows;

vec3 field(ivec2 address) {
	ivec4 y = keys * (rows * 2) + ivec4(address.y);
	return weights.x * texelFetch(corrections, ivec2(address.x, y.x), 0).xyz
		+ weights.y * texelFetch(corrections, ivec2(address.x, y.y), 0).xyz
		+ weights.z * texelFetch(corrections, ivec2(address.x, y.z), 0).xyz
		+ weights.w * texelFetch(corrections, ivec2(address.x, y.w), 0).xyz;
}

void deform(vec2 slot, out vec3 point, out vec3 normal) {
	int bone = int(slot.y + 0.5);
	int index = int(slot.x + 0.5);
	int width = textureSize(corrections, 0).x;
	ivec2 address = ivec2(index % width, index / width);
	int base = bone * 3;
	vec4 a = frames[base];
	vec4 b = frames[base + 1];
	vec4 c = frames[base + 2];
	mat3 rotation = mat3(a.xyz, b.xyz, c.xyz);
	point = rotation * field(address) + vec3(a.w, b.w, c.w);
	int section = (bone - 3) % 8;
	if (bone >= 3 && section >= 2 && section <= 4) {
		point.y = max(0.0, point.y);
	}
	normal = normalize(rotation * field(address + ivec2(0, rows)));
}
