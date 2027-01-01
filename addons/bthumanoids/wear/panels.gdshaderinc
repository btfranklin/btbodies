// Fitted panels reuse the corrected skin topology. Each sample has one
// binding and one outer surface, even along shared armholes and inseams.
uniform vec4 clothes = vec4(0.0); // shirt, trousers, gloves, shoe height class
uniform vec4 layers = vec4(0.0); // outer layer, belt, shoulder strap, cutaway
uniform vec4 fitting = vec4(1.0); // scale, left/right elbow flexion, leg flexion
uniform vec3 jacket;
uniform vec3 hide_color;
uniform vec3 linen;
uniform vec4 cut_lines; // cuff end, cuff depth, collar height, waistband depth
uniform vec4 finish; // thickness in mm, bend, fade, inspection mode
uniform vec4 construction; // fastening, first fastener, spacing, ease in mm
uniform vec4 pocket_cut; // centre and half size
uniform vec4 patches; // knee extent and repair centre

float band(float x, float center, float half_size, float feather) {
	return 1.0 - smoothstep(half_size, half_size + feather, abs(x - center));
}

// Return the panel coordinates and exposed material. Codes run from the
// neckline to the hips, from each shoulder to the cuff and hip to ankle.
vec4 tailor(vec4 pattern, int bone, inout vec3 point, vec3 normal) {
	vec2 arc = (pattern.xy * 255.0 - 127.0) / 127.0;
	float row = round(pattern.z * 255.0);
	float side = round(pattern.w * 255.0);
	int section = (bone - 3) % 8;
	float zone = 0.0;
	float mm = 0.0;
	bool open = layers.w > 0.5 && (bone < 3 ? arc.x > 0.0 : side > 0.5);
	bool outer = layers.x > 0.5 && !open;
	float allowance = construction.w + finish.x;
	if (bone < 3) {
		if (row < 26.0 && clothes.x > 0.5) {
			zone = 1.0;
			float shoulder = band(row, 9.0, 2.0, 6.0);
			mm = allowance + 3.0 * shoulder + 3.5 * band(row, 21.0, 1.0, 3.0);
			mm += sin(row * 2.2 + 6.0 * arc.x) * band(row, 21.0, 1.0, 3.0);
			if (outer) {
				float gap = construction.x > 1.5 && arc.y > 0.0 ? 1.0 - smoothstep(0.12, 0.26, abs(arc.x)) : 0.0;
				mm += (1.0 - gap) * (7.0 + finish.x + 4.0 * shoulder);
				if (arc.y > 0.5) {
					mm += 2.0 * band(abs(arc.x), 0.08 + gap * 0.13, 0.04, 0.08);
					mm += 2.0 * band(abs(arc.x), pocket_cut.x, pocket_cut.z, 0.08)
						* band(row, pocket_cut.y, pocket_cut.w, 1.0);
				}
				if (row < cut_lines.z) {
					mm += 6.0;
					// Raise the collar along its surface on a downward-facing fold.
					vec3 rise = vec3(0.0, fitting.x * 0.009 * (1.0 - row / cut_lines.z), 0.0);
					point += rise - normal * min(0.0, dot(rise, normal));
				}
			}
			mm *= smoothstep(0.0, 3.0, row);
			if (layers.z > 0.5 && !open) {
				mm += 4.0 * band(arc.x, (row - 14.0) * 0.09, 0.13, 0.13);
			}
		} else if (row >= 26.0 && clothes.y > 0.5) {
			zone = 3.0;
			mm = allowance + 4.0 * fitting.w;
		}
		if (layers.y > 0.5 && !open && row >= 23.0 && row <= 26.0) {
			mm = max(mm + 4.0, 14.0);
			zone = 1.0;
		}
	} else if (section <= 1 && clothes.y > 0.5) {
		zone = 2.0;
		float knee = band(row, 46.0, 2.0, patches.y + 1.0);
		float seat = 1.0 - smoothstep(4.0, 20.0, row);
		mm = allowance + 1.5 + (3.0 + 4.0 * fitting.w) * knee + 3.0 * seat;
		mm += 1.6 * sin(row * 1.46 + arc.x * 3.0) * (knee + band(row, 69.0, 1.5, 4.0));
		mm *= 0.40 + 0.6 * smoothstep(-1.0, -0.62, arc.x);
		// Tuck the trouser leg into the shaft above the top of the boot.
		mm *= clothes.w > 1.5 ? 1.0 - smoothstep(54.0, 62.0, row)
			: 1.0 - 0.76 * smoothstep(68.0, 74.0, row);
	} else if (section >= 2 && section <= 4 && clothes.w > 0.5) {
		zone = -1.0;
	} else if (section == 5 || section == 6) {
		if (clothes.x > 0.5 && row <= cut_lines.x) {
			zone = 4.0;
			float elbow = band(row, 30.0, 2.0, 6.0);
			float bend = mix(fitting.y, fitting.z, side);
			mm = allowance + 2.0 * band(row, 6.0, 2.0, 6.0) + (3.0 + 4.0 * bend) * elbow;
			mm += (outer ? 6.0 + finish.x : 0.0) + 1.6 * sin(row * 1.7 + 3.1 * arc.x) * elbow;
			float fold = smoothstep(cut_lines.x - cut_lines.y - 1.0, cut_lines.x - cut_lines.y, row);
			mm += fold * (1.5 + finish.x * (1.0 + (50.0 - cut_lines.x) * 0.08));
		}
	} else if (section == 7) {
		if (clothes.x > 0.5 && row < 5.0 && row + 47.0 <= cut_lines.x) {
			zone = 4.0;
			mm = allowance + (outer ? 5.0 : 1.0) + finish.x;
			row += 47.0;
		} else if (clothes.z > 0.5) {
			// The gripping surfaces follow the compressed pad exactly.
			zone = 5.0;
			mm = (1.0 - smoothstep(10.0, 14.0, row)) * (3.5 + 2.5 * band(row, 7.0, 1.1, 0.6));
		}
	}
	point += normal * (mm * fitting.x * 0.001);
	if (action_row > 0 && controls[4].x > 0.0 && (zone == 2.0 || zone == 3.0)) {
		float z = point.z - controls[4].y;
		if (abs(z + 0.025) < 0.16 && abs(point.x) < 0.245) {
			point.y = max(point.y, controls[4].x);
		}
	}
	return vec4(arc, row, zone);
}

