// The room's painted walls and ceiling (marcos, 2026-12-02): seamless local FLUX.1 Kontext
// matte violet paint sampled in world space, darkened by `tint`, with exact-fit primary hull
// panel seams continuous across the wall-ceiling corners, subtle bevels, world-space grime,
// and selected architectural sub-panel variations inspired by the reference illustration.
shader_type spatial;

#include "res://look/ink.gdshaderinc"

uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
// Multiplies the picture (1 leaves it as painted).
uniform vec3 tint : source_color = vec3(1.0);
uniform float roughness : hint_range(0.0, 1.0) = 0.85;
// How dark the blotches get (0 clean).
uniform float grime : hint_range(0.0, 1.0) = 0.22;
// Blotches per metre.
uniform float grime_scale = 0.8;
// The fine mottling's strength.
uniform float mottle : hint_range(0.0, 0.5) = 0.08;
uniform float seed = 0.0;
// Tile size of the paint texture in world metres.
uniform float tile_m = 1.6;
// Room inside size and primary panel counts (for exact corner-aligned joints with no slivers).
uniform vec3 room_size = vec3(6.0, 3.2, 7.2);
uniform vec2 panel_counts = vec2(5.0, 6.0);
uniform float row_height = 1.2;
// Subtle tonal variation per hull plate and strength of architectural sub-panel details.
uniform float panel_var : hint_range(0.0, 0.2) = 0.045;
uniform float panel_detail : hint_range(0.0, 1.0) = 1.0;
// The joints' ink: stroke width and how far it wanders off the joint, metres (0 width: none).
uniform float ink_width = 0.01;
uniform float ink_wobble = 0.0;
uniform vec3 ink_color : source_color = vec3(0.05, 0.035, 0.085);
// Extra grime along the joints, and how far it spreads, metres.
uniform float seam_grime : hint_range(0.0, 1.0) = 0.25;
uniform float seam_spread = 0.06;
// Light the surface gives back on its own, as a share of its colour (ceiling grazing fill).
uniform float fill = 0.0;

varying vec3 world;
varying vec3 world_n;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

// Signed distance to a straight axis-aligned segment on a plane: returns (ink, highlight).
vec2 seg_ink(float across, float along, float a_min, float a_max, float width, float wobble, float key) {
	if (along < a_min - 0.02 || along > a_max + 0.02) {
		return vec2(0.0);
	}
	float end_fade = smoothstep(a_min - 0.01, a_min + 0.015, along)
		* (1.0 - smoothstep(a_max - 0.015, a_max + 0.01, along));
	return ink_line(across, along, width, wobble, 0.4, key) * end_fade;
}

// Inset rectangular panel outline + subtle recessed darkening + 4 corner rivets.
void inset_panel(
	vec2 p,
	vec2 bmin,
	vec2 bmax,
	float inset,
	float stroke_w,
	float key,
	bool with_rivets,
	inout float ink_acc,
	inout float lit_acc,
	inout float dark_mul
) {
	vec2 rmin = bmin + vec2(inset);
	vec2 rmax = bmax - vec2(inset);
	vec2 center = 0.5 * (rmin + rmax);
	vec2 half_ext = 0.5 * (rmax - rmin);
	if (half_ext.x <= 0.05 || half_ext.y <= 0.05) {
		return;
	}
	vec2 q = abs(p - center) - half_ext;
	float sdf = length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0);
	float aa = max(fwidth(sdf), 1e-4);
	float inside = 1.0 - smoothstep(-aa, aa, sdf);
	dark_mul *= mix(1.0, 0.945, inside);

	float along = p.x + p.y;
	vec2 s = ink_line(sdf, along, stroke_w, 0.0, 0.35, key);
	ink_acc = max(ink_acc, s.x);
	lit_acc = max(lit_acc, s.y);

	if (with_rivets) {
		vec2 rc = abs(p - center) - (half_ext - vec2(0.045));
		float d_rivet = length(rc);
		float r_aa = max(fwidth(d_rivet), 1e-4);
		float rivet = (1.0 - smoothstep(0.008 - r_aa, 0.008 + r_aa, d_rivet)) * inside;
		ink_acc = max(ink_acc, rivet * 0.62);
	}
}

