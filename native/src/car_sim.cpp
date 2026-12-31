// car_sim.cpp
// ------------------------------------------------------------------
// C++ port of sim/collision.gd (the queries the car and the sensors use) and
// sim/car.gd (car physics v3 with nitro), for the native training simulation.
// Read the GDScript files for the model; this file keeps their structure,
// their comments (shortened) and, line by line, their order of operations.
//
// Bit parity with GDScript: GDScript computes in doubles and calls the C
// library for sin, cos, tan, atan, atan2, asin, exp, sqrt, fmod, floor, so the
// same expressions here give the same results on the same machine. Build with
// -ffp-contract=off (native/SConstruct): no fused multiply-adds, which would
// round differently. GDScript's minf/maxf are `a < b ? a : b` / `a > b ? a : b`.
#include "car_sim.h"

#include <cmath>

namespace trackrush {

namespace {

constexpr double PI = 3.14159265358979323846;
constexpr double G = 9.81; // car.gd G
constexpr double SKIN = 0.03; // car.gd SKIN: m, contact skin around the capsule
constexpr double WALL_Y = 0.45; // car.gd WALL_Y: m above the car's base where wall_y puts a contact
constexpr double U_MIN = 1.5; // car.gd U_MIN
constexpr int SEARCH_WINDOW = 8; // collision.gd SEARCH_WINDOW
constexpr double KINK_DOT = 0.5; // collision.gd KINK_DOT
// (v6.27) open edges: collision.gd OFF_SLOPE, OFF_SLOPE_K, OFF_SLOPE_MAX; car.gd VERGE_BLEND, VERGE_ROLL, VERGE_V, VERGE_GRIP
constexpr double OFF_SLOPE = 1.5;
constexpr double OFF_SLOPE_K = 1.5;
constexpr double OFF_SLOPE_MAX = 6.0;
constexpr double VERGE_BLEND = 1.0;
constexpr double VERGE_ROLL = 13.0;
constexpr double VERGE_V = 8.0;
constexpr double VERGE_GRIP = 0.8;
// (v8.2) open land: car.gd CLIFF ... FENCE_AWAY, Land.CLEAR and CELL, TrackBuilder.FENCE_FLARE
constexpr double CLIFF = 0.9;
constexpr double CLIFF_STEP = 0.6;
constexpr double LAND_REACH = 6.0;
constexpr double LAND_LIFT = 6.0;
constexpr double LAND_LOSS = 0.02;
constexpr double LAND_CRASH = 0.4;
constexpr double BACK_V = 8.0;
constexpr double BACK_LAT = 0.4;
constexpr double FENCE_BEHIND = 2.0;
constexpr double FENCE_OVER = 12.0;
constexpr double CUT_MAX = 25.0;
constexpr double FENCE_AWAY = 1.2;
// (v8.4) run-off: car.gd EDGE_BLEND, WHEEL_OUT, TrackEdges.DIRT
constexpr double EDGE_BLEND = 0.4;
constexpr double WHEEL_OUT = 0.8;
constexpr double CATCH_HEIGHT = 4.0;
constexpr double EDGE_DIRT = 0.85;
constexpr double LAND_CLEAR = 10.0;
constexpr double LAND_CELL = 16.0;
constexpr double FENCE_FLARE = 5.0;

// GDScript utility functions with their exact semantics.
inline double minf(double a, double b) { return a < b ? a : b; }
inline double maxf(double a, double b) { return a > b ? a : b; }
inline int mini(int a, int b) { return a < b ? a : b; }
inline int maxi(int a, int b) { return a > b ? a : b; }
inline int posmod(int a, int b) {
	int v = a % b;
	if ((v < 0 && b > 0) || (v > 0 && b < 0)) {
		v += b;
	}
	return v;
}
inline double signf(double x) { return x > 0.0 ? 1.0 : (x < 0.0 ? -1.0 : 0.0); }
// car.gd _clamp
inline double clampd(double v, double a, double b) { return v < a ? a : (v > b ? b : v); }

} // namespace

// ===========================================================================
// js_math.gd
// ===========================================================================

double js_hypot2(double a, double b) {
	double aa = std::fabs(a);
	double ab = std::fabs(b);
	if (std::isnan(a) || std::isnan(b)) {
		return (std::isinf(a) || std::isinf(b)) ? INFINITY : NAN;
	}
	double mx = aa > ab ? aa : ab;
	if (mx == INFINITY) {
		return INFINITY;
	}
	if (mx == 0.0) {
		return 0.0;
	}
	// Kahan summation of the squares, normalised by the largest value
	double sum = 0.0;
	double comp = 0.0;
	double n = aa / mx;
	double summand = n * n - comp;
	double pre = sum + summand;
	comp = (pre - sum) - summand;
	sum = pre;
	n = ab / mx;
	summand = n * n - comp;
	pre = sum + summand;
	sum = pre;
	return std::sqrt(sum) * mx;
}

double Spec::pacejka(double x) const {
	double b = pac_b * x;
	return std::sin(pac_c * std::atan(b - pac_e * (b - std::atan(b))));
}

double Spec::engine_torque(double rpm) const {
	const int n = (int)torque_rpm.size();
	if (rpm <= torque_rpm[0]) {
		return torque_nm[0];
	}
	for (int k = 1; k < n; k++) {
		if (rpm <= torque_rpm[k]) {
			double a0 = torque_rpm[k - 1];
			double a1 = torque_nm[k - 1];
			return a1 + ((torque_nm[k] - a1) * (rpm - a0)) / (torque_rpm[k] - a0);
		}
	}
	return torque_nm[n - 1];
}

// ===========================================================================
// collision.gd
// ===========================================================================

// Land.height: the ground, bilinear.
double Land::height(double x, double z) const {
	double fx = (x - x0) / step;
	double fz = (z - z0) / step;
	fx = fx < 0.0 ? 0.0 : (fx > nx - 1.001 ? nx - 1.001 : fx);
	fz = fz < 0.0 ? 0.0 : (fz > nz - 1.001 ? nz - 1.001 : fz);
	int i = (int)fx;
	int k = (int)fz;
	fx -= i;
	fz -= k;
	int64_t a = (int64_t)k * nx + i;
	double h0 = (double)h[a] + ((double)h[a + 1] - (double)h[a]) * fx;
	double h1 = (double)h[a + nx] + ((double)h[a + nx + 1] - (double)h[a + nx]) * fx;
	return h0 + (h1 - h0) * fz;
}

// Land.slope_at: the same with the ground's gradient.
double Land::slope_at(double x, double z, double &gx, double &gz) const {
	double fx = (x - x0) / step;
	double fz = (z - z0) / step;
	fx = fx < 0.0 ? 0.0 : (fx > nx - 1.001 ? nx - 1.001 : fx);
	fz = fz < 0.0 ? 0.0 : (fz > nz - 1.001 ? nz - 1.001 : fz);
	int i = (int)fx;
	int k = (int)fz;
	fx -= i;
	fz -= k;
	int64_t a = (int64_t)k * nx + i;
	double d0 = (double)h[a + 1] - (double)h[a];
	double d1 = (double)h[a + nx + 1] - (double)h[a + nx];
	double h0 = (double)h[a] + d0 * fx;
	double h1 = (double)h[a + nx] + d1 * fx;
	gx = (d0 + (d1 - d0) * fz) / step;
	gz = (h1 - h0) / step;
	return h0 + (h1 - h0) * fz;
}

// Collision.locate: nearest straight segment in a window around the hint, then the
// smooth projection (locate_near).
Loc &locate(const Track &track, double x, double z, int hint, Loc &out) {
	const int N = track.N;
	const bool closed = track.closed;
	const double *px = track.px.data();
	const double *pz = track.pz.data();
	const int seg_count = track.seg_count;
	double best = INFINITY;
	int bi = 0;
	for (int k = -SEARCH_WINDOW; k <= SEARCH_WINDOW; k++) {
		int i = hint + k;
		if (closed) {
			i = posmod(i, N);
		} else if (i < 0 || i >= seg_count) {
			continue;
		}
		int j = closed ? (i + 1) % N : i + 1;
		double ax = px[i];
		double az = pz[i];
		double ex = px[j] - ax;
		double ez = pz[j] - az;
		double t = ((x - ax) * ex + (z - az) * ez) / (ex * ex + ez * ez);
		t = t < 0.0 ? 0.0 : (t > 1.0 ? 1.0 : t);
		double qx = ax + ex * t - x;
		double qz = az + ez * t - z;
		double d2 = qx * qx + qz * qz;
		if (d2 < best) {
			best = d2;
			bi = i;
		}
	}
	return locate_near(track, x, z, bi, out);
}

// Collision.locate_near: smooth projection starting at segment i, walking to the
// neighbour segment (at most a few) until the point projects inside a segment.
// (v6.27) Collision.off_slope: how far down the run-off's slope a point e m beyond the road edge is.
double off_slope(double drop, double e) {
	double w = OFF_SLOPE + OFF_SLOPE_K * (drop > 0.0 ? drop : 0.0);
	if (w > OFF_SLOPE_MAX) {
		w = OFF_SLOPE_MAX;
	}
	double u = e / w;
	if (u >= 1.0) {
		return 1.0;
	}
	if (u <= 0.0) {
		return 0.0;
	}
	return u * u * (3.0 - 2.0 * u);
}

// (v6.27) BuiltTrack.runoff_at: how far beyond the road edge a car may go at sample i + t on side s.
double runoff_at(const Track &track, int i, double t, double side) {
	int j = track.closed ? (i + 1) % track.N : mini(i + 1, track.count - 1);
	int o = side > 0.0 ? 0 : 1;
	double a = track.runoff[i * 2 + o];
	return a + (track.runoff[j * 2 + o] - a) * t;
}

Loc &locate_near(const Track &track, double x, double z, int i, Loc &out) {
	const int N = track.N;
	const bool closed = track.closed;
	const double *px = track.px.data();
	const double *pz = track.pz.data();
	const double *nx = track.nx.data();
	const double *nz = track.nz.data();
	const int seg_count = track.seg_count;
	if (closed) {
		i = posmod(i, N);
	} else {
		i = i < 0 ? 0 : (i >= seg_count ? seg_count - 1 : i);
	}

	double t = 0.0;
	int dir = 0;
	for (int iter = 0; iter < 8; iter++) {
		// t = _smooth_t(track, x, z, i), inlined
		int j0 = closed ? (i + 1) % N : i + 1;
		double wx = x - px[i];
		double wz = z - pz[i];
		double ex0 = px[j0] - px[i];
		double ez0 = pz[j0] - pz[i];
		if (nx[i] * nx[j0] + nz[i] * nz[j0] < KINK_DOT) {
			double ee = ex0 * ex0 + ez0 * ez0;
			t = (wx * ex0 + wz * ez0) / (ee != 0.0 ? ee : 1e-9);
		} else {
			double tix = -nz[i];
			double tiz = nx[i];
			double dtx = -nz[j0] - tix;
			double dtz = nx[j0] - tiz;
			double a2 = -(ex0 * dtx + ez0 * dtz);
			double a1 = wx * dtx + wz * dtz - (ex0 * tix + ez0 * tiz);
			double a0 = wx * tix + wz * tiz;
			if (std::fabs(a2) < 1e-9 * std::fabs(a1)) {
				t = -a0 / a1;
			} else {
				double disc = a1 * a1 - 4.0 * a2 * a0;
				if (disc < 0.0) {
					t = -a0 / a1;
				} else {
					t = a0 / (-0.5 * (a1 + (a1 < 0.0 ? -1.0 : 1.0) * std::sqrt(disc)));
				}
			}
		}
		if (t < 0.0) {
			if (!closed && i == 0) {
				break;
			}
			if (dir == 1) {
				t = 0.0; // ping-pong between two segments: on the boundary
				break;
			}
			dir = -1;
			i = closed ? (i - 1 + N) % N : i - 1;
		} else if (t > 1.0) {
			if (!closed && i == seg_count - 1) {
				break;
			}
			if (dir == -1) {
				t = 1.0;
				break;
			}
			dir = 1;
			i = closed ? (i + 1) % N : i + 1;
		} else {
			break;
		}
	}

	int j = closed ? (i + 1) % N : i + 1;
	double t_raw = t;
	double tc = t < 0.0 ? 0.0 : (t > 1.0 ? 1.0 : t);
	// For points beyond the ends of an open track, extrapolate along the end segment.
	double te = closed ? tc : t_raw;
	double cx = px[i] + (px[j] - px[i]) * te;
	double cz = pz[i] + (pz[j] - pz[i]) * te;
	double mx = nx[i] + (nx[j] - nx[i]) * tc;
	double mz = nz[i] + (nz[j] - nz[i]) * tc;
	if (nx[i] * nx[j] + nz[i] * nz[j] < KINK_DOT) {
		// kink: use the segment's own left normal
		double ex = px[j] - px[i];
		double ez = pz[j] - pz[i];
		double el = std::sqrt(ex * ex + ez * ez);
		if (el == 0.0) {
			el = 1.0;
		}
		mx = ez / el;
		mz = -ex / el;
	}
	double m2 = mx * mx + mz * mz;
	double lat = ((x - cx) * mx + (z - cz) * mz) / m2;
	double inv = 1.0 / std::sqrt(m2);
	const double *bk = track.bank.data();
	double bank_i = bk[i];
	double bank = bank_i + (bk[j] - bank_i) * tc;
	const double *py = track.py.data();
	double py_i = py[i];
	double cy = py_i + (py[j] - py_i) * tc;
	const double *hw = track.hw.data();
	double hw_i = hw[i];

	out.idx = i;
	out.t = tc;
	out.t_raw = t_raw;
	out.prog = i + tc;
	out.lat = lat;
	out.nx = mx * inv;
	out.nz = mz * inv;
	out.bank = bank;
	out.hw = hw_i + (hw[j] - hw_i) * tc;
	// Positive bank (left-hand turn) raises the right edge (negative lat).
	out.ground_y = cy - lat * std::tan(bank);
	if (track.open_edges) {
		out.off = 0.0;
		double e = (lat > 0.0 ? lat : -lat) - out.hw;
		if (e > 0.0) {
			double edge = cy - (lat > 0.0 ? out.hw : -out.hw) * std::tan(bank);
			double gy;
			double u;
			if (track.has_land) {
				gy = track.land.height(x, z);
				u = off_slope(std::fabs(edge - gy), e);
			} else {
				const double *sy = track.side_y.data();
				gy = sy[i] + (sy[j] - sy[i]) * tc;
				u = off_slope(edge - gy, e);
			}
			out.off = u;
			out.ground_y = edge + (gy - edge) * u;
			out.bank = bank * (1.0 - u);
		}
	}
	return out;
}

// Collision.raycast: grid DDA traversal; distance to the first wall, or max_dist.
double raycast(const Track &track, double ox, double oz, double dx, double dz, double max_dist) {
	const WallGrid &grid = track.grid;
	const double cell = grid.cell;
	const double min_x = grid.min_x;
	const double min_z = grid.min_z;
	const int cols = grid.cols;
	const int rows = grid.rows;
	const double *seg_d = grid.seg_d.data();
	const int32_t *cell_start = grid.cell_start.data();
	const int32_t *cell_segs = grid.cell_segs.data();
	int cx = (int)std::floor((ox - min_x) / cell);
	int cz = (int)std::floor((oz - min_z) / cell);
	int step_x = dx > 0.0 ? 1 : -1;
	int step_z = dz > 0.0 ? 1 : -1;
	double t_delta_x = dx != 0.0 ? cell / std::fabs(dx) : INFINITY;
	double t_delta_z = dz != 0.0 ? cell / std::fabs(dz) : INFINITY;
	double t_max_x = dx != 0.0 ? ((cx + (dx > 0.0 ? 1 : 0)) * cell + min_x - ox) / dx : INFINITY;
	double t_max_z = dz != 0.0 ? ((cz + (dz > 0.0 ? 1 : 0)) * cell + min_z - oz) / dz : INFINITY;
	double best = max_dist;

	while (cx >= 0 && cz >= 0 && cx < cols && cz < rows) {
		int ci = cz * cols + cx;
		int end = cell_start[ci + 1];
		for (int k = cell_start[ci]; k < end; k++) {
			int o = cell_segs[k] << 2;
			double ex = seg_d[o + 2];
			double ez = seg_d[o + 3];
			double denom = dx * ez - dz * ex;
			if (denom > -1e-9 && denom < 1e-9) {
				continue;
			}
			double wx = seg_d[o] - ox;
			double wz = seg_d[o + 1] - oz;
			double t = (wx * ez - wz * ex) / denom;
			if (t < 0.0 || t >= best) {
				continue;
			}
			double s = (wx * dz - wz * dx) / denom;
			if (s >= 0.0 && s <= 1.0) {
				best = t;
			}
		}
		double t_next = t_max_x < t_max_z ? t_max_x : t_max_z;
		if (best <= t_next || t_next > max_dist) {
			break;
		}
		if (t_max_x < t_max_z) {
			cx += step_x;
			t_max_x += t_delta_x;
		} else {
			cz += step_z;
			t_max_z += t_delta_z;
		}
	}
	return best;
}

// Collision.collide_capsule: deepest contact between a capsule (core P0-P1, radius R)
// and the one-sided walls in the grid cells it overlaps.
bool collide_capsule(const WallGrid &grid, double p0x, double p0z, double p1x, double p1z, double R, Contact &out,
		double max_behind) {
	const double cell = grid.cell;
	const double min_x = grid.min_x;
	const double min_z = grid.min_z;
	const int cols = grid.cols;
	const int rows = grid.rows;
	const double *seg_d = grid.seg_d.data();
	const int32_t *cell_start = grid.cell_start.data();
	const int32_t *cell_segs = grid.cell_segs.data();
	const int32_t *seg_cell = grid.seg_cell.data();
	const double *inward = grid.inward.data();
	double x0 = minf(p0x, p1x) - R;
	double x1 = maxf(p0x, p1x) + R;
	double z0 = minf(p0z, p1z) - R;
	double z1 = maxf(p0z, p1z) + R;
	int c0 = maxi(0, (int)std::floor((x0 - min_x) / cell));
	int c1 = mini(cols - 1, (int)std::floor((x1 - min_x) / cell));
	int r0 = maxi(0, (int)std::floor((z0 - min_z) / cell));
	int r1 = mini(rows - 1, (int)std::floor((z1 - min_z) / cell));
	double best_depth = 0.0;
	bool found = false;
	double ux = p1x - p0x;
	double uz = p1z - p0z;
	double uu = ux * ux + uz * uz;
	if (uu == 0.0) {
		uu = 1e-9;
	}

	for (int r = r0; r <= r1; r++) {
		for (int c = c0; c <= c1; c++) {
			int ci = r * cols + c;
			int end = cell_start[ci + 1];
			for (int k = cell_start[ci]; k < end; k++) {
				int s = cell_segs[k];
				// each segment once: in the first cell of the query that lists it
				if (c != maxi(c0, seg_cell[s * 2]) || r != maxi(r0, seg_cell[s * 2 + 1])) {
					continue;
				}
				int o = s * 4;
				double ax = seg_d[o];
				double az = seg_d[o + 1];
				double ex = seg_d[o + 2];
				double ez = seg_d[o + 3];
				double bx = ax + ex;
				double bz = az + ez;
				// quick reject: segment bounding box vs capsule bounding box
				if ((ax < x0 && bx < x0) || (ax > x1 && bx > x1) || (az < z0 && bz < z0) || (az > z1 && bz > z1)) {
					continue;
				}
				double mx = inward[s * 2];
				double mz = inward[s * 2 + 1];
				double ee = ex * ex + ez * ez;
				if (ee == 0.0) {
					ee = 1e-9;
				}
				// signed distances of the core ends to the wall line (+ = road side)
				double s0 = (p0x - ax) * mx + (p0z - az) * mz;
				double s1 = (p1x - ax) * mx + (p1z - az) * mz;
				double depth;
				double n_x;
				double n_z;
				double min_s = s0 < s1 ? s0 : s1;
				if (min_s < 0.0) {
					// Some of the core is behind the wall line: inside the wall's span?
					if (min_s < -max_behind) {
						continue;
					}
					double qx = s0 < s1 ? p0x : p1x;
					double qz = s0 < s1 ? p0z : p1z;
					double tc;
					if (s0 * s1 < 0.0) {
						double f = s0 / (s0 - s1);
						tc = ((p0x + ux * f - ax) * ex + (p0z + uz * f - az) * ez) / ee;
					} else {
						tc = ((qx - ax) * ex + (qz - az) * ez) / ee;
					}
					if (!(tc < 0.0 || tc > 1.0)) {
						depth = R - min_s;
						if (depth > best_depth) {
							best_depth = depth;
							found = true;
							out.depth = depth;
							out.nx = mx;
							out.nz = mz;
							out.px = qx - mx * R;
							out.pz = qz - mz * R;
							out.seg = s;
						}
						continue;
					}
					// beyond the wall's ends: treat as an ordinary distance test below
				}
				// Closest points between the two segments: at an endpoint of one of them.
				double bd = INFINITY;
				double bcx = 0.0, bcz = 0.0, bwx = 0.0, bwz = 0.0;
				// core ends against the wall segment
				double t = ((p0x - ax) * ex + (p0z - az) * ez) / ee;
				t = t < 0.0 ? 0.0 : (t > 1.0 ? 1.0 : t);
				double wx = ax + ex * t;
				double wz = az + ez * t;
				double d = (p0x - wx) * (p0x - wx) + (p0z - wz) * (p0z - wz);
				if (d < bd) {
					bd = d; bcx = p0x; bcz = p0z; bwx = wx; bwz = wz;
				}
				t = ((p1x - ax) * ex + (p1z - az) * ez) / ee;
				t = t < 0.0 ? 0.0 : (t > 1.0 ? 1.0 : t);
				wx = ax + ex * t;
				wz = az + ez * t;
				d = (p1x - wx) * (p1x - wx) + (p1z - wz) * (p1z - wz);
				if (d < bd) {
					bd = d; bcx = p1x; bcz = p1z; bwx = wx; bwz = wz;
				}
				// wall ends against the core
				t = ((ax - p0x) * ux + (az - p0z) * uz) / uu;
				t = t < 0.0 ? 0.0 : (t > 1.0 ? 1.0 : t);
				double cx = p0x + ux * t;
				double cz = p0z + uz * t;
				d = (cx - ax) * (cx - ax) + (cz - az) * (cz - az);
				if (d < bd) {
					bd = d; bcx = cx; bcz = cz; bwx = ax; bwz = az;
				}
				t = ((bx - p0x) * ux + (bz - p0z) * uz) / uu;
				t = t < 0.0 ? 0.0 : (t > 1.0 ? 1.0 : t);
				cx = p0x + ux * t;
				cz = p0z + uz * t;
				d = (cx - bx) * (cx - bx) + (cz - bz) * (cz - bz);
				if (d < bd) {
					bd = d; bcx = cx; bcz = cz; bwx = bx; bwz = bz;
				}
				if (bd >= R * R) {
					continue;
				}
				double dist = std::sqrt(bd);
				if (dist > 1e-6) {
					n_x = (bcx - bwx) / dist;
					n_z = (bcz - bwz) / dist;
					// never push towards the back of the wall
					if (n_x * mx + n_z * mz < 0.0) {
						n_x = mx;
						n_z = mz;
					}
				} else {
					n_x = mx;
					n_z = mz;
				}
				depth = R - dist;
				if (depth > best_depth) {
					best_depth = depth;
					found = true;
					out.depth = depth;
					out.nx = n_x;
					out.nz = n_z;
					out.px = bcx - n_x * R;
					out.pz = bcz - n_z * R;
					out.seg = s;
				}
			}
		}
	}
	if (!found) {
		out.depth = 0.0;
	}
	return found;
}

// Collision.collide_solids (v8.2): deepest contact with a solid thing on the land, deeper than out.depth.
static bool collide_solids(const Land &land, double p0x, double p0z, double p1x, double p1z, double R, double above, Contact &out) {
	if (land.gnx == 0) {
		return false;
	}
	int c0 = (int)std::floor((minf(p0x, p1x) - R) / LAND_CELL) - land.gx0;
	int c1 = (int)std::floor((maxf(p0x, p1x) + R) / LAND_CELL) - land.gx0;
	int r0 = (int)std::floor((minf(p0z, p1z) - R) / LAND_CELL) - land.gz0;
	int r1 = (int)std::floor((maxf(p0z, p1z) + R) / LAND_CELL) - land.gz0;
	c0 = c0 < 0 ? 0 : c0;
	r0 = r0 < 0 ? 0 : r0;
	c1 = c1 > land.gnx - 1 ? land.gnx - 1 : c1;
	r1 = r1 > land.gnz - 1 ? land.gnz - 1 : r1;
	double ux = p1x - p0x;
	double uz = p1z - p0z;
	double uu = ux * ux + uz * uz;
	if (uu == 0.0) {
		uu = 1e-9;
	}
	bool found = false;
	for (int r = r0; r <= r1; r++) {
		for (int c = c0; c <= c1; c++) {
			int ci = r * land.gnx + c;
			for (int k = land.start[ci]; k < land.start[ci + 1]; k++) {
				int item = land.items[k];
				if (item >= 0) {
					const double *s = &land.round[item * 4];
					double sx = s[0];
					double sz = s[1];
					double reach = R + s[2];
					double t = ((sx - p0x) * ux + (sz - p0z) * uz) / uu;
					t = t < 0.0 ? 0.0 : (t > 1.0 ? 1.0 : t);
					double dx = p0x + ux * t - sx;
					double dz = p0z + uz * t - sz;
					double d2 = dx * dx + dz * dz;
					if (d2 >= reach * reach) {
						continue;
					}
					double d = std::sqrt(d2);
					if (reach - d <= out.depth) {
						continue;
					}
					if (above != INFINITY && above > land.height(sx, sz) + s[3]) {
						continue;
					}
					if (d > 1e-6) {
						dx /= d;
						dz /= d;
					} else { // the core lies on the middle: out along the car
						d = std::sqrt(uu);
						dx = -ux / d;
						dz = -uz / d;
						d = 0.0;
					}
					found = true;
					out.depth = reach - d;
					out.nx = dx;
					out.nz = dz;
					out.px = p0x + ux * t - dx * R;
					out.pz = p0z + uz * t - dz * R;
					out.seg = item;
				} else {
					const double *s = &land.box[(-1 - item) * 7];
					double bx = s[0];
					double bz = s[1];
					double hl = s[2];
					double hw = s[3];
					double sn = s[4];
					double cs = s[5];
					// the core in the box's frame: a along its length (sin, cos), b across it (cos, -sin)
					double a0 = (p0x - bx) * sn + (p0z - bz) * cs;
					double b0 = (p0x - bx) * cs - (p0z - bz) * sn;
					double a1 = (p1x - bx) * sn + (p1z - bz) * cs;
					double b1 = (p1x - bx) * cs - (p1z - bz) * sn;
					if ((a0 > hl + R && a1 > hl + R) || (a0 < -hl - R && a1 < -hl - R) || (b0 > hw + R && b1 > hw + R) || (b0 < -hw - R && b1 < -hw - R)) {
						continue;
					}
					double depth = 0.0;
					double na = 0.0;
					double nb = 0.0;
					double qa = 0.0;
					double qb = 0.0;
					// the core's ends against the box
					for (int e = 0; e < 2; e++) {
						double a = e == 0 ? a0 : a1;
						double b = e == 0 ? b0 : b1;
						double ca = a < -hl ? -hl : (a > hl ? hl : a);
						double cb = b < -hw ? -hw : (b > hw ? hw : b);
						double da = a - ca;
						double db = b - cb;
						if (da == 0.0 && db == 0.0) { // inside: out through the nearest side
							double oa = hl - std::fabs(a);
							double ob = hw - std::fabs(b);
							double dd = R + (oa < ob ? oa : ob);
							if (dd > depth) {
								depth = dd;
								na = oa < ob ? (a > 0.0 ? 1.0 : -1.0) : 0.0;
								nb = oa < ob ? 0.0 : (b > 0.0 ? 1.0 : -1.0);
								qa = a;
								qb = b;
							}
							continue;
						}
						double l = std::sqrt(da * da + db * db);
						if (R - l > depth) {
							depth = R - l;
							na = da / l;
							nb = db / l;
							qa = a;
							qb = b;
						}
					}
					// the box's corners against the core
					double ua = a1 - a0;
					double ub = b1 - b0;
					for (int e = 0; e < 4; e++) {
						double ka = e < 2 ? hl : -hl;
						double kb = (e & 1) == 0 ? hw : -hw;
						double t = ((ka - a0) * ua + (kb - b0) * ub) / uu;
						if (t <= 0.0 || t >= 1.0) {
							continue; // (an end is nearer: done above)
						}
						double da = a0 + ua * t - ka;
						double db = b0 + ub * t - kb;
						double l = std::sqrt(da * da + db * db);
						if (l < 1e-6 || R - l <= depth) {
							continue;
						}
						if (da * ka < 0.0 && db * kb < 0.0) {
							// the core has gone past the corner into the box: back out
							da = -da;
							db = -db;
							depth = R + l;
						} else {
							depth = R - l;
						}
						na = da / l;
						nb = db / l;
						qa = a0 + ua * t;
						qb = b0 + ub * t;
					}
					if (depth <= out.depth) {
						continue;
					}
					if (above != INFINITY && above > land.height(bx, bz) + s[6]) {
						continue;
					}
					found = true;
					out.depth = depth;
					out.nx = na * sn + nb * cs;
					out.nz = na * cs - nb * sn;
					out.px = bx + qa * sn + qb * cs - out.nx * R;
					out.pz = bz + qa * cs - qb * sn - out.nz * R;
					out.seg = item;
				}
			}
		}
	}
	return found;
}

// ===========================================================================
// car.gd
// ===========================================================================

namespace {

// Car._land_grad (v8.2): the land's share under the car; its gradient into c.land_at, the shoulder's slope into c.land_edge.
double land_grad(CarState &c, const Track &track, int i, double t, double at_lat, double half) {
	double e = (at_lat > 0.0 ? at_lat : -at_lat) - half;
	if (e <= 0.0) {
		return 0.0;
	}
	int j = track.closed ? (i + 1) % track.N : mini(i + 1, track.count - 1);
	double cy = track.py[i] + (track.py[j] - track.py[i]) * t;
	double bk = track.bank[i] + (track.bank[j] - track.bank[i]) * t;
	double edge = cy - (at_lat > 0.0 ? half : -half) * std::tan(bk);
	double rise = track.land.slope_at(c.x, c.z, c.land_at.gx, c.land_at.gz) - edge;
	double u = off_slope(std::fabs(rise), e);
	c.land_edge = 0.0;
	if (u < 1.0) {
		double w = minf(OFF_SLOPE + OFF_SLOPE_K * std::fabs(rise), OFF_SLOPE_MAX);
		c.land_edge = rise * 6.0 * (e / w) * (1.0 - e / w) / w;
	}
	return u;
}

// Car._height_near (v8.2): the ground (dx, dz) m from the car, which is beside the road at loc.
double height_near(const CarState &c, const Track &track, const Loc &loc, double dx, double dz) {
	double at = loc.lat + dx * loc.nx + dz * loc.nz;
	double e = (at > 0.0 ? at : -at) - loc.hw;
	if (e >= OFF_SLOPE_MAX) {
		return track.land.height(c.x + dx, c.z + dz);
	}
	int i = loc.idx;
	int j = track.closed ? (i + 1) % track.N : mini(i + 1, track.count - 1);
	double slope_t = track.phys_slope[i] + (track.phys_slope[j] - track.phys_slope[i]) * loc.t;
	double road = track.py[i] + (track.py[j] - track.py[i]) * loc.t + slope_t * (dz * loc.nx - dx * loc.nz);
	double tb = std::tan(track.bank[i] + (track.bank[j] - track.bank[i]) * loc.t);
	if (e <= 0.0) {
		return road - at * tb;
	}
	double edge = road - (at > 0.0 ? loc.hw : -loc.hw) * tb;
	double gy = track.land.height(c.x + dx, c.z + dz);
	return edge + (gy - edge) * off_slope(std::fabs(edge - gy), e);
}

// Car._land_press (v8.2): the push of the land's curvature on the car (m/s2).
double land_press(const CarState &c, const Track &track, double x0, double z0) {
	double v2 = c.vx * c.vx + c.vz * c.vz;
	if (v2 < 1.0) {
		return 0.0;
	}
	double k = LAND_REACH / std::sqrt(v2);
	const Land &land = track.land;
	return (land.height(x0 + c.vx * k, z0 + c.vz * k) - 2.0 * land.height(x0, z0) + land.height(x0 - c.vx * k, z0 - c.vz * k)) / (LAND_REACH * LAND_REACH) * v2;
}

// Car._road_grad: the gradient of the road's (or the land's) height under the car (into grad_x, grad_z).
void road_grad(CarState &c, const Track &track, const Loc &loc) {
	int i = loc.idx;
	int j = track.closed ? (i + 1) % track.N : mini(i + 1, track.count - 1);
	const double *ps = track.phys_slope.data();
	double slope_t = ps[i] + (ps[j] - ps[i]) * loc.t;
	double tb = std::tan(loc.bank);
	double nx = loc.nx;
	double nz = loc.nz;
	double tx = -nz;
	double tz = nx;
	c.grad_x = slope_t * tx - tb * nx;
	c.grad_z = slope_t * tz - tb * nz;
	if (track.has_land && track.open_edges && loc.off > 0.0) {
		double off = land_grad(c, track, i, loc.t, loc.lat, loc.hw);
		c.grad_x += (c.land_at.gx - slope_t * tx) * off;
		c.grad_z += (c.land_at.gz - slope_t * tz) * off;
	}
}

// Car._road_attitude: pitch/roll of the road surface under the car (into att_pitch / att_roll).
void road_attitude(CarState &c, const Track &track, const Loc &loc) {
	road_grad(c, track, loc);
	double gx = c.grad_x;
	double gz = c.grad_z;
	if (track.has_land && track.open_edges && loc.off > 0.0) { // half the shoulder's own slope (it is narrower than the car)
		double s = c.land_edge * (loc.lat > 0.0 ? 0.5 : -0.5);
		gx += s * loc.nx;
		gz += s * loc.nz;
	}
	double fx = std::sin(c.yaw);
	double fz = std::cos(c.yaw);
	c.att_pitch = std::atan(gx * fx + gz * fz); // uphill ahead -> nose up
	c.att_roll = std::atan(gx * fz - gz * fx); // ground rising to the left -> left side up
}

// Car._axle_mix: blend of the surfaces at fractional sample p (into c.mx_*).
void axle_mix(CarState &c, const Spec &P, const Track &track, double p) {
	int n = track.count;
	int k;
	double f;
	if (track.closed) {
		double kf = std::floor(p);
		f = p - kf;
		k = posmod((int)kf, track.N);
	} else if (p <= 0.0) {
		k = 0;
		f = 0.0;
	} else if (p >= n - 1) {
		k = n - 2;
		f = 1.0;
	} else {
		double kf2 = std::floor(p);
		k = (int)kf2;
		f = p - kf2;
	}
	int j = track.closed ? (k + 1) % track.N : k + 1;
	int S = track.surf_n;
	const double *W = track.surf_w.data();
	double g = 0.0;
	double st = 0.0;
	double r = 0.0;
	double e = 0.0;
	double bk = 0.0;
	double ab = 0.0;
	double wl = 0.0;
	double a0 = 0.0;
	double off = c.mx_off;
	int vg = track.verge;
	for (int s = 0; s < S; s++) {
		double wa = W[k * S + s];
		double w = wa + (W[j * S + s] - wa) * f;
		if (off > 0.0) {
			w = w * (1.0 - off) + (s == vg ? off : 0.0);
		}
		if (s == 0) {
			a0 = w;
		}
		g += w * P.surf_grip[s];
		st += w * track.surf_stiff[s];
		r += w * track.surf_roll[s];
		e += w * track.surf_esc[s];
		bk += w * track.surf_brake[s];
		ab += w * track.surf_abs[s];
		wl += w * track.surf_wall[s];
	}
	c.mx_pure = a0 == 1.0;
	c.mx_g = g * (1.0 - (1.0 - VERGE_GRIP) * off);
	c.mx_k = st;
	double vr = VERGE_ROLL * std::min(c.speed / VERGE_V, 1.0); // (the speed of the last step)
	if (vr < r)
		vr = r;
	c.mx_r = r + (vr - r) * off;
	c.mx_e = e;
	c.mx_b = bk;
	c.mx_a = ab;
	c.mx_w = wl;
}

// Car._edge_add (v8.4): a share w of a kind of run-off (into c.mx_*).
void edge_add(CarState &c, const Spec &P, const Track &track, int kind, double w) {
	if (w <= 0.0) {
		return;
	}
	double g = track.kind_grip[kind];
	if (track.kind_loose[kind] > 0.0) {
		g = minf(0.95, g * (P.surf_grip.size() > 1 ? P.surf_grip[1] : EDGE_DIRT) / EDGE_DIRT);
	}
	double s = c.speed / track.kind_fast[kind]; // (the speed of the last step)
	s = s > 1.0 ? 1.0 : s;
	c.mx_g += w * g;
	c.mx_k += w * track.kind_stiff[kind];
	c.mx_r += w * (track.kind_slow[kind] + (track.kind_roll[kind] - track.kind_slow[kind]) * s);
	c.mx_e += w * track.kind_esc[kind];
	c.mx_b += w * track.kind_brake[kind];
	c.mx_a += w * track.kind_abs[kind];
	c.mx_w += w * track.kind_wall[kind];
}

// Car._edge_axle (v8.4): one axle at fractional sample p, e m beyond the road's edge, its wheels w m either side, on side o.
void edge_axle(CarState &c, const Spec &P, const Track &track, double p, double e, double w, int o) {
	int k = (int)std::floor(p + 0.5);
	int n = track.count;
	if (track.closed) {
		k = posmod(k, n);
	} else {
		k = k < 0 ? 0 : (k > n - 1 ? n - 1 : k);
	}
	int q = k * 2 + o;
	double kerb = track.edge_kerb[q];
	double to = track.edge_to[q];
	double u = (e + w - kerb) / EDGE_BLEND;
	u = u < 0.0 ? 0.0 : (u > 1.0 ? 1.0 : u);
	double v = (e + w - to) / EDGE_BLEND;
	v = v < 0.0 ? 0.0 : (v > 1.0 ? 1.0 : v);
	double u2 = (e - w - kerb) / EDGE_BLEND;
	u2 = u2 < 0.0 ? 0.0 : (u2 > 1.0 ? 1.0 : u2);
	double v2 = (e - w - to) / EDGE_BLEND;
	v2 = v2 < 0.0 ? 0.0 : (v2 > 1.0 ? 1.0 : v2);
	double wb = (u * v + u2 * v2) * 0.5;
	double wa = (u + u2) * 0.5 - wb;
	double wr = 1.0 - wa - wb;
	c.mx_pure = u == 0.0 && u2 == 0.0;
	c.mx_g = wr;
	c.mx_k = wr;
	c.mx_r = wr;
	c.mx_e = wr;
	c.mx_b = wr;
	c.mx_a = wr * 0.97;
	c.mx_w = wr;
	edge_add(c, P, track, track.edge_kind[q], wa);
	edge_add(c, P, track, track.edge_kind2[q], wb);
}

// Car._edge_mix (v8.4): the run-off of a real circuit under the car.
void edge_mix(CarState &c, const Spec &P, const Track &track) {
	double side = c.lat > 0.0 ? 1.0 : -1.0;
	double e = c.lat * side - c.hw;
	if (e < -(P.half_length + P.radius)) {
		return;
	}
	double fx = std::sin(c.yaw);
	double fz = std::cos(c.yaw);
	double cos_t = fx * -c.nz + fz * c.nx; // heading along the road, and out of it
	double out = (fx * c.nx + fz * c.nz) * side;
	double w = WHEEL_OUT * P.radius * (cos_t > 0.0 ? cos_t : -cos_t);
	int o = c.lat > 0.0 ? 0 : 1;
	double p0 = c.idx + c.t;
	edge_axle(c, P, track, p0 + (P.cg_to_front * cos_t) / track.seg_len, e + P.cg_to_front * out, w, o);
	bool pure_f = c.mx_pure;
	c.env_gf = c.mx_g;
	c.env_kf = c.mx_k;
	c.env_rf = c.mx_r;
	double esc_f = c.mx_e;
	double bk_f = c.mx_b;
	double abs_f = c.mx_a;
	double wall_f = c.mx_w;
	edge_axle(c, P, track, p0 - (P.cg_to_rear * cos_t) / track.seg_len, e - P.cg_to_rear * out, w, o);
	if (pure_f && c.mx_pure) {
		return;
	}
	c.env_loose = true;
	c.env_gr = c.mx_g;
	c.env_kr = c.mx_k;
	c.env_rr = c.mx_r;
	c.env_sesc = (esc_f + c.mx_e) * 0.5;
	c.env_pk = std::atan((P.peak_slip / c.env_kf) * P.steer_slip_gain);
	c.env_bk = (bk_f + c.mx_b) * 0.5;
	c.env_abs = (abs_f + c.mx_a) * 0.5;
	c.env_wall = (wall_f + c.mx_w) * 0.5;
}

// Car._surface_mix: the surface blend under both axles (front cg_to_front ahead, rear cg_to_rear behind).
void surface_mix(CarState &c, const Spec &P, const Track &track) {
	c.env_loose = false;
	if (track.surf_w.empty()) {
		if (track.has_edges) {
			edge_mix(c, P, track);
		}
		return;
	}
	double cos_t = std::sin(c.yaw) * -c.nz + std::cos(c.yaw) * c.nx; // heading against the road's tangent
	double p0 = c.idx + c.t;
	// (v6.27) open edges: off the road the run-off's surface takes over across a metre around the edge
	double off = 0.0;
	if (track.open_edges) {
		off = ((c.lat > 0.0 ? c.lat : -c.lat) - c.hw + 0.5) / VERGE_BLEND;
		off = off < 0.0 ? 0.0 : (off > 1.0 ? 1.0 : off);
	}
	c.mx_off = off;
	axle_mix(c, P, track, p0 + (P.cg_to_front * cos_t) / track.seg_len);
	bool pure_f = c.mx_pure;
	c.env_gf = c.mx_g;
	c.env_kf = c.mx_k;
	c.env_rf = c.mx_r;
	double esc_f = c.mx_e;
	double bk_f = c.mx_b;
	double abs_f = c.mx_a;
	double wall_f = c.mx_w;
	axle_mix(c, P, track, p0 - (P.cg_to_rear * cos_t) / track.seg_len);
	if (pure_f && c.mx_pure) {
		return;
	}
	c.env_loose = true;
	c.env_gr = c.mx_g;
	c.env_kr = c.mx_k;
	c.env_rr = c.mx_r;
	c.env_sesc = (esc_f + c.mx_e) * 0.5;
	c.env_pk = std::atan((P.peak_slip / c.env_kf) * P.steer_slip_gain);
	c.env_bk = (bk_f + c.mx_b) * 0.5;
	c.env_abs = (abs_f + c.mx_a) * 0.5;
	c.env_wall = (wall_f + c.mx_w) * 0.5;
}

// Car._surface_env: gravity along the road and the normal load (once per step).
void surface_env(CarState &c, const Spec &P, const Track &track) {
	surface_mix(c, P, track);
	int i = c.idx;
	int j = track.closed ? (i + 1) % track.N : mini(i + 1, track.count - 1);
	double t = c.t;
	const double *ps = track.phys_slope.data();
	double slope_t = ps[i] + (ps[j] - ps[i]) * t;
	double tb = std::tan(c.bank);
	// gradient of the road height on the x/z plane: along the tangent + across (bank)
	double nx = c.nx; // left normal
	double nz = c.nz;
	double tx = -nz; // tangent
	double tz = nx;
	double gx = slope_t * tx - tb * nx;
	double gz = slope_t * tz - tb * nz;
	double off = 0.0;
	if (track.has_land && track.open_edges) {
		off = land_grad(c, track, i, t, c.lat, c.hw);
		if (off > 0.0) { // (v8.2) the land's gradient takes over across the shoulder
			gx += (c.land_at.gx - slope_t * tx) * off;
			gz += (c.land_at.gz - slope_t * tz) * off;
		}
	}
	double g2 = gx * gx + gz * gz;
	double inv_s = 1.0 / std::sqrt(1.0 + g2); // cos of the surface tilt
	c.env_gx = -G * gx * inv_s;
	c.env_gz = -G * gz * inv_s;
	if (!c.grounded) {
		c.env_gn = 0.0;
		return;
	}
	// normal acceleration: g cos + (lateral acceleration into the slope) sin + vertical curvature
	double fx = std::sin(c.yaw);
	double fz = std::cos(c.yaw);
	double u = c.vx * fx + c.vz * fz;
	double a_lat = u * c.yaw_rate; // centripetal, towards the car's left
	double lx = fz;
	double lz = -fx;
	double gl = std::sqrt(g2);
	double into = 0.0;
	if (gl > 1e-4) {
		into = -a_lat * (lx * gx + lz * gz) / gl; // acceleration towards down-slope
	}
	double sin_s = gl * inv_s;
	const double *pk = track.phys_kv.data();
	double kv_t = pk[i] + (pk[j] - pk[i]) * t;
	double vt = c.vx * tx + c.vz * tz;
	double press = kv_t * vt * vt;
	if (off > 0.0) {
		press += (land_press(c, track, c.x, c.z) - press) * off;
	}
	double gn = G * inv_s + into * sin_s + press;
	c.env_gn = gn < 0.0 ? 0.0 : (gn > 2.2 * G ? 2.2 * G : gn);
}

// Car._drivetrain: gearbox, engine, brakes, handbrake lever, ESC gating (once per step).
void drivetrain(CarState &c, const Spec &P, double thr, bool hb, double dt) {
	double fx = std::sin(c.yaw);
	double fz = std::cos(c.yaw);
	double u = c.vx * fx + c.vz * fz;
	double wheel_rpm = (std::fabs(u) / P.wheel_radius) * (30.0 / PI);

	// Direction logic: brake to a stop first, then reverse (and the other way round).
	double drive = 0.0;
	double brake = 0.0;
	if (c.gear_ == -1) {
		if (thr > 0.02 && u > -1.0) {
			c.gear_ = 1;
		}
	} else if (thr < -0.02 && u < 1.0) {
		c.gear_ = -1;
	}
	if (c.gear_ >= 1 && thr < -0.02) {
		brake = -thr;
	} else if (c.gear_ == -1 && thr > 0.02) {
		brake = thr;
	}

	if (c.gear_ >= 1) {
		// automatic gearbox
		if (c.shift > 0.0) {
			c.shift -= dt;
		}
		double fd = P.final_drive;
		const std::vector<double> &gears = P.gears;
		double rpm_w = wheel_rpm * gears[c.gear_ - 1] * fd;
		if (c.shift <= 0.0 && c.grounded) {
			if (rpm_w > P.upshift_rpm && c.gear_ < (int)gears.size() && thr > 0.02) {
				c.gear_ += 1;
				c.shift = P.shift_time;
			} else if (c.gear_ > 1 && rpm_w < P.downshift_rpm && wheel_rpm * gears[c.gear_ - 2] * fd < P.upshift_rpm - 700.0) {
				c.gear_ -= 1;
				c.shift = P.shift_time * 0.5;
			}
			rpm_w = wheel_rpm * gears[c.gear_ - 1] * fd;
		}
		double ratio = gears[c.gear_ - 1] * fd;
		// clutch slip when pulling away in first gear
		double rpm_eng = rpm_w;
		if (c.gear_ == 1 && thr > 0.02) {
			rpm_eng = maxf(rpm_w, P.idle_rpm + (P.launch_rpm - P.idle_rpm) * thr);
		}
		rpm_eng = maxf(P.idle_rpm, rpm_eng);
		if (thr > 0.02) {
			if (c.shift <= 0.0 && rpm_w < P.redline) {
				drive = (P.engine_torque(rpm_eng) * thr * ratio * P.efficiency) / P.wheel_radius;
			}
		} else if (c.grounded && rpm_w > P.idle_rpm * 1.2) {
			// engine braking (friction + pumping torque grows with rpm)
			drive = -((25.0 + 0.009 * rpm_w) * ratio) / P.wheel_radius * signf(u);
		}
		c.gear = (c.speed < 0.3 && thr <= 0.02) ? 0 : c.gear_;
		double rpm_target = c.grounded ? rpm_eng : maxf(rpm_eng, P.idle_rpm + (P.redline - P.idle_rpm) * maxf(0.0, thr));
		c.rpm += (minf(P.redline, rpm_target) - c.rpm) * minf(1.0, dt * 18.0);
	} else {
		// reverse gear
		double ratio = P.reverse_ratio * P.final_drive;
		double rpm_w = wheel_rpm * ratio;
		double rpm_eng = maxf(rpm_w, P.idle_rpm + 2500.0 * maxf(0.0, -thr));
		if (thr < -0.02 && u > -P.max_reverse) {
			drive = -(P.engine_torque(rpm_eng) * -thr * ratio * P.efficiency * 0.6) / P.wheel_radius;
		}
		c.gear = -1;
		c.rpm += (minf(P.redline, rpm_eng) - c.rpm) * minf(1.0, dt * 18.0);
	}
	c.env_drive = drive;
	c.env_brake = brake * P.brake_force;
	// handbrake lever: ramps in (a keyboard tap gives a short, partial pull)
	if (hb) {
		c.hb = minf(1.0, c.hb + P.handbrake_rate * dt);
	} else {
		c.hb = maxf(0.0, c.hb - 2.0 * P.handbrake_rate * dt);
	}
	c.env_hb = c.hb;
	// stability control: off while the handbrake is used and for a moment after, then fades back in
	if (c.hb > 0.02) {
		c.esc_off = P.esc_handbrake_hold;
	} else if (c.esc_off > 0.0) {
		c.esc_off = maxf(0.0, c.esc_off - dt);
	}
	c.env_esc = P.esc * (c.esc_off <= 0.0 ? 1.0 : (c.esc_off >= 0.5 ? 0.0 : 1.0 - c.esc_off / 0.5));
	// ... and while scraping a wall (the wall, not the tyres, sets the rotation then)
	int wt = c.wall_t;
	if (wt < 45) {
		c.env_esc *= wt < 15 ? 0.0 : (wt - 15) / 30.0;
	}
	c.braking = brake > 0.02 || (c.hb > 0.1 && c.speed > 1.0);
}

// Car._mu_at
inline double mu_at(const Spec &P, double load, double load0) {
	double r = load / load0;
	double k = 1.0 - P.load_sensitivity * (r - 1.0);
	return P.mu * (k < 0.6 ? 0.6 : (k > 1.2 ? 1.2 : k));
}

// Car._secant: magic formula force ratio divided by slip (secant stiffness), finite at 0.
inline double secant(const Spec &P, double xs) {
	double ax = xs < 0.0 ? -xs : xs;
	if (ax < 1e-4) {
		return P.pac_slope0;
	}
	return P.pacejka(ax) / ax;
}

// Car._planar_step: bicycle model, one sub-step.
void planar_step(CarState &c, const Spec &P, double h) {
	double L = P.wheelbase;
	double m = P.mass;
	double iz = P.inertia;
	double a = P.cg_to_front;
	double b = P.cg_to_rear;
	double yaw0 = c.yaw;
	double fx = std::sin(yaw0);
	double fz = std::cos(yaw0);
	double lx = fz;
	double lz = -fx;
	double u = c.vx * fx + c.vz * fz;
	double v = c.vx * lx + c.vz * lz;
	double r = c.yaw_rate;
	double spd = std::sqrt(u * u + v * v);

	// External forces in the car frame: aero drag, gravity along the road.
	double drag_k = P.drag * spd;
	double fx_e = -drag_k * u + m * (c.env_gx * fx + c.env_gz * fz);
	double fy_e = -drag_k * v + m * (c.env_gx * lx + c.env_gz * lz);

	if (!c.grounded) {
		// In the air: no tyre forces; the take-off yaw rate slowly damped, steering adds a little.
		double r0 = (r - c.air_rs) * std::exp(-P.air_yaw_damp * h);
		c.air_rs += (c.sc * P.air_steer - c.air_rs) * (1.0 - std::exp(-h / P.air_steer_tau));
		c.yaw_rate = r0 + c.air_rs;
		c.vx += ((fx_e * fx + fy_e * lx) / m) * h;
		c.vz += ((fx_e * fz + fy_e * lz) / m) * h;
		c.yaw = yaw0 + c.yaw_rate * h;
		c.x += c.vx * h;
		c.z += c.vz * h;
		c.steer_angle = c.sc * P.steer_lock * 0.5;
		c.slip_f = 0.0;
		c.slip_r = 0.0;
		c.tc_cut = 0.0;
		c.ax += (0.0 - c.ax) * minf(1.0, h * 10.0);
		c.ay = 0.0;
		return;
	}

	// --- normal loads ---
	double down = P.downforce * spd * spd;
	double w = m * c.env_gn;
	// longitudinal weight transfer (v6.37: while slowing, only brake_dive of the height counts)
	double hc = c.ax >= 0.0 ? P.cg_height : P.cg_height * P.brake_dive;
	double tr = (m * c.ax * hc) / L;
	double load_f = (w * b) / L + down * P.aero_front - tr;
	double load_r = (w * a) / L + down * (1.0 - P.aero_front) + tr;
	double min_load = 0.03 * w;
	if (load_f < min_load) {
		load_f = min_load;
	}
	if (load_r < min_load) {
		load_r = min_load;
	}
	double load_f0 = (m * G * b) / L;
	double load_r0 = (m * G * a) / L;
	double cap_f = mu_at(P, load_f, load_f0) * load_f;
	double cap_r = mu_at(P, load_r, load_r0) * load_r;
	bool loose = c.env_loose; // dirt / snow under an axle
	if (loose) {
		cap_f *= c.env_gf;
		cap_r *= c.env_gr;
	}

	// rolling resistance (opposes u, never reverses it)
	double sgn_u = u > 0.0 ? 1.0 : (u < 0.0 ? -1.0 : 0.0);
	double stop_f = (m * std::fabs(u)) / h; // force that would stop the car this sub-step
	double roll_f = P.roll_resist * (load_f + load_r);
	if (loose) {
		roll_f = P.roll_resist * (load_f * c.env_rf + load_r * c.env_rr);
	}
	if (roll_f > stop_f * 0.5) {
		roll_f = stop_f * 0.5;
	}
	fx_e -= roll_f * sgn_u;

	// --- longitudinal tyre forces ---
	double brake = c.env_brake;
	if (loose) {
		brake *= c.env_bk; // (v6.10) the brakes do more on loose ground
	}
	if (brake > stop_f * 0.9) {
		brake = stop_f * 0.9;
	}
	double hb = c.env_hb; // handbrake lever 0..1
	double drive_f = c.env_drive * P.drive_front;
	double drive_r = c.env_drive - drive_f;
	// Rear: cornering has priority (EBD / traction control), unless the handbrake is on.
	double fx_r = 0.0;
	double fy_cap_r = cap_r;
	double tc_cut = 0.0;
	if (hb > 0.0) {
		// Handbrake: a strong rear brake that bypasses the electronics; the drive the rear can't take goes to the front.
		drive_f += drive_r * hb;
		drive_r *= 1.0 - hb;
		double hbk = u < 25.0 ? P.handbrake : (u > 55.0 ? P.handbrake_fast : P.handbrake + ((P.handbrake_fast - P.handbrake) * (u - 25.0)) / 30.0);
		double fb = hb * hbk * cap_r;
		if (fb > stop_f * 0.5) {
			fb = stop_f * 0.5;
		}
		fx_r = drive_r - fb * sgn_u - brake * (1.0 - P.brake_front) * sgn_u;
		if (fx_r > 0.97 * cap_r) {
			fx_r = 0.97 * cap_r;
		} else if (fx_r < -0.97 * cap_r) {
			fx_r = -0.97 * cap_r;
		}
		fy_cap_r = std::sqrt(maxf(0.0, cap_r * cap_r - fx_r * fx_r));
	} else {
		double fy_prev = std::fabs(c.fyr) < cap_r ? std::fabs(c.fyr) : cap_r;
		double long_cap = 0.97 * std::sqrt(cap_r * cap_r - fy_prev * fy_prev);
		if (loose && brake > 0.0) {
			// (v6.10) braking on loose ground: more braking grip, the ABS's share of it
			long_cap = c.env_abs * c.env_bk * std::sqrt(cap_r * cap_r - fy_prev * fy_prev);
		}
		double want = drive_r - brake * (1.0 - P.brake_front) * sgn_u;
		bool sliding = std::fabs(c.slip_r) > P.peak_slip * P.slide_drive;
		if (sliding && want > 0.0) {
			// rear already sliding: the driven wheels spin up and keep it loose (power slide)
			if (want > 0.97 * cap_r) {
				want = 0.97 * cap_r;
			}
			fy_cap_r = std::sqrt(maxf(0.0, cap_r * cap_r - want * want));
		} else if (want > long_cap) {
			// traction control: cut what the rear can't use without losing cornering grip
			if (drive_r > 0.0) {
				tc_cut = maxf(tc_cut, (want - long_cap) / (std::fabs(c.env_drive) + 1.0));
			}
			want = long_cap;
		} else if (want < -long_cap) {
			want = -long_cap;
		}
		fx_r = want;
	}
	// Front: driving/braking has priority, cornering gets what is left.
	double fx_f = drive_f - brake * P.brake_front * sgn_u;
	double fx_cap_f = 0.97 * cap_f;
	bool ellipse = loose && brake > 0.0;
	if (ellipse) {
		// (v6.10) braking on loose ground: braking grip × env_bk, the ABS's share of it, cornering on an ellipse
		fx_cap_f = c.env_abs * c.env_bk * cap_f;
	}
	if (fx_f > fx_cap_f) {
		tc_cut = maxf(tc_cut, (fx_f - fx_cap_f) / (std::fabs(c.env_drive) + 1.0));
		fx_f = fx_cap_f;
	} else if (fx_f < -fx_cap_f) {
		fx_f = -fx_cap_f;
	}
	double fy_cap_f = std::sqrt(maxf(0.0, cap_f * cap_f - fx_f * fx_f));
	if (ellipse && cap_f > 0.0) { // (v6.23) not with an unloaded front axle: 0 / 0
		double q = fx_f / (c.env_bk * cap_f);
		fy_cap_f = cap_f * std::sqrt(maxf(0.0, 1.0 - q * q));
	}
	c.tc_cut = tc_cut;

	// --- steering angle: speed-sensitive lock + countersteer assist when the rear slides ---
	double sc = c.sc;
	double delta = 0.0;
	double delta_cmd = 0.0;
	if (u > 0.5) {
		double wf = (u - P.steer_slow_speed) / (P.steer_fast_speed - P.steer_slow_speed);
		wf = wf <= 0.0 ? 0.0 : (wf >= 1.0 ? 1.0 : wf * wf * (3.0 - 2.0 * wf));
		double lock;
		if (loose) {
			// the same lock for the grip and the tyre this surface leaves
			lock = std::atan((L * P.steer_ref_accel * c.env_gf) / (u * u)) + c.env_pk + (P.steer_extra_fast / c.env_kf - c.env_pk) * wf;
		} else {
			lock = std::atan((L * P.steer_ref_accel) / (u * u)) + P.peak_steer + (P.steer_extra_fast - P.peak_steer) * wf;
		}
		delta = sc * (lock < P.steer_lock ? lock : P.steer_lock);
		delta_cmd = delta;
		if (u > 3.0) {
			double slide_r = std::atan((v - b * r) / u); // rear slip angle
			double ab = slide_r < 0.0 ? -slide_r : slide_r;
			if (ab > P.assist_from) {
				double aw = (ab - P.assist_from) / (P.assist_full - P.assist_from);
				aw = aw > 1.0 ? 1.0 : aw * aw * (3.0 - 2.0 * aw);
				double fade = u < 8.0 ? (u - 3.0) / 5.0 : 1.0;
				delta += slide_r * aw * fade * P.steer_assist;
			}
		}
	} else {
		double rev = u < -0.5 ? minf(1.0, 6.0 / -u) : 1.0;
		delta = sc * P.steer_lock * rev;
	}
	if (delta > P.steer_lock) {
		delta = P.steer_lock;
	} else if (delta < -P.steer_lock) {
		delta = -P.steer_lock;
	}
	c.steer_angle = delta;
	double cs = std::cos(delta);
	double s = std::sin(delta);

	// --- lateral tyre stiffness (secant of the magic formula) ---
	double vfa = v + a * r;
	double uw = u * cs + vfa * s;
	double vw = -u * s + vfa * cs;
	double uf = std::fabs(uw) > U_MIN ? std::fabs(uw) : U_MIN;
	double x_f = vw / uf;
	double k_f = (fy_cap_f * secant(P, x_f)) / uf; // N per (m/s) of lateral wheel velocity
	double vr = v - b * r;
	double ur = std::fabs(u) > U_MIN ? std::fabs(u) : U_MIN;
	double x_r = vr / ur;
	double k_r = (fy_cap_r * secant(P, x_r)) / ur;
	if (loose) {
		// a softer tyre: the force at slip x is the asphalt force at x * stiffness
		k_f = (fy_cap_f * (c.env_kf * secant(P, x_f * c.env_kf))) / uf;
		k_r = (fy_cap_r * (c.env_kr * secant(P, x_r * c.env_kr))) / ur;
	}
	c.slip_f = x_f;
	c.slip_r = x_r;

	// --- semi-implicit solve for the new sideways speed v' and yaw rate r' ---
	double kfc2 = k_f * cs * cs;
	double hm = h / m;
	double hi = h / iz;
	double a11 = 1.0 + hm * (kfc2 + k_r);
	double a12 = hm * (kfc2 * a - k_r * b) + h * u;
	double b1 = v + hm * (fx_f * s + k_f * cs * u * s + fy_e);
	double a21 = hi * (a * kfc2 - b * k_r);
	double a22 = 1.0 + hi * (a * a * kfc2 + b * b * k_r);
	double b2 = r + hi * (a * (fx_f * s + k_f * cs * u * s));
	double det = a11 * a22 - a12 * a21;
	double v1 = (b1 * a22 - a12 * b2) / det;
	double r1 = (a11 * b2 - a21 * b1) / det;

	// tyre forces at the solved state, clamped to their grip
	double fy_f = k_f * (u * s - cs * (v1 + a * r1));
	if (fy_f > fy_cap_f) {
		fy_f = fy_cap_f;
	} else if (fy_f < -fy_cap_f) {
		fy_f = -fy_cap_f;
	}
	double fy_r = -k_r * (v1 - b * r1);
	if (fy_r > fy_cap_r) {
		fy_r = fy_cap_r;
	} else if (fy_r < -fy_cap_r) {
		fy_r = -fy_cap_r;
	}
	c.fyr = fy_r;

	// body-frame totals
	double f_x = fx_f * cs - fy_f * s + fx_r + fx_e;
	double f_y = fx_f * s + fy_f * cs + fy_r + fy_e;
	double mz = a * (fx_f * s + fy_f * cs) - b * fy_r;

	// integrate (world frame for velocity, so turning never creates speed)
	double r_n = r + (mz / iz) * h;
	double vx_n = c.vx + ((f_x * fx + f_y * lx) / m) * h;
	double vz_n = c.vz + ((f_x * fz + f_y * lz) / m) * h;

	// --- stability control (ESC) ---
	if (c.env_esc > 0.0 && u > P.esc_from) {
		double r_lim = (fy_cap_f + fy_cap_r) / (m * u); // yaw rate of a grip-limited steady turn
		double r_ref = (u * std::tan(delta_cmd)) / L;
		if (r_ref > r_lim) {
			r_ref = r_lim;
		} else if (r_ref < -r_lim) {
			r_ref = -r_lim;
		}
		double e = r_n - r_ref;
		double ae = (e < 0.0 ? -e : e) - P.esc_deadband;
		if (ae > 0.0) {
			bool under = e * r_ref < 0.0 && r_n * r_ref > 0.0;
			double fade_in = u < P.esc_from + 4.0 ? (u - P.esc_from) / 4.0 : 1.0;
			double mom = iz * P.esc_gain * ae;
			double m_max = P.esc_moment * (under ? P.esc_under : 1.0);
			if (loose) {
				m_max *= c.env_sesc;
			}
			if (mom > m_max) {
				mom = m_max;
			}
			mom *= c.env_esc * fade_in;
			r_n -= (e > 0.0 ? mom : -mom) * (h / iz);
			// the single-wheel braking that makes the moment also slows the car a little
			double sp = std::sqrt(vx_n * vx_n + vz_n * vz_n);
			if (sp > 1.0) {
				double dv = ((mom / 0.8) * P.esc_slow * h) / m;
				if (dv > sp * 0.5) {
					dv = sp * 0.5;
				}
				vx_n -= (vx_n / sp) * dv;
				vz_n -= (vz_n / sp) * dv;
			}
		}
	}
	c.yaw_rate = r_n;
	c.vx = vx_n;
	c.vz = vz_n;
	c.yaw = yaw0 + c.yaw_rate * h;
	c.x += c.vx * h;
	c.z += c.vz * h;
	// filtered accelerations for weight transfer and body attitude (suspension lag)
	double kf = minf(1.0, h * 12.0);
	c.ax += ((f_x - fx_e + (-drag_k * u)) / m - c.ax) * kf;
	c.ay += (f_y / m + 0.0 - c.ay) * kf;
}

// Car._wall_contact: remember the latest wall contact for effects.
inline void wall_contact(CarState &c, double px, double pz, double nx, double nz) {
	c.wall_x = px;
	c.wall_z = pz;
	c.wall_nx = nx;
	c.wall_nz = nz;
	c.wall_now = true;
}

// Car._rub: the sliding speed along a wall fades by wall_rub per second, building up over wall_rub_build s.
void rub(CarState &c, const Spec &P, double h) {
	double nx = c.wall_nx;
	double nz = c.wall_nz;
	double vn = c.vx * nx + c.vz * nz;
	double tvx = c.vx - vn * nx;
	double tvz = c.vz - vn * nz;
	c.rub_t = minf(P.wall_rub_build, c.rub_t + h);
	double k = P.wall_rub * h * (P.wall_rub_build > 0.0 ? c.rub_t / P.wall_rub_build : 1.0);
	if (c.env_loose) {
		k *= c.env_wall; // (v6.10) slipperier walls along dirt and snow
	}
	c.vx -= tvx * k;
	c.vz -= tvz * k;
}

// Car._stop_rotation: remove part of the rotation that swings the contact point into the wall.
inline void stop_rotation(CarState &c, const Spec &P, double dx, double dz, double nx, double nz) {
	double kn = dz * nx - dx * nz; // normal velocity of the contact point per unit yaw rate
	double wn = c.yaw_rate * kn;
	if (wn < 0.0 && std::fabs(kn) > 0.05) {
		c.yaw_rate -= (P.wall_yaw_stop * wn) / kn;
	}
}

// Car._impulse: velocity response at a wall contact.
void impulse(CarState &c, const Spec &P, double dx, double dz, double nx, double nz, double h) {
	double vn = c.vx * nx + c.vz * nz;
	if (vn < 0.0) {
		c.wall_impact -= vn;
		// almost no bounce, and never more than max_rebound m/s
		double reb = -vn * P.wall_restitution;
		double jn = -vn + (reb < P.max_rebound ? reb : P.max_rebound);
		c.vx += nx * jn;
		c.vz += nz * jn;
		double vn2 = c.vx * nx + c.vz * nz;
		double tvx = c.vx - vn2 * nx;
		double tvz = c.vz - vn2 * nz;
		double vt = std::sqrt(tvx * tvx + tvz * tvz);
		if (vt > 1e-6) {
			double dv = (P.wall_friction + P.wall_crush * jn) * jn;
			if (c.env_loose) {
				// (v6.10) slipperier walls along dirt and snow: less friction, the hard hit's crush as before
				dv = (P.wall_friction * c.env_wall + P.wall_crush * jn) * jn;
			}
			// slow sliding: the friction fades out, so a car pressed nose-in slides off
			if (vt < P.wall_slide) {
				dv *= vt / P.wall_slide;
			}
			if (dv > vt) {
				dv = vt;
			}
			c.vx -= (tvx / vt) * dv;
			c.vz -= (tvz / vt) * dv;
		}
	}
	// rotation pushing the contact point into the wall: take it away (over a few sub-steps)
	stop_rotation(c, P, dx, dz, nx, nz);
	// gentle alignment with the wall, in the direction the car is sliding
	double fx = std::sin(c.yaw);
	double fz = std::cos(c.yaw);
	double u = c.vx * fx + c.vz * fz;
	if (std::fabs(u) > 2.0) {
		double dir = u > 0.0 ? 1.0 : -1.0; // the end of the car that leads
		double fn = (fx * nx + fz * nz) * dir; // < 0: leading end points into the wall
		if (fn < 0.0) {
			double ln = (fz * nx - fx * nz) * dir; // turning left lifts the nose off the wall if > 0
			double ang = std::asin(minf(1.0, -fn)); // angle between heading and wall
			double target = (ln >= 0.0 ? 1.0 : -1.0) * dir * minf(P.wall_align, ang * P.wall_align_gain);
			if (c.yaw_rate * target < target * target) {
				double mm = P.wall_align_accel * h;
				double d = target - c.yaw_rate;
				c.yaw_rate += d > mm ? mm : (d < -mm ? -mm : d);
			}
		}
	}
}

// Car._fence_contact (v8.2): a barrier's contact, for a car on the road's side of it.
bool fence_contact(const CarState &c, const Track &track, double p0x, double p0z, double p1x, double p1z, double R, Contact &ct) {
	const WallGrid &grid = track.fence_grid;
	if (!collide_capsule(grid, p0x, p0z, p1x, p1z, R, ct, 0.5)) {
		return false;
	}
	int o = ct.seg * 4;
	double mx = grid.inward[ct.seg * 2];
	double mz = grid.inward[ct.seg * 2 + 1];
	double mid = (c.x - grid.seg_d[o]) * mx + (c.z - grid.seg_d[o + 1]) * mz;
	return mid > 0.0 && c.vx * mx + c.vz * mz < FENCE_AWAY;
}

// Car._open_walls (v8.2): the same on a track with open edges: barriers, a sprint's ends, the solid things
// and too steep slopes of the land.
void open_walls(CarState &c, const Spec &P, const Track &track, const Loc &loc, bool near_end, double h) {
	double e = std::fabs(loc.lat) - loc.hw;
	double reach = P.half_length + 1.5;
	bool fences = near_end || (e > -reach && e < FENCE_FLARE + reach && (track.fence_near[loc.idx] & (loc.lat > 0.0 ? 1 : 2)) != 0);
	double high = P.wall_height;
	if (track.has_edges) { // (v8.4: set back from the road)
		fences = near_end || e > track.wall_from[loc.idx * 2 + (loc.lat > 0.0 ? 0 : 1)] - reach;
		high = CATCH_HEIGHT;
	}
	if (!track.has_fences || (!c.grounded && c.y - loc.ground_y > high)) {
		fences = false;
	}
	bool solids = track.has_land && e > LAND_CLEAR - 2.0 * reach;
	if (!fences && !solids) {
		return;
	}
	double R = P.radius;
	double core = P.core;
	double above = c.grounded ? INFINITY : c.y;
	Contact &ct = c.contact;
	bool touched = false;
	for (int iter = 0; iter < 4; iter++) {
		double fx = std::sin(c.yaw);
		double fz = std::cos(c.yaw);
		double p0x = c.x - fx * core;
		double p0z = c.z - fz * core;
		double p1x = c.x + fx * core;
		double p1z = c.z + fz * core;
		bool hit = fences && fence_contact(c, track, p0x, p0z, p1x, p1z, R + SKIN, ct);
		if (!hit) {
			ct.depth = 0.0;
		}
		if (solids && collide_solids(track.land, p0x, p0z, p1x, p1z, R + SKIN, above, ct)) {
			hit = true;
		}
		if (!hit) {
			if (iter == 0 && fences && c.wall_t < P.wall_latch_steps && fence_contact(c, track, p0x, p0z, p1x, p1z, R + P.wall_latch, ct)) {
				c.hit_wall = true;
				touched = true;
				wall_contact(c, ct.px, ct.pz, ct.nx, ct.nz);
				stop_rotation(c, P, ct.px - c.x, ct.pz - c.z, ct.nx, ct.nz);
			}
			break;
		}
		touched = true;
		c.hit_wall = true;
		c.wall_t = -1;
		double nx = ct.nx;
		double nz = ct.nz;
		double depth = ct.depth - SKIN;
		ct.px += nx * SKIN;
		ct.pz += nz * SKIN;
		if (depth <= 1e-5) {
			wall_contact(c, ct.px, ct.pz, nx, nz);
			if (c.vx * nx + c.vz * nz < 0.0) {
				impulse(c, P, ct.px - c.x, ct.pz - c.z, nx, nz, h);
			}
			break;
		}
		c.x += nx * depth;
		c.z += nz * depth;
		double dx = ct.px + nx * depth - c.x;
		double dz = ct.pz + nz * depth - c.z;
		wall_contact(c, c.x + dx, c.z + dz, nx, nz);
		impulse(c, P, dx, dz, nx, nz, h);
	}
	// a slope too steep to climb, half a car's length ahead
	double v2 = c.vx * c.vx + c.vz * c.vz;
	if (solids && v2 > 0.25) {
		double k = P.half_length / std::sqrt(v2);
		double qx = c.x + c.vx * k;
		double qz = c.z + c.vz * k;
		double rise = track.land.slope_at(qx, qz, c.land_at.gx, c.land_at.gz) - c.y;
		double g2 = c.land_at.gx * c.land_at.gx + c.land_at.gz * c.land_at.gz;
		if (g2 > CLIFF * CLIFF && rise > CLIFF_STEP && c.vx * c.land_at.gx + c.vz * c.land_at.gz > 0.0) {
			double gl = std::sqrt(g2);
			double nx = -c.land_at.gx / gl;
			double nz = -c.land_at.gz / gl;
			touched = true;
			c.hit_wall = true;
			c.wall_t = -1;
			wall_contact(c, qx, qz, nx, nz);
			impulse(c, P, qx - c.x, qz - c.z, nx, nz, h);
		}
	}
	if (!touched) {
		return;
	}
	rub(c, P, h);
	locate_near(track, c.x, c.z, c.idx, c.loc);
}

// Car._walls: wall collisions for one sub-step. Returns true with the located position in
// c.loc, or false when the safety net moved the car (the GDScript returns null then).
bool walls(CarState &c, const Spec &P, const Track &track, double h) {
	double R = P.radius;
	double core = P.core;
	// Broad phase: far from both walls and from the ends of a sprint track -> nothing to do.
	int hint = c.idx;
	Loc &loc = locate_near(track, c.x, c.z, hint, c.loc);
	c.idx = loc.idx;
	c.t = loc.t;
	c.nx = loc.nx;
	c.nz = loc.nz;
	c.hw = loc.hw;
	bool near_end = !track.closed && (loc.idx < 4 || loc.idx > track.seg_count - 5);
	if (track.open_edges) {
		open_walls(c, P, track, loc, near_end, h);
		return true;
	}
	double reach = P.half_length + 1.5;
	if (!near_end && std::fabs(loc.lat) < loc.hw - reach) {
		return true;
	}

	// Flying higher than the barriers: only kept inside the barrier line.
	if (!c.grounded && c.y - loc.ground_y > P.wall_height && !near_end) {
		double ax = std::sin(c.yaw) * loc.nx + std::cos(c.yaw) * loc.nz; // how far the capsule's axis points across the road
		double lim = loc.hw - R - core * (ax < 0.0 ? -ax : ax);
		if (std::fabs(loc.lat) <= lim) {
			return true;
		}
		double sgn = loc.lat > 0.0 ? 1.0 : -1.0;
		double push = std::fabs(loc.lat) - lim;
		c.x -= loc.nx * push * sgn;
		c.z -= loc.nz * push * sgn;
		double vn = (c.vx * loc.nx + c.vz * loc.nz) * sgn;
		if (vn > 0.0) {
			c.vx -= loc.nx * vn * sgn;
			c.vz -= loc.nz * vn * sgn;
		}
		locate_near(track, c.x, c.z, c.idx, c.loc);
		return true;
	}

	Contact &ct = c.contact;
	bool touched = false;
	for (int iter = 0; iter < 4; iter++) {
		double fx = std::sin(c.yaw);
		double fz = std::cos(c.yaw);
		double p0x = c.x - fx * core;
		double p0z = c.z - fz * core;
		double p1x = c.x + fx * core;
		double p1z = c.z + fz * core;
		// a thin skin keeps the contact (and hit_wall) steady while scraping along a wall
		if (!collide_capsule(track.grid, p0x, p0z, p1x, p1z, R + SKIN, ct)) {
			// contact hysteresis: a car that touched in the last few steps still counts as scraping
			if (iter == 0 && c.wall_t < P.wall_latch_steps && collide_capsule(track.grid, p0x, p0z, p1x, p1z, R + P.wall_latch, ct)) {
				c.hit_wall = true;
				touched = true;
				wall_contact(c, ct.px, ct.pz, ct.nx, ct.nz);
				stop_rotation(c, P, ct.px - c.x, ct.pz - c.z, ct.nx, ct.nz);
			}
			break;
		}
		touched = true;
		c.hit_wall = true;
		c.wall_t = -1;
		double nx = ct.nx;
		double nz = ct.nz;
		double depth = ct.depth - SKIN;
		ct.px += nx * SKIN;
		ct.pz += nz * SKIN;
		if (depth <= 1e-5) {
			// touching: only stop motion into the wall
			wall_contact(c, ct.px, ct.pz, nx, nz);
			if (c.vx * nx + c.vz * nz < 0.0) {
				impulse(c, P, ct.px - c.x, ct.pz - c.z, nx, nz, h);
			}
			break;
		}
		// push out (no velocity change from the push)
		c.x += nx * depth;
		c.z += nz * depth;
		// contact point relative to the centre (after the push)
		double dx = ct.px + nx * depth - c.x;
		double dz = ct.pz + nz * depth - c.z;
		wall_contact(c, c.x + dx, c.z + dz, nx, nz);
		impulse(c, P, dx, dz, nx, nz, h);
	}
	if (touched) {
		rub(c, P, h);
	}

	// Safety net: the centre must stay on the road whatever happens (a small bounded nudge).
	// (Untouched and on the same segment, the query above is still in c.loc.)
	Loc &l2 = (!touched && c.idx == hint) ? loc : locate_near(track, c.x, c.z, c.idx, c.loc);
	double lim2 = l2.hw - 0.3;
	if (std::fabs(l2.lat) > lim2) {
		double sgn = l2.lat > 0.0 ? 1.0 : -1.0;
		double push = std::fabs(l2.lat) - lim2;
		if (!(push < 0.5)) {
			push = 0.5;
		}
		c.x -= l2.nx * push * sgn;
		c.z -= l2.nz * push * sgn;
		double vn = (c.vx * l2.nx + c.vz * l2.nz) * sgn;
		if (vn > 0.0) {
			c.vx -= l2.nx * vn * sgn;
			c.vz -= l2.nz * vn * sgn;
			c.wall_impact += vn;
		}
		double gap = l2.hw - std::fabs(l2.lat) + push; // from the centre (after the nudge) out to the wall line
		wall_contact(c, c.x + l2.nx * gap * sgn, c.z + l2.nz * gap * sgn, -l2.nx * sgn, -l2.nz * sgn);
		c.hit_wall = true;
		c.wall_t = -1;
		return false;
	}
	return true;
}

// Car._road_height_at
double road_height_at(const Track &track, double p, double lat_at) {
	double kf = std::floor(p);
	double t = p - kf;
	int k = (int)kf;
	int n = track.count;
	if (track.closed) {
		k = ((k % track.N) + track.N) % track.N;
	} else if (k >= n - 1) {
		k = n - 2;
		t = 1.0;
	} else if (k < 0) {
		k = 0;
		t = 0.0;
	}
	int j = track.closed ? (k + 1) % track.N : k + 1;
	double py = track.py[k] + (track.py[j] - track.py[k]) * t;
	double bk = track.bank[k] + (track.bank[j] - track.bank[k]) * t;
	if (track.open_edges) {
		double hw = track.hw[k] + (track.hw[j] - track.hw[k]) * t;
		double e = (lat_at > 0.0 ? lat_at : -lat_at) - hw;
		if (e > 0.0) {
			double gy = track.side_y[k] + (track.side_y[j] - track.side_y[k]) * t;
			double edge = py - (lat_at > 0.0 ? hw : -hw) * std::tan(bk);
			return edge + (gy - edge) * off_slope(edge - gy, e);
		}
	}
	return py - lat_at * std::tan(bk);
}

// Car._vertical_land (v8.2): the same on the land beside the road.
void vertical_land(CarState &c, const Spec &P, const Track &track, const Loc &loc, double dt, double g_eff) {
	double g_y = loc.ground_y;
	double v2 = c.vx * c.vx + c.vz * c.vz;
	if (c.grounded) {
		double v_ground = (g_y - c.y) / dt;
		c.ground += dt;
		c.air_time = 0.0;
		if (c.ground > 0.05 && v2 > 25.0) {
			double v = std::sqrt(v2);
			double k = LAND_REACH / v;
			double back = height_near(c, track, loc, -c.vx * k, -c.vz * k);
			if ((height_near(c, track, loc, c.vx * k, c.vz * k) - 2.0 * g_y + back) / (LAND_REACH * LAND_REACH) * v2 < -g_eff) {
				double v0 = minf((g_y - back) / LAND_REACH * v, LAND_LIFT);
				double max_sep = 0.0;
				double flight = 0.0;
				for (int n = 1; n < 37; n++) {
					double T = n * dt;
					double sep = g_y + v0 * T - 0.5 * g_eff * T * T - height_near(c, track, loc, c.vx * T, c.vz * T);
					if (sep < 0.0) {
						break;
					}
					flight = T;
					if (sep > max_sep) {
						max_sep = sep;
					}
				}
				if (max_sep > P.lift_separation && flight >= P.min_flight) {
					c.grounded = false;
					c.air_rs = 0.0;
					c.vy = v0;
					c.y = g_y;
					c.ground_y = g_y;
					return;
				}
			}
		}
		double hit = v_ground - c.vy;
		if (hit > P.hard_landing) {
			double loss = minf(LAND_CRASH, LAND_LOSS * (hit - P.hard_landing));
			c.vx *= 1.0 - loss;
			c.vz *= 1.0 - loss;
			c.pitch_v -= minf(0.6, 0.03 * hit);
		}
		c.y = g_y;
		c.vy = v_ground;
	} else {
		c.air_time += dt;
		c.y += c.vy * dt - 0.5 * g_eff * dt * dt;
		c.vy -= g_eff * dt;
		if (c.air_time < 0.1 && c.y < g_y && c.y > g_y - 0.02) {
			c.y = g_y;
		} else if (c.y < g_y) {
			road_grad(c, track, loc);
			double v_road = c.grad_x * c.vx + c.grad_z * c.vz;
			double impact = v_road - c.vy;
			if (impact > P.hard_landing) {
				double loss = minf(LAND_CRASH, LAND_LOSS * (impact - P.hard_landing));
				c.vx *= 1.0 - loss;
				c.vz *= 1.0 - loss;
			}
			c.pitch_v -= minf(0.6, 0.03 * impact);
			c.y = g_y;
			c.vy = v_road;
			c.grounded = true;
			c.ground = 0.0;
		}
	}
	c.ground_y = g_y;
}

// Car._vertical: glued to the road, real jumps only, damped landings.
void vertical(CarState &c, const Spec &P, const Track &track, const Loc &loc, double dt) {
	double g_y = loc.ground_y;
	double spd2 = c.vx * c.vx + c.vz * c.vz;
	double g_eff = P.gravity + (P.downforce * spd2) / P.mass;
	if (track.has_land && track.open_edges && loc.off > 0.0) {
		vertical_land(c, P, track, loc, dt, g_eff);
		return;
	}
	if (c.grounded) {
		double v_ground = (g_y - c.y) / dt; // vertical speed of the road under the car
		c.ground += dt;
		// Could the road be dropping away faster than the car can follow?
		int i = loc.idx;
		int j = track.closed ? (i + 1) % track.N : mini(i + 1, track.count - 1);
		const double *pk = track.phys_kv.data();
		double kv = pk[i] + (pk[j] - pk[i]) * loc.t;
		double tx = -loc.nz;
		double tz = loc.nx;
		double vt = c.vx * tx + c.vz * tz;
		bool take_off = false;
		if (kv * vt * vt < -g_eff && c.ground > 0.05 && std::fabs(vt) > 5.0) {
			// Confirm by flying the ballistic path forward against the actual road ahead.
			double v0 = v_ground;
			double max_sep = 0.0;
			double flight = 0.0;
			for (int k = 1; k < 37; k++) {
				double T = k * dt;
				double road = road_height_at(track, loc.prog + (vt * T) / track.seg_len, loc.lat);
				double sep = g_y + v0 * T - 0.5 * g_eff * T * T - road;
				if (sep < 0.0) {
					break;
				}
				flight = T;
				if (sep > max_sep) {
					max_sep = sep;
				}
			}
			take_off = max_sep > P.lift_separation && flight >= P.min_flight;
		}
		if (take_off) {
			c.grounded = false;
			c.air_time = 0.0;
			c.air_rs = 0.0;
			c.vy = v_ground;
			c.y = g_y;
		} else {
			c.y = g_y;
			c.vy = v_ground;
			c.air_time = 0.0;
		}
	} else {
		c.air_time += dt;
		c.y += c.vy * dt - 0.5 * g_eff * dt * dt; // exact ballistic step
		c.vy -= g_eff * dt;
		// Just after take-off the path skims the road: don't let rounding end the jump.
		if (c.air_time < 0.1 && c.y < g_y && c.y > g_y - 0.02) {
			c.y = g_y;
		} else if (c.y < g_y) {
			// Landing: the vertical speed relative to the road under the car.
			double slope_along = (road_height_at(track, loc.prog + 0.5, loc.lat) - road_height_at(track, loc.prog - 0.5, loc.lat)) / track.seg_len;
			double tx = -loc.nz;
			double tz = loc.nx;
			double vt = c.vx * tx + c.vz * tz;
			double v_road = slope_along * vt;
			double impact = v_road - c.vy; // > 0 when hitting the road
			if (impact > P.hard_landing) {
				double loss = minf(0.15, P.landing_loss * (impact - P.hard_landing));
				c.vx *= 1.0 - loss;
				c.vz *= 1.0 - loss;
			}
			c.pitch_v -= minf(0.6, 0.03 * impact); // nose dips as the suspension compresses
			c.y = g_y;
			c.vy = v_road;
			c.grounded = true;
			c.ground = 0.0;
		}
	}
	c.ground_y = g_y;
}

// Car._attitude: smoothed visual pitch / roll (a damped spring).
void attitude(CarState &c, const Track &track, const Loc &loc, double dt) {
	double tp;
	double tr;
	double w;
	if (c.grounded) {
		road_attitude(c, track, loc);
		// squat under acceleration (nose up), dive under braking; roll out of corners
		double ax = clampd(c.ax, -20.0, 20.0);
		double ay = clampd(c.forward_speed * c.yaw_rate, -25.0, 25.0);
		tp = c.att_pitch + 0.0032 * ax;
		tr = c.att_roll + 0.0035 * ay;
		w = 11.0;
	} else {
		double vh = maxf(4.0, c.speed);
		tp = clampd(std::atan2(c.vy, vh) * 0.6, -0.4, 0.4);
		tr = c.roll * 0.98;
		w = 3.0;
	}
	// critically-damped-ish spring (semi-implicit, stable at 60 Hz)
	double zeta = 0.8;
	c.pitch_v += (w * w * (tp - c.pitch) - 2.0 * zeta * w * c.pitch_v) * dt;
	c.roll_v += (w * w * (tr - c.roll) - 2.0 * zeta * w * c.roll_v) * dt;
	c.pitch += c.pitch_v * dt;
	c.roll += c.roll_v * dt;
}

} // namespace

// Car.place: the car (x, z, yaw, vx, vz, idx, laps set by the caller, as from a state) on the road there. Keeps
// the nitro tank.
static void place(CarState &c, const Spec &P, const Track &track) {
	c.vy = 0.0;
	Loc &loc = locate(track, c.x, c.z, c.idx, c.loc);
	c.idx = loc.idx;
	c.y = loc.ground_y;
	c.ground_y = loc.ground_y;
	c.prog = c.laps * track.N + loc.prog;
	c.lat = loc.lat;
	c.bank = loc.bank;
	c.t = loc.t;
	c.nx = loc.nx;
	c.nz = loc.nz;
	c.hw = loc.hw;
	c.grounded = true;
	c.air_time = 0.0;
	c.drifting = false;
	c.hit_wall = false;
	c.steer = 0.0;
	c.throttle = 0.0;
	c.yaw_rate = 0.0;
	c.steer_angle = 0.0;
	c.braking = false;
	c.slip = 0.0;
	c.wall_impact = 0.0;
	c.wall_scrape = 0.0;
	c.wall_x = 0.0;
	c.wall_y = 0.0;
	c.wall_z = 0.0;
	c.wall_nx = 0.0;
	c.wall_nz = 0.0;
	c.sc = 0.0;
	c.ax = 0.0;
	c.ay = 0.0;
	c.fyr = 0.0;
	c.shift = 0.0;
	c.ground = 1.0;
	c.slip_f = 0.0;
	c.slip_r = 0.0;
	c.tc_cut = 0.0;
	c.hb = 0.0;
	c.esc_off = 0.0;
	c.air_rs = 0.0;
	c.wall_t = 1000000;
	c.wall_now = false;
	c.rub_t = 0.0;
	c.off_road = false;
	c.put_back = false;
	c.back_p = c.prog;
	c.back_lat = c.lat;
	c.cut = 0.0;
	c.boost = 0.0;
	c.boosting = false;
	double fx = std::sin(c.yaw);
	double fz = std::cos(c.yaw);
	c.speed = js_hypot2(c.vx, c.vz);
	c.forward_speed = c.vx * fx + c.vz * fz;
	c.side_speed = c.vx * fz - c.vz * fx;
	// pick the gear that suits the speed
	c.gear_ = 1;
	const std::vector<double> &gears = P.gears;
	double wheel_rpm = (std::fabs(c.forward_speed) / P.wheel_radius) * (30.0 / PI);
	while (c.gear_ < (int)gears.size() && wheel_rpm * gears[c.gear_ - 1] * P.final_drive > P.upshift_rpm - 600.0) {
		c.gear_ += 1;
	}
	c.gear = c.speed < 0.3 ? 0 : c.gear_;
	c.rpm = maxf(P.idle_rpm, wheel_rpm * gears[c.gear_ - 1] * P.final_drive);
	// body attitude straight from the road, no spring transient
	road_attitude(c, track, loc);
	c.pitch = c.att_pitch;
	c.roll = c.att_roll;
	c.pitch_v = 0.0;
	c.roll_v = 0.0;
}

// Car._init + Car.place(track, sample_idx) without a snapshot: a car standing on the
// sample, facing along the track, with a full nitro tank.
void car_init(CarState &car, const Spec &P, const Track &track, int sample_idx, double shift, double turn) {
	car = CarState();
	CarState &c = car;
	c.rpm = P.idle_rpm;
	c.env_gn = G;
	int i = maxi(0, mini(track.count - 1, sample_idx));
	c.x = track.px[i];
	c.z = track.pz[i];
	c.yaw = std::atan2(track.tx[i], track.tz[i]);
	if (shift != 0.0 || turn != 0.0) {
		// (v7.6.0) Trainer.new_agent with variety: to the left by `shift`, turned by `turn`
		c.x = c.x + std::cos(c.yaw) * shift;
		c.z = c.z - std::sin(c.yaw) * shift;
		c.yaw = c.yaw + turn;
	}
	c.vx = 0.0;
	c.vz = 0.0;
	c.idx = mini(i, track.seg_count - 1);
	c.laps = 0;
	place(c, P, track);
}

void car_place(CarState &c, const Spec &P, const Track &track, double x, double z, double yaw, double vx, double vz, int idx) {
	c.x = x;
	c.z = z;
	c.yaw = yaw;
	c.vx = vx;
	c.vz = vz;
	c.idx = idx;
	c.laps = 0;
	place(c, P, track);
}

// Car._put_back (v8.2): back on the road where the car left it, rolling along it.
static void put_back(CarState &c, const Spec &P, const Track &track) {
	double p = c.back_p;
	int lap = 0;
	if (track.closed) {
		lap = (int)std::floor(p / track.N);
		p -= lap * track.N;
	}
	int i = maxi(0, mini(track.seg_count - 1, (int)p));
	double t = clampd(p - i, 0.0, 1.0);
	int j = track.closed ? (i + 1) % track.N : i + 1;
	double nx = track.nx[i] + (track.nx[j] - track.nx[i]) * t;
	double nz = track.nz[i] + (track.nz[j] - track.nz[i]) * t;
	double l = std::sqrt(nx * nx + nz * nz);
	nx /= l;
	nz /= l;
	double most = (track.hw[i] + (track.hw[j] - track.hw[i]) * t) * BACK_LAT;
	double at = clampd(c.back_lat, -most, most);
	c.x = track.px[i] + (track.px[j] - track.px[i]) * t + nx * at;
	c.z = track.pz[i] + (track.pz[j] - track.pz[i]) * t + nz * at;
	c.yaw = std::atan2(-nz, nx);
	c.vx = -nz * BACK_V;
	c.vz = nx * BACK_V;
	c.idx = i;
	c.laps = lap;
	place(c, P, track);
	c.put_back = true;
	c.put_backs += 1;
}

// Car._beside_the_road (v8.2): after a step on a track with open edges: off the road, last on it, to be put back?
static bool beside_the_road(CarState &c, const Spec &P, const Track &track, const Loc &loc, double prev_prog, double dt) {
	double al = c.lat > 0.0 ? c.lat : -c.lat;
	double e = al - c.hw;
	c.off_road = false;
	if (e <= 0.0 && loc.t_raw >= 0.0 && loc.t_raw <= 1.0) {
		c.cut = 0.0;
		if (c.grounded) {
			c.back_p = c.prog;
			c.back_lat = c.lat;
		}
		return false;
	}
	double fx = std::sin(c.yaw);
	double fz = std::cos(c.yaw);
	if (c.grounded) {
		// the outline's reach across the road, from the car's middle
		double across = std::fabs(fx * c.nx + fz * c.nz) * P.half_length + std::fabs(fz * c.nx - fx * c.nz) * P.radius;
		double kerb = 0.0;
		if (track.has_edges) { // (v8.4: a kerb is part of the road)
			kerb = track.edge_kerb[c.idx * 2 + (c.lat > 0.0 ? 0 : 1)];
		}
		c.off_road = e - kerb > across;
	}
	c.cut += (c.prog - prev_prog) * track.seg_len - std::sqrt(c.vx * c.vx + c.vz * c.vz) * dt;
	if (c.cut < 0.0) {
		c.cut = 0.0;
	}
	double side = c.lat > 0.0 ? 1.0 : -1.0;
	double lim = runoff_at(track, c.idx, c.t, side);
	if (track.has_edges) { // (v8.4: behind a barrier set back from the road)
		int o = c.lat > 0.0 ? 0 : 1;
		int j = track.closed ? (c.idx + 1) % track.N : mini(c.idx + 1, track.count - 1);
		lim = minf(lim, maxf(track.wall_at[c.idx * 2 + o], track.wall_at[j * 2 + o]) + (c.grounded ? FENCE_BEHIND : FENCE_OVER));
	} else if ((track.fenced[c.idx] & (c.lat > 0.0 ? 1 : 2)) != 0) {
		lim = minf(lim, c.grounded ? FENCE_BEHIND : FENCE_OVER);
	}
	double past_end = !track.closed ? maxf(-loc.t_raw, loc.t_raw - 1.0) : 0.0;
	if (e <= lim && c.cut <= CUT_MAX && past_end * track.seg_len <= FENCE_BEHIND) {
		return false;
	}
	put_back(c, P, track);
	return true;
}

// Car.step: advance one fixed physics step.
void car_step(CarState &c, const Spec &P, const Track &track, const Controls &ctrl, double dt) {
	double steer_in = clampd(std::isnan(ctrl.steer) ? 0.0 : ctrl.steer, -1.0, 1.0);
	double thr = clampd(std::isnan(ctrl.throttle) ? 0.0 : ctrl.throttle, -1.0, 1.0);
	bool hb = ctrl.handbrake;
	// nitro: on the ground, in a forward gear, not braking, no handbrake, with something in the tank
	double boost_now = 0.0;
	double n_in = ctrl.nitro;
	if (n_in != 0.0 && !std::isnan(n_in) && !hb && c.nitro > 0.0 && c.grounded && c.gear_ >= 1 && thr > -0.02) {
		boost_now = clampd(n_in, 0.0, 1.0);
		if (thr < boost_now) {
			thr = boost_now;
		}
	}
	c.steer = steer_in;
	c.throttle = thr;
	c.hit_wall = false;
	c.wall_impact = 0.0;
	c.wall_now = false;
	c.put_back = false;
	int prev_idx = c.idx;
	double prev_prog = c.prog;

	// --- 1. steering command (rate limited) ---
	double d = steer_in - c.sc;
	double m = P.steer_rate * dt;
	c.sc += d > m ? m : (d < -m ? -m : d);

	// --- 2. surface under the car, drivetrain, nitro ---
	surface_env(c, P, track);
	drivetrain(c, P, thr, hb, dt);
	if (boost_now > 0.0) {
		double u = c.vx * std::sin(c.yaw) + c.vz * std::cos(c.yaw);
		double fade = clampd((P.nitro_top - u) / P.nitro_fade, 0.0, 1.0);
		c.env_drive += boost_now * fade * minf(P.nitro_force, P.nitro_power / (u > 1.0 ? u : 1.0));
		double left = c.nitro - (boost_now * dt) / P.nitro_time;
		c.nitro = left > 1e-9 ? left : 0.0;
	}
	c.boost = boost_now;
	c.boosting = boost_now > 0.0;

	// --- 3 + 4. planar dynamics and walls, in sub-steps ---
	int n = P.substeps;
	double h = dt / n;
	bool have_loc = false;
	for (int s = 0; s < n; s++) {
		planar_step(c, P, h);
		have_loc = walls(c, P, track, h);
	}

	// --- 5. locate, vertical ---
	if (!have_loc) {
		locate_near(track, c.x, c.z, c.idx, c.loc);
	}
	const Loc &loc = c.loc;
	vertical(c, P, track, loc, dt);

	// --- bookkeeping ---
	if (track.closed) {
		if (loc.idx - prev_idx < -track.N / 2.0) {
			c.laps += 1;
		} else if (loc.idx - prev_idx > track.N / 2.0) {
			c.laps -= 1;
		}
	}
	if (c.hit_wall) {
		c.wall_hits += 1;
	}
	if (c.wall_t < 1000000) {
		c.wall_t += 1;
	}
	// wall contact for effects; the rub memory fades while off the wall
	if (c.wall_now) {
		c.wall_y = c.y + WALL_Y;
	}
	if (c.hit_wall) {
		double vn = c.vx * c.wall_nx + c.vz * c.wall_nz;
		c.wall_scrape = std::sqrt(maxf(0.0, c.vx * c.vx + c.vz * c.vz - vn * vn));
	} else {
		c.wall_scrape = 0.0;
		if (c.rub_t > 0.0) {
			c.rub_t = maxf(0.0, c.rub_t - dt);
		}
	}
	c.idx = loc.idx;
	c.prog = c.laps * track.N + loc.prog;
	c.lat = loc.lat;
	c.bank = loc.bank;
	c.t = loc.t;
	c.nx = loc.nx;
	c.nz = loc.nz;
	c.hw = loc.hw;
	if (track.open_edges && beside_the_road(c, P, track, loc, prev_prog, dt)) {
		return;
	}
	double fx = std::sin(c.yaw);
	double fz = std::cos(c.yaw);
	c.forward_speed = c.vx * fx + c.vz * fz;
	c.side_speed = c.vx * fz - c.vz * fx;
	c.speed = std::sqrt(c.vx * c.vx + c.vz * c.vz);
	c.wheel_rot = std::fmod(c.wheel_rot + (c.forward_speed / P.wheel_radius) * dt, 2.0 * PI);
	if (c.wheel_rot < 0.0) {
		c.wheel_rot += 2.0 * PI;
	}

	// derived "drifting" flag and slip amount (for effects)
	double a_r = std::fabs(c.slip_r);
	double a_f = std::fabs(c.slip_f);
	bool fast = c.speed > 8.0;
	bool hb_on = c.hb > 0.5 && c.speed > 12.0;
	if (c.drifting) {
		c.drifting = c.grounded && fast && (a_r > 0.1 || hb_on);
	} else {
		c.drifting = c.grounded && fast && (a_r > 0.16 || hb_on);
	}
	double sl = 0.0;
	if (c.grounded && c.speed > 3.0) {
		double lateral = (maxf(a_r, a_f) - 0.8 * P.peak_slip) / (2.2 * P.peak_slip);
		sl = maxf(maxf(lateral, c.tc_cut), c.hb * 0.9);
		sl *= minf(1.0, (c.speed - 3.0) / 6.0);
	}
	c.slip = clampd(sl, 0.0, 1.0);

	attitude(c, track, loc, dt);
}

} // namespace trackrush