// Fade fine stitches and the weave below a pixel, preserving the seam line.
float thread(float t) {
	float detail = 1.0 - smoothstep(0.28, 0.75, fwidth(t));
	return mix(0.4, smoothstep(-0.3, 0.1, cos(6.283 * t)), detail);
}

vec3 textile(vec4 panel, vec3 base, float open, float gap) {
	float x = panel.x;
	float z = panel.y;
	float row = panel.z;
	float region = round(panel.w);
	bool outer = layers.x > 0.5 && open < 0.5;
	vec3 cloth = outer ? jacket : linen;
	vec3 piping = vec3(0.88, 0.62, 0.29);
	vec3 pants = vec3(0.195, 0.245, 0.291);
	vec3 leather = hide_color;
	vec3 dye = base;
	float seam = band(z, 0.0, 0.027, 0.024);
	float stitch = thread(row * 1.7);
	float wear = finish.z;
	float abrasion = 0.0;
	float repair = 10.0;
	bool hardware = false;
	if (region == 1.0 || (region == 3.0 && layers.y > 0.5 && row < 25.95 && open < 0.5)) {
		dye = cloth;
		float front = step(0.52, z);
		float opening = outer && construction.x > 1.5 ? 0.20 : 0.0;
		float placket = band(abs(x), opening, 0.072, 0.028) * front;
		seam = max(seam, band(abs(x), opening + 0.077, 0.01, 0.014) * front);
		if (opening > 0.0 && front > 0.5 && abs(x) < opening) { dye = linen * 0.85; }
		dye *= 1.0 - 0.18 * placket;
		dye *= 1.0 - 0.26 * band(abs(z), 0.0, 0.023, 0.018);
		float lapel = abs(x) - max(opening, 0.58 - 0.057 * (row - 5.0));
		if (outer && z > 0.52 && row < 15.0) {
			dye = mix(linen, dye, smoothstep(-0.04, 0.0, lapel));
			dye = mix(dye, cloth * 0.70, band(lapel, 0.12, 0.118, 0.024));
			dye = mix(dye, piping, band(lapel, 0.01, 0.017, 0.018));
		}
		if (row < cut_lines.z + 1.0) {
			dye = cloth * 0.63;
			dye = mix(dye, piping, band(row, cut_lines.z, 0.18, 0.19));
		}
		if (front > 0.5 && row > 5.0) {
			float pitch = (row - construction.y) / construction.z;
			if (construction.x < 0.5 && row > (outer ? 14.4 : 5.0)) {
				float button = length(vec2(x * 9.0, (fract(pitch + 0.5) - 0.5) * 3.3));
				dye = mix(dye, piping, 1.0 - smoothstep(0.21, 0.32, button));
			} else if (construction.x < 1.5 && construction.x > 0.5 && row > 13.0) {
				dye = mix(dye, piping * (0.65 + 0.35 * stitch), band(x, 0.0, 0.014, 0.018));
			}
			vec2 pos = (vec2(abs(x), row) - pocket_cut.xy) / pocket_cut.zw;
			float pocket = max(abs(pos.x), abs(pos.y));
			dye *= 1.0 - 0.13 * band(pocket, 0.0, 0.99, 0.03);
			dye *= 1.0 - 0.26 * band(pos.y, -0.55 + 0.24 * (1.0 - abs(pos.x)), 0.04, 0.05) * step(pocket, 1.0);
			seam = max(seam, band(pocket, 1.0, 0.022, 0.045));
			repair = max(abs(x + patches.z) * 6.0, abs(row - patches.w - 1.6 * (x + patches.z)) * 0.64);
		}
		if (layers.z > 0.5 && open < 0.5 && row > 4.0) {
			float strap = abs(x - (row - 14.0) * 0.09);
			hardware = strap < 0.14;
			vec3 band_color = mix(leather, leather * 1.75, band(strap, 0.093, 0.006, 0.009));
			dye = mix(dye, band_color, 1.0 - smoothstep(0.122, 0.14, strap));
		}
		if (layers.y > 0.5 && open < 0.5 && row > 24.25 - 0.72 * cut_lines.w) {
			hardware = true;
			dye = leather * (0.88 + 0.25 * band(row, 24.25, 1.25, 0.13));
			dye = mix(dye, piping, band(row, 24.25, 1.36, 0.10) - band(row, 24.25, 1.30, 0.10));
			if (front > 0.5 && abs(x) < 0.21) {
				dye = mix(piping, leather, band(x, 0.0, 0.13, 0.03) * band(row, 24.25, 0.82, 0.17));
			}
		}
	} else if (region == 2.0 || region == 3.0) {
		dye = pants;
		if (region == 2.0) {
			float knee = max(abs(x) / patches.x, abs(row - 46.0) / patches.y);
			abrasion = max(smoothstep(59.0, 74.0, row), 1.0 - smoothstep(0.3, 1.1, knee));
			if (z > 0.0) {
				dye *= 1.0 - 0.17 * band(knee, 0.0, 0.9, 0.1);
				seam = max(seam, band(knee, 0.89, 0.013, 0.052));
			}
			dye *= 1.0 - 0.33 * band(z, 0.0, 0.044, 0.03);
			dye *= 1.0 - 0.29 * smoothstep(72.0, 73.0, row);
		}
	} else if (region == 4.0) {
		dye = cloth * (1.0 - 0.09 * band(z, 0.0, 0.044, 0.043));
		float cuff = cut_lines.x - cut_lines.y;
		abrasion = max(band(row, 30.0, 1.0, 4.0), smoothstep(cuff - 1.0, cuff, row));
		repair = max(abs(x - patches.z) * 3.0, abs(row - 18.0 - patches.w * 0.4) * 0.32);
		seam = max(seam, band(row, cuff, 0.09, 0.13));
		dye *= 1.0 - 0.29 * smoothstep(cuff - 1.0, cuff, row);
		dye = mix(dye, piping, band(row, cuff + 1.6, 0.29, 0.23));
	} else if (region == 5.0) {
		dye = leather * 0.64 * (1.0 - 0.31 * band(row, 6.5, 1.0, 0.5));
		dye = mix(dye, piping, band(row, 7.0, 0.17, 0.16));
	}
	if (region < 5.0 && !hardware) {
		float grain = thread(52.0 * x + row * 4.0);
		dye *= 0.97 + 0.06 * grain;
		dye = mix(dye, dye * 0.74 + vec3(0.16), wear);
		dye *= 1.0 - wear * 0.36 * abrasion;
		if (wear > 0.56 && repair < 1.0) {
			dye = mix(dye, cloth.bgr * 0.72, 0.84);
			seam = max(seam, band(repair, 0.85, 0.025, 0.07));
		}
		dye = mix(dye, dye * 0.45 + piping * 0.43 * stitch, seam);
	}
	if (finish.w == 1.0) {
		dye = region == 1.0 ? vec3(0.86,0.46,0.25) : (region == 4.0 ? vec3(0.22,0.64,0.81) : vec3(0.49,0.73,0.58));
		dye *= z < 0.0 ? 0.68 : 1.0;
	} else if (finish.w == 2.0) {
		dye = mix(dye * 0.33, piping, seam);
	} else if (finish.w == 3.0) {
		dye = mix(vec3(0.94,0.22,0.08), vec3(0.19,0.76,0.61), smoothstep(-0.001,0.002,gap));
	}
	return dye;
}
