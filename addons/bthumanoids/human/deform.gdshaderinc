// Two strips per key, positions then normals. The CPU supplies live joint frames.
uniform sampler2D corrections : filter_nearest, repeat_disable;
uniform ivec4 keys;
uniform vec4 weights;
// Action palette: body, wrists, forearm roll, then 3 links per digit.
uniform vec4 frames[106];
uniform int rows;
uniform float cycle_breath;
uniform int action_row = 0;
uniform vec4 controls[5];
uniform vec3 sole_normals[2];

vec3 field(ivec2 address) {
	ivec4 y = keys * (rows * 2) + ivec4(address.y);
	return weights.x * texelFetch(corrections, ivec2(address.x, y.x), 0).xyz
		+ weights.y * texelFetch(corrections, ivec2(address.x, y.y), 0).xyz
		+ weights.z * texelFetch(corrections, ivec2(address.x, y.z), 0).xyz
		+ weights.w * texelFetch(corrections, ivec2(address.x, y.w), 0).xyz;
}

vec3 rotate_by(vec4 q, vec3 v) {
	return v + 2.0 * cross(q.xyz, cross(q.xyz, v) + q.w * v);
}

void pose_vertex(int a, int b, float t, inout vec3 point, inout vec3 normal) {
	vec4 qa = frames[2 * a];
	vec4 qb = frames[2 * b];
	float sign_b = dot(qa, qb) < 0.0 ? -1.0 : 1.0;
	vec4 q = mix(qa, sign_b * qb, t);
	vec4 d = mix(frames[2 * a + 1], sign_b * frames[2 * b + 1], t);
	float scale = inversesqrt(dot(q, q));
	q *= scale;
	d *= scale;
	vec3 shift = 2.0 * (q.w * d.xyz - d.w * q.xyz + cross(q.xyz, d.xyz));
	point = rotate_by(q, point) + shift;
	normal = normalize(rotate_by(q, normal));
}

void action_vertex(ivec2 address, int bone, out vec3 point, out vec3 normal) {
	vec4 p = texelFetch(corrections, address + ivec2(0, action_row), 0);
	vec4 n = texelFetch(corrections, address + ivec2(0, action_row + rows), 0);
	point = p.xyz;
	normal = n.xyz;
	int side = bone < 11 ? 0 : 1;
	if (n.w >= 2.0) {
		int digit = int(n.w) - 2;
		if (digit < 5) {
			int base = 23 + side * 15 + ((digit + 4) % 5) * 3;
			int link = p.w < 30.0 ? 0 : 1;
			float joint = 20.0 * float(link + 1);
			float blend = smoothstep(joint - 9.0, joint + 9.0, p.w);
			pose_vertex(base + link, base + link + 1, blend, point, normal);
			if (digit == 0) {
				float root = smoothstep(14.0, 26.0, p.w);
				point = mix(p.xyz, point, root);
				normal = mix(n.xyz, normal, root);
			}
		}
		// A supported grip cups the whole palm against the handle.
		// Curling individual fingers in free space keeps the palm open.
		float contact = controls[2 * side].y;
		ivec2 grip = address + ivec2(0, action_row - 2 * rows);
		point = mix(point, texelFetch(corrections, grip, 0).xyz, contact);
		normal = mix(normal, texelFetch(corrections, grip + ivec2(0, rows), 0).xyz, contact);
		pose_vertex(19 + side, 19 + side, 0.0, point, normal);
	} else {
		if (bone <= 2) {
			// Ease the breath out before the collar, shoulder and belt seams.
			float height = point.y / controls[4].w;
			float rib = smoothstep(0.30, 0.66, height) * (1.0 - smoothstep(0.66, 0.88, height));
			float side_fade = 1.0 - smoothstep(0.07, 0.13, abs(point.x));
			point.xz *= 1.0 + vec2(0.015, 0.024) * controls[4].z * rib * side_fade;
		}
		int pair = int(p.w);
		pose_vertex(pair / 32, pair % 32, n.w, point, normal);
	}
	int section = (bone - 3) % 8;
	if (bone >= 3 && section >= 2 && section <= 4) {
		vec3 axis = sole_normals[side];
		float gap = dot(point, axis) - controls[2 * side].x;
		float contact = 1.0 - smoothstep(0.004, 0.018, gap);
		float offset = min(gap, controls[2 * side].w * contact);
		point -= axis * offset;
	}
	if ((bone == 2 || section == 0) && controls[4].x > 0.0) {
		// Compress soft tissue against the seat and ease it around the lip.
		float depth = point.z - controls[4].y;
		float edge = smoothstep(-0.235, -0.185, depth) * (1.0 - smoothstep(0.135, 0.25, depth));
		float gap = point.y - controls[4].x;
		float roundness = max(0.007 - abs(gap), 0.0);
		point.y += edge * (max(0.0, -gap) + roundness * roundness / 0.028);
		float load = edge * (1.0 - smoothstep(-0.012, 0.012, gap));
		normal = normalize(mix(normal, vec3(0.0, -1.0, 0.0), load));
	}
}

void deform(vec2 slot, out vec3 point, out vec3 normal) {
	int bone = int(slot.y + 0.5);
	int index = int(slot.x + 0.5);
	int width = textureSize(corrections, 0).x;
	ivec2 address = ivec2(index % width, index / width);
	if (action_row > 0) {
		action_vertex(address, bone, point, normal);
		return;
	}
	int base = bone * 3;
	vec4 a = frames[base];
	vec4 b = frames[base + 1];
	vec4 c = frames[base + 2];
	mat3 rotation = mat3(a.xyz, b.xyz, c.xyz);
	vec3 local = field(address);
	if (bone == 1 && cycle_breath != 0.0) {
		// Chest-local metres from the collar. Keep the neck and waist fixed.
		float rib = smoothstep(0.025, 0.12, -local.y) * (1.0 - smoothstep(0.12, 0.22, -local.y));
		float sides = 1.0 - smoothstep(0.07, 0.13, abs(local.x));
		local.xz *= 1.0 + vec2(0.015, 0.024) * cycle_breath * rib * sides;
	}
	point = rotation * local + vec3(a.w, b.w, c.w);
	int section = (bone - 3) % 8;
	if (bone >= 3 && section >= 2 && section <= 4) {
		point.y = max(0.0, point.y);
	}
	normal = normalize(rotation * field(address + ivec2(0, rows)));
}