void fragment() {
	vec3 s = vec3(seed * 17.0);
	float hw = room_size.x * 0.5;
	float hl = room_size.z * 0.5;
	float h = room_size.y;
	float dx = room_size.x / max(panel_counts.x, 1.0);
	float dz = room_size.z / max(panel_counts.y, 1.0);

	bool is_ceiling = abs(world_n.y) > 0.85;
	bool is_side = abs(world_n.x) > 0.85;

	// World-space planar UVs so paint grain density matches identically across walls & ceiling.
	vec2 paint_uv = is_ceiling
		? world.xz / tile_m
		: (is_side ? vec2(world.z, -world.y) / tile_m : vec2(world.x, -world.y) / tile_m);
	vec3 c = texture(picture, paint_uv).rgb * tint;

	// World-space grime and fine mottling (continuous across corners).
	float blot = smoothstep(0.42, 0.78, ink_fbm(world * grime_scale + s));
	float fine = ink_fbm(world * grime_scale * 9.0 + s) - 0.47;
	c *= clamp(1.0 - grime * blot - mottle * fine, 0.0, 1.2);

	float ink_mask = 0.0;
	float lit_mask = 0.0;

	if (ink_width > 0.0) {
		float sec_ink = 0.0;
		float sec_lit = 0.0;
		float detail_dark = 1.0;

		float d_u = 10.0;
		float d_v = 10.0;
		vec2 cell_id = vec2(0.0);
		float plate_seed = 0.0;

		if (is_ceiling) {
			float gx = (world.x + hw) / dx;
			float gz = (world.z + hl) / dz;
			float ix = floor(gx + 0.5);
			float iz = floor(gz + 0.5);
			float ax = (gx - ix) * dx;
			float az = (gz - iz) * dz;

			// Suppress outer boundary lines (covered by Room._corners).
			float mask_x = step(0.04, hw - abs(world.x));
			float mask_z = step(0.04, hl - abs(world.z));

			// Shared world-space keys (no `seed`) so ceiling & wall strokes match across the corner.
			float aa_x = max(fwidth(world.x), 1e-5);
			float aa_z = max(fwidth(world.z), 1e-5);
			vec2 vx = ink_line_aa(ax, world.z, aa_x, ink_width, ink_wobble, 0.45, ix * 1.73 + 2.1) * mask_x;
			vec2 vz = ink_line_aa(az, world.x, aa_z, ink_width, ink_wobble, 0.45, iz * 2.41 + 5.3) * mask_z;
			ink_mask = max(vx.x, vz.x);
			lit_mask = max(vx.y, vz.y);

			d_u = mix(10.0, abs(ax), mask_x);
			d_v = mix(10.0, abs(az), mask_z);
			cell_id = vec2(floor(gx), floor(gz));
			plate_seed = 11.0;

			if (panel_detail > 0.0) {
				// Continuous central bulkhead strap at z = 0.0 (frame z = +-0.032 m).
				vec2 strap_a = ink_line(world.z - 0.032, world.x, ink_width * 0.62, 0.0, 0.35, 31.1) * mask_z;
				vec2 strap_b = ink_line(world.z + 0.032, world.x, ink_width * 0.62, 0.0, 0.35, 31.7) * mask_z;
				sec_ink = max(strap_a.x, strap_b.x);
				sec_lit = max(strap_a.y, strap_b.y);
				if (abs(world.z) < 0.032) {
					detail_dark *= 0.955;
				}
				// Clean inset plates only in the 4 outer corner bays (clear of ceiling lights).
				if (abs(world.x) > hw - dx && abs(world.z) > hl - dz) {
					vec2 bmin = vec2(cell_id.x * dx - hw, cell_id.y * dz - hl);
					vec2 bmax = bmin + vec2(dx, dz);
					float pkey = 40.0 + cell_id.x * 3.1 + cell_id.y * 7.3;
					inset_panel(world.xz, bmin, bmax, 0.15, ink_width * 0.58, pkey, false,
						sec_ink, sec_lit, detail_dark);
				}
			}
		} else if (is_side) {
			float gz = (world.z + hl) / dz;
			float gy = world.y / row_height;
			float iz = floor(gz + 0.5);
			float iy = floor(gy + 0.5);
			float az = (gz - iz) * dz;
			float ay = (gy - iy) * row_height;

			// Keep z = +-hl (bay cheek boundaries), suppress floor & ceiling corners.
			float mask_y = step(0.04, world.y) * step(0.04, h - world.y);

			float aa_z = max(fwidth(world.z), 1e-5);
			float aa_y = max(fwidth(world.y), 1e-5);
			vec2 vz = ink_line_aa(az, world.y, aa_z, ink_width, ink_wobble, 0.45, iz * 2.41 + 5.3);
			vec2 vy = ink_line_aa(ay, world.z, aa_y, ink_width, ink_wobble, 0.45, iy * 3.19 + 8.7) * mask_y;
			ink_mask = max(vz.x, vy.x);
			lit_mask = max(vz.y, vy.y);

			d_u = abs(az);
			d_v = mix(10.0, abs(ay), mask_y);
			cell_id = vec2(floor(gz), floor(gy));
			plate_seed = (world_n.x > 0.0) ? 23.0 : 37.0;

			if (panel_detail > 0.0) {
				// Central bulkhead strap continuing seamlessly down from the ceiling at z = 0.0.
				vec2 strap_a = ink_line(world.z - 0.032, world.y, ink_width * 0.62, 0.0, 0.35, 31.1);
				vec2 strap_b = ink_line(world.z + 0.032, world.y, ink_width * 0.62, 0.0, 0.35, 31.7);
				sec_ink = max(strap_a.x, strap_b.x);
				sec_lit = max(strap_a.y, strap_b.y);
				if (abs(world.z) < 0.032) {
					detail_dark *= 0.955;
				}

				// Upper bulkhead header frieze at y = h - 0.34 (reference-inspired top band).
				float frieze_y = h - 0.34;
				vec2 fr = seg_ink(world.y - frieze_y, world.z, -hl, hl, ink_width * 0.72, 0.0, 51.3);
				sec_ink = max(sec_ink, fr.x);
				sec_lit = max(sec_lit, fr.y);
				if (world.y > frieze_y && abs(world.z) < hl) {
					detail_dark *= 0.96;
					// Subtle rivets near the bottom corners of each header segment.
					float seg_z = world.z - (floor(gz) * dz - hl);
					float rz = min(abs(seg_z - 0.05), abs(dz - seg_z - 0.05));
					float ry = abs(world.y - (frieze_y + 0.045));
					float d_r = length(vec2(rz, ry));
					float r_aa = max(fwidth(d_r), 1e-4);
					sec_ink = max(sec_ink, (1.0 - smoothstep(0.008 - r_aa, 0.008 + r_aa, d_r)) * 0.58);
				}

				// Selected distinct wall sub-panels (clean modular hull plates).
				float cz = floor(gz);
				float cy = floor(gy);
				vec2 bmin = vec2(cz * dz - hl, cy * row_height);
				vec2 bmax = bmin + vec2(dz, row_height);
				if (world_n.x < -0.5) {
					// Right wall: recessed panel in mid-front bay, utility split below, twin band back.
					if (cz == 1.0 && cy == 1.0) {
						inset_panel(world.zy, bmin, bmax, 0.14, ink_width * 0.64, 61.2, true,
							sec_ink, sec_lit, detail_dark);
					} else if (cz == 3.0 && cy == 0.0) {
						vec2 hsplit = seg_ink(world.y - 0.60, world.z, bmin.x, bmax.x, ink_width * 0.62, 0.0, 62.4);
						vec2 vsplit = seg_ink(world.z - (bmax.x - 0.28), world.y, 0.0, 1.20, ink_width * 0.62, 0.0, 62.9);
						sec_ink = max(sec_ink, max(hsplit.x, vsplit.x));
						sec_lit = max(sec_lit, max(hsplit.y, vsplit.y));
					} else if (cz == 5.0 && cy == 1.0) {
						vec2 b1 = seg_ink(world.y - 1.77, world.z, bmin.x, bmax.x, ink_width * 0.58, 0.0, 63.1);
						vec2 b2 = seg_ink(world.y - 1.83, world.z, bmin.x, bmax.x, ink_width * 0.58, 0.0, 63.7);
						sec_ink = max(sec_ink, max(b1.x, b2.x));
						sec_lit = max(sec_lit, max(b1.y, b2.y));
						if (world.y > 1.77 && world.y < 1.83) {
							detail_dark *= 0.955;
						}
					}
				} else {
					// Left wall (avoiding cabin door in bay cz == 3, z in [0.0, 1.20]).
					if (cz == 0.0 && cy == 1.0) {
						inset_panel(world.zy, bmin, bmax, 0.14, ink_width * 0.64, 71.5, true,
							sec_ink, sec_lit, detail_dark);
					} else if (cz == 2.0 && cy == 0.0) {
						vec2 hsplit = seg_ink(world.y - 0.60, world.z, bmin.x, bmax.x, ink_width * 0.62, 0.0, 72.8);
						sec_ink = max(sec_ink, hsplit.x);
						sec_lit = max(sec_lit, hsplit.y);
					}
				}
			}
		} else {
			// Front & back low walls and slanted window bays.
			float gx = (world.x + hw) / dx;
			float ix = floor(gx + 0.5);
			float ax = (gx - ix) * dx;
			float mask_x = step(0.04, hw - abs(world.x));
			float mask_y = step(0.04, world.y) * step(0.04, h - world.y);

			float aa_x = max(fwidth(world.x), 1e-5);
			vec2 vx = ink_line_aa(ax, world.y, aa_x, ink_width, ink_wobble, 0.45, ix * 1.73 + 2.1) * mask_x * mask_y;
			ink_mask = vx.x;
			lit_mask = vx.y;
			d_u = mix(10.0, abs(ax), mask_x);
			cell_id = vec2(floor(gx), (world.z < 0.0) ? 0.0 : 1.0);
			plate_seed = 43.0;

			// Subtle plinth trim & outer bay frames on the upright low walls below the neon bars.
			if (panel_detail > 0.0 && abs(world_n.z) > 0.85 && world.y < 1.25) {
				vec2 kick = seg_ink(world.y - 0.22, world.x, -hw + 0.04, hw - 0.04,
					ink_width * 0.64, 0.0, 81.2);
				sec_ink = max(sec_ink, kick.x);
				sec_lit = max(sec_lit, kick.y);
				if (world.y < 0.22) {
					detail_dark *= 0.955;
				}
				if (abs(world.x) > hw - dx) {
					float top_y = (world.z < 0.0) ? 0.58 : 0.90;
					float cx = floor(gx);
					vec2 bmin = vec2(cx * dx - hw, 0.22);
					vec2 bmax = vec2((cx + 1.0) * dx - hw, top_y);
					inset_panel(world.xy, bmin, bmax, 0.08, ink_width * 0.58,
						84.0 + cx * 2.3 + ((world.z < 0.0) ? 0.0 : 10.0), false,
						sec_ink, sec_lit, detail_dark);
				}
			}
		}

		// Subtle per-panel tonal variation like hand-painted hull plates.
		float plate_h = ink_hash(vec3(cell_id, plate_seed));
		c *= 1.0 + (plate_h - 0.5) * 2.0 * panel_var;
		c *= mix(1.0, detail_dark, panel_detail);

		// Extra grime + subtle matte bevel shadow near primary seams.
		float d_primary = min(d_u, d_v);
		float near = exp(-d_primary / seam_spread);
		c *= 1.0 - seam_grime * near * smoothstep(0.3, 0.7, ink_fbm(world * 6.0 + s + 9.0));
		float groove = 1.0 - smoothstep(0.0, 0.014, d_primary);
		c *= 1.0 - 0.14 * groove;

		ink_mask = max(ink_mask, sec_ink * panel_detail);
		lit_mask = max(lit_mask, sec_lit * panel_detail);
		c += vec3(0.035, 0.025, 0.055) * lit_mask;
		c = mix(c, ink_color, ink_mask);
	}

	ALBEDO = c;
	EMISSION = c * fill * (1.0 - ink_mask);
	ROUGHNESS = mix(roughness, 0.96, ink_mask);
}
