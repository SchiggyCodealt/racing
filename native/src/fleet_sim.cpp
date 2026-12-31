// fleet_sim.cpp
// ------------------------------------------------------------------
// FleetSim (see fleet_sim.h): sensors, network, race gates, fitness and the
// elimination rules for a whole population, mirroring ai/sensors.gd,
// ai/network.gd and Trainer.step() in ai/trainer.gd; car physics in car_sim.cpp.
//
// Threads: the cars are independent within a step, except for the "cut off"
// rule, which needs the time of the first finish. Each thread steps its cars
// (every T-th car) through a chunk of up to CHUNK steps, then the threads'
// findings are merged (first finish, deaths, wall count, best times). A
// thread sees its own cars' finishes at once and the others' at the next
// chunk; that changes nothing, because a car can only be cut off
// finish_cutoff × first finish + finish_slack (>= 5 s) after the first finish
// while a chunk lasts 1 s. So every thread count gives the same results.
#include "fleet_sim.h"
#include "car_sim.h"

#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/array.hpp>

#include <algorithm>
#include <thread>

using namespace godot;

namespace trackrush {

namespace {

constexpr double PI = 3.14159265358979323846;
// ai/sensors.gd constants
constexpr int NR = 9;
constexpr int INPUT_COUNT = 20; // (v6.15: 18 = the nitro tank, v7.5.0: 19 = the braking margin)
constexpr int NITRO_INPUT = 18;
constexpr int PLAN_INPUT = 19;
constexpr int OUTPUT_COUNT = 3; // steer, throttle, nitro (v6.15)
// ScoreState.SCORE (sim/score.gd): the points that refill an AI car's nitro tank (Sensors.NitroRefill)
constexpr int CP_POINTS = 500, COMBO_MAX = 5;
constexpr double CLEAN_LAP = 2000.0, POINTS_PER_TANK = 16000.0;
// (v8.2) RaceState.OFF_RATE and OFF_FREE: the clock's cost of a second off the road, the free start of a trip
constexpr double OFF_RATE = 1.0;
constexpr double OFF_FREE = 0.3;
// (v7.6.0) Trainer.VARIETY: the start shifted up to 1.5 m and turned up to 0.06 rad, the distance sensors
// off by up to 4 %; the noise's k for the start's two numbers
constexpr double VARIETY_SHIFT = 1.5, VARIETY_TURN = 0.06, VARIETY_SENSE = 0.04;
constexpr int VARIETY_K_SHIFT = 100, VARIETY_K_TURN = 101;

// (v7.6.0) Trainer.noise(): a number in -1..1 from four whole numbers, the same in GDScript
inline double noise(int64_t seed, int64_t car, int64_t step, int64_t k) {
	uint32_t h = (uint32_t)seed * 0x9E3779B1u + (uint32_t)car * 0x85EBCA77u + (uint32_t)step * 0xC2B2AE3Du + (uint32_t)k * 0x27D4EB2Fu;
	h = (h ^ (h >> 15)) * 0x2C1B3C6Du;
	h = (h ^ (h >> 12)) * 0x297A2D39u;
	h = h ^ (h >> 15);
	return (double)h / 2147483647.5 - 1.0;
}
constexpr double SENSOR_ANGLES[NR] = { 90, 60, 35, 15, 0, -15, -35, -60, -90 };
constexpr double SENSOR_RANGE = 100.0;
constexpr double AIM_BASE = 10.0, AIM_TIME = 0.6, AIM_FAR = 2.5;
constexpr double TURN_FROM = 25.0, TURN_TO = 60.0, TURN_SCALE = 1.6;
constexpr double CORNER_WINDOWS[3][2] = { { 0, 50 }, { 50, 110 }, { 110, 200 } };
constexpr double CORNER_GRIP = 14.5, MARGIN_SCALE = 20.0, PLAN_SCALE = 10.0;
constexpr double CAP_GAIN = 0.5; // the governor (Sensors.govern)
constexpr int MIRROR_NEGATE[5] = { NR + 1, NR + 2, NR + 3, NR + 4, NR + 5 };
// steps per thread chunk (must stay well under 5 s of steps, see the header)
constexpr int CHUNK = 60;
// fewer car-steps than this in a chunk: one thread (starting threads costs more)
constexpr int MIN_PARALLEL = 400;
// get_view_states(): numbers per car
constexpr int VIEW_STRIDE = 37;

const char *REASON_NAMES[REASONS] = { "", "finished", "wall", "backwards", "stalled", "too slow", "cut off", "time", "off the road" };

inline int posmod(int a, int b) {
	int v = a % b;
	if ((v < 0 && b > 0) || (v > 0 && b < 0)) {
		v += b;
	}
	return v;
}
inline double maxf(double a, double b) { return a > b ? a : b; }
inline double minf(double a, double b) { return a < b ? a : b; }
// Sensors.clamp1
inline double clamp1(double v) { return v > 1.0 ? 1.0 : (v < -1.0 ? -1.0 : v); }
// JsMath.roundi: JS Math.round (halves up)
inline int js_roundi(double x) {
	double f = std::floor(x);
	return (int)(x - f >= 0.5 ? f + 1.0 : f);
}

// Sensors.heading_at: unwrapped road heading at a fractional sample position s.
double heading_at(const Track &h, double s) {
	const std::vector<double> &theta = h.head_theta;
	int n = h.head_n;
	if (h.closed) {
		double lap = std::floor(s / n);
		double r = s - lap * n;
		int i = std::min(n - 1, (int)std::floor(r));
		double t = r - i;
		double a = theta[i];
		double b = i + 1 < n ? theta[i + 1] : theta[0] + h.head_total;
		return a + (b - a) * t + lap * h.head_total;
	}
	if (s <= 0.0) {
		return theta[0];
	}
	if (s >= n - 1) {
		return theta[n - 1];
	}
	int i2 = (int)std::floor(s);
	double t2 = s - i2;
	return theta[i2] + (theta[i2 + 1] - theta[i2]) * t2;
}

// Sensors.plan_at: the plan's speed at a fractional sample position s within the lap.
double plan_at(const Track &track, double s) {
	const std::vector<double> &plan = track.speed_plan;
	int n = (int)plan.size();
	if (track.closed) {
		s = std::fmod(std::fmod(s, n) + n, n); // Sensors.fposmod_js
	} else if (s < 0.0) {
		s = 0.0;
	} else if (s > n - 1) {
		s = n - 1;
	}
	int i = std::min(n - 1, (int)std::floor(s));
	int j = i + 1;
	if (j == n) {
		j = track.closed ? 0 : i;
	}
	return plan[i] + (plan[j] - plan[i]) * (s - i);
}

// Sensors.sharpest: largest road curvature between samples l and r (range-maximum table).
double sharpest(const Track &h, int l, int r) {
	if (h.closed) {
		int span = std::min(r - l, h.head_n - 1);
		l = posmod(l, h.head_n);
		r = l + span;
	} else {
		if (l < 0) {
			l = 0;
		}
		if (r > h.head_len - 1) {
			r = h.head_len - 1;
		}
		if (r < l) {
			return 0.0;
		}
	}
	int k = 0;
	int v = r - l + 1;
	while (v > 1) {
		v >>= 1;
		k += 1;
	}
	const std::vector<double> &t = h.head_sparse[k];
	double a = t[l];
	double b = t[r - (1 << k) + 1];
	return a > b ? a : b;
}

// Sensors.bearing: angle (+ = left) from the car's heading to the centre line at sample s.
double bearing(const Track &track, const CarState &car, double s, double fx, double fz) {
	int i;
	double t;
	if (track.closed) {
		int n = track.N;
		s = std::fmod(std::fmod(s, n) + n, n); // Sensors.fposmod_js
		i = std::min(n - 1, (int)std::floor(s));
		t = s - i;
	} else if (s >= track.count - 1) {
		i = track.count - 2;
		t = 1.0;
	} else if (s <= 0.0) {
		i = 0;
		t = 0.0;
	} else {
		i = (int)std::floor(s);
		t = s - i;
	}
	int j = track.closed ? (i + 1) % track.N : i + 1;
	double x = track.px[i] + (track.px[j] - track.px[i]) * t - car.x;
	double z = track.pz[i] + (track.pz[j] - track.pz[i]) * t - car.z;
	return std::atan2(x * fz - z * fx, x * fx + z * fz);
}

// --- Dictionary readers -----------------------------------------------------------------

double num(const Dictionary &d, const char *key, double fallback) {
	Variant v = d.get(key, fallback);
	return (double)v;
}

std::vector<double> doubles(const Variant &v) {
	std::vector<double> out;
	if (v.get_type() == Variant::PACKED_FLOAT32_ARRAY) {
		PackedFloat32Array a = v;
		out.resize(a.size());
		for (int64_t k = 0; k < a.size(); k++) {
			out[k] = (double)a[k]; // exact: float32 -> double
		}
	} else if (v.get_type() == Variant::PACKED_FLOAT64_ARRAY) {
		PackedFloat64Array a = v;
		out.assign(a.ptr(), a.ptr() + a.size());
	} else if (v.get_type() == Variant::ARRAY) {
		Array a = v;
		out.resize(a.size());
		for (int64_t k = 0; k < a.size(); k++) {
			out[k] = (double)a[k];
		}
	}
	return out;
}

std::vector<int32_t> ints(const Variant &v) {
	std::vector<int32_t> out;
	if (v.get_type() == Variant::PACKED_INT32_ARRAY) {
		PackedInt32Array a = v;
		out.assign(a.ptr(), a.ptr() + a.size());
	} else if (v.get_type() == Variant::ARRAY) {
		Array a = v;
		out.resize(a.size());
		for (int64_t k = 0; k < a.size(); k++) {
			out[k] = (int32_t)(int64_t)a[k];
		}
	} else if (v.get_type() == Variant::PACKED_BYTE_ARRAY) {
		PackedByteArray a = v;
		out.assign(a.ptr(), a.ptr() + a.size());
	}
	return out;
}

// A Collision.WallGrid from Trainer.track_data()'s `prefix`_cell, `prefix`_min_x ...
void read_grid(const Dictionary &d, const String &prefix, WallGrid &g) {
	g.cell = (double)d.get(prefix + String("_cell"), 12.0);
	g.min_x = (double)d.get(prefix + String("_min_x"), 0.0);
	g.min_z = (double)d.get(prefix + String("_min_z"), 0.0);
	g.cols = (int)(int64_t)d.get(prefix + String("_cols"), 0);
	g.rows = (int)(int64_t)d.get(prefix + String("_rows"), 0);
	g.seg_d = doubles(d.get(prefix + String("_seg_d"), Variant()));
	g.inward = doubles(d.get(prefix + String("_inward"), Variant()));
	g.cell_start = ints(d.get(prefix + String("_cell_start"), Variant()));
	g.cell_segs = ints(d.get(prefix + String("_cell_segs"), Variant()));
	g.seg_cell = ints(d.get(prefix + String("_seg_cell"), Variant()));
}

inline bool grid_ok(const WallGrid &g) {
	return (int)g.cell_start.size() == g.cols * g.rows + 1;
}

} // namespace

FleetSim::FleetSim() {
	for (int k = 0; k < NR; k++) {
		double r = (SENSOR_ANGLES[k] * PI) / 180.0;
		ray_cos[k] = std::cos(r);
		ray_sin[k] = std::sin(r);
	}
}

// ---- setup -------------------------------------------------------------------------------

// Every number of the spec (sim/car_spec.gd CarSpec) as (field, JS name): what set_spec reads
// and get_spec gives back. A new CarSpec field that the physics uses goes here too.
#define TRACKRUSH_SPEC_FIELDS(X) \
	X(mass, "mass") X(inertia, "inertia") X(cg_to_front, "cgToFront") X(cg_to_rear, "cgToRear") \
	X(cg_height, "cgHeight") X(brake_dive, "brakeDive") X(wheel_radius, "wheelRadius") \
	X(mu, "mu") X(handbrake, "handbrake") X(handbrake_fast, "handbrakeFast") X(handbrake_rate, "handbrakeRate") \
	X(load_sensitivity, "loadSensitivity") X(pac_b, "pacB") X(pac_c, "pacC") X(pac_e, "pacE") \
	X(drag, "drag") X(downforce, "downforce") X(aero_front, "aeroFront") X(roll_resist, "rollResist") \
	X(idle_rpm, "idleRpm") X(redline, "redline") X(upshift_rpm, "upshiftRpm") X(downshift_rpm, "downshiftRpm") \
	X(launch_rpm, "launchRpm") X(final_drive, "finalDrive") X(reverse_ratio, "reverseRatio") \
	X(efficiency, "efficiency") X(shift_time, "shiftTime") X(drive_front, "driveFront") X(slide_drive, "slideDrive") \
	X(max_reverse, "maxReverse") X(brake_force, "brakeForce") X(brake_front, "brakeFront") \
	X(steer_lock, "steerLock") X(steer_rate, "steerRate") X(steer_ref_accel, "steerRefAccel") \
	X(steer_slip_gain, "steerSlipGain") X(steer_extra_fast, "steerExtraFast") X(steer_slow_speed, "steerSlowSpeed") \
	X(steer_fast_speed, "steerFastSpeed") X(steer_assist, "steerAssist") X(assist_from, "assistFrom") \
	X(assist_full, "assistFull") \
	X(esc, "esc") X(esc_gain, "escGain") X(esc_moment, "escMoment") X(esc_under, "escUnder") \
	X(esc_deadband, "escDeadband") X(esc_slow, "escSlow") X(esc_from, "escFrom") X(esc_handbrake_hold, "escHandbrakeHold") \
	X(radius, "radius") X(half_length, "halfLength") X(wall_restitution, "wallRestitution") X(max_rebound, "maxRebound") \
	X(wall_friction, "wallFriction") X(wall_crush, "wallCrush") X(wall_slide, "wallSlide") X(wall_rub, "wallRub") \
	X(wall_rub_build, "wallRubBuild") X(wall_align, "wallAlign") X(wall_align_gain, "wallAlignGain") \
	X(wall_align_accel, "wallAlignAccel") X(wall_yaw_stop, "wallYawStop") X(wall_latch, "wallLatch") \
	X(wall_latch_steps, "wallLatchSteps") X(wall_height, "wallHeight") \
	X(gravity, "gravity") X(lift_separation, "liftSeparation") X(min_flight, "minFlight") X(hard_landing, "hardLanding") \
	X(landing_loss, "landingLoss") X(air_steer, "airSteer") X(air_steer_tau, "airSteerTau") X(air_yaw_damp, "airYawDamp") \
	X(nitro_time, "nitroTime") X(nitro_force, "nitroForce") X(nitro_power, "nitroPower") X(nitro_top, "nitroTop") \
	X(nitro_fade, "nitroFade") X(nitro_refill, "nitroRefill") X(max_speed, "maxSpeed") \
	X(wheelbase, "wheelbase") X(core, "core") X(peak_slip, "peakSlip") X(pac_slope0, "pacSlope0") \
	X(peak_steer, "peakSteer")

// Trainer.spec_data(): the CarSpec fields with their JS names + the derived constants. Every
// car is just data (sim/cars.gd): a new car needs no change here. max_speed (the car's top
// speed) also scales the speed sensor (Sensors.speed_scale).
void FleetSim::set_spec(const Dictionary &d) {
	Spec &s = spec;
#define SPEC(field, key) s.field = num(d, key, s.field);
	TRACKRUSH_SPEC_FIELDS(SPEC)
#undef SPEC
	s.substeps = (int)num(d, "substeps", s.substeps);
	if (s.substeps < 1) {
		s.substeps = 1;
	}
	s.gears = doubles(d.get("gears", Variant()));
	s.torque_rpm = doubles(d.get("torqueRpm", Variant()));
	s.torque_nm = doubles(d.get("torqueNm", Variant()));
	// the grip share on every road surface (Trainer.spec_data "surfGrip", from CarSpec.surface_grip)
	s.surf_grip = doubles(d.get("surfGrip", Variant()));
	if (s.surf_grip.empty()) {
		s.surf_grip.push_back(1.0);
	}
	have_spec = !s.gears.empty() && !s.torque_rpm.empty() && s.torque_rpm.size() == s.torque_nm.size();
	run_over = true;
}

// The spec as set_spec read it (the same keys as Trainer.spec_data; tests compare them).
Dictionary FleetSim::get_spec() const {
	Dictionary d;
	const Spec &s = spec;
#define SPEC(field, key) d[key] = s.field;
	TRACKRUSH_SPEC_FIELDS(SPEC)
#undef SPEC
	d["substeps"] = s.substeps;
	PackedFloat64Array gears, rpm, nm, surf;
	for (double v : s.gears) {
		gears.push_back(v);
	}
	for (double v : s.surf_grip) {
		surf.push_back(v);
	}
	d["surfGrip"] = surf;
	for (double v : s.torque_rpm) {
		rpm.push_back(v);
	}
	for (double v : s.torque_nm) {
		nm.push_back(v);
	}
	d["gears"] = gears;
	d["torqueRpm"] = rpm;
	d["torqueNm"] = nm;
	return d;
}

// Trainer.track_data(): the built track with every table the GDScript computed.
void FleetSim::set_track(const Dictionary &d) {
	Track &t = track;
	t.closed = (bool)d.get("closed", true);
	t.N = (int)(int64_t)d.get("N", 0);
	t.count = (int)(int64_t)d.get("count", 0);
	t.seg_count = (int)(int64_t)d.get("seg_count", 0);
	t.start_idx = (int)(int64_t)d.get("start_idx", 0);
	t.finish_idx = (int)(int64_t)d.get("finish_idx", 0);
	t.seg_len = num(d, "seg_len", 2.0);
	t.length = num(d, "length", 0.0);
	t.px = doubles(d.get("px", Variant()));
	t.py = doubles(d.get("py", Variant()));
	t.pz = doubles(d.get("pz", Variant()));
	t.tx = doubles(d.get("tx", Variant()));
	t.tz = doubles(d.get("tz", Variant()));
	t.nx = doubles(d.get("nx", Variant()));
	t.nz = doubles(d.get("nz", Variant()));
	t.hw = doubles(d.get("hw", Variant()));
	t.bank = doubles(d.get("bank", Variant()));
	t.phys_slope = doubles(d.get("phys_slope", Variant()));
	t.phys_kv = doubles(d.get("phys_kv", Variant()));
	// road surfaces: the blend weights (empty: all asphalt) and the surface table's physics columns
	t.surf_w = doubles(d.get("surf_w", Variant()));
	t.surf_n = (int)(int64_t)d.get("surf_n", 0);
	t.surf_roll = doubles(d.get("surf_roll", Variant()));
	t.surf_stiff = doubles(d.get("surf_stiff", Variant()));
	t.surf_esc = doubles(d.get("surf_esc", Variant()));
	t.surf_brake = doubles(d.get("surf_brake", Variant()));
	t.surf_abs = doubles(d.get("surf_abs", Variant()));
	t.surf_wall = doubles(d.get("surf_wall", Variant()));
	t.open_edges = (bool)d.get("open_edges", false);
	t.side_y = doubles(d.get("side_y", Variant()));
	t.runoff = doubles(d.get("runoff", Variant()));
	t.verge = (int)(int64_t)d.get("verge", 0);
	read_grid(d, "grid", t.grid);
	// (v8.2) the land and the barriers of a track with open edges
	t.fenced = ints(d.get("fenced", Variant()));
	t.fence_near = ints(d.get("fence_near", Variant()));
	t.has_fences = d.has("fence_cell");
	if (t.has_fences) {
		read_grid(d, "fence", t.fence_grid);
	}
	// (v8.4) a real circuit's run-off
	t.has_edges = d.has("edge_kerb");
	t.edge_kerb = doubles(d.get("edge_kerb", Variant()));
	t.edge_to = doubles(d.get("edge_to", Variant()));
	t.edge_kind = ints(d.get("edge_kind", Variant()));
	t.edge_kind2 = ints(d.get("edge_kind2", Variant()));
	t.wall_at = doubles(d.get("wall_at", Variant()));
	t.wall_from = doubles(d.get("wall_from", Variant()));
	t.kind_grip = doubles(d.get("kind_grip", Variant()));
	t.kind_loose = doubles(d.get("kind_loose", Variant()));
	t.kind_roll = doubles(d.get("kind_roll", Variant()));
	t.kind_slow = doubles(d.get("kind_slow", Variant()));
	t.kind_fast = doubles(d.get("kind_fast", Variant()));
	t.kind_stiff = doubles(d.get("kind_stiff", Variant()));
	t.kind_esc = doubles(d.get("kind_esc", Variant()));
	t.kind_brake = doubles(d.get("kind_brake", Variant()));
	t.kind_abs = doubles(d.get("kind_abs", Variant()));
	t.kind_wall = doubles(d.get("kind_wall", Variant()));
	t.has_land = d.has("land_h");
	Land &l = t.land;
	l = Land();
	land_h = PackedFloat32Array();
	if (t.has_land) {
		land_h = d["land_h"]; // the GDScript's own array, shared
		l.h = land_h.ptr();
		l.x0 = num(d, "land_x0", 0.0);
		l.z0 = num(d, "land_z0", 0.0);
		l.step = num(d, "land_step", 4.0);
		l.nx = (int)(int64_t)d.get("land_nx", 0);
		l.nz = (int)(int64_t)d.get("land_nz", 0);
		l.round = doubles(d.get("land_round", Variant()));
		l.box = doubles(d.get("land_box", Variant()));
		l.gx0 = (int)(int64_t)d.get("land_gx0", 0);
		l.gz0 = (int)(int64_t)d.get("land_gz0", 0);
		l.gnx = (int)(int64_t)d.get("land_gnx", 0);
		l.gnz = (int)(int64_t)d.get("land_gnz", 0);
		l.start = ints(d.get("land_start", Variant()));
		l.items = ints(d.get("land_items", Variant()));
	}
	t.gate_prog = doubles(d.get("gate_prog", Variant()));
	t.gate_kind = ints(d.get("gate_kind", Variant()));
	t.race_len = num(d, "race_len", 0.0);
	t.head_theta = doubles(d.get("head_theta", Variant()));
	t.head_total = num(d, "head_total", 0.0);
	t.head_n = (int)(int64_t)d.get("head_n", 0);
	t.head_len = (int)(int64_t)d.get("head_len", 0);
	t.head_sparse.clear();
	Array sparse = d.get("head_sparse", Array());
	for (int64_t k = 0; k < sparse.size(); k++) {
		t.head_sparse.push_back(doubles(sparse[k]));
	}
	t.speed_plan = doubles(d.get("speed_plan", Variant()));
	const size_t n = (size_t)t.count;
	have_track = n >= 2 && t.px.size() == n && t.pz.size() == n && t.py.size() == n && t.nx.size() == n && t.nz.size() == n &&
			t.hw.size() == n && t.bank.size() == n && t.tx.size() == n && t.tz.size() == n && t.phys_slope.size() == n &&
			t.phys_kv.size() == n && !t.gate_prog.empty() && t.gate_prog.size() == t.gate_kind.size() &&
			grid_ok(t.grid) && !t.head_theta.empty() && !t.head_sparse.empty();
	if (!t.surf_w.empty()) {
		const size_t S = (size_t)t.surf_n;
		bool surf_ok = S >= 1 && t.surf_w.size() == n * S && t.surf_roll.size() == S && t.surf_stiff.size() == S &&
				t.surf_esc.size() == S && t.surf_brake.size() == S && t.surf_abs.size() == S && t.surf_wall.size() == S;
		if (!surf_ok) {
			ERR_PRINT("FleetSim.set_track: the road surface tables do not match");
			have_track = false;
		}
	}
	if (t.open_edges && (t.side_y.size() != n || t.runoff.size() != 2 * n || t.fenced.size() != n || t.fence_near.size() != n ||
			(t.has_fences && !grid_ok(t.fence_grid)))) {
		ERR_PRINT("FleetSim.set_track: the open edges' tables do not match");
		have_track = false;
	}
	if (t.has_edges) {
		const size_t K = t.kind_grip.size();
		bool ok = t.open_edges && t.edge_kerb.size() == 2 * n && t.edge_to.size() == 2 * n && t.edge_kind.size() == 2 * n && t.edge_kind2.size() == 2 * n &&
				t.wall_at.size() == 2 * n && t.wall_from.size() == 2 * n && K >= 1 && t.kind_loose.size() == K && t.kind_roll.size() == K &&
				t.kind_slow.size() == K && t.kind_fast.size() == K && t.kind_stiff.size() == K && t.kind_esc.size() == K &&
				t.kind_brake.size() == K && t.kind_abs.size() == K && t.kind_wall.size() == K;
		for (size_t q = 0; ok && q < 2 * n; q++) {
			ok = t.edge_kind[q] >= 0 && t.edge_kind[q] < (int32_t)K && t.edge_kind2[q] >= 0 && t.edge_kind2[q] < (int32_t)K;
		}
		if (!ok) {
			ERR_PRINT("FleetSim.set_track: the run-off's tables do not match");
			have_track = false;
			t.has_edges = false;
		}
	}
	if (t.has_land && (l.nx < 2 || l.nz < 2 || land_h.size() != (int64_t)l.nx * l.nz || (l.gnx > 0 && (int)l.start.size() != l.gnx * l.gnz + 1))) {
		ERR_PRINT("FleetSim.set_track: the land's tables do not match");
		have_track = false;
	}
	run_over = true;
}

void FleetSim::set_rules(const Dictionary &d) {
	Rules &r = rules;
	r.stall_time = num(d, "stall_time", r.stall_time);
	r.backwards = num(d, "backwards", r.backwards);
	r.min_pace = num(d, "min_pace", r.min_pace);
	r.gate_slack = num(d, "gate_slack", r.gate_slack);
	r.time_slack = num(d, "time_slack", r.time_slack);
	r.finish_cutoff = num(d, "finish_cutoff", r.finish_cutoff);
	r.finish_slack = num(d, "finish_slack", r.finish_slack);
	r.ref_speed = num(d, "ref_speed", r.ref_speed);
	r.walls_crash = (bool)d.get("walls_crash", false);
	r.wall_second = num(d, "wall_second", 0.0);
	r.wall_hit = num(d, "wall_hit", 0.0);
	r.laps = (int)(int64_t)d.get("laps", 1);
	r.nitro = (bool)d.get("nitro", true);
	r.speed_cap = num(d, "speed_cap", INFINITY);
	r.score_distance = num(d, "score_distance", 1000.0);
	r.score_gates = num(d, "score_gates", 200.0);
	r.score_finish = num(d, "score_finish", 500.0);
	r.score_speed = num(d, "score_speed", 50.0);
	r.off_cost = num(d, "off_cost", OFF_RATE);
	r.variety = (bool)d.get("variety", false);
	r.variety_seed = (int64_t)d.get("variety_seed", 0);
}

// The networks of the population: layer sizes and every network's weights and biases,
// one after the other (NeuralNetwork.params() layout: per layer the weights, then the biases).
void FleetSim::set_networks(const PackedInt32Array &p_sizes, const PackedFloat32Array &p_params, int count) {
	sizes.assign(p_sizes.ptr(), p_sizes.ptr() + p_sizes.size());
	per_net = 0;
	act_count = 0;
	for (size_t l = 0; l < sizes.size(); l++) {
		act_count += sizes[l];
		if (l + 1 < sizes.size()) {
			per_net += sizes[l] * sizes[l + 1] + sizes[l + 1];
		}
	}
	bool ok = sizes.size() >= 2 && sizes[0] == INPUT_COUNT && sizes.back() == OUTPUT_COUNT && count >= 0 &&
			(int64_t)per_net * count == p_params.size();
	if (!ok) {
		ERR_PRINT("FleetSim.set_networks: sizes or parameter count do not match");
		net_count = 0;
		params.clear();
		run_over = true;
		return;
	}
	params.assign(p_params.ptr(), p_params.ptr() + p_params.size());
	net_count = count;
	run_over = true;
}

void FleetSim::set_threads(int n) {
	threads = std::max(1, std::min(64, n));
}

int FleetSim::get_threads() const {
	return threads;
}

// ---- a track run ------------------------------------------------------------------------------

// Trainer.begin_track_run(): every car on the start line, the run's limits.
void FleetSim::begin_run() {
	agents.clear();
	run_over = true;
	if (!have_spec || !have_track || net_count <= 0) {
		ERR_PRINT("FleetSim.begin_run: set_spec, set_track and set_networks first");
		return;
	}
	if (!track.surf_w.empty() && spec.surf_grip.size() < (size_t)track.surf_n) {
		ERR_PRINT("FleetSim.begin_run: the car has no grip share for every road surface of the track");
		return;
	}
	race_len = track.race_len;
	ref_time = race_len / rules.ref_speed;
	time_limit = race_len / rules.min_pace + rules.time_slack;
	sim_time = 0.0;
	first_finish = INFINITY;
	std::fill(std::begin(deaths), std::end(deaths), 0);
	wall_cars = 0;
	best_lap = INFINITY;
	best_finish = INFINITY;
	any_gate = false;
	agents.resize(net_count);
	for (int k = 0; k < net_count; k++) {
		Agent &a = agents[k];
		if (rules.variety) {
			car_init(a.car, spec, track, track.start_idx, VARIETY_SHIFT * noise(rules.variety_seed, k, 0, VARIETY_K_SHIFT),
					VARIETY_TURN * noise(rules.variety_seed, k, 0, VARIETY_K_TURN));
		} else {
			car_init(a.car, spec, track, track.start_idx);
		}
		if (!rules.nitro) {
			a.car.nitro = 0.0; // (a run without nitro)
		}
		a.prev_x = a.car.x;
		a.prev_y = a.car.y;
		a.prev_z = a.car.z;
		a.prev_yaw = a.car.yaw;
		a.start_prog = a.car.prog;
		a.max_prog = a.car.prog;
		a.acts.assign(act_count, 0.0f);
		a.gate_deadline = gate_deadline_for(a, a.start_prog, 0.0);
	}
	run_over = false;
}

// Trainer.gate_deadline()
double FleetSim::gate_deadline_for(const Agent &a, double from_prog, double now) const {
	const int n = (int)track.gate_prog.size();
	double g = track.gate_prog[std::min(a.next_gate, n - 1)];
	double metres = maxf(0.0, (g - from_prog) * track.seg_len);
	return now + metres / rules.min_pace + rules.gate_slack;
}

// Trainer.score()
double FleetSim::score(const Agent &a, double now) const {
	double metres = maxf(0.0, (maxf(a.car.prog, a.max_prog - 3.0) - a.start_prog) * track.seg_len);
	double frac = minf(1.0, metres / race_len);
	double f = rules.score_distance * frac + (rules.score_gates * a.next_gate) / (int)track.gate_prog.size();
	if (a.race_finished) {
		f += rules.score_finish * minf(1.5, ref_time / a.finish_time);
	} else if (now > 1.0) {
		f += rules.score_speed * minf(1.0, metres / now / rules.ref_speed);
	}
	if (a.car.wall_hits > 0) {
		// (v7.5.0) Trainer.wall_seconds(): walls cost points, never more than the run earned
		double lost = rules.wall_second * a.car.wall_hits / 60.0 + rules.wall_hit * a.wall_speed;
		f = maxf(0.0, f - rules.score_finish * lost / ref_time);
	}
	return f;
}

// Sensors.sense(): the 20 inputs (32-bit floats) and the ray distances.
void FleetSim::sense(Agent &a) const {
	const CarState &car = a.car;
	float *inputs = a.inputs;
	double fx = std::sin(car.yaw);
	double fz = std::cos(car.yaw);
	double lx = fz;
	double lz = -fx;
	double ox = car.x + fx * 1.5;
	double oz = car.z + fz * 1.5;
	for (int k = 0; k < NR; k++) {
		double c = ray_cos[k];
		double s = ray_sin[k];
		double d = raycast(track, ox, oz, fx * c + lx * s, fz * c + lz * s, SENSOR_RANGE);
		inputs[k] = (float)(d / SENSOR_RANGE);
		a.rays[k] = (float)d;
	}
	double u = car.forward_speed;
	double top = spec.max_speed; // Sensors.speed_scale(): the car's own top speed
	inputs[NR] = (float)(u / top);
	inputs[NR + 1] = (float)clamp1(car.side_speed / 8.0); // side_speed: + = moving to the car's left
	inputs[NR + 2] = (float)clamp1(car.yaw_rate / 1.5);

	// Where the road goes, and how fast the next corners can be taken.
	double s0 = track.closed ? car.prog - car.laps * track.N : car.prog; // progress within the lap, samples
	double inv = 1.0 / track.seg_len;
	double L = (AIM_BASE + AIM_TIME * (u > 0.0 ? u : 0.0)) * inv;
	inputs[NR + 3] = (float)clamp1(bearing(track, car, s0 + L, fx, fz) / (PI / 2.0));
	inputs[NR + 4] = (float)clamp1(bearing(track, car, s0 + AIM_FAR * L, fx, fz) / PI);
	double turn = heading_at(track, s0 + TURN_TO * inv) - heading_at(track, s0 + TURN_FROM * inv);
	inputs[NR + 5] = (float)std::tanh(turn / TURN_SCALE);
	int i0 = js_roundi(s0);
	for (int w = 0; w < 3; w++) {
		double kappa = sharpest(track, i0 + js_roundi(CORNER_WINDOWS[w][0] * inv), i0 + js_roundi(CORNER_WINDOWS[w][1] * inv));
		double vc = kappa > 1e-6 ? std::sqrt(CORNER_GRIP / kappa) : top;
		if (vc > top) {
			vc = top;
		}
		inputs[NR + 6 + w] = (float)clamp1((vc - u) / MARGIN_SCALE);
	}
	inputs[NITRO_INPUT] = (float)car.nitro; // (v6.15: the tank, 0..1)
	inputs[PLAN_INPUT] = track.speed_plan.empty() ? 0.0f : (float)clamp1((plan_at(track, s0) - u) / PLAN_SCALE); // (v7.5.0)
}

// NeuralNetwork.forward(): float32 weights and activations, double sums, tanh.
// p: the network's parameters; acts: every layer's activations (layer 0 = the inputs).
void FleetSim::forward(const float *p, float *acts, const float *inputs) const {
	const int n0 = sizes[0];
	for (int i = 0; i < n0; i++) {
		acts[i] = inputs[i];
	}
	float *inp = acts;
	for (size_t l = 0; l + 1 < sizes.size(); l++) {
		const int n_in = sizes[l];
		const int n_out = sizes[l + 1];
		const float *w = p;
		const float *b = p + n_in * n_out;
		p = b + n_out;
		float *out = inp + n_in;
		for (int o = 0; o < n_out; o++) {
			double s = (double)b[o];
			const float *wo = w + o * n_in;
			for (int i = 0; i < n_in; i++) {
				s += (double)wo[i] * (double)inp[i];
			}
			out[o] = (float)std::tanh(s);
		}
		inp = out;
	}
}

// Sensors.drive_network(): the network on the mirrored inputs, then on the real ones;
// steer = (s - s') / 2, throttle = (t + t') / 2, nitro = (n + n') / 2 (used above 0), stored as
// 32-bit floats in the output layer.
void FleetSim::drive(int k, Agent &a) const {
	const float *src = a.inputs;
	float *dst = a.mirrored;
	for (int i = 0; i < NR; i++) {
		dst[i] = src[NR - 1 - i];
	}
	for (int i = NR; i < INPUT_COUNT; i++) {
		dst[i] = src[i];
	}
	for (int i : MIRROR_NEGATE) {
		dst[i] = -src[i];
	}
	const float *p = params.data() + (size_t)k * per_net;
	float *acts = a.acts.data();
	float *out = acts + (act_count - OUTPUT_COUNT);
	forward(p, acts, a.mirrored);
	double ms = out[0];
	double mt = out[1];
	double mn = out[2];
	forward(p, acts, a.inputs);
	out[0] = (float)(0.5 * ((double)out[0] - ms));
	out[1] = (float)(0.5 * ((double)out[1] + mt));
	out[2] = (float)(0.5 * ((double)out[2] + mn));
	a.ctrl.steer = out[0];
	a.ctrl.throttle = out[1];
	a.ctrl.handbrake = false;
	a.ctrl.nitro = out[2] > 0.0f ? (double)out[2] : 0.0;
	if (rules.speed_cap < INFINITY) { // (v7.5.0: Sensors.govern)
		double hold = (rules.speed_cap - a.car.speed) * CAP_GAIN;
		hold = hold < -1.0 ? -1.0 : (hold > 1.0 ? 1.0 : hold);
		if (hold < a.ctrl.throttle) {
			a.ctrl.throttle = hold;
		}
	}
}

// Car.add_nitro(): a share of a tank, clamped to 0..1.
inline void add_nitro(CarState &c, double amount) {
	double n = c.nitro + (std::isnan(amount) ? 0.0 : amount);
	c.nitro = n < 0.0 ? 0.0 : (n > 1.0 ? 1.0 : n);
}

// Sensors.NitroRefill.spoils(): this step spoils a clean section: a wall contact, a trip off the road that costs
// time, or being put back on it.
static inline bool spoils(const Agent &a) {
	return a.car.hit_wall || a.car.put_back || a.off > OFF_FREE;
}

// Sensors.NitroRefill.on_gate(): a gate taken (lap_gate: a lap line of a circuit) refills the tank
// when the section since the gate before was clean (a combo like the player's clean checkpoints)
// and, at a lap line, when the lap was clean.
void FleetSim::refill_gate(Agent &a, bool lap_gate) const {
	CarState &car = a.car;
	if (a.section) {
		int mult = std::min(COMBO_MAX, a.combo + 1);
		a.combo += 1;
		add_nitro(car, (double)(CP_POINTS * mult) / POINTS_PER_TANK * spec.nitro_refill);
	}
	a.section = !spoils(a);
	if (lap_gate) {
		if (a.lap) {
			add_nitro(car, CLEAN_LAP / POINTS_PER_TANK * spec.nitro_refill);
		}
		a.lap = !spoils(a);
	}
}

// One car through one step: the body of the loop in Trainer.step().
void FleetSim::step_agent(Agent &a, int k, double dt, double now, double cutoff, ThreadStats &st) const {
	CarState &car = a.car;
	a.prev_x = car.x;
	a.prev_y = car.y;
	a.prev_z = car.z;
	a.prev_yaw = car.yaw;
	sense(a);
	if (rules.variety) {
		// (v7.6.0) Trainer.step: the distance sensors a little off
		for (int r = 0; r < NR; r++) {
			double v = (double)a.inputs[r] * (1.0 + VARIETY_SENSE * noise(rules.variety_seed, k, a.steps, r));
			a.inputs[r] = (float)(v < 0.0 ? 0.0 : (v > 1.0 ? 1.0 : v));
		}
	}
	a.steps += 1;
	drive(k, a);
	car_step(car, spec, track, a.ctrl, dt);
	if (car.put_back) { // (v8.2: no streak across the picture)
		a.prev_x = car.x;
		a.prev_y = car.y;
		a.prev_z = car.z;
		a.prev_yaw = car.yaw;
	}
	// RaceState.update(): timer, gates in order, lap and finish times
	bool events = false;
	const int gate0 = a.next_gate;
	if (!a.race_finished) {
		a.race_time += dt;
		if (track.open_edges) {
			// (v8.2) RaceState._off_the_road: a second off the road costs off_cost seconds, its first 0.3 s are free
			if (car.off_road) {
				bool paid = a.off > OFF_FREE;
				a.off += dt;
				if (a.off > OFF_FREE) {
					a.race_time += (paid ? dt : a.off - OFF_FREE) * rules.off_cost;
				}
			} else if (car.grounded) {
				a.off = 0.0;
			}
		}
		const int n_gates = (int)track.gate_prog.size();
		while (a.next_gate < n_gates && car.prog >= track.gate_prog[a.next_gate]) {
			int kind = track.gate_kind[a.next_gate];
			if (kind == 1 || kind == 2) {
				double lap_time = a.race_time - a.lap_start;
				if (lap_time < st.best_lap) {
					st.best_lap = lap_time; // Trainer.record_time
				}
				a.lap_start = a.race_time;
			}
			if (kind == 2) {
				a.race_finished = true;
				a.finish_time = a.race_time;
				if (a.race_time < st.best_finish) {
					st.best_finish = a.race_time;
				}
			}
			a.next_gate += 1;
			events = true;
			st.any_gate = true; // (Trainer.record_time makes the track's entry on any event)
		}
	}
	// Sensors.NitroRefill.update(): a wall contact (v8.2: or a trip off the road that costs time) spoils the combo, the section and the lap; each
	// checkpoint or lap line taken may refill the tank (the finish refills nothing)
	if (rules.nitro) {
		if (spoils(a)) {
			a.combo = 0;
			a.section = false;
			a.lap = false;
		}
		for (int g = gate0; g < a.next_gate; g++) {
			const int kind = track.gate_kind[g];
			if (kind != 2) {
				refill_gate(a, kind == 1 && track.closed);
			}
		}
	}
	if (events && !a.race_finished) {
		a.gate_deadline = gate_deadline_for(a, track.gate_prog[a.next_gate - 1], now);
	}

	if (car.prog > a.max_prog + 3.0) {
		a.max_prog = car.prog;
		a.last_improve = now;
	}
	a.wall_speed += car.wall_impact;
	a.fitness = score(a, now);
	if (car.hit_wall && !a.touched_wall) {
		a.touched_wall = true;
		st.wall_cars += 1;
	}

	int reason = 0;
	if (a.race_finished) {
		reason = 1; // finished
		a.finished = true;
		if (a.finish_time < st.first_finish) {
			st.first_finish = a.finish_time;
		}
	} else if (car.hit_wall && rules.walls_crash) {
		reason = 2; // wall
	} else if (car.put_back && (rules.walls_crash || (a.max_prog - car.prog) * track.seg_len > rules.backwards)) {
		reason = 8; // off the road (v8.2: it left the open land beside the road)
	} else if ((a.max_prog - car.prog) * track.seg_len > rules.backwards) {
		reason = 3; // backwards
	} else if (now - a.last_improve > rules.stall_time) {
		reason = 4; // stalled
	} else if (now > a.gate_deadline) {
		reason = 5; // too slow
	} else if (now > cutoff) {
		reason = 6; // cut off
	} else if (now > time_limit) {
		reason = 7; // time
	}
	if (reason != 0) {
		a.alive = false;
		a.reason = reason;
		st.deaths[reason] += 1;
		a.prev_x = car.x; // parked: no interpolation wobble
		a.prev_y = car.y;
		a.prev_z = car.z;
		a.prev_yaw = car.yaw;
	}
	st.car_steps += 1;
}

int FleetSim::alive_in(int first, int stride) const {
	int n = 0;
	for (int k = first; k < (int)agents.size(); k += stride) {
		if (agents[k].alive) {
			n++;
		}
	}
	return n;
}

// One thread's share of a chunk: cars first, first + stride, ... for up to n_steps steps,
// stopping when none of them is alive. The step clock and the first-finish time follow
// Trainer.step() (the clock adds dt each step exactly like the trainer's sim_time).
void FleetSim::run_cars(int first, int stride, int n_steps, double dt, double start_time, ThreadStats &st) {
	double now = start_time;
	const int n = (int)agents.size();
	if (alive_in(first, stride) == 0) {
		return;
	}
	for (int s = 0; s < n_steps; s++) {
		now += dt;
		double ff = first_finish < st.first_finish ? first_finish : st.first_finish;
		double cutoff = ff != INFINITY ? ff * rules.finish_cutoff + rules.finish_slack : INFINITY;
		bool any_alive = false;
		for (int k = first; k < n; k += stride) {
			Agent &a = agents[k];
			if (!a.alive) {
				continue;
			}
			step_agent(a, k, dt, now, cutoff, st);
			if (a.alive) {
				any_alive = true;
			}
		}
		st.steps = s + 1;
		if (!any_alive) {
			break;
		}
	}
}

// Advance up to max_steps steps of dt; stops early at the end of the run (no car alive).
// Returns the steps done. Trainer.step_many() calls it and handles the run's end.
int FleetSim::step(int max_steps, double dt) {
	if (run_over || max_steps <= 0) {
		return 0;
	}
	int done = 0;
	while (done < max_steps && !run_over) {
		const int chunk = std::min(CHUNK, max_steps - done);
		const int alive = alive_count();
		int nt = std::min(threads, std::max(1, alive));
		if (chunk * alive < MIN_PARALLEL) {
			nt = 1;
		}
		std::vector<ThreadStats> stats(nt);
		const double t0 = sim_time;
		if (nt == 1) {
			run_cars(0, 1, chunk, dt, t0, stats[0]);
		} else {
			std::vector<std::thread> pool;
			pool.reserve(nt - 1);
			for (int t = 1; t < nt; t++) {
				pool.emplace_back([this, t, nt, chunk, dt, t0, &stats]() { run_cars(t, nt, chunk, dt, t0, stats[t]); });
			}
			run_cars(0, nt, chunk, dt, t0, stats[0]);
			for (std::thread &th : pool) {
				th.join();
			}
		}
		// merge what the threads found
		int steps = 0;
		for (const ThreadStats &st : stats) {
			steps = std::max(steps, st.steps);
			for (int r = 0; r < REASONS; r++) {
				deaths[r] += st.deaths[r];
			}
			wall_cars += st.wall_cars;
			best_lap = std::min(best_lap, st.best_lap);
			best_finish = std::min(best_finish, st.best_finish);
			any_gate = any_gate || st.any_gate;
			first_finish = std::min(first_finish, st.first_finish);
			car_steps += st.car_steps;
		}
		if (steps == 0) {
			run_over = true; // (no car was alive)
			break;
		}
		for (int s = 0; s < steps; s++) {
			sim_time += dt; // the same additions as each thread's clock
		}
		done += steps;
		if (alive_count() == 0) {
			run_over = true;
		}
	}
	return done;
}

bool FleetSim::is_run_over() const {
	return run_over;
}

int FleetSim::alive_count() const {
	return alive_in(0, 1);
}

int FleetSim::agent_count() const {
	return (int)agents.size();
}

// ---- results --------------------------------------------------------------------------------

double FleetSim::get_sim_time() const {
	return sim_time;
}

double FleetSim::get_first_finish() const {
	return first_finish;
}

int FleetSim::get_wall_cars() const {
	return wall_cars;
}

Dictionary FleetSim::get_deaths() const {
	Dictionary d;
	for (int r = 1; r < REASONS; r++) {
		if (deaths[r] > 0) {
			d[REASON_NAMES[r]] = deaths[r];
		}
	}
	return d;
}

double FleetSim::get_best_lap() const {
	return best_lap;
}

double FleetSim::get_best_finish() const {
	return best_finish;
}

bool FleetSim::get_any_gate() const {
	return any_gate;
}

int64_t FleetSim::get_car_steps() const {
	return car_steps;
}

PackedFloat64Array FleetSim::get_fitness() const {
	PackedFloat64Array out;
	out.resize(agents.size());
	for (size_t k = 0; k < agents.size(); k++) {
		out.set(k, agents[k].fitness);
	}
	return out;
}

PackedInt32Array FleetSim::get_reasons() const {
	PackedInt32Array out;
	out.resize(agents.size());
	for (size_t k = 0; k < agents.size(); k++) {
		out.set(k, agents[k].reason);
	}
	return out;
}

// What the view draws of every car (VIEW_STRIDE numbers each; see Trainer.sync_agents()).
PackedFloat64Array FleetSim::get_view_states() const {
	PackedFloat64Array out;
	out.resize(agents.size() * VIEW_STRIDE);
	double *o = out.ptrw();
	for (const Agent &a : agents) {
		const CarState &c = a.car;
		const double v[VIEW_STRIDE] = {
			c.x, c.y, c.z, c.yaw, c.pitch, c.roll, c.steer_angle, c.wheel_rot, c.vx, c.vz,
			c.speed, c.forward_speed, c.side_speed, c.steer, c.throttle, c.slip,
			c.grounded ? 1.0 : 0.0, c.drifting ? 1.0 : 0.0, c.braking ? 1.0 : 0.0, c.hit_wall ? 1.0 : 0.0,
			(double)c.wall_hits, c.wall_impact, c.wall_scrape, c.wall_x, c.wall_y, c.wall_z, c.wall_nx, c.wall_nz,
			(double)c.idx, c.prog, c.yaw_rate, a.prev_x, a.prev_y, a.prev_z, a.prev_yaw, c.nitro, c.boost,
		};
		std::copy(v, v + VIEW_STRIDE, o);
		o += VIEW_STRIDE;
	}
	return out;
}

int FleetSim::view_stride() const {
	return VIEW_STRIDE;
}

PackedFloat32Array FleetSim::get_rays(int k) const {
	PackedFloat32Array out;
	if (k >= 0 && k < (int)agents.size()) {
		out.resize(NR);
		for (int i = 0; i < NR; i++) {
			out.set(i, agents[k].rays[i]);
		}
	}
	return out;
}

PackedFloat32Array FleetSim::get_inputs(int k) const {
	PackedFloat32Array out;
	if (k >= 0 && k < (int)agents.size()) {
		out.resize(INPUT_COUNT);
		for (int i = 0; i < INPUT_COUNT; i++) {
			out.set(i, agents[k].inputs[i]);
		}
	}
	return out;
}

PackedFloat32Array FleetSim::get_acts(int k) const {
	PackedFloat32Array out;
	if (k >= 0 && k < (int)agents.size()) {
		const std::vector<float> &acts = agents[k].acts;
		out.resize(acts.size());
		for (size_t i = 0; i < acts.size(); i++) {
			out.set(i, acts[i]);
		}
	}
	return out;
}

// The whole car state with the JS names, like Car.to_state() (tests compare them).
Dictionary FleetSim::get_car_state(int k) const {
	Dictionary d;
	if (k < 0 || k >= (int)agents.size()) {
		return d;
	}
	const CarState &c = agents[k].car;
	d["x"] = c.x; d["y"] = c.y; d["z"] = c.z; d["vx"] = c.vx; d["vy"] = c.vy; d["vz"] = c.vz; d["yaw"] = c.yaw;
	d["speed"] = c.speed; d["forwardSpeed"] = c.forward_speed; d["sideSpeed"] = c.side_speed;
	d["grounded"] = c.grounded; d["airTime"] = c.air_time; d["drifting"] = c.drifting; d["idx"] = c.idx;
	d["lat"] = c.lat; d["bank"] = c.bank; d["groundY"] = c.ground_y; d["prog"] = c.prog; d["laps"] = c.laps;
	d["hitWall"] = c.hit_wall; d["wallHits"] = c.wall_hits; d["steer"] = c.steer; d["throttle"] = c.throttle;
	d["yawRate"] = c.yaw_rate; d["steerAngle"] = c.steer_angle; d["pitch"] = c.pitch; d["roll"] = c.roll;
	d["rpm"] = c.rpm; d["gear"] = c.gear; d["braking"] = c.braking; d["slip"] = c.slip; d["wheelRot"] = c.wheel_rot;
	d["wallImpact"] = c.wall_impact; d["wallScrape"] = c.wall_scrape; d["wallX"] = c.wall_x; d["wallY"] = c.wall_y;
	d["wallZ"] = c.wall_z; d["wallNx"] = c.wall_nx; d["wallNz"] = c.wall_nz;
	d["nitro"] = c.nitro; d["boost"] = c.boost; d["boosting"] = c.boosting;
	d["_sc"] = c.sc; d["_ax"] = c.ax; d["_ay"] = c.ay; d["_fyr"] = c.fyr; d["_shift"] = c.shift; d["_gear"] = c.gear_;
	d["_pitchV"] = c.pitch_v; d["_rollV"] = c.roll_v; d["_t"] = c.t; d["_nx"] = c.nx; d["_nz"] = c.nz; d["_hw"] = c.hw;
	d["_ground"] = c.ground; d["_slipF"] = c.slip_f; d["_slipR"] = c.slip_r; d["_tcCut"] = c.tc_cut; d["_hb"] = c.hb;
	d["_escOff"] = c.esc_off; d["_airRs"] = c.air_rs; d["_wallT"] = c.wall_t; d["_wallNow"] = c.wall_now; d["_rubT"] = c.rub_t;
	d["offRoad"] = c.off_road; d["putBack"] = c.put_back; d["putBacks"] = c.put_backs; d["_backP"] = c.back_p; d["_backLat"] = c.back_lat;
	d["_cut"] = c.cut;
	return d;
}

// One car's training bookkeeping (Trainer.Agent fields and its race), for tests.
Dictionary FleetSim::get_agent(int k) const {
	Dictionary d;
	if (k < 0 || k >= (int)agents.size()) {
		return d;
	}
	const Agent &a = agents[k];
	d["alive"] = a.alive;
	d["finished"] = a.finished;
	d["fitness"] = a.fitness;
	d["start_prog"] = a.start_prog;
	d["max_prog"] = a.max_prog;
	d["last_improve"] = a.last_improve;
	d["gate_deadline"] = a.gate_deadline;
	d["death_reason"] = REASON_NAMES[a.reason];
	d["touched_wall"] = a.touched_wall;
	d["wall_speed"] = a.wall_speed;
	d["next_gate"] = a.next_gate;
	d["race_time"] = a.race_time;
	d["finish_time"] = a.finish_time;
	d["race_finished"] = a.race_finished;
	d["off"] = a.off;
	d["combo"] = a.combo;
	d["section"] = a.section;
	d["lap"] = a.lap;
	return d;
}

double FleetSim::debug_sharpest(int l, int r) const {
	return sharpest(track, l, r);
}

double FleetSim::debug_heading(double s) const {
	return heading_at(track, s);
}

// One car driven by a control tape on the current spec and track (no network, no rules): for
// tests comparing the physics with sim/car.gd step by step. tape: DRIVE_IN values a step
// (steer, throttle, handbrake 0/1, nitro); the result: DRIVE_OUT values a step after it
// (x, y, z, yaw, vx, vz, speed, yaw_rate, prog, slip, lat, vy, put_backs, wall_hits), or empty without a spec / track.
// (v8.2) from: the car's state at the start [x, z, yaw, vx, vz, idx], as Car.place takes it (empty: standing on start_idx).
PackedFloat64Array FleetSim::debug_drive(int start_idx, const PackedFloat64Array &tape, double dt, const PackedFloat64Array &from) const {
	PackedFloat64Array out;
	const int DRIVE_IN = 4, DRIVE_OUT = 14;
	if (!have_spec || !have_track || (!track.surf_w.empty() && spec.surf_grip.size() < (size_t)track.surf_n)) {
		ERR_PRINT("FleetSim.debug_drive: set_spec and set_track first");
		return out;
	}
	const int steps = (int)(tape.size() / DRIVE_IN);
	out.resize((int64_t)steps * DRIVE_OUT);
	CarState c;
	car_init(c, spec, track, start_idx);
	if (from.size() == 6) {
		car_place(c, spec, track, from[0], from[1], from[2], from[3], from[4], (int)from[5]);
	}
	for (int s = 0; s < steps; s++) {
		Controls ctrl;
		ctrl.steer = tape[s * DRIVE_IN];
		ctrl.throttle = tape[s * DRIVE_IN + 1];
		ctrl.handbrake = tape[s * DRIVE_IN + 2] > 0.5;
		ctrl.nitro = tape[s * DRIVE_IN + 3];
		car_step(c, spec, track, ctrl, dt);
		double *o = out.ptrw() + (int64_t)s * DRIVE_OUT;
		o[0] = c.x; o[1] = c.y; o[2] = c.z; o[3] = c.yaw; o[4] = c.vx; o[5] = c.vz;
		o[6] = c.speed; o[7] = c.yaw_rate; o[8] = c.prog; o[9] = c.slip;
		o[10] = c.lat; o[11] = c.vy; o[12] = c.put_backs; o[13] = c.wall_hits;
	}
	return out;
}

String FleetSim::version() const {
	return "trackrush-native 11";
}

void FleetSim::_bind_methods() {
	ClassDB::bind_method(D_METHOD("set_spec", "spec"), &FleetSim::set_spec);
	ClassDB::bind_method(D_METHOD("get_spec"), &FleetSim::get_spec);
	ClassDB::bind_method(D_METHOD("set_track", "track"), &FleetSim::set_track);
	ClassDB::bind_method(D_METHOD("set_rules", "rules"), &FleetSim::set_rules);
	ClassDB::bind_method(D_METHOD("set_networks", "sizes", "params", "count"), &FleetSim::set_networks);
	ClassDB::bind_method(D_METHOD("set_threads", "n"), &FleetSim::set_threads);
	ClassDB::bind_method(D_METHOD("get_threads"), &FleetSim::get_threads);
	ClassDB::bind_method(D_METHOD("begin_run"), &FleetSim::begin_run);
	ClassDB::bind_method(D_METHOD("step", "max_steps", "dt"), &FleetSim::step);
	ClassDB::bind_method(D_METHOD("is_run_over"), &FleetSim::is_run_over);
	ClassDB::bind_method(D_METHOD("alive_count"), &FleetSim::alive_count);
	ClassDB::bind_method(D_METHOD("agent_count"), &FleetSim::agent_count);
	ClassDB::bind_method(D_METHOD("get_sim_time"), &FleetSim::get_sim_time);
	ClassDB::bind_method(D_METHOD("get_first_finish"), &FleetSim::get_first_finish);
	ClassDB::bind_method(D_METHOD("get_wall_cars"), &FleetSim::get_wall_cars);
	ClassDB::bind_method(D_METHOD("get_deaths"), &FleetSim::get_deaths);
	ClassDB::bind_method(D_METHOD("get_best_lap"), &FleetSim::get_best_lap);
	ClassDB::bind_method(D_METHOD("get_best_finish"), &FleetSim::get_best_finish);
	ClassDB::bind_method(D_METHOD("get_any_gate"), &FleetSim::get_any_gate);
	ClassDB::bind_method(D_METHOD("get_car_steps"), &FleetSim::get_car_steps);
	ClassDB::bind_method(D_METHOD("get_fitness"), &FleetSim::get_fitness);
	ClassDB::bind_method(D_METHOD("get_reasons"), &FleetSim::get_reasons);
	ClassDB::bind_method(D_METHOD("get_view_states"), &FleetSim::get_view_states);
	ClassDB::bind_method(D_METHOD("view_stride"), &FleetSim::view_stride);
	ClassDB::bind_method(D_METHOD("get_rays", "k"), &FleetSim::get_rays);
	ClassDB::bind_method(D_METHOD("get_inputs", "k"), &FleetSim::get_inputs);
	ClassDB::bind_method(D_METHOD("get_acts", "k"), &FleetSim::get_acts);
	ClassDB::bind_method(D_METHOD("get_car_state", "k"), &FleetSim::get_car_state);
	ClassDB::bind_method(D_METHOD("get_agent", "k"), &FleetSim::get_agent);
	ClassDB::bind_method(D_METHOD("version"), &FleetSim::version);
	ClassDB::bind_method(D_METHOD("debug_sharpest", "l", "r"), &FleetSim::debug_sharpest);
	ClassDB::bind_method(D_METHOD("debug_heading", "s"), &FleetSim::debug_heading);
	ClassDB::bind_method(D_METHOD("debug_drive", "start_idx", "tape", "dt", "from"), &FleetSim::debug_drive, DEFVAL(PackedFloat64Array()));
}

} // namespace trackrush
