// fleet_sim.h
// ------------------------------------------------------------------
// FleetSim: the native fast path of AI training (a GDExtension class).
// One call steps a whole population of AI cars for one track run:
// sensors (ai/sensors.gd) + network forward with the mirrored pass
// (ai/network.gd, Sensors.drive_network: steer, throttle and, v6.15, nitro) + car physics (sim/car.gd) +
// race gates (sim/race.gd) + the nitro tank's refills (Sensors.NitroRefill, v6.15) + fitness and elimination rules (ai/trainer.gd
// Trainer.step), optionally on several native threads.
//
// The GDScript Trainer (ai/trainer.gd) drives it: it hands over the car spec (any car of
// sim/cars.gd, as data: Trainer.spec_data; its max_speed also scales the speed sensor),
// the track (with every table GDScript computed: wall grid, gates, physics and
// heading tables) and the networks, then calls step() and reads the results.
// The genetic algorithm stays in GDScript.
//
// Results are the same as the GDScript path's, bit for bit on the same machine
// (tests/test_ai.gd checks it): same expressions in the same order, doubles
// everywhere, 32-bit floats exactly where the GDScript stores them.
#pragma once

#include "sim_types.h"

#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <godot_cpp/variant/packed_float32_array.hpp>
#include <godot_cpp/variant/packed_float64_array.hpp>
#include <godot_cpp/variant/packed_int32_array.hpp>
#include <godot_cpp/variant/string.hpp>

#include <cmath>
#include <cstdint>
#include <vector>

namespace trackrush {

// The training rules (Trainer.RULES + settings), see ai/trainer.gd.
struct Rules {
	double stall_time = 3.0, backwards = 20.0, min_pace = 8.0, gate_slack = 10.0, time_slack = 20.0;
	double finish_cutoff = 1.25, finish_slack = 5.0, ref_speed = 50.0;
	bool walls_crash = false;
	// (v7.5.0) what walls cost with walls "ride", in seconds of the finish bonus: each second against one,
	// each m/s of speed one takes (0 = nothing)
	double wall_second = 0.0, wall_hit = 0.0;
	int laps = 1;
	bool nitro = true; // (v6.15) false: empty tanks, no refills (Trainer cfg.nitro)
	double speed_cap = INFINITY; // (v7.5.0) the speed the cars are held to (Sensors.govern), m/s
	// (v7.6.0) the player's scoring (Trainer cfg.score_*): points for the whole distance, for every gate, the
	// finish bonus at the reference time, the speed tie-breaker; and (v8.2) the cost of a second off the road in
	// seconds (cfg.off_cost)
	double score_distance = 1000.0, score_gates = 200.0, score_finish = 500.0, score_speed = 50.0;
	double off_cost = 1.0;
	// (v7.6.0) variety (Trainer cfg.variety): each car starts a little aside and turned, and its distance
	// sensors are a little off, from Trainer.noise(variety_seed, car, step, k)
	bool variety = false;
	int64_t variety_seed = 0;
};

// Trainer.REASONS: how many reasons to leave the run there are (0 = still driving).
constexpr int REASONS = 9;

// One car of the run (Trainer.Agent with its RaceState).
struct Agent {
	CarState car;
	Controls ctrl;
	// RaceState (sim/race.gd), only what training uses
	int next_gate = 0;
	double race_time = 0.0, lap_start = 0.0, finish_time = INFINITY;
	bool race_finished = false;
	// Trainer.Agent
	bool alive = true, finished = false, touched_wall = false;
	double wall_speed = 0.0; // (v7.5.0) the speed walls took off the car so far (m/s)
	double off = 0.0; // (v8.2) RaceState.off: how long the car has been off the road now (s)
	int reason = 0; // Trainer.REASONS index (0 = still driving)
	int64_t steps = 0; // (v7.6.0) Trainer.Agent.steps: steps driven this run (the sensor noise's clock)
	double fitness = 0.0, start_prog = 0.0, max_prog = 0.0, last_improve = 0.0, gate_deadline = 0.0;
	double prev_x = 0.0, prev_y = 0.0, prev_z = 0.0, prev_yaw = 0.0;
	// (v6.15) the nitro tank's refills from clean gates (Sensors.NitroRefill)
	int combo = 0;
	bool section = true, lap = true;
	float inputs[20] = {};
	float mirrored[20] = {};
	float rays[9] = {};
	std::vector<float> acts; // every layer's activations after the last forward
};

// What one thread found while stepping its cars (merged after each chunk).
struct ThreadStats {
	int steps = 0;
	int deaths[REASONS] = {};
	int wall_cars = 0;
	double best_lap = INFINITY, best_finish = INFINITY, first_finish = INFINITY;
	bool any_gate = false; // a car passed a gate (checkpoint, lap or finish)
	int64_t car_steps = 0;
};

class FleetSim : public godot::RefCounted {
	GDCLASS(FleetSim, godot::RefCounted)

	Spec spec;
	Track track;
	godot::PackedFloat32Array land_h; // (v8.2) the land's heights, shared with the GDScript (Track.land.h points into it)
	Rules rules;
	std::vector<int> sizes;
	std::vector<float> params;
	int per_net = 0;
	int act_count = 0;
	int net_count = 0;
	std::vector<Agent> agents;
	int threads = 1;
	bool have_spec = false, have_track = false;
	// run state (Trainer: sim_time, first_finish, deaths, wall_cars, race_len, ...)
	double sim_time = 0.0;
	double first_finish = INFINITY;
	double race_len = 0.0, ref_time = 0.0, time_limit = 0.0;
	int deaths[REASONS] = {};
	int wall_cars = 0;
	double best_lap = INFINITY, best_finish = INFINITY;
	bool any_gate = false; // a car of this run passed a gate (Trainer: the track's best-times entry exists)
	bool run_over = true;
	int64_t car_steps = 0;
	double ray_cos[9] = {}, ray_sin[9] = {};

	void sense(Agent &a) const;
	void forward(const float *p, float *acts, const float *inputs) const;
	void drive(int k, Agent &a) const;
	double gate_deadline_for(const Agent &a, double from_prog, double now) const;
	void refill_gate(Agent &a, bool lap_gate) const;
	double score(const Agent &a, double now) const;
	void step_agent(Agent &a, int k, double dt, double now, double cutoff, ThreadStats &st) const;
	void run_cars(int first, int stride, int n_steps, double dt, double start_time, ThreadStats &st);
	int alive_in(int first, int stride) const;

protected:
	static void _bind_methods();

public:
	FleetSim();

	void set_spec(const godot::Dictionary &d);
	godot::Dictionary get_spec() const;
	void set_track(const godot::Dictionary &d);
	void set_rules(const godot::Dictionary &d);
	void set_networks(const godot::PackedInt32Array &p_sizes, const godot::PackedFloat32Array &p_params, int count);
	void set_threads(int n);
	int get_threads() const;

	void begin_run();
	int step(int max_steps, double dt);
	bool is_run_over() const;
	int alive_count() const;
	int agent_count() const;

	double get_sim_time() const;
	double get_first_finish() const;
	int get_wall_cars() const;
	godot::Dictionary get_deaths() const;
	double get_best_lap() const;
	double get_best_finish() const;
	bool get_any_gate() const;
	int64_t get_car_steps() const;
	godot::PackedFloat64Array get_fitness() const;
	godot::PackedInt32Array get_reasons() const;
	godot::PackedFloat64Array get_view_states() const;
	int view_stride() const;
	godot::PackedFloat32Array get_rays(int k) const;
	godot::PackedFloat32Array get_inputs(int k) const;
	godot::PackedFloat32Array get_acts(int k) const;
	godot::Dictionary get_car_state(int k) const;
	godot::Dictionary get_agent(int k) const;
	godot::String version() const;
	// the sensors' track queries, for tests
	double debug_sharpest(int l, int r) const;
	double debug_heading(double s) const;
	// one car driven by a control tape (steer, throttle, handbrake, nitro a step), for tests
	godot::PackedFloat64Array debug_drive(int start_idx, const godot::PackedFloat64Array &tape, double dt, const godot::PackedFloat64Array &from) const;
};

} // namespace trackrush
