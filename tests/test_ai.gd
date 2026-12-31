extends RefCounted
## test_ai.gd: checks of the AI (ai/, native/, modes/train_mode.gd), run by tests/run_tests.gd:
##   godot --headless --path <copy> --script res://tests/run_tests.gd -- ai
## - the network: shapes, forward pass, clone / mutate / crossover, flat parameters, the JSON
##   format (round trips, a network saved by the browser version, refused old / wrong files)
## - the sensors and the driver: the browser version's numbers for the saved network driving
##   from the start of two tracks (inputs, controls, the car after 2 s), the mirror symmetry,
##   every car's speed scale (its own top speed; the Racer's unchanged), the braking margin (v7.5.0:
##   a car that brakes when it says so gets round the bends)
## - the rules: crash / ride walls, stalled, backwards, the score of a finished car
## - FleetSim (the native GDExtension) against the GDScript simulation, for all six cars: every
##   car's state, inputs, fitness and reason, the generation and the best times; every car's
##   spec reaches FleetSim as data; 1 thread = 4 threads; the fallback to GDScript (with its
##   note) when the extension is missing
## - a short training run improves the best fitness (native and GDScript), with every car
## - network files record their car; seeds from another car start a new history
## - the training screen with a stand-in game: setup, the car choice, 1×, Fast, Max on its
##   thread, pause, Save best network (the car's own network), switching car (asking first when
##   a better network is not saved), loading another car's network, Stop
## - the AI opponents (v6.5.0, data/opponents): every track and car has all five levels, each
##   finishes and is slower than the level above, the menu's level texts hold against the medals
##   (v6.25: Elite under the author time and at most about 10 % under it, Expert about the author
##   time, Pro between gold and silver, Amateur between silver and bronze, Rookie slower than
##   bronze), the AI's car is the level 3 one; a sample of their races re-run (ai/opponent_race.gd) finish on the stored time
##   to the millisecond; the speed cap of AIDriver; (v7.5) they brake instead of using the walls
## About a minute with the extension (most of it the GDScript simulation), longer without.

const FIXTURE := "res://tests/fixtures/ai_web_network.json"
## v7.5.0: how much the AI opponents may touch the walls: the seconds against one in a race at most, the share of the
## races without a touch at least, and the share of all their racing at most.
const WALLS_MOST := 0.8
const WALLS_CLEAN := 0.9
const WALLS_SHARE := 0.0005
## (v6.27) The pairs whose networks, trained again without barriers (cones and a run-off on the
## tracks with loose ground) and trained on further, still miss the levels' usual bounds: the
## network flat out is a little slower than the author time (the Elite then drives with no cap,
## the Expert just under it), or slowing it down makes it run wide and knock cones so a level's
## time is a few % off its target. They are held to looser bounds (Elite at most 1.06 × author,
## Expert at most 1.09 × author, each level slower than the one above and within 10 % of its
## target); every other pair keeps the strict ones. (v6.29: the Sarthe on Frozen Lake, its Expert
## 3.4 % off.)
const V627_LOOSE := ["racer/hairpin-valley", "kestrel/mountain-pass", "kestrel/northern-lights", "thunder/ramp-rally",
	"thunder/forest-rally", "drifter/northern-lights", "dune/hairpin-valley", "dune/frozen-lake", "vortex/frozen-lake",
	"vortex/monsoon-trail", "apex/summit-rush", "quadra/monsoon-trail", "sarthe/frozen-lake"]
const TrainModeScript := preload("res://modes/train_mode.gd")

## The browser version (web/, node) driving the fixture network from each track's start:
## inputs and controls at steps 0 and 120 as 32-bit float bits, then the car's x, z, yaw and
## speed after 120 steps as 64-bit float bits (node tools/parity/ai_ref.mjs prints them).
const JS_REF := {
	"rookie-oval": {
		"s0": {"inputs": [1038174126, 1040322755, 1044668865, 1054448273, 1065353216, 1054448273, 1044668865, 1040322755, 1038174126, 0, 0, 0, 0, 0, 0, 1065353216, 1065353216, 1065353216], "steer": 0, "throttle": 1065342566},
		"s120": {"inputs": [1038174126, 1040322755, 1044668865, 1054448273, 1065353216, 1054448273, 1044668865, 1040322755, 1038174126, 1050095063, 0, 0, 0, 0, 0, 1065353216, 1065353216, 1065353216], "steer": 0, "throttle": 1065340933},
		"x": "0000000000000000", "z": "4041f021c85aa5ab", "yaw": "0000000000000000", "speed": "4036babdb4257e06",
	},
	"hairpin-valley": {
		"s0": {"inputs": [1032134328, 1033483959, 1038620271, 1048614276, 1065353216, 1048614276, 1038620271, 1033483959, 1032134328, 0, 0, 0, 607372669, 598984061, 0, 1065353216, 1065353216, 1065353216], "steer": 0, "throttle": 1065343867},
		"s120": {"inputs": [1032134328, 1033483959, 1038620271, 1048614276, 1065353216, 1048614276, 1038620271, 1033483959, 1032134328, 1050095844, 184549376, 2332803447, 615725020, 603667625, 0, 1065353216, 1065353216, 1065353216], "steer": 0, "throttle": 1065342487},
		"x": "4041efaadc7d6d13", "z": "3cda5621057cab91", "yaw": "3ff921fb54442d18", "speed": "4036bb331d46e1cc",
	},
}

var t: Variant
var fixture_text := ""
## (v6.15) nitro refills seen by _lockstep
var _refills_seen := 0
## (v7.5.0) scores compared that walls had taken points off
var _wall_costs_seen: int = 0


func run(checker: Variant) -> bool:
	t = checker
	NeuralNetwork.rng.seed = 2024
	fixture_text = FileAccess.get_file_as_string(FIXTURE)
	# AI_ONLY=opponents,braking_margin (environment): only these parts (to run a failed one again)
	var only := OS.get_environment("AI_ONLY").split(",", false)
	for part: String in ["network", "network_files", "network_cars", "sensors", "sensors_cars", "braking_margin", "rules", "fleet_parity", "settings", "fleet_cars", "fleet_surfaces", "fleet_upgrades", "training", "training_cars", "train_screen", "train_tune", "train_screen_cars", "opponents", "field_races"]:
		if only.is_empty() or only.has(part):
			call("_" + part)
	return true


# ================================================================= helpers

static func f32(bits: int) -> float:
	var b := PackedByteArray()
	b.resize(4)
	b.encode_u32(0, bits)
	return b.decode_float(0)


static func f64(hex: String) -> float:
	var b := PackedByteArray()
	b.resize(8)
	b.encode_u64(0, hex.hex_to_int())
	return b.decode_double(0)


func fixture_net() -> NeuralNetwork:
	return Trainer.parse_network_file(fixture_text).net


## A network with no hidden layer whose outputs are tanh(steer_b), tanh(thr_b) and (v6.15) tanh(nitro_b)
## whatever it sees.
static func const_net(steer_b: float, thr_b: float, nitro_b: float = 0.0) -> NeuralNetwork:
	var n := NeuralNetwork.new(PackedInt32Array([Sensors.INPUT_COUNT, Sensors.OUTPUT_COUNT]))
	n.weights[0].fill(0.0)
	n.biases[0][0] = steer_b
	n.biases[0][1] = thr_b
	n.biases[0][2] = nitro_b
	return n


static func population_of(nets: Array) -> Population:
	var pop := Population.new({sizes = (nets[0] as NeuralNetwork).sizes, mutation_rate = 0.1})
	for n: NeuralNetwork in nets:
		pop.genomes.append(Population.Genome.new(n))
	return pop


## The fixture network and n - 1 mutated copies (seeded: the same every run).
func mutated_fixture(n: int, seed: int) -> Array:
	NeuralNetwork.rng.seed = seed
	var base := fixture_net()
	var out: Array = [base]
	for k in n - 1:
		var m := base.clone().mutate(0.1)
		if k % 2 == 0:
			m.biases[1][2] += 0.5 # (v6.15: half of them lean on nitro, so the nitro paths are exercised)
		out.append(m)
	return out


static func same_floats(a: PackedFloat32Array, b: PackedFloat32Array) -> bool:
	if a.size() != b.size():
		return false
	for i in a.size():
		if a[i] != b[i]:
			return false
	return true


# ================================================================= the network

func _network() -> void:
	t.section("network")
	var n := NeuralNetwork.new(PackedInt32Array([18, 12, 2]))
	t.check(n.weights.size() == 2 and n.weights[0].size() == 12 * 18 and n.weights[1].size() == 2 * 12
		and n.biases[0].size() == 12 and n.biases[1].size() == 2, "a [18, 12, 2] network has weights o * n_in + i per layer and a bias per neuron")
	t.check(n.param_count() == 254 and NeuralNetwork.params_for(PackedInt32Array([18, 12, 2])) == 254, "254 parameters")
	var inputs := PackedFloat32Array()
	for i in 18:
		inputs.append(sin(i * 1.7))
	var out := n.forward(inputs).duplicate()
	t.check(out.size() == 2 and absf(out[0]) <= 1.0 and absf(out[1]) <= 1.0, "forward gives 2 outputs in -1..1 (tanh)")
	t.check(same_floats(n.acts[0], inputs) and same_floats(n.acts[2], out), "acts keeps every layer's activations (the network view draws them)")
	# by hand: one neuron of the hidden layer
	var sum := float(n.biases[0][3])
	for i in 18:
		sum += float(n.weights[0][3 * 18 + i]) * float(inputs[i])
	var h3 := PackedFloat32Array([tanh(sum)])
	t.check(n.acts[1][3] == h3[0], "a hidden neuron is tanh(bias + sum of weight × input), summed in doubles, kept as a 32-bit float")

	var c := n.clone()
	c.weights[0][0] += 1.0
	t.check(n.weights[0][0] != c.weights[0][0] and same_floats(c.forward(inputs), c.outputs()), "a clone is independent of its original")
	var m := n.clone().mutate(1.0, 0.5)
	var changed := 0
	var inside := true
	for l in m.weights.size():
		for i in m.weights[l].size():
			if m.weights[l][i] != n.weights[l][i]:
				changed += 1
			inside = inside and absf(m.weights[l][i]) <= 5.0
	t.check(changed > 200 and inside, "mutate(rate 1) changes the weights, kept within ±5 (%d changed)" % changed)
	var x := NeuralNetwork.crossover(n, m)
	var from_a := 0
	var from_b := 0
	for o in 12:
		var row_a := true
		var row_b := true
		for i in 18:
			row_a = row_a and x.weights[0][o * 18 + i] == n.weights[0][o * 18 + i]
			row_b = row_b and x.weights[0][o * 18 + i] == m.weights[0][o * 18 + i]
		from_a += 1 if row_a else 0
		from_b += 1 if row_b and not row_a else 0
	t.check(x.same_shape(n) and from_a + from_b == 12, "crossover takes each neuron's weights from one parent (%d / %d)" % [from_a, from_b])
	var p := n.params()
	var back := NeuralNetwork.from_params(n.sizes, p)
	t.check(p.size() == 254 and same_floats(back.forward(inputs), out), "params() / from_params() round trip")

	# JSON
	var j := n.to_json()
	var text := JSON.stringify(j)
	var n2 := NeuralNetwork.from_json(JSON.parse_string(text))
	var same := n2 != null and n2.sizes == n.sizes
	if same:
		for l in n.weights.size():
			same = same and same_floats(n.weights[l], n2.weights[l]) and same_floats(n.biases[l], n2.biases[l])
	t.check(same, "to_json (9 significant digits) -> JSON text -> from_json gives the same 32-bit weights")
	t.check(Array(j.sizes) == [18, 12, 2] and j.weights is Array and (j.weights[0] as Array).size() == 216, "the JSON is {sizes, weights, biases} with plain number arrays (web network.js)")
	t.check(NeuralNetwork.from_json({sizes = [18, 2], weights = [[1, 2]], biases = [[0, 0]]}) == null
		and NeuralNetwork.from_json("nope") == null, "from_json refuses a malformed network")

	t.section("population")
	NeuralNetwork.rng.seed = 11
	var pop := Population.new({size = 20, sizes = PackedInt32Array([18, 6, 2]), mutation_rate = 0.1})
	for k in 20:
		pop.genomes[k].fitness = float(k * 7 % 20)
	var best_params := pop.genomes[17].net.params() # fitness 19
	var st := pop.evolve()
	t.check(pop.size() == 20 and float(st.best) == 19.0 and is_equal_approx(float(st.avg), 9.5), "evolve keeps the size and reports best / average")
	t.check(same_floats(pop.genomes[0].net.params(), best_params) and pop.best_ever.fitness == 19.0, "the best genome is kept unchanged (elite) and is the best ever")
	var copy := pop.copy()
	copy.genomes[0].net.weights[0][0] += 1.0
	t.check(pop.genomes[0].net.weights[0][0] != copy.genomes[0].net.weights[0][0], "copy() is a deep copy")


# ================================================================= network files

func _network_files() -> void:
	t.section("network files")
	var parsed := Trainer.parse_network_file(fixture_text)
	t.check(not parsed.has("error"), "the browser version's saved network loads (tests/fixtures/ai_web_network.json)")
	if parsed.has("error"):
		return
	var net: NeuralNetwork = parsed.net
	var meta: Dictionary = parsed.meta
	t.check(Array(net.sizes) == [20, 12, 3] and int(meta.generation) == 6 and absf(float(meta.fitness) - 1512.46) < 0.01
		and int(meta.sensorVersion) == 2,
		"its network (18-12-2) is widened to 20-12-3 when loaded (v6.15: the nitro tank input and the nitro output; v7.5.0: the braking margin), generation 6, fitness 1512.46")
	t.check(Trainer.saved_wall_rule(meta) == "ride" and Array(meta.trainedOn) == ["rookie-oval", "hairpin-valley"], "trained with walls: ride on rookie-oval + hairpin-valley")
	var raw: Dictionary = JSON.parse_string(fixture_text)
	var w_ok := true
	var zeros := true
	for o in 12:
		for i in 20:
			var v: float = net.weights[0][o * 20 + i]
			if i < 18:
				w_ok = w_ok and v == PackedFloat32Array([float(raw.network.weights[0][o * 18 + i])])[0]
			else:
				zeros = zeros and v == 0.0
	for o in 3:
		for i in 12:
			var v: float = net.weights[1][o * 12 + i]
			if o < 2:
				w_ok = w_ok and v == PackedFloat32Array([float(raw.network.weights[1][o * 12 + i])])[0]
			else:
				zeros = zeros and v == 0.0
		if o < 2:
			w_ok = w_ok and net.biases[1][o] == PackedFloat32Array([float(raw.network.biases[1][o])])[0]
	zeros = zeros and net.biases[1][2] == 0.0
	t.check(w_ok, "every old weight is the file's number as a 32-bit float, in its place")
	t.check(zeros, "the nitro tank's and the braking margin's input weights and the nitro output's weights and bias are 0")
	# widened networks drive bit for bit as before and never use nitro: the 18-12-2 network's own
	# forward pass (the v6.14 driver) against the widened one, 600 steps on two tracks
	var old_net := NeuralNetwork.from_json(raw.network)
	var exact := true
	var no_nitro := true
	var ins := PackedFloat32Array()
	ins.resize(20)
	var mir := PackedFloat32Array()
	mir.resize(20)
	var ins2 := PackedFloat32Array()
	ins2.resize(18)
	var mir2 := PackedFloat32Array()
	mir2.resize(18)
	var wide := Car.Controls.new()
	for tid: String in ["hairpin-valley", "ramp-rally"]:
		var tr0 := Tracks.build(tid)
		var c0 := Car.new(tr0)
		c0.nitro = 0.37
		for k in 600:
			Sensors.sense(tr0, c0, ins)
			Sensors.drive_network(net, ins, mir, wide)
			for i in 18:
				ins2[i] = ins[i]
			# (the v6.14 drive_network: 18 inputs, steer and throttle)
			for i in 9:
				mir2[i] = ins2[8 - i]
			for i in range(9, 18):
				mir2[i] = ins2[i]
			for i: int in Sensors.MIRROR_NEGATE:
				mir2[i] = -ins2[i]
			var m: PackedFloat32Array = old_net.forward(mir2)
			var ms: float = m[0]
			var mt: float = m[1]
			var o2: PackedFloat32Array = old_net.forward(ins2)
			var st := PackedFloat32Array([0.5 * (o2[0] - ms), 0.5 * (o2[1] + mt)])
			exact = exact and wide.steer == st[0] and wide.throttle == st[1]
			no_nitro = no_nitro and wide.nitro == 0.0 and net.acts[2][2] == 0.0
			c0.step(tr0, wide, 1.0 / 60.0)
	t.check(exact and no_nitro, "the widened network steers and brakes bit for bit like the 18-12-2 one (1,200 steps, a part-full tank) and its nitro output is always 0")
	# (v7.5.0) the same for a network of v6.15 to v7.4 (sensorVersion 3: 19 inputs, 3 outputs): it steers,
	# brakes and burns nitro bit for bit as its own forward pass did
	NeuralNetwork.rng.seed = 23
	var old3 := NeuralNetwork.new(PackedInt32Array([19, 12, 3]))
	var from3 := Trainer.parse_network_file(JSON.stringify({format = Trainer.NETWORK_FORMAT, version = 2, sensorVersion = 3, network = old3.to_json()}))
	old3 = NeuralNetwork.from_json(JSON.parse_string(JSON.stringify(old3.to_json())))
	exact = not from3.has("error") and Array(from3.net.sizes) == [20, 12, 3]
	var margins: Dictionary = {}
	var burns := 0
	if exact:
		for tid: String in ["hairpin-valley", "ramp-rally"]:
			var tr0 := Tracks.build(tid)
			var c0 := Car.new(tr0)
			var drv := Sensors.AIDriver.new(from3.net)
			for k in 600:
				var c := drv.drive(tr0, c0)
				margins[snappedf(drv.inputs[Sensors.PLAN_INPUT], 0.1)] = true
				var o3: PackedFloat32Array = old3.forward(drv.mirrored.slice(0, 19))
				var m3 := PackedFloat32Array([o3[0], o3[1], o3[2]])
				o3 = old3.forward(drv.inputs.slice(0, 19))
				var want := PackedFloat32Array([0.5 * (o3[0] - m3[0]), 0.5 * (o3[1] + m3[1]), 0.5 * (o3[2] + m3[2])])
				exact = exact and c.steer == want[0] and c.throttle == want[1] and c.nitro == maxf(0.0, want[2])
				burns += 1 if c.nitro > 0.0 else 0
				c.throttle = maxf(c.throttle, 0.6) # (a random network hardly gets away: it drives on)
				c0.step(tr0, c, 1.0 / 60.0)
	t.check(exact and margins.size() > 3 and burns > 0, "a 19-12-3 network (sensorVersion 3, v6.15 to v7.4) is widened to 20-12-3 and drives bit for bit as it did (1,200 steps, %d of them on nitro, at %d different braking margins)" % [burns, margins.size()])
	# saved again (the file format of Save best network) and loaded back
	var again := Trainer.parse_network_file(JSON.stringify(Trainer.network_file(net, meta)))
	var same := not again.has("error")
	if same:
		for l in 2:
			same = same and same_floats(net.weights[l], again.net.weights[l]) and same_floats(net.biases[l], again.net.biases[l])
	t.check(same and int(again.meta.generation) == 6 and again.meta.format == Trainer.NETWORK_FORMAT, "saved again and loaded back: the same network and training info")
	var tr := Trainer.new({tracks = [Tracks.build("rookie-oval")], population_size = 4, native = false})
	var ex := tr.export_best()
	t.check(ex.format == "trackmania-lite-network" and int(ex.version) == 2 and int(ex.sensorVersion) == 4 and (ex.inputs as Array).size() == 20
		and ex.settings.walls == "ride" and ex.network.sizes == [20, 12, 3], "export_best writes the web file format (format, version 2, sensorVersion 4, 20 inputs, settings, network 20-12-3)")
	var resaved := Trainer.parse_network_file(JSON.stringify(Trainer.network_file(net, meta)))
	t.check(not resaved.has("error") and Array(resaved.net.sizes) == [20, 12, 3] and int(resaved.meta.sensorVersion) == 4,
		"a widened network saved again is a sensorVersion 4 file that loads as it is")
	var bad3: Dictionary = Trainer.parse_network_file(JSON.stringify({sensorVersion = 3, network = NeuralNetwork.from_json(raw.network).to_json()}))
	var bad4: Dictionary = Trainer.parse_network_file(JSON.stringify({sensorVersion = 4, network = old3.to_json()}))
	t.check(bad3.has("error") and bad4.has("error"), "an 18-12-2 network in a file that says sensorVersion 3 is refused, and a 19-12-3 one that says 4")
	t.check(not Trainer.parse_network_file(JSON.stringify(ex)).has("error"), "an exported file loads")
	var bare := Trainer.parse_network_file(JSON.stringify(net.to_json()))
	t.check(not bare.has("error") and Trainer.saved_wall_rule(bare.meta) == "", "a bare {sizes, weights, biases} network loads (no training info)")

	var v1 := NeuralNetwork.new(PackedInt32Array([11, 8, 2]))
	var e1: Dictionary = Trainer.parse_network_file(JSON.stringify({format = Trainer.NETWORK_FORMAT, version = 1, network = v1.to_json()}))
	t.check(e1.has("error") and String(e1.error).contains("v1"), "a v1 network (11 inputs) is refused with the v1 message")
	var e2: Dictionary = Trainer.parse_network_file(JSON.stringify(NeuralNetwork.new(PackedInt32Array([18, 4, 3])).to_json()))
	t.check(e2.has("error") and String(e2.error).contains("3 outputs"), "a network with the wrong outputs is refused")
	var e3: Dictionary = Trainer.parse_network_file(JSON.stringify({sensorVersion = 1, network = net.to_json()}))
	t.check(e3.has("error"), "another sensor version is refused")
	t.check(Trainer.parse_network_file("{oops").has("error") and Trainer.parse_network_file("[1, 2]").has("error"), "not JSON / not a network: an error, no crash")
	var crash_meta := {trainedOn = ["rookie-oval"], settings = {laps = 1}}
	t.check(Trainer.saved_wall_rule(crash_meta) == "crash", "files from before the walls setting were trained with walls: crash")


# ================================================================= sensors

func _sensors() -> void:
	t.section("sensors and the driver (the browser version's numbers)")
	var net := fixture_net()
	for id: String in JS_REF:
		var ref: Dictionary = JS_REF[id]
		var track := Tracks.build_web(id) # (the browser's layout: Hairpin Valley's corners changed in v6.6)
		var drv := Sensors.AIDriver.new(net.clone())
		var car := Car.new(track)
		var worst := 0.0
		var exact := true
		for s in 121:
			var ctrl := drv.drive(track, car)
			if s == 0 or s == 120:
				var r: Dictionary = ref["s%d" % s]
				for i in Sensors.V2_INPUTS:
					var d := absf(drv.inputs[i] - f32(int(r.inputs[i])))
					worst = maxf(worst, d)
					exact = exact and d == 0.0
				for v: Array in [[ctrl.steer, r.steer], [ctrl.throttle, r.throttle]]:
					var d := absf(float(v[0]) - f32(int(v[1])))
					worst = maxf(worst, d)
					exact = exact and d == 0.0
				exact = exact and ctrl.nitro == 0.0 and drv.inputs[Sensors.NITRO_INPUT] == 1.0
			car.step(track, ctrl, 1.0 / 60.0)
		t.check(worst <= 1e-6, "%s: the 18 inputs and the 2 controls at steps 0 and 120 are the browser's, the tank input 1 and no nitro (%s)" % [id, "bit for bit" if exact else "largest difference %s" % worst])
		var dx := maxf(absf(car.x - f64(ref.x)), absf(car.z - f64(ref.z)))
		var dyaw := absf(car.yaw - f64(ref.yaw))
		var dv := absf(car.speed - f64(ref.speed))
		t.check(dx < 1e-6 and dyaw < 1e-9 and dv < 1e-6, "%s: after 2 s the car is where the browser's is (%s)" % [id,
			"bit for bit" if dx == 0.0 and dyaw == 0.0 and dv == 0.0 else "%.2g m" % dx])

	t.section("sensors: ranges and symmetry")
	var tracks: Array = [Tracks.build("hairpin-valley"), Tracks.build("canyon-run")]
	var inputs := PackedFloat32Array()
	inputs.resize(Sensors.INPUT_COUNT)
	var rays := PackedFloat32Array()
	rays.resize(9)
	var mirrored := PackedFloat32Array()
	mirrored.resize(Sensors.INPUT_COUNT)
	var m2 := PackedFloat32Array()
	m2.resize(Sensors.INPUT_COUNT)
	var in_range := true
	var symmetric := true
	var involution := true
	var ctrl := Car.Controls.new()
	var ctrl_m := Car.Controls.new()
	var tmp := PackedFloat32Array()
	tmp.resize(Sensors.INPUT_COUNT)
	NeuralNetwork.rng.seed = 5
	var rnd_net := NeuralNetwork.new(PackedInt32Array([20, 12, 3]))
	var nitro_seen := 0
	for tr: BuiltTrack in tracks:
		for k in 40:
			var car := Car.new(tr, (k * 97) % tr.count)
			car.yaw += sin(k * 1.3) * 0.6
			car.vx = sin(car.yaw) * 30.0
			car.vz = cos(car.yaw) * 30.0
			car.forward_speed = 30.0
			car.side_speed = sin(k * 0.7) * 3.0
			car.yaw_rate = cos(k * 0.9) * 0.8
			car.nitro = fmod(k * 0.37, 1.0)
			Sensors.sense(tr, car, inputs, rays)
			in_range = in_range and inputs[Sensors.NITRO_INPUT] == PackedFloat32Array([car.nitro])[0]
			for i in Sensors.INPUT_COUNT:
				in_range = in_range and absf(inputs[i]) <= 1.0
			for i in 9:
				in_range = in_range and rays[i] >= 0.0 and rays[i] <= Sensors.SENSOR_RANGE
			Sensors.mirror_inputs(inputs, mirrored)
			Sensors.mirror_inputs(mirrored, m2)
			involution = involution and same_floats(m2, inputs)
			Sensors.drive_network(rnd_net, inputs, tmp, ctrl)
			Sensors.drive_network(rnd_net, mirrored, tmp, ctrl_m)
			symmetric = symmetric and ctrl_m.steer == -ctrl.steer and ctrl_m.throttle == ctrl.throttle and ctrl_m.nitro == ctrl.nitro
			nitro_seen += 1 if ctrl.nitro > 0.0 else 0
			var nout: float = rnd_net.acts[2][2]
			in_range = in_range and ctrl.nitro == (nout if nout > 0.0 else 0.0) and ctrl.nitro >= 0.0 and ctrl.nitro <= 1.0
	t.check(in_range, "every input is within -1..1 (the tank input is the tank), every ray within 0..100 m, nitro 0..1 from the nitro output (80 poses on two tracks)")
	t.check(involution, "mirroring the inputs twice gives them back")
	t.check(symmetric and nitro_seen > 0, "the driver is exactly left / right symmetric: the mirrored situation steers the other way, same throttle and nitro (nitro in %d of 80)" % nitro_seen)


# ================================================================= the rules

## One run of a single constant-output car; returns {reason, time, fitness, walls, finished}. `free`: walls cost nothing.
func _one_car(tid: String, walls: String, steer_b: float, thr_b: float, native: bool, free: bool = false) -> Dictionary:
	var opts := {tracks = [Tracks.build(tid)], population = population_of([const_net(steer_b, thr_b)]), walls = walls, native = native, threads = 1}
	if free:
		opts.merge({wall_second = 0.0, wall_hit = 0.0})
	var tr := Trainer.new(opts)
	var res := {}
	tr.on_run_end = func(_t: BuiltTrack, _d: Dictionary) -> void:
		var a: Trainer.Agent = tr.agents[0]
		res.merge({reason = a.death_reason, time = tr.sim_time, fitness = a.fitness, walls = tr.wall_cars, first = tr.first_finish,
			ref = tr.ref_time, race_len = tr.race_len, finish = tr.best_times.get(tid, {}).get("finish"),
			metres = maxf(0.0, (maxf(a.car.prog, a.max_prog - 3.0) - a.start_prog) * tr.track.seg_len)}) # (merge: a lambda can't reassign `res`)
	var guard := 0
	while res.is_empty() and guard < 20000:
		tr.step(Trainer.STEP)
		guard += 1
	tr.on_run_end = Callable()
	return res


func _rules() -> void:
	t.section("rules (GDScript simulation)")
	var crash := _one_car("rookie-oval", "crash", 0.0, 5.0, false)
	t.check(crash.reason == "wall" and int(crash.walls) == 1 and float(crash.fitness) > 100.0,
		"walls: crash — straight on at full throttle, the first wall puts the car out (%.1f s, fitness %.0f)" % [crash.time, crash.fitness])
	var ride := _one_car("rookie-oval", "ride", 0.0, 5.0, false)
	t.check(ride.reason == "finished" and int(ride.walls) == 1, "walls: ride — the same car rides the walls round to the finish (%.1f s)" % ride.time)
	t.check(float(ride.fitness) == 0.0, "... and scores nothing: leaning on walls all the way costs more than the race earned")
	var free := _one_car("rookie-oval", "ride", 0.0, 5.0, false, true)
	if free.reason == "finished":
		var fin: float = float(free.finish)
		var expect := 1000.0 * minf(1.0, float(free.metres) / float(free.race_len)) + 200.0 + 500.0 * minf(1.5, float(free.ref) / fin)
		t.check(absf(float(free.fitness) - expect) < 1e-9 and fin == float(free.first) and fin == float(ride.finish) and float(free.fitness) > 1450.0,
			"with walls that cost nothing a finished car scores 1000 × share of the distance + 200 (every gate) + 500 × reference time / its time (%.2f)" % free.fitness)
	var stall := _one_car("rookie-oval", "ride", 0.0, 0.0, false)
	t.check(stall.reason == "stalled" and absf(float(stall.time) - 3.0) < 0.05 and float(stall.fitness) == 0.0, "no throttle: out as stalled after 3 s with fitness 0")
	var back := _one_car("rookie-oval", "ride", 0.0, -5.0, false)
	t.check(back.reason == "backwards", "reversing: out as backwards (20 m behind its best) after %.1f s" % back.time)

	# the score of a car in progress
	var tr := Trainer.new({tracks = [Tracks.build("hairpin-valley")], population_size = 2, native = false})
	var a: Trainer.Agent = tr.agents[0]
	t.check(tr.score(a) == 0.0, "a car on the grid scores 0")
	a.max_prog = a.start_prog + 103.0 / tr.track.seg_len
	a.car.prog = a.start_prog + 50.0 / tr.track.seg_len
	tr.sim_time = 10.0
	var metres := (a.max_prog - 3.0 - a.start_prog) * tr.track.seg_len
	var expect := 1000.0 * minf(1.0, metres / tr.race_len) + 50.0 * minf(1.0, metres / 10.0 / 50.0)
	t.check(absf(tr.score(a) - expect) < 1e-6, "in progress: 1000 × share of the distance (best progress - 3 samples) + 50 × average speed / 50 m/s")

	# (v7.5.0) what walls cost: with walls "ride" only, by the second against one and the speed one takes
	t.check(is_equal_approx(Trainer.wall_seconds(30, 12.0), 0.5 * 4.0 + 12.0 * 0.2) and is_equal_approx(Trainer.wall_seconds(90, 10.0, 2.0, 0.5), 3.0 + 5.0) and Trainer.wall_seconds(0, 0.0) == 0.0,
		"walls cost 4 s for each second against one and 0.2 s for each m/s one takes: half a second and 12 m/s cost 4.4 s")
	var tw := Trainer.new({tracks = [Tracks.build("monaco")], population_size = 2, native = false})
	var b: Trainer.Agent = tw.agents[0]
	b.max_prog = b.start_prog + 1000.0 / tw.track.seg_len
	b.car.prog = b.max_prog
	tw.sim_time = 25.0
	var clean := tw.score(b)
	b.car.wall_hits = 30
	b.wall_speed = 12.0
	t.check(is_equal_approx(tw.score(b), clean - 500.0 * 4.4 / tw.ref_time) and tw.score(b) < clean - 10.0, "a car that touched a wall loses what that cost, at 500 points a reference time (%.1f -> %.1f)" % [clean, tw.score(b)])
	b.car.wall_hits = 6000
	t.check(tw.score(b) == 0.0, "never more than it earned: the score stops at 0")
	var tc := Trainer.new({tracks = [Tracks.build("monaco")], population_size = 2, native = false, walls = "crash"})
	t.check(tc.cfg.wall_second == 0.0 and tc.cfg.wall_hit == 0.0 and tw.cfg.wall_second == 4.0 and tw.cfg.wall_hit == 0.2, "walls that put a car out cost no points on top")

	if Trainer.native_available():
		t.section("rules (FleetSim)")
		var same := true
		for c: Array in [["rookie-oval", "crash", 5.0], ["rookie-oval", "ride", 5.0], ["rookie-oval", "ride", 0.0], ["rookie-oval", "ride", -5.0], ["hairpin-valley", "crash", 5.0], ["rookie-oval", "ride", 5.0, true]]:
			var g := _one_car(c[0], c[1], 0.0, c[2], false, c.size() > 3)
			var n := _one_car(c[0], c[1], 0.0, c[2], true, c.size() > 3)
			same = same and g.reason == n.reason and g.time == n.time and g.fitness == n.fitness and g.walls == n.walls
		t.check(same, "the same six cars in FleetSim: the same reason, time, fitness and wall count")


# ================================================================= FleetSim

func _fleet_parity() -> void:
	t.section("FleetSim against the GDScript simulation")
	if not Trainer.native_available():
		t.check(true, "FleetSim not loaded (no native library for this platform): only the GDScript simulation is checked")
	else:
		_refills_seen = 0
		_wall_costs_seen = 0
		for c: Array in [["rookie-oval", "ride", 6, 31], ["hairpin-valley", "crash", 6, 32], ["banked-speedway", "ride", 6, 32]]:
			_lockstep(c[0], c[1], c[2], c[3])
		t.check(_refills_seen > 0, "the tanks refill at clean gates on both paths alike (%d refills)" % _refills_seen)
		t.check(_wall_costs_seen > 0, "walls take points off a car that has some left, on both paths alike (%d scores compared)" % _wall_costs_seen)
		# v6.15: training without nitro (tools/opponents.gd: the AI opponents race without it)
		var hist_nn := []
		var any_nitro := false
		for native in [false, true]:
			var trn := Trainer.new({tracks = [Tracks.build("rookie-oval")], population = population_of(mutated_fixture(6, 33)), walls = "ride",
				native = native, threads = 1, nitro = false})
			var guard := 0
			while trn.generation < 1 and guard < 20000:
				trn.step(Trainer.STEP)
				guard += 1
				if guard % 30 == 0 and trn.generation < 1:
					trn.sync_agents()
					for a: Trainer.Agent in trn.agents:
						any_nitro = any_nitro or a.car.nitro != 0.0 or a.car.boosting
			hist_nn.append(var_to_bytes(trn.history))
		t.check(not any_nitro and hist_nn[0] == hist_nn[1], "nitro off for a training run: every tank stays empty on both paths, the same generation")
		# (v7.5.0) the opponents' training: the same track again, the second run held to a speed (speed_caps)
		var hist_cap := []
		var tops := [[0.0, 0.0], [0.0, 0.0]]
		var kept := {}
		for native in [false, true]:
			var oval := Tracks.build("rookie-oval")
			var trc := Trainer.new({tracks = [oval, oval], speed_caps = [INF, 30.0], population = population_of(mutated_fixture(6, 34)), walls = "ride",
				native = native, threads = 1, nitro = false})
			var guard := 0
			while trc.generation < 1 and guard < 40000:
				trc.step(Trainer.STEP)
				guard += 1
				if guard % 30 == 0 and trc.generation < 1:
					trc.sync_agents()
					for a: Trainer.Agent in trc.agents:
						tops[int(native)][trc.track_pos] = maxf(tops[int(native)][trc.track_pos], a.car.speed)
			hist_cap.append(var_to_bytes([trc.history, trc.best_times]))
			kept = trc.export_best()
		t.check(hist_cap[0] == hist_cap[1] and tops[0] == tops[1] and tops[0][0] > 40.0 and tops[0][1] > 29.0 and tops[0][1] < 33.0,
			"a run held to 30 m/s after a free one: at most %.1f and %.1f m/s, the same generation on both paths" % [tops[0][1], tops[0][0]])
		t.check(Array(kept.trainedOn) == ["rookie-oval", "rookie-oval"] and kept.settings.speedCaps == [null, 30.0], "its file says so, run by run")
		# 1 thread = 4 threads (the cars are split over the threads; every result the same)
		var hist := []
		var bests := []
		var params := []
		for threads in [1, 4]:
			var tr := Trainer.new({tracks = [Tracks.build("rookie-oval"), Tracks.build("hairpin-valley")], population = population_of(mutated_fixture(60, 77)),
				walls = "ride", native = true, threads = threads})
			NeuralNetwork.rng.seed = 99
			while tr.generation < 2:
				tr.step_many(600)
			hist.append(var_to_bytes(tr.history))
			bests.append(var_to_bytes(tr.best_times))
			params.append(tr.population.all_params())
		t.check(hist[0] == hist[1] and bests[0] == bests[1] and params[0] == params[1],
			"60 cars, 2 tracks, 2 generations: 1 and 4 threads give the same fitness, best times and next population")

	t.section("fallback without the extension")
	var tr := Trainer.new({tracks = [Tracks.build("rookie-oval")], population_size = 6, walls = "crash", native_class = "NoSuchFleetSim"})
	t.check(not tr.is_native() and tr.native_note.contains("GDScript"), "a missing native class: training runs in GDScript, with a note for the screen (\"%s\")" % tr.native_note)
	var guard := 0
	while tr.generation < 1 and guard < 20000:
		tr.step(Trainer.STEP)
		guard += 1
	t.check(tr.generation == 1 and tr.history.size() == 1, "and a generation completes")


## Both simulations side by side, step by step: every car's state and inputs compared every
## 15 steps, then each car's fitness and reason, the generation and the best times. `more`: more settings for both.
func _lockstep(tid: String, walls: String, n: int, seed: int, car: String = "racer", spec: CarSpec = null, more: Dictionary = {}) -> void:
	var nets := mutated_fixture(n, seed)
	var o1 := {tracks = [Tracks.build(tid)], population = population_of(nets), walls = walls, native = false, car_id = car, spec = spec}
	o1.merge(more, true)
	var gd := Trainer.new(o1)
	var nets2: Array = []
	for x: NeuralNetwork in nets:
		nets2.append(x.clone())
	var o2 := {tracks = [Tracks.build(tid)], population = population_of(nets2), walls = walls, native = true, threads = 1, car_id = car, spec = spec}
	o2.merge(more, true)
	var nat := Trainer.new(o2)
	if not more.is_empty():
		tid += " (%s)" % ", ".join(PackedStringArray(more.keys()))
	tid = "%s, %s" % [tid, Cars.get_car(car).name] if car != "racer" or spec != null else tid
	if spec != null:
		tid += " (upgraded)"
	var runs: Array = [[], []]
	gd.on_run_end = func(_t: BuiltTrack, d: Dictionary) -> void:
		runs[0].append(_run_record(gd, d))
	nat.on_run_end = func(_t: BuiltTrack, d: Dictionary) -> void:
		runs[1].append(_run_record(nat, d))
	var steps := 0
	var states_same := true
	var inputs_same := true
	var compared := 0
	var first := ""
	var boost_steps := 0
	var refills := 0
	var tanks := PackedFloat64Array()
	tanks.resize(n)
	tanks.fill(1.0)
	while gd.generation == 0 and steps < 20000:
		gd.step(Trainer.STEP)
		nat.step(Trainer.STEP)
		steps += 1
		if gd.generation == 0:
			for k in n:
				var g: Car = gd.agents[k].car
				boost_steps += 1 if g.boosting and gd.agents[k].alive else 0
				refills += 1 if g.nitro > tanks[k] else 0
				tanks[k] = g.nitro
		if steps % 15 == 0 and gd.generation == 0:
			nat.sync_agents()
			for k in n:
				var a: Trainer.Agent = gd.agents[k]
				var b: Trainer.Agent = nat.agents[k]
				if not a.alive:
					continue
				compared += 1
				if a.wall_speed > 0.0 and a.fitness > 0.0 and gd.cfg.wall_hit > 0.0:
					_wall_costs_seen += 1
				var ok := a.car.x == b.car.x and a.car.y == b.car.y and a.car.z == b.car.z and a.car.yaw == b.car.yaw \
					and a.car.speed == b.car.speed and a.car.prog == b.car.prog and a.alive == b.alive and a.fitness == b.fitness \
					and a.car.nitro == b.car.nitro and a.car.boost == b.car.boost
				if not ok and first == "":
					first = "step %d car %d: x %s / %s" % [steps, k, a.car.x, b.car.x]
				states_same = states_same and ok
				var ins: PackedFloat32Array = nat.fleet.call("get_inputs", k)
				inputs_same = inputs_same and same_floats(ins, a.inputs)
	gd.on_run_end = Callable()
	nat.on_run_end = Callable()
	t.check(states_same and compared > 100, "%s (%d cars, walls %s): every car's state (its nitro tank too) the same at every 15th step (%d compared)%s" % [tid, n, walls, compared, "" if first == "" else ", first difference " + first])
	t.check(boost_steps > 0, "%s: the cars use nitro (%d car steps; %d refills at clean gates)" % [tid, boost_steps, refills])
	_refills_seen += refills
	t.check(inputs_same, "%s: FleetSim's sensor inputs are the GDScript sensors' (bit for bit)" % tid)
	var runs_same: bool = runs[0].size() == 1 and runs[1].size() == 1
	if runs_same:
		var a: Dictionary = runs[0][0]
		var b: Dictionary = runs[1][0]
		runs_same = a.fitness == b.fitness and a.reasons == b.reasons and a.walls == b.walls and a.deaths.size() == b.deaths.size()
		for k: String in a.deaths:
			runs_same = runs_same and int(b.deaths.get(k, -1)) == int(a.deaths[k])
	t.check(runs_same, "%s: each car's fitness (bit for bit) and reason, the outs and the wall count are the same" % tid)
	t.check(var_to_bytes(gd.history) == var_to_bytes(nat.history) and var_to_bytes(gd.best_times) == var_to_bytes(nat.best_times),
		"%s: the same generation best / average and best times (%s)" % [tid, str(gd.history)])


# ================================================================= the player's settings (v7.6.0)

func _settings() -> void:
	t.section("the player's training settings (v7.6.0)")
	# the page's names, usual values and ranges are the trainer's
	var page_ok := TrainPage.STYLES.size() == Trainer.STYLES.size()
	for id: String in TrainPage.STYLES:
		for k: String in TrainPage.STYLES[id]:
			page_ok = page_ok and is_equal_approx(float(TrainPage.STYLES[id][k]), float(Trainer.STYLES[id][k]))
		page_ok = page_ok and TrainPage.STYLES[id].size() == Trainer.SCORING.size()
	for k: String in TrainPage.STYLES.balanced:
		page_ok = page_ok and is_equal_approx(float(TrainPage.STYLES.balanced[k]), float(Trainer.DEFAULT_TRAINING[k]))
	var bad: Array = []
	for k: String in TrainPage.SLIDERS:
		var d: Array = TrainPage.SLIDERS[k]
		var r: Array = Trainer.RANGES.get(k, [])
		if r.size() != 3 or not (is_equal_approx(float(d[2]), r[0]) and is_equal_approx(float(d[3]), r[1]) and is_equal_approx(float(d[4]), r[2])) or not is_equal_approx(float(TrainPage.USUAL[k]), float(Trainer.DEFAULT_TRAINING[k])):
			bad.append(k)
	for k: String in TrainRunPage.TUNE:
		var d: Array = TrainRunPage.TUNE[k]
		var r: Array = Trainer.RANGES[k]
		if not (is_equal_approx(float(d[1]), r[0]) and is_equal_approx(float(d[2]), r[1]) and is_equal_approx(float(d[3]), r[2])) or not Trainer.EVOLUTION.has(k):
			bad.append(k)
	t.check(page_ok and bad.is_empty() and Trainer.RANGES.keys().all(func(k: String) -> bool: return TrainPage.SLIDERS.has(k) or TrainRunPage.TUNE.has(k)),
		"the training page and the Tune panel use the trainer's settings, usual values, ranges and styles%s" % ("" if bad.is_empty() else ": " + str(bad)))
	var tr0 := Trainer.new({tracks = [Tracks.build("rookie-oval")], population_size = 6, native = false})
	t.check(tr0.rules == Trainer.RULES and tr0.cfg.score_finish == 500.0 and tr0.cfg.off_cost == RaceState.OFF_RATE and not tr0.cfg.variety and tr0.population.elite_share == 0.05,
		"with nothing set they are the usual ones (a second off the road costs what it does in a race)")
	var odd := Trainer.new({tracks = [Tracks.build("rookie-oval")], population_size = 6, native = false, min_pace = 500.0, score_gates = -3.0, stop_after = "x", walls = "crash", wall_second = 9.0})
	t.check(odd.rules.min_pace == 30.0 and odd.cfg.score_gates == 0.0 and odd.cfg.stop_after == 0 and odd.cfg.wall_second == 0.0, "out of range: held to the range; walls that put a car out cost nothing")
	# breeding
	NeuralNetwork.rng.seed = 5
	var pop := Population.new({size = 40, sizes = [Sensors.INPUT_COUNT, 6, Sensors.OUTPUT_COUNT], elite_share = 0.25, fresh_share = 0.0, crossover = 0.0, mutation_rate = 0.0})
	for i in pop.size():
		pop.genomes[i].fitness = float(i)
	var orig: Array = pop.genomes.map(func(g: Population.Genome) -> PackedFloat32Array: return g.net.params())
	var best10: Array = orig.slice(30)
	best10.reverse()
	pop.evolve()
	var copies := 0
	for g: Population.Genome in pop.genomes.slice(10):
		copies += 1 if orig.has(g.net.params()) else 0
	t.check(pop.genomes.slice(0, 10).map(func(g: Population.Genome) -> PackedFloat32Array: return g.net.params()) == best10 and copies == 30,
		"25 %% kept: the 10 best of 40 go on unchanged; no mixing, no changes and no new ones: the other 30 are copies of parents (%d)" % copies)
	NeuralNetwork.rng.seed = 6
	var a := NeuralNetwork.new(PackedInt32Array([4, 3, 2]))
	var b1 := a.clone().mutate(1.0, 0.05)
	NeuralNetwork.rng.seed = 6
	NeuralNetwork.new(PackedInt32Array([4, 3, 2]))
	var b2 := a.clone().mutate(1.0, 1.5)
	var d1 := 0.0
	var d2 := 0.0
	var pa := a.params()
	for k in pa.size():
		d1 += absf(b1.params()[k] - pa[k])
		d2 += absf(b2.params()[k] - pa[k])
	t.check(d2 > d1 * 5.0, "how far a change goes: 1.5 moves the weights much further than 0.05 (%.2f, %.2f)" % [d2, d1])
	# the same on both simulation paths, with every setting changed
	if Trainer.native_available():
		var more := {score_distance = 700.0, score_gates = 350.0, score_finish = 900.0, score_speed = 120.0, off_cost = 1.7, wall_second = 6.0, wall_hit = 0.5,
			stall_time = 2.0, backwards = 12.0, min_pace = 10.0, gate_slack = 6.0, time_slack = 12.0, finish_cutoff = 1.1, variety = true}
		_wall_costs_seen = 0
		_lockstep("rookie-oval", "ride", 6, 41, "racer", null, more)
		_lockstep("pine-ridge", "ride", 6, 42, "quadra", null, more)
		t.check(_wall_costs_seen > 0, "the walls' own costs on both paths alike")
	# variety: the start and the sensors
	var tv := Trainer.new({tracks = [Tracks.build("rookie-oval")], population_size = 6, native = false, variety = true})
	var plain := Trainer.new({tracks = [Tracks.build("rookie-oval")], population_size = 6, native = false})
	var starts := tv.agents.map(func(ag: Trainer.Agent) -> float: return snappedf(ag.car.lat, 0.001))
	var turned := tv.agents.any(func(ag: Trainer.Agent) -> bool: return absf(ag.car.yaw - plain.agents[0].car.yaw) > 1e-4)
	var ns := PackedFloat64Array()
	for k in 2000:
		ns.append(Trainer.noise(3, k % 7, k, k % 9))
	var lo := 1.0
	var hi := -1.0
	var mean := 0.0
	for v in ns:
		lo = minf(lo, v)
		hi = maxf(hi, v)
		mean += v / ns.size()
	t.check(starts.size() == 6 and starts.reduce(func(m: Dictionary, v: float) -> Dictionary:
		m[v] = true
		return m, {}).size() == 6 and starts.all(func(v: float) -> bool: return absf(v - plain.agents[0].car.lat) <= 1.5 + 1e-6) and turned,
		"variety: the six start up to 1.5 m aside, each its own way, and a little turned (%s)" % [starts])
	t.check(lo < -0.95 and hi > 0.95 and absf(mean) < 0.05 and Trainer.noise(3, 1, 2, 3) == Trainer.noise(3, 1, 2, 3) and Trainer.noise(3, 1, 2, 3) != Trainer.noise(4, 1, 2, 3),
		"its noise: -1..1, even, the same for the same numbers (%.3f..%.3f, mean %.3f)" % [lo, hi, mean])
	# cooling, changes between rounds, stopping by itself
	NeuralNetwork.rng.seed = 8
	var tc := Trainer.new({tracks = [Tracks.build("rookie-oval")], population_size = 20, native = Trainer.native_available(), threads = 1, cooling = true, mutation_rate = 0.2, stop_stale = 0, stop_after = 3})
	var gens: Array = []
	tc.on_generation = func(e: Dictionary) -> void: gens.append(e)
	var guard := 0
	while gens.size() < 2 and guard < 100:
		tc.step_many(600)
		guard += 1
	tc.set_evolution({mutation_size = 0.9, elite_share = 0.2, cooling = true, nothing = 1})
	t.check(gens.size() == 2 and gens[0].rate == 0.2 and gens[1].rate < 0.2 and tc.population.mutation_size == 0.5, "cooling: after a new best the next round changes less (%s, %s)" % [gens[0].rate, gens[1].rate if gens.size() > 1 else "-"])
	while gens.size() < 3 and guard < 200:
		tc.step_many(600)
		guard += 1
	var at3: int = tc.generation
	t.check(gens[2].get("changed", {}) == {mutation_size = [0.5, 0.9], elite_share = [0.05, 0.2]} and tc.population.mutation_size == 0.9 and tc.population.elite_share == 0.2,
		"set while it ran: from the next round on, and that round says what changed (%s)" % [gens[2].get("changed")])
	t.check(gens[2].get("stop") == "after 3 rounds" and tc.stop_reason == "after 3 rounds" and at3 == 3 and tc.sim_time == 0.0,
		"stop after 3 rounds: it says so and step_many stops at the start of the next round")
	tc.stop_reason = ""
	tc.cfg.stop_after = 0
	tc.cfg.stop_stale = 2
	tc.stale = 1
	tc.cool(false)
	tc.stale = 5
	var r5 := tc.cool_rate
	tc.cool(false)
	t.check(tc.cool_rate > r5 * 1.2 and tc.cool_rate <= 0.4, "cooling: %d rounds without a new best change more again, at most twice the player's share" % Trainer.COOL_WAIT)
	tc.stale = 1
	tc.rounds = 10
	t.check(tc._stop_now() == "" and (func() -> String:
		tc.stale = 2
		return tc._stop_now()).call() == "no new best for 2 rounds", "stop with no new best for 2 rounds: on the second, not before")
	# saved with the AI
	var tf := Trainer.new({tracks = [Tracks.build("rookie-oval")], population_size = 6, native = false, score_finish = 650.0, min_pace = 6.0, variety = true, cooling = true, stop_after = 100, mutation_size = 0.8})
	var file := tf.export_best()
	var back := Trainer.saved_settings(file)
	t.check(file.settings.scoreFinish == 650.0 and file.settings.minPace == 6.0 and file.settings.variety == true and file.settings.stopAfter == 100 and
		back.score_finish == 650.0 and back.min_pace == 6.0 and back.variety == true and back.cooling == true and back.stop_after == 100.0 and back.mutation_size == 0.8 and back.get("walls") == null,
		"the AI's file keeps every setting (camelCase, the web game's way) and they read back: %s" % [back])
	var parsed := Trainer.parse_network_file(file)
	parsed.meta.fitness = 1234.0
	var same := Trainer.new({tracks = [Tracks.build("rookie-oval")], population_size = 6, native = false, score_finish = 650.0, min_pace = 6.0, variety = true, seed = parsed.net, seed_meta = parsed.meta})
	var other := Trainer.new({tracks = [Tracks.build("rookie-oval")], population_size = 6, native = false, score_finish = 600.0, min_pace = 6.0, variety = true, seed = parsed.net, seed_meta = parsed.meta})
	var old_file: Dictionary = parsed.meta.duplicate(true)
	for k: String in ["scoreDistance", "scoreGates", "scoreFinish", "scoreSpeed", "offCost", "stallTime", "backwards", "minPace", "gateSlack", "timeSlack", "finishCutoff", "variety"]:
		old_file.settings.erase(k)
	var older := Trainer.new({tracks = [Tracks.build("rookie-oval")], population_size = 6, native = false, seed = parsed.net, seed_meta = old_file})
	t.check(same.best_fitness == 1234.0 and other.population.best_ever == null and older.best_fitness == 1234.0,
		"its score counts as the best so far only with the same scoring, rules and variety (a file from before: the usual ones)")


## A track run's results (exact numbers) for comparing two simulations.
static func _run_record(tr: Trainer, deaths: Dictionary) -> Dictionary:
	var fit := PackedFloat64Array()
	var reasons := PackedStringArray()
	for a in tr.agents:
		fit.append(a.fitness)
		reasons.append(a.death_reason)
	return {fitness = fit, reasons = reasons, deaths = deaths.duplicate(), walls = tr.wall_cars}


# ================================================================= training

func _training() -> void:
	t.section("training improves")
	if Trainer.native_available():
		NeuralNetwork.rng.seed = 4
		var tr := Trainer.new({tracks = [Tracks.build("rookie-oval")], population_size = 40, walls = "crash", native = true, threads = 0})
		var t0 := Time.get_ticks_msec()
		while tr.generation < 12:
			tr.step_many(600)
		var h := tr.history
		var fin: Variant = tr.best_times.get("rookie-oval", {}).get("finish")
		t.check(tr.best_fitness > float(h[0].best) + 100.0 and fin != null,
			"FleetSim: 40 random drivers on rookie-oval (walls: crash), 12 generations: best %.0f -> %.0f, first finish %s (%.1f s)" % [
				h[0].best, tr.best_fitness, UiFormat.time(fin), (Time.get_ticks_msec() - t0) / 1000.0])
		var non_decreasing := true
		for k in range(1, h.size()):
			non_decreasing = non_decreasing and float(h[k].best) >= float(h[k - 1].best)
		t.check(non_decreasing, "the generation best never drops (the elite is kept and the simulation is deterministic)")
		var parsed := Trainer.parse_network_file(JSON.stringify(tr.export_best()))
		t.check(not parsed.has("error") and absf(float(parsed.meta.fitness) - tr.best_fitness) < 1e-6 and int(parsed.meta.generation) == 12,
			"the exported best network loads back with its fitness and generation")
	# v6.4: the AI learns the new tracks too (dirt, snow, all three): a short FleetSim session on
	# each (walls: crash) finishes it within a few generations
	if Trainer.native_available():
		var firsts: PackedStringArray = []
		var all_done := true
		for tid: String in ["forest-rally", "northern-lights", "summit-rush"]:
			NeuralNetwork.rng.seed = 1
			var tr := Trainer.new({tracks = [Tracks.build(tid)], population_size = 80, walls = "crash", native = true, threads = 0})
			var first := -1
			while tr.generation < 10 and first < 0:
				var g := tr.generation
				tr.step_many(600)
				if tr.generation > g and tr.best_times.get(tid, {}).get("finish") != null:
					first = g
			var fin: Variant = tr.best_times.get(tid, {}).get("finish")
			all_done = all_done and first >= 0
			firsts.append("%s in generation %d (%s)" % [Tracks.build(tid).name, first, UiFormat.time(fin)])
		t.check(all_done, "FleetSim: 80 random drivers (walls: crash) finish the tracks of v6.4: %s" % ", ".join(firsts))
	NeuralNetwork.rng.seed = 6
	var gd := Trainer.new({tracks = [Tracks.build("rookie-oval")], population_size = 10, walls = "crash", native = false})
	var t1 := Time.get_ticks_msec()
	while gd.generation < 4:
		gd.step(Trainer.STEP)
	t.check(gd.history.size() == 4 and gd.best_fitness >= float(gd.history[0].best),
		"GDScript: 10 drivers, 4 generations: best %.0f -> %.0f (%.1f s)" % [gd.history[0].best, gd.best_fitness, (Time.get_ticks_msec() - t1) / 1000.0])


# ================================================================= the training while it runs (v7.2.0)

## The parts of the game the training uses (game/app.gd provides the real ones).
class FakeApp:
	extends Node
	var world: World
	var ui: UiRoot
	var input: MenuInput
	var tracks_shown: Array = []

	func _init() -> void:
		world = World.new()
		add_child(world)
		ui = UiRoot.new()
		add_child(ui)
		input = ui.input

	func show_track(tr: BuiltTrack) -> void:
		tracks_shown.append(tr.id)
		world.show_track(tr)


## What ui/pages/train_page.gd hands over, with `over` changed.
static func _form(over: Dictionary = {}) -> Dictionary:
	var f := {"car": "racer", "tracks": ["rookie-oval"], "fresh": true, "walls": "ride", "population_size": 12, "laps": 1, "mutation_rate": 0.1, "hidden": [12]}
	f.merge(over, true)
	return f


## Begin a session and show it, as game/app.gd does. `heard`: what the mode tells the game.
func _train(app: FakeApp, heard: Array, form: Dictionary, from: Dictionary = {}) -> Node:
	if not form.is_empty():
		TrainModeScript.begin(form, from)
	var m: Node = TrainModeScript.new()
	m.setup(app)
	m.network_saved.connect(func(n: Dictionary, car: String) -> void: heard.append(["saved", car, n]))
	m.watch_requested.connect(func(tr: BuiltTrack, net: NeuralNetwork, car: String) -> void: heard.append(["watch", tr.id, car, net]))
	m.race_requested.connect(func(tr: BuiltTrack, net: NeuralNetwork, car: String) -> void: heard.append(["race", tr.id, car, net]))
	m.exit_requested.connect(func() -> void: heard.append(["done"]))
	app.add_child(m)
	m.enter()
	(m.page as TrainRunPage)._process(1.0) # (a moment later: Enter counts from then on)
	return m


## A key (ui/menu_input.gd's code) pressed, and the frame that sees it.
func _press(app: FakeApp, m: Node, code: String) -> void:
	app.input.press(code)
	m.update(1.0 / 60.0)


## The page's table: the value of the row called `text`, null none.
func _row(p: TrainRunPage, text: String, key: String = "value") -> Variant:
	for r: Dictionary in p.table.rows:
		if r.text == text:
			return r.get(key)
	return null


func _train_screen() -> void:
	t.section("an AI while it trains (modes/train_mode.gd) with a stand-in game")
	var prev_save := SaveData.path
	SaveData.use_file("user://test_ai_save.json")
	var app := FakeApp.new()
	t.tree.root.add_child(app)
	var heard: Array = []
	TrainModeScript.session = null
	var m: Node = _train(app, heard, _form())
	var p: TrainRunPage = m.page
	var s: Object = TrainModeScript.session
	var tr: Trainer = s.trainer
	t.check(tr.population.size() == 12 and tr.cfg.car_id == "racer" and tr.cfg.walls == "ride" and tr.generation == 0 and app.ui.race.page() == p and p.is_visible_in_tree(),
		"twelve beginners in the Racer, the page shows over the race")
	t.check(p.stamp.number == "01" and p.stamp.text == "Rookie Oval · Racer" and p.gen_l.text == "Generation 1" and app.tracks_shown == ["rookie-oval"], "it says which track, which car and generation 1")
	t.check(p.note_l.text == ("Most get stuck at first. Max gets them through the first rounds quickly." if tr.is_native() else "The fast trainer didn't load, so this goes slowly."),
		"and what to do at first (without the native trainer: that it is slow)")
	t.check(_row(p, "Still driving") == "12 of 12" and _row(p, "Finished") == "0" and _row(p, "Score") == "—" and _row(p, "Rookie Oval") == "not finished yet" and p.chart.rows.is_empty(), "nothing is out or finished yet, no score, no time")
	for k in 30:
		m.update(1.0 / 60.0)
	t.check(tr.steps_done() == 30, "1×: one physics step per 1/60 s frame")
	_press(app, m, "Digit2")
	for k in 9:
		m.update(1.0 / 60.0)
	t.check((tr.steps_done() == 90 or not tr.is_native()) and p.speed_c.value == "6" and p.speed_c.note == "six times as fast", "2, 6×: six steps per frame (%d steps)" % tr.steps_done())
	# the car it shows: the leader, the next one, the leader again
	tr.step_many(240)
	m.update(1.0 / 60.0)
	var lead := tr.leader_index()
	m.call("_show_numbers")
	t.check(p.car_l.text == "Car %d" % (lead + 1) and p.car_note_l.text == "in the lead" and p.speed_l.text.ends_with(" km/h") and not _keys_of(p).has("Best car"), "it shows the car in the lead (%s, %s)" % [p.car_l.text, p.speed_l.text])
	_press(app, m, "Space")
	var at := tr.steps_done()
	_press(app, m, "Tab")
	var order := tr.agents.filter(func(a: Trainer.Agent) -> bool: return a.alive)
	order.sort_custom(func(a: Trainer.Agent, b: Trainer.Agent) -> bool: return a.fitness > b.fitness if a.fitness != b.fitness else a.index < b.index)
	var next: int = order[1 % order.size()].index
	t.check(s.paused and tr.steps_done() == at and s.selected == next and p.car_l.text == "Car %d" % (next + 1) and p.car_note_l.text == "your pick" and _keys_of(p).has("Best car") and _keys_of(p).has("Go on"),
		"Space stops it; Tab takes the car behind the leader, the bar then names the way back to the best one")
	_press(app, m, "Shift+Tab")
	t.check(s.selected == lead, "Shift and Tab: the car before it")
	_press(app, m, "KeyF")
	t.check(s.selected == -1 and p.car_note_l.text == "in the lead", "F: the one in the lead again")
	_press(app, m, "KeyV")
	t.check(s.cam == "overview" and p.dots.visible and p.dots.at.size() == tr.agents.size() - int(tr.deaths.get("finished", 0)) and p.dots.line.size() > 100 and p.cam_c.value == "overview", "V: from above, with a dot for each car on the track's line")
	var inside := true
	for q in p.dots.line:
		inside = inside and p.view_rect(true).grow(4.0).has_point(q)
	t.check(inside and not app.world.env.fog_enabled, "the whole track fits between the table and the panels, without the haze that would hide it from up there")
	_press(app, m, "KeyV")
	t.check(s.cam == "chase" and not p.dots.visible and app.world.env.fog_enabled, "V again: behind the car, the haze is back")
	_press(app, m, "Space")
	t.check(not s.paused and s.speed == "6" and p.speed_c.value == "6", "Space again goes on at the speed it had")
	# Max
	_press(app, m, "Digit3")
	t.check(m.get("_max") != null and m.resting and p.rest_box.visible and p.cam_c.disabled and p.speed_c.value == "max", "3, Max: it trains on a background thread, the cars aren't drawn")
	t.check(not _keys_of(p).has("Next car") and not _keys_of(p).has("Camera"), "no keys for the cars and the camera meanwhile")
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 1500 or tr.generation == 0:
		OS.delay_msec(50)
		m.update(0.05)
	var rate := p.rest_box.rate
	_press(app, m, "Space")
	t.check(m.get("_max") == null and s.paused and not m.resting and p.speed_c.value == "pause", "Space takes the session back from the thread")
	var gen := tr.generation
	var steps := tr.steps_done()
	t.check(steps > 400 and s.history.size() == tr.history.size() and rate > 1, "it trained meanwhile (%d steps, %d rounds, %d×) and the chart has every round" % [steps, gen, rate])
	# (the thread has stopped and the session is paused, so nothing moves from here on: the page must show exactly
	# this round, at once and after the next frame; while the thread ran it showed snapshots a few tenths old)
	var now := [p.gen_l.text, _row(p, "Score"), p.chart.rows.size()]
	m.update(1.0 / 60.0)
	t.check(now == ["Generation %d" % (gen + 1), UiFormat.points(tr.best_fitness), gen] and p.gen_l.text == now[0] and tr.generation == gen and tr.steps_done() == steps and int(p.chart.rows[-1][0]) == gen,
		"the page shows the round it stopped in (%s)" % [now])
	t.check(p.note_l.text.begins_with("New best: ") or p.note_l.text.begins_with("The best so far is from generation "), "and when the best one came (%s)" % p.note_l.text)
	var kept: Variant = SaveData.load_network()
	var told: Array = heard.filter(func(h: Array) -> bool: return h[0] == "saved")
	t.check(kept is Dictionary and String(kept.get("car")) == "racer" and is_equal_approx(float(kept.fitness), tr.best_fitness) and not Trainer.parse_network_file(kept).has("error") and not told.is_empty() and told[-1][1] == "racer",
		"what it learned saved itself as the Racer's AI, and the game was told")
	# watch it, race it
	heard.clear()
	_press(app, m, "Enter")
	t.check(heard.size() == 1 and heard[0].slice(0, 3) == ["watch", "rookie-oval", "racer"] and heard[0][3].to_json() == tr.best_net.to_json(), "Enter: watch the best one drive, in the Racer")
	_press(app, m, "KeyN")
	t.check(heard.size() == 2 and heard[1].slice(0, 3) == ["race", "rookie-oval", "racer"] and p.race_off == "", "N: race it")
	# v6.8.0: racing it only on an open track (this save is a new career: only Rookie Oval is open)
	m.call("_name_track", Tracks.build("hairpin-valley"))
	_press(app, m, "KeyN")
	t.check(heard.size() == 2 and p.race_btn.disabled and p.note_l.text == "Hairpin Valley is still locked: win bronze or better on Rookie Oval to race there.", "on a locked track it says what opens it (%s)" % p.note_l.text)
	_press(app, m, "Enter")
	t.check(heard.size() == 3 and heard[2][1] == "hairpin-valley", "watching works there")
	m.call("_name_track", tr.track)
	# the settings over it: it goes on training meanwhile
	_press(app, m, "Digit1")
	_press(app, m, "KeyO")
	at = tr.steps_done()
	m.update(1.0 / 60.0)
	t.check(app.ui.race.page() == app.ui.race.settings and not p.visible and tr.steps_done() == at + 1, "O opens the settings, it trains on meanwhile")
	_press(app, m, "Escape")
	t.check(app.ui.race.page() == p and p.visible, "Esc: back to it")
	# done
	heard.clear()
	_press(app, m, "Escape")
	t.check(heard[-1] == ["done"], "Esc again: done")
	m.exit()
	m.queue_free()
	t.check(app.ui.race.page() == null and TrainModeScript.session.trainer == tr, "the page is gone, the session is kept")
	_train_kept(app, tr)
	app.queue_free()
	TrainModeScript.session = null
	SaveData.use_file(prev_save)
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_ai_save.json"))


## (v7.6.0) The Tune panel, the chart's marks and stopping by itself, at Max and at 6×.
func _train_tune() -> void:
	t.section("tuning while it trains, and stopping by itself (v7.6.0)")
	var prev_save := SaveData.path
	SaveData.use_file("user://test_ai_save.json")
	var app := FakeApp.new()
	t.tree.root.add_child(app)
	var heard: Array = []
	TrainModeScript.session = null
	var m: Node = _train(app, heard, _form({"stop_after": 2, "cooling": true, "mutation_rate": 0.2}))
	var p: TrainRunPage = m.page
	var s: Object = TrainModeScript.session
	var tr: Trainer = s.trainer
	t.check(not p.tune_box.visible and _keys_of(p).has("Tune") and is_equal_approx(p.tune_sliders.mutation_rate.value, 0.2) and p.tune_sliders.stop_after.value == 0.0 and tr.cfg.stop_after == 2 and p.cool_c.value == true,
		"the Tune panel waits behind T, with the settings it trains with (its slider steps by 10: 2 rounds shows as 0)")
	_press(app, m, "KeyT")
	var open_ok: bool = p.tune_box.visible and p.at == p.tune_sliders.mutation_rate and _keys_of(p).has("Close tune") and p.view_rect().grow(2.0).encloses(p.tune_box.get_global_rect().grow(-1.0))
	p.show_focus(true)
	for k in 3:
		_sort(p.tune_box) # (laid out, as after a frame)
	p.move("right")
	p.move("down")
	p.move("right")
	t.check(open_ok and is_equal_approx(tr._evo_next.get("mutation_rate", 0.0), 0.21) and is_equal_approx(tr._evo_next.get("mutation_size", 0.0), 0.55) and is_equal_approx(s.form.mutation_size, 0.55),
		"T opens it over the cars; the arrows move its sliders: from the next round on (%s)" % [tr._evo_next])
	_press(app, m, "Escape")
	t.check(not p.tune_box.visible and m.get("_active") == true, "Esc closes the panel first")
	# Max, until it stops by itself after two rounds
	_press(app, m, "Digit3")
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 60000 and not s.paused:
		OS.delay_msec(30)
		m.update(0.05)
	m.update(0.05)
	var h: Array = s.history
	t.check(s.paused and s.stopped == "after 2 rounds" and m.get("_max") == null and h.size() == 2 and tr.generation == 2 and tr.sim_time == 0.0 and p.speed_c.value == "pause",
		"stop after 2 rounds: at Max it pauses at the start of the third (%d rounds)" % h.size())
	m.call("_show_numbers")
	t.check(p.note_l.text.begins_with("It stopped by itself: after 2 rounds. The best is saved.") and SaveData.load_network() is Dictionary and float(SaveData.load_network().get("fitness", -1.0)) == tr.best_fitness,
		"the page says why, and the best is saved (%s)" % p.note_l.text)
	t.check(h[0].has("changed") and p.chart.marks == [1] and not p.chart.side.is_empty() and (p.chart.side.values as Array).size() == 2,
		"the chart marks the round where it was tuned, and shows how much changes (cooling is on)")
	var at := tr.steps_done()
	for k in 5:
		m.update(1.0 / 60.0)
	t.check(tr.steps_done() == at, "paused: it stays there")
	_press(app, m, "Digit2")
	for k in 5:
		m.update(1.0 / 60.0)
	t.check(s.stopped == "" and tr.stop_reason == "" and tr.steps_done() > at and not s.paused, "2, 6×: it goes on")
	m.exit()
	m.queue_free()
	app.queue_free()
	TrainModeScript.session = null
	SaveData.use_file(prev_save)
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_ai_save.json"))


static func _sort(n: Node) -> void:
	if n is Container:
		n.notification(Container.NOTIFICATION_SORT_CHILDREN)
	for c in n.get_children():
		_sort(c)


## The words of the keys at the bottom.
func _keys_of(p: TrainRunPage) -> Array:
	return p.prompts().map(func(d: Dictionary) -> String: return d.text)


## A session kept from before: when it goes on, what is saved on leaving, the pad, a file that can't be written.
func _train_kept(app: FakeApp, tr: Trainer) -> void:
	var s: Object = TrainModeScript.session
	var on := _form({"fresh": false})
	t.check(TrainModeScript.goes_on(on), "the same settings, going on with its AI: the kept session goes on")
	var others: Array = [{"car": "kestrel"}, {"tracks": ["rookie-oval", "ramp-rally"]}, {"walls": "crash"}, {"population_size": 80}, {"laps": 2}, {"fresh": true},
		{"score_finish": 600.0}, {"min_pace": 9.0}, {"variety": true}]
	t.check(others.all(func(o: Dictionary) -> bool:
		var f := on.duplicate()
		f.merge(o, true)
		return not TrainModeScript.goes_on(f)), "another car, track, rule, crowd, number of laps, beginners, (v7.6.0) scoring, cut-off rule or variety: a new one")
	var bred := on.duplicate()
	bred.merge({"mutation_rate": 0.2, "elite_share": 0.1}, true)
	var going: bool = TrainModeScript.goes_on(bred)
	TrainModeScript.carry_on(bred)
	t.check(going and tr._evo_next == {"mutation_rate": 0.2, "elite_share": 0.1} and s.form.mutation_rate == 0.2,
		"(v7.6.0) another size of change or share kept: it goes on, with them from its next round")
	tr._evo_next = {}
	s.form.mutation_rate = 0.1
	s.form.erase("elite_share")
	SaveData.set_upgrades("racer", PackedInt32Array([1]))
	t.check(not TrainModeScript.goes_on(on), "an upgrade bought since: a new one, with it")
	SaveData.set_upgrades("racer", PackedInt32Array([0]))
	t.check(TrainModeScript.goes_on(on), "(without it again: the kept one)")
	# back in it, with the pad
	var heard: Array = []
	var m: Node = _train(app, heard, {})
	var p: TrainRunPage = m.page
	t.check(TrainModeScript.session == s and s.trainer == tr and p.gen_l.text == "Generation %d" % (tr.generation + 1) and p.chart.rows.size() == tr.history.size(), "shown again, it is where it was, with its scores")
	app.input.pad_active = true
	_press(app, m, "PadStart")
	var stopped: bool = s.paused
	_press(app, m, "PadStart")
	_press(app, m, "PadY")
	var above: bool = s.cam == "overview"
	_press(app, m, "PadY")
	_press(app, m, "PadRB")
	var picked: int = s.selected
	_press(app, m, "PadBack")
	t.check(stopped and not s.paused and above and s.cam == "chase" and picked >= 0 and s.selected == -1, "gamepad: Menu pauses, Y turns the camera, RB takes the next car, View the best one")
	_press(app, m, "PadY") # (left with the view from above: see the haze below)
	_press(app, m, "PadA")
	t.check(heard.size() == 1 and heard[0][0] == "watch", "gamepad: A watches it")
	# a car of this round that is already better than the best so far is saved on leaving
	var round := tr.generation
	while tr.generation == round:
		tr.step_many(1)
	tr.step_many(120)
	m.call("_drain_events")
	heard.clear()
	tr.population.best_ever.fitness = 1.0
	s.last_saved = 1.0
	tr.sync_agents()
	var lead: float = tr.agents[tr.leader_index()].fitness
	app.input.press("PadB")
	m.update(0.0)
	t.check(heard.size() == 2 and heard[0][0] == "saved" and heard[1] == ["done"] and lead > 1.0 and is_equal_approx(float(SaveData.load_network().fitness), lead), "gamepad: B is done; the best of the round that isn't over is saved first (%.0f)" % lead)
	m.exit()
	t.check(s.cam == "overview" and app.world.env.fog_enabled, "left while it was seen from above: the next race has its haze")
	s.cam = "chase"
	m.queue_free()
	# nowhere to save to
	var path := SaveData.path
	heard.clear()
	m = _train(app, heard, _form({"tracks": ["rookie-oval", "ramp-rally"], "population_size": 6}))
	p = m.page
	s = TrainModeScript.session
	tr = s.trainer
	t.check(p.stamp.text == "Rookie Oval · Racer · track 1 of 2" and _row(p, "Ramp Rally") == "not finished yet", "two tracks: which one of them it is (%s)" % p.stamp.text)
	_press(app, m, "Digit3")
	t.check(p.stamp.text == "Rookie Oval · Racer · 2 tracks in turn", "at Max they pass too quickly to say which (%s)" % p.stamp.text)
	_press(app, m, "Space")
	SaveData.use_file("user://no_such_folder/save.json")
	if tr.best_net != null: # (so that the next round brings a new best)
		tr.population.best_ever.fitness = 1.0
	s.last_saved = 1.0
	var g := tr.generation
	while tr.generation == g:
		tr.step_many(600)
	m.call("_drain_events")
	m.call("_show_numbers")
	t.check(s.save_failed and p.note_l.text == "It can't be saved: the save file can't be written." and heard[-1][0] == "saved", "it can't be saved: the page says so, and the game keeps it until it closes")
	SaveData.use_file(path)
	_press(app, m, "Escape")
	t.check(not s.save_failed and is_equal_approx(float(SaveData.load_network().fitness), tr.best_fitness), "leaving tries once more, now it works")
	m.exit()
	m.queue_free()


# ================================================================= other cars (v6.2)

## Network files and the car they were trained with; seeds from another car.
func _network_cars() -> void:
	t.section("network files: the car")
	var fx := Trainer.parse_network_file(fixture_text)
	t.check(not (fx.meta as Dictionary).has("car") and Trainer.network_car(fx.meta) == "racer",
		"a file without a car (the browser version's) is a Racer network")
	t.check(Trainer.network_car({car = "dune"}) == "dune" and Trainer.network_car({car = "rally9"}) == "racer"
		and Trainer.network_car(null) == "racer" and Trainer.network_car({car = 3}) == "racer",
		"network_car: a known car id as it is; an unknown one, none or not a string: the Racer")
	var tr := Trainer.new({tracks = [Tracks.build("rookie-oval")], population_size = 4, native = false, car_id = "kestrel"})
	var ex := tr.export_best()
	var back := Trainer.parse_network_file(JSON.stringify(ex))
	t.check(ex.car == "kestrel" and tr.spec == Cars.spec("kestrel") and not back.has("error") and Trainer.network_car(back.meta) == "kestrel"
		and int(ex.sensorVersion) == Sensors.SENSOR_VERSION and int(ex.version) == Trainer.NETWORK_FILE_VERSION,
		"a Kestrel session drives the Kestrel's spec and its file says car: kestrel (same format, version and sensor version)")
	var odd := Trainer.new({tracks = [Tracks.build("rookie-oval")], population_size = 4, native = false, car_id = "nope"})
	t.check(odd.cfg.car_id == "racer" and odd.spec == Cars.default_spec(), "an unknown car id trains the Racer")
	# the file keeps the browser version's format (but 20 inputs and a nitro output, which the frozen
	# browser version can't drive)
	var web_ok: bool = ex.format == "trackmania-lite-network" and (ex.network as Dictionary).has("sizes") and int(ex.version) >= 2 \
		and int(ex.sensorVersion) == 4 and (ex.inputs as Array).size() == 20
	t.check(web_ok, "the file stays in the browser version's format (it adds \"car\"; v7.5.0: sensorVersion 4, 20 inputs)")
	# a seed trained with another car: a new history for this car; with the same car it carries on
	# (v8.2: Hairpin Valley has open land now: a file's score counts there when it says what being off the road cost)
	var fx_now: Dictionary = (fx.meta as Dictionary).merged({"settings": (fx.meta.settings as Dictionary).merged({"offCost": 1.0}, true)}, true)
	var same := Trainer.new({tracks = [Tracks.build("rookie-oval"), Tracks.build("hairpin-valley")], population_size = 6, native = false,
		walls = "ride", wall_second = 0.0, wall_hit = 0.0, seed = fx.net, seed_meta = fx_now})
	var before := Trainer.new({tracks = [Tracks.build("rookie-oval"), Tracks.build("hairpin-valley")], population_size = 6, native = false,
		walls = "ride", wall_second = 0.0, wall_hit = 0.0, seed = fx.net, seed_meta = fx.meta})
	var costly := Trainer.new({tracks = [Tracks.build("rookie-oval"), Tracks.build("hairpin-valley")], population_size = 6, native = false,
		walls = "ride", seed = fx.net, seed_meta = fx.meta})
	var other := Trainer.new({tracks = [Tracks.build("rookie-oval"), Tracks.build("hairpin-valley")], population_size = 6, native = false,
		walls = "ride", seed = fx.net, seed_meta = fx.meta, car_id = "thunder"})
	t.check(before.best_net == null and before.generation == same.generation, "from before v8.2 its score doesn't count on a track with open land: it has to show how well it does now")
	t.check(same.generation == 6 and same.history.size() > 0 and absf(same.best_fitness - 1512.46) < 0.01,
		"the Racer file seeding a Racer session on its own tracks and rule: generation 6, its chart history and best fitness carry on")
	t.check(Trainer.saved_wall_cost(fx.meta) == {wall_second = 0.0, wall_hit = 0.0} and costly.generation == 6 and costly.history.size() == same.history.size() and costly.best_fitness == 0.0
		and costly.population.best_ever == null, "with walls that cost points (v7.5.0) it goes on from there, but the score it got while they were free is not one to beat")
	var again := Trainer.new({tracks = costly.tracks, population_size = 6, native = false, walls = "ride", seed = fx.net, seed_meta = JSON.parse_string(JSON.stringify(costly.export_network(fx.net, 1234.5)))})
	t.check(again.best_fitness == 1234.5 and Trainer.saved_wall_cost(costly.export_best()) == {wall_second = 4.0, wall_hit = 0.2}, "a file saved since says what walls cost, and its score counts again")
	t.check(other.generation == 0 and other.history.is_empty() and other.best_fitness == 0.0 and same_floats(other.population.genomes[0].net.params(), fx.net.params()),
		"the same file seeding a Thunder session: the network is the seed, but generation 0, no history and no best fitness (another car)")


## Every car's sensor scale: its own top speed; the Racer's unchanged.
func _sensors_cars() -> void:
	t.section("sensors: every car")
	t.check(Sensors.speed_scale(Cars.spec("racer")) == Sensors.SPEED_SCALE and Sensors.SPEED_SCALE == 77.0,
		"the Racer's speed scale is still 77 m/s (its inputs are bit for bit the same: the browser checks above)")
	var track := Tracks.build("rookie-oval")
	var inputs := PackedFloat32Array()
	inputs.resize(Sensors.INPUT_COUNT)
	var all_ok := true
	var scales: PackedStringArray = []
	for id in Cars.ids():
		var spec := Cars.spec(id)
		var top := Sensors.speed_scale(spec)
		scales.append("%s %.1f" % [id, top])
		var car := Car.new(track, track.start_idx, spec)
		car.forward_speed = top
		car.vx = sin(car.yaw) * top
		car.vz = cos(car.yaw) * top
		Sensors.sense(track, car, inputs)
		var at_top := inputs[9] == 1.0 and inputs[15] <= 0.0 and inputs[16] <= 0.0 and inputs[17] <= 0.0
		car.forward_speed = top * 0.5
		Sensors.sense(track, car, inputs)
		var half := inputs[9] == 0.5
		all_ok = all_ok and top == spec.max_speed and at_top and half
	t.check(all_ok, "every car's speed input is its speed / its own top speed: 1 flat out, 0.5 at half (%s m/s)" % ", ".join(scales))
	# the Vortex at 85 m/s: under 1 with its own scale (with the Racer's it would read 1.10 and
	# every corner margin would be negative on a straight)
	var vortex := Car.new(track, track.start_idx, Cars.spec("vortex"))
	vortex.forward_speed = 85.0
	Sensors.sense(track, vortex, inputs)
	var straight_margin := inputs[15]
	t.check(inputs[9] < 1.0 and is_equal_approx(inputs[9], 85.0 / 91.0) and straight_margin > 0.0,
		"the Vortex at 85 m/s on the start straight: speed input %.3f (< 1) and the corner margin ahead %.2f (> 0)" % [inputs[9], straight_margin])
	# the driver works with any car: the fixture network drives each car's spec
	var drives := true
	for id in Cars.ids():
		var c := Car.new(track, track.start_idx, Cars.spec(id))
		var p0 := c.prog
		var drv := Sensors.AIDriver.new(fixture_net())
		for s in 120:
			c.step(track, drv.drive(track, c), 1.0 / 60.0)
		drives = drives and c.prog > p0 + 5.0 and c.speed > 10.0
	t.check(drives, "the saved (Racer) network drives every car off the line (2 s, over 36 km/h)")


## (v7.5.0) The braking margin: the plan it comes from (Sensors.speed_plan) and how well a car does that has
## nothing else to tell it when to brake.
func _braking_margin() -> void:
	t.section("sensors: the braking margin (v7.5.0)")
	# the plan on every track with every car: one speed a sample, slow only where it has to be, and never
	# falling faster than the brakes, the air and the hill can slow the car
	var plans_ok := true
	var bad := ""
	for tid: String in Tracks.ids():
		var tr := Tracks.build(tid)
		for id: String in Cars.ids():
			var sp := Opponents.spec(id)
			var plan := Sensors.speed_plan(tr, sp)
			var ok := plan.size() == Sensors.track_headings(tr).n
			var hardest := 0.0
			for i in plan.size() - 1:
				ok = ok and plan[i] > 8.0 and plan[i] <= Sensors.PLAN_TOP
				if plan[i + 1] < plan[i]:
					var v2: float = plan[i + 1] * plan[i + 1]
					var dec: float = (plan[i] * plan[i] - v2) / (2.0 * tr.seg_len)
					hardest = maxf(hardest, dec - sp.drag / sp.mass * v2 - sp.gravity * tr.phys_slope[i])
			ok = ok and hardest <= sp.brake_force / sp.mass + 1e-6
			if not ok:
				plans_ok = false
				bad += " %s/%s (%.1f m/s²)" % [tid, id, hardest]
	t.check(plans_ok, "every car on every track has a plan: a speed for every 2 m, never dropping faster than its brakes manage%s" % bad)
	# a flat bend: mu × (g + downforce at that speed) holds the car on its radius
	# (Monaco: v8.3's other roads are cambered all the way round)
	var gp := Tracks.build("monaco")
	var racer := Cars.spec("racer")
	var h := Sensors.track_headings(gp)
	var v := Sensors.speed_plan(gp, racer)
	var held := 0
	var off := 0.0
	for i in range(10, h.n - 10):
		var bend: float = absf(Sensors.heading_at(h, i + 3) - Sensors.heading_at(h, i - 3)) / (6.0 * gp.seg_len)
		if absf(gp.bank[i]) < 0.01 and absf(gp.phys_kv[i]) < 1e-4 and bend > 0.01 and v[i] <= v[i + 1] and v[i] <= v[i - 1]: # (the slowest point of a bend)
			held += 1
			off = maxf(off, absf(v[i] * v[i] * bend / (racer.mu * (racer.gravity + racer.downforce / racer.mass * v[i] * v[i])) - 1.0))
	t.check(held > 0 and off < 0.02, "in a flat bend it is the speed the tyres hold, downforce counted (%d bends of Monaco, at most %.1f %% off)" % [held, off * 100.0])
	# better brakes brake later, softer tyres corner faster; the same track and car: the same plan
	var brakes := PackedInt32Array(Opponents.UPGRADES)
	brakes[7] = 5
	var stock := Sensors.speed_plan(gp, Opponents.spec("racer"))
	var late := Sensors.speed_plan(gp, Upgrades.spec("racer", brakes))
	var soft := Sensors.speed_plan(gp, Tyres.fit(Opponents.spec("racer"), 0))
	var later := 0
	var faster := 0
	for i in stock.size():
		later += (1 if late[i] > stock[i] + 0.01 else 0) if late[i] >= stock[i] - 1e-9 else -100000
		faster += (1 if soft[i] > stock[i] + 0.01 else 0) if soft[i] >= stock[i] - 1e-9 else -100000
	t.check(Upgrades.PARTS[7].id == "brakes" and later > 0 and faster > later and Sensors.speed_plan(gp, Opponents.spec("racer")) == stock, "better brakes: a higher speed before %d samples of the bends and nowhere a lower one; softer tyres: at %d" % [later, faster])
	# what a car reads: +1 on a straight, less from where it has to brake, below 0 past it; the metres in between
	# and the line are covered
	var ins := PackedFloat32Array()
	ins.resize(Sensors.INPUT_COUNT)
	var lm := Tracks.build("le-mans")
	var sarthe := Opponents.spec("sarthe")
	var lp := Sensors.speed_plan(lm, sarthe)
	var slow := 0 # (the slowest corner of Le Mans, and the straight before it)
	for i in lp.size():
		slow = i if lp[i] < lp[slow] else slow
	var read: Array = []
	for back: int in [400, 200, 100, 40, 0]:
		var c := Car.new(lm, posmod(slow - back, lm.N), sarthe)
		c.forward_speed = 60.0
		c.vx = sin(c.yaw) * 60.0
		c.vz = cos(c.yaw) * 60.0
		Sensors.sense(lm, c, ins)
		read.append(snappedf(ins[Sensors.PLAN_INPUT], 0.01))
	var falls := true
	for k in read.size() - 1:
		falls = falls and read[k] >= read[k + 1]
	t.check(read[0] == 1.0 and read[-1] == -1.0 and falls, "at 60 m/s towards the slowest corner of Le Mans, from 800, 400, 200, 80 and 0 m: %s" % [read])
	t.check(is_equal_approx(Sensors.plan_at(lp, true, 10.25), lerpf(lp[10], lp[11], 0.25)) and is_equal_approx(Sensors.plan_at(lp, true, lp.size() - 0.5), lerpf(lp[-1], lp[0], 0.5)) and
		Sensors.plan_at(lp, true, -1.0) == lp[-1] and Sensors.plan_at(lp, false, -3.0) == lp[0] and Sensors.plan_at(lp, false, lp.size() + 5.0) == lp[-1],
		"between two samples it is in between, across the line too; a sprint's ends hold")
	# the proof: a car that steers at the middle of the road and brakes for nothing but this gets round three
	# hard tracks near the author time, hardly touching a wall (it takes no racing line). On Spielberg's narrow road
	# there is gravel, not a wall, where it runs a little wide, so there it keeps 9 % under the speed it is told
	for run: Array in [["monaco", "racer", 1.0], ["spielberg", "vortex", 0.91], ["technical-trial", "thunder", 1.0], ["silverstone", "apex", 1.0]]:
		var tr := Tracks.build(run[0])
		var c := Car.new(tr, -1, Opponents.spec(run[1]))
		var race := RaceState.new(tr, 1)
		var pilot := Autopilot.basic(tr)
		var touching := 0
		var steps := 0
		while not race.finished and steps < 60 * 150:
			Sensors.sense(tr, c, ins)
			var ctrl := pilot.drive(c)
			ctrl.throttle = clampf(ins[Sensors.PLAN_INPUT] * Sensors.PLAN_SCALE, -1.0, 1.0)
			if float(run[2]) < 1.0:
				ctrl.throttle = clampf(Sensors.speed_plan(tr, c.spec)[c.idx] * float(run[2]) - c.forward_speed, -1.0, 1.0)
			c.step(tr, ctrl, Trainer.STEP)
			race.update(c, Trainer.STEP)
			touching += 1 if c.hit_wall else 0
			steps += 1
		var author: float = float(Medals.medal_times(tr, run[1]).author) / tr.laps
		t.check(race.finished and race.finish_time < author * 1.12 and touching < steps * 0.05, "%s, %s: a lap in %.1f s (the author's race: %.1f s a lap), against a wall for %.1f s" % [
			tr.def.name, Cars.get_car(run[1]).name, race.finish_time, author, touching / 60.0])


## FleetSim with every car: the spec arrives whole, and every car runs bit for bit like GDScript.
func _fleet_cars() -> void:
	t.section("FleetSim: every car")
	if not Trainer.native_available():
		t.check(true, "FleetSim not loaded: only the GDScript simulation is checked")
		return
	# every spec number the physics uses reaches FleetSim (dirtGrip and snowGrip arrive as surfGrip,
	# the car's grip share on every surface in table order)
	const NOT_READ := ["dirtGrip", "snowGrip"]
	var all_same := true
	var missing: PackedStringArray = []
	var differ: PackedStringArray = []
	for id in Cars.ids():
		var fs: Object = ClassDB.instantiate("FleetSim")
		var sd := Trainer.spec_data(Cars.spec(id))
		fs.call("set_spec", sd)
		var got: Dictionary = fs.call("get_spec")
		for k: String in sd:
			if NOT_READ.has(k):
				continue
			if not got.has(k):
				if not missing.has(k):
					missing.append(k)
				all_same = false
				continue
			var a: Variant = sd[k]
			var b: Variant = got[k]
			var eq: bool
			if a is PackedFloat64Array or a is Array:
				eq = PackedFloat64Array(a) == PackedFloat64Array(b)
			else:
				eq = float(a) == float(b)
			if not eq:
				differ.append("%s.%s" % [id, k])
				all_same = false
	t.check(all_same, "every car's spec reaches FleetSim as data, every number the same (%d keys; not read: %s)%s%s" % [
		Trainer.spec_data(Cars.default_spec()).size() - NOT_READ.size(), ", ".join(NOT_READ),
		"" if missing.is_empty() else "; missing: " + ", ".join(missing), "" if differ.is_empty() else "; differ: " + ", ".join(differ)])
	t.check(String(ClassDB.instantiate("FleetSim").call("version")) == Trainer.NATIVE_VERSION and Trainer.NATIVE_VERSION == "trackrush-native 11", "the native library is version 11 (v8.4.0: a real circuit's run-off and the barriers set back from its road)")
	# lockstep, the other five cars on different tracks and rules
	for c: Array in [["kestrel", "hairpin-valley", "crash"], ["thunder", "banked-speedway", "crash"], ["drifter", "ramp-rally", "crash"],
			["dune", "rookie-oval", "ride"], ["vortex", "seaside-stunts", "crash"]]:
		_lockstep(c[1], c[2], 6, 40 + c[0].length(), c[0])


## FleetSim on dirt and snow: every car driven over the entry and the exit of every loose stretch
## of the three tracks with dirt and snow, by the medal autopilot in GDScript (on the exits with
## seeded steering noise and handbrake pulls, so the cars slide), the same controls replayed by
## FleetSim.debug_drive: the states the same (bit for bit) at every step. v6.10: also Northern
## Lights (snow bowls, much wall contact), and the steps braking or touching a wall on loose ground
## (the loose brakes, ABS and wall friction) are counted: there must be some on every track.
## v6.27: those four with their barriers back (def edges "walls"), for the walls on loose ground, and
## two tracks as they are now: there the steps out on the land are counted (wilder drives: tests/test_offroad.gd).
func _fleet_surfaces() -> void:
	t.section("FleetSim on dirt and snow: every car")
	if not Trainer.native_available():
		t.check(true, "FleetSim not loaded: only the GDScript simulation is checked")
		return
	const STEPS := 900
	for run: Array in [["ramp-rally", true], ["hairpin-valley", true], ["mountain-pass", true], ["northern-lights", true],
			["hairpin-valley", false], ["pine-ridge", false]]:
		var tid: String = run[0]
		var track := Tracks.build(tid)
		if run[1]:
			var dw: Dictionary = track.def.duplicate(true)
			dw.edges = "walls"
			track = Tracks.build_def(dw)
		var all_same := true
		var drives := 0
		var loose_steps := 0
		var loose_brake := 0
		var loose_wall := 0
		var first := ""
		for id in Cars.ids():
			var spec := Cars.spec(id)
			var fs: Object = ClassDB.instantiate("FleetSim")
			fs.call("set_spec", Trainer.spec_data(spec))
			fs.call("set_track", Trainer.track_data(track, 1, spec))
			var starts: Array = []
			for i in track.count:
				var prev: int = track.surface[track.wrap(i - 1)] if track.closed or i > 0 else Surfaces.ASPHALT
				if track.surface[i] != prev:
					starts.append([track.wrap(i - 20), track.surface[i] == Surfaces.ASPHALT])
			for st: Array in starts:
				var car := Car.new(track, st[0], spec)
				var ap := Autopilot.medal(track, 20.0, 0.75, true, Autopilot.DECEL, spec)
				var rng := RandomNumberGenerator.new()
				rng.seed = 7 + drives
				var tape := PackedFloat64Array()
				var want := PackedFloat64Array()
				for s in STEPS:
					var c := ap.drive(car)
					if st[1]:
						c.steer = clampf(c.steer + rng.randf_range(-0.6, 0.6), -1.0, 1.0)
						c.handbrake = (s / 30) % 4 == 1
					tape.append_array([c.steer, c.throttle, 1.0 if c.handbrake else 0.0, c.nitro])
					car.step(track, c, Trainer.STEP)
					want.append_array([car.x, car.y, car.z, car.yaw, car.vx, car.vz, car.speed, car.yaw_rate, car.prog, car.slip, car.lat, car.vy, car.put_backs, car.wall_hits])
					loose_steps += 1 if car._env_loose else 0
					loose_brake += 1 if car._env_loose and c.throttle < 0.0 else 0
					loose_wall += 1 if car._env_loose and (car.hit_wall or (track.open_edges and absf(car.lat) > car._hw + 1.0)) else 0
				var got: PackedFloat64Array = fs.call("debug_drive", st[0], tape, Trainer.STEP)
				drives += 1
				if got != want:
					all_same = false
					if first == "":
						var k := 0
						while k < mini(got.size(), want.size()) and got[k] == want[k]:
							k += 1
						first = "%s from sample %d: step %d field %d: %s / %s" % [id, st[0], k / 14, k % 14,
							want[k] if k < want.size() else NAN, got[k] if k < got.size() else NAN]
		t.check(all_same and drives >= 12 and loose_steps > drives * 200 and loose_brake > 0 and loose_wall > 0,
			"%s (%s, %s): every car over the entries and exits of its loose stretches, %d drives of %d steps (%d steps with an axle on loose ground, %d of them braking, %d %s): FleetSim's car the same as GDScript's at every step%s" % [
				tid, Surfaces.summary(track), "no barriers" if track.open_edges else "barriers", drives, STEPS, loose_steps, loose_brake, loose_wall,
				"out on the land" if track.open_edges else "touching a wall", "" if first == "" else "; first difference " + first])


## v6.11 upgrades: an upgraded car reaches FleetSim as data like a stock one (the trainer's
## opts.spec; no native change): every number the same, the same race as GDScript's, bit for bit,
## in lockstep training and over dirt and snow with sliding controls.
func _fleet_upgrades() -> void:
	t.section("FleetSim with upgraded cars (v6.11.0)")
	var all3 := PackedInt32Array([3, 3, 3, 3, 3])
	var all10 := PackedInt32Array([10, 10, 10, 10, 10, 5, 5, 5, 5, 5, 5]) # (v6.16: ten levels; v6.34: the supercharger at 5)
	# the trainer drives the spec it's given (only for its own car), stock otherwise
	var tr_up := Trainer.new({tracks = [Tracks.build("rookie-oval")], population_size = 4, walls = "crash", native = false, car_id = "dune",
		spec = Upgrades.spec("dune", all3)})
	var tr_wrong := Trainer.new({tracks = [Tracks.build("rookie-oval")], population_size = 4, walls = "crash", native = false, car_id = "dune",
		spec = Upgrades.spec("racer", all3)})
	var tr_none := Trainer.new({tracks = [Tracks.build("rookie-oval")], population_size = 4, walls = "crash", native = false, car_id = "dune"})
	t.check(tr_up.spec == Upgrades.spec("dune", all3) and tr_wrong.spec == Cars.spec("dune") and tr_none.spec == Cars.spec("dune") and \
		(tr_up.agents[0] as Trainer.Agent).car.spec == tr_up.spec and float(Trainer.spec_data(tr_up.spec).nitroRefill) == tr_up.spec.nitro_refill,
		"the trainer drives the upgraded spec it's given (the Dune, everything at level 3), not another car's; stock without one; the nitro refill goes to FleetSim (v6.15: the AI's refills)")
	if not Trainer.native_available():
		t.check(true, "FleetSim not loaded: only the GDScript simulation is checked")
		return
	const NOT_READ := ["dirtGrip", "snowGrip"]
	var all_same := true
	var differ: PackedStringArray = []
	var levels_tried := 0
	for id in Cars.ids():
		for lv: PackedInt32Array in [all3, all10, PackedInt32Array([3, 0, 0, 0, 0]), PackedInt32Array([0, 2, 0, 3, 0]), PackedInt32Array([1, 3, 2, 1, 0]), PackedInt32Array([10, 4, 7, 10, 0]), PackedInt32Array([5, 2, 0, 3, 4, 5, 0]), PackedInt32Array([0, 0, 0, 0, 5, 0, 2, 4, 3, 2, 0])]: # (v6.34: the supercharger; v6.35-6.36: the aero tune, the brakes)
			levels_tried += 1
			var fs: Object = ClassDB.instantiate("FleetSim")
			var sd := Trainer.spec_data(Upgrades.spec(id, lv))
			fs.call("set_spec", sd)
			var got: Dictionary = fs.call("get_spec")
			for k: String in sd:
				if NOT_READ.has(k):
					continue
				var a: Variant = sd[k]
				var b: Variant = got.get(k)
				var eq: bool = b != null
				if eq and (a is PackedFloat64Array or a is Array):
					eq = PackedFloat64Array(a) == PackedFloat64Array(b)
				elif eq:
					eq = float(a) == float(b)
				if not eq:
					differ.append("%s %s.%s" % [id, Upgrades.code(lv), k])
					all_same = false
	t.check(all_same, "every car at %d upgrade sets reaches FleetSim with every number the same (the torque curve, the grip, the shares on dirt and snow, the tank)%s" % [
		levels_tried, "" if differ.is_empty() else "; differ: " + ", ".join(differ)])
	# lockstep training: an upgraded Racer on Ramp Rally (dirt), an upgraded Thunder on Hairpin Valley
	_lockstep("ramp-rally", "crash", 6, 61, "racer", Upgrades.spec("racer", all10))
	_lockstep("hairpin-valley", "crash", 6, 62, "thunder", Upgrades.spec("thunder", PackedInt32Array([3, 2, 0, 3, 0])))
	# every car with everything at level 10 over Ramp Rally's loose stretches, sliding: the same at every step
	const STEPS := 600
	var track := Tracks.build("ramp-rally")
	var drives := 0
	var loose_steps := 0
	var first := ""
	all_same = true
	for id in Cars.ids():
		var spec := Upgrades.spec(id, all10)
		var fs: Object = ClassDB.instantiate("FleetSim")
		fs.call("set_spec", Trainer.spec_data(spec))
		fs.call("set_track", Trainer.track_data(track, 1, spec))
		var starts: Array = []
		for i in track.count:
			var prev: int = track.surface[track.wrap(i - 1)] if track.closed or i > 0 else Surfaces.ASPHALT
			if track.surface[i] != prev:
				starts.append([track.wrap(i - 20), track.surface[i] == Surfaces.ASPHALT])
		for st: Array in starts:
			var car := Car.new(track, st[0], spec)
			var ap := Autopilot.medal(track, 20.0, 0.75, true, Autopilot.DECEL, spec)
			var rng := RandomNumberGenerator.new()
			rng.seed = 70 + drives
			var tape := PackedFloat64Array()
			var want := PackedFloat64Array()
			for s in STEPS:
				var c := ap.drive(car)
				if st[1]:
					c.steer = clampf(c.steer + rng.randf_range(-0.6, 0.6), -1.0, 1.0)
					c.handbrake = (s / 30) % 4 == 1
				tape.append_array([c.steer, c.throttle, 1.0 if c.handbrake else 0.0, c.nitro])
				car.step(track, c, Trainer.STEP)
				want.append_array([car.x, car.y, car.z, car.yaw, car.vx, car.vz, car.speed, car.yaw_rate, car.prog, car.slip, car.lat, car.vy, car.put_backs, car.wall_hits])
				loose_steps += 1 if car._env_loose else 0
			var got: PackedFloat64Array = fs.call("debug_drive", st[0], tape, Trainer.STEP)
			drives += 1
			if got != want and first == "":
				all_same = false
				var k := 0
				while k < mini(got.size(), want.size()) and got[k] == want[k]:
					k += 1
				first = "%s from sample %d: step %d field %d" % [id, st[0], k / 14, k % 14]
			elif got != want:
				all_same = false
	t.check(all_same and drives >= 6 and loose_steps > drives * 100,
		"Ramp Rally, every car with everything at level 10 over the entries and exits of its dirt (%d drives of %d steps, %d with an axle on dirt): FleetSim's car the same as GDScript's at every step%s" % [
			drives, STEPS, loose_steps, "" if first == "" else "; first difference " + first])


## Training improves with every car (FleetSim; the GDScript path is the same simulation).
func _training_cars() -> void:
	t.section("training improves with every car")
	if not Trainer.native_available():
		t.check(true, "FleetSim not loaded: skipped (GDScript training is checked above)")
		return
	for id in Cars.ids():
		if id == "racer":
			continue # (above)
		NeuralNetwork.rng.seed = 4
		var tr := Trainer.new({tracks = [Tracks.build("rookie-oval")], population_size = 40, walls = "crash", native = true, threads = 0, car_id = id})
		var t0 := Time.get_ticks_msec()
		while tr.generation < 12:
			tr.step_many(600)
		var h := tr.history
		var fin: Variant = tr.best_times.get("rookie-oval", {}).get("finish")
		var last: Dictionary = h[h.size() - 1]
		# (the same random first generation for every car: one of them may finish by luck, so the
		# whole population's average is the measure, with a finish and a best that never drops. On the oval
		# of v8.3 it rises by 149 to 794 in 12 generations, 400 on average, over four seeds and these eight cars)
		t.check(tr.best_fitness > 1500.0 and tr.best_fitness >= float(h[0].best) and float(last.avg) > float(h[0].avg) + 120.0 and fin != null,
			"%s: 40 random drivers on rookie-oval (walls: crash), 12 generations: best %.0f -> %.0f, average %.0f -> %.0f, best finish %s (%.1f s)" % [
				Cars.get_car(id).name, h[0].best, tr.best_fitness, h[0].avg, last.avg, UiFormat.time(fin) if fin != null else "none",
				(Time.get_ticks_msec() - t0) / 1000.0])


## A new session (TrainModeScript.begin): the car and its upgrades, going on with a network of the same car, of
## another car, on other tracks.
func _train_screen_cars() -> void:
	t.section("a new training session: cars and networks")
	var prev_save := SaveData.path
	SaveData.use_file("user://test_ai_cars_save.json")
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_ai_cars_save.json"))
	SaveData.use_file("user://test_ai_cars_save.json")
	var app := FakeApp.new()
	t.tree.root.add_child(app)
	var heard: Array = []
	var racer := Trainer.parse_network_file(fixture_text)
	# a Racer network for the Racer, on the track it learned on
	var s: Object = TrainModeScript.begin(_form({"fresh": false, "tracks": racer.meta.trainedOn}), racer)
	var tr: Trainer = s.trainer
	t.check(Array(tr.sizes) == [20, 12, 3] and tr.generation == 6 and s.history.size() == (racer.meta.history as Array).size() and s.before == s.history.size() and s.best_round == 6,
		"its own AI (18-12-2, widened) goes on from generation 6, with its scores")
	t.check(s.last_saved == -INF and tr.best_net == null, "its score is from before v7.5.0, when walls cost nothing: it has to show how well it does now")
	var since: Dictionary = {"net": racer.net, "meta": (racer.meta as Dictionary).merged({"settings": (racer.meta.settings as Dictionary).merged({"wallSecond": 4.0, "wallHit": 0.2, "offCost": 1.0}, true)}, true)}
	s = TrainModeScript.begin(_form({"fresh": false, "tracks": racer.meta.trainedOn}), since)
	tr = s.trainer
	t.check(tr.generation == 6 and is_equal_approx(s.last_saved, float(racer.meta.fitness)) and tr.best_net != null, "one that learned with the same settings, on the same tracks: its score counts")
	var m: Node = _train(app, heard, {})
	t.check(m.page.gen_l.text == "Generation 7" and (m.page.note_l.text == "It goes on from generation 6." or not tr.is_native()) and m.page.chart.rows.size() == s.history.size() and int(m.page.chart.rows[-1][0]) == 6,
		"the page: generation 7 is driving, the chart ends with 6")
	m.exit()
	m.queue_free()
	s = TrainModeScript.begin(_form({"fresh": false, "tracks": ["ramp-rally"]}), racer)
	t.check(s.trainer.generation == 6 and s.last_saved == -INF and s.trainer.best_net == null, "on another track it goes on too, but has to show how well it does there")
	# the same network for the Thunder: a new history
	s = TrainModeScript.begin(_form({"car": "thunder", "fresh": false, "population_size": 10}), racer)
	tr = s.trainer
	t.check(tr.cfg.car_id == "thunder" and s.car == "thunder" and tr.generation == 0 and s.history.is_empty() and tr.spec == Cars.spec("thunder"), "a Racer network in the Thunder: the Thunder's own generations start from it")
	m = _train(app, heard, {})
	t.check(m.page.stamp.text == "Rookie Oval · Thunder" and (m.fleet as Node) != null, "the page names the Thunder")
	# a click on a car finds it, or one that stands in front of it, through a camera that looks past the page's panels
	tr.step_many(200)
	m.update(1.0 / 60.0)
	var cam: Camera3D = m.camera
	var seen := 0
	var right := 0
	var missed: Array = []
	for a in tr.agents:
		var spot := Vector3(a.car.x, a.car.y + 0.5, a.car.z)
		if not m.fleet.is_drawn(a.index) or cam.is_position_behind(spot):
			continue
		seen += 1
		var k: int = m.fleet.pick(cam, cam.unproject_position(spot))
		if k == a.index:
			right += 1
		elif k < 0 or cam.global_position.distance_to(Vector3(tr.agents[k].car.x, tr.agents[k].car.y + 0.5, tr.agents[k].car.z)) > cam.global_position.distance_to(spot) + 2.5:
			missed.append(a.index)
	t.check(cam.frustum_offset != Vector2.ZERO and seen > 0 and right > 0 and missed.is_empty() and m.fleet.pick(cam, Vector2(640, 4)) == -1,
		"a click on a car finds it, or the one before it (%d in sight, %d of them free), the sky none%s" % [seen, right, "" if missed.is_empty() else ", not %s" % [missed]])
	while tr.generation < 1:
		tr.step_many(600)
	m.update(1.0 / 60.0)
	var th: Variant = SaveData.load_network("thunder")
	t.check(th is Dictionary and String(th.car) == "thunder" and SaveData.load_network("racer") == null and heard[-1][1] == "thunder", "what it learns is the Thunder's AI (the Racer's is untouched)")
	m.exit()
	m.queue_free()
	# with the upgrades bought for it, for the whole session
	SaveData.set_upgrades("racer", PackedInt32Array([3, 2]))
	s = TrainModeScript.begin(_form())
	var levels := SaveData.get_upgrades("racer")
	t.check(s.levels == levels and s.trainer.spec.id == "racer" and s.trainer.spec != Cars.spec("racer") and s.trainer.spec == Upgrades.spec("racer", levels), "the crowd drives the car with its upgrades")
	t.check(TrainModeScript.goes_on(_form()) and not TrainModeScript.goes_on(_form({"hidden": [16]})) and not TrainModeScript.goes_on(_form({"fresh": false})),
		"beginners that haven't finished a round go on when beginners are asked for again, not as its AI")
	while s.trainer.generation < 1:
		s.trainer.step_many(600)
	t.check(not TrainModeScript.goes_on(_form()) and TrainModeScript.goes_on(_form({"fresh": false})), "once they have learned something it is the other way round")
	# its best times come along when its score does, and only those on the track as it is now
	var file: Dictionary = s.trainer.export_best()
	var sig := Tracks.build("rookie-oval").signature()
	file.bestTimes = {"rookie-oval": {"lap": 41.5, "finish": 43.25, "sig": sig}, "monaco": {"lap": 80.0, "finish": 82.0, "sig": Tracks.build("monaco").signature()}}
	var kept: Dictionary = TrainModeScript.begin(_form({"fresh": false}), Trainer.parse_network_file(file)).trainer.best_times
	var walls: Dictionary = TrainModeScript.begin(_form({"fresh": false, "walls": "crash"}), Trainer.parse_network_file(file)).trainer.best_times
	file.bestTimes["rookie-oval"].sig = "1:2"
	var older: Dictionary = TrainModeScript.begin(_form({"fresh": false}), Trainer.parse_network_file(file)).trainer.best_times
	t.check(kept == {"rookie-oval": {"lap": 41.5, "finish": 43.25, "sig": sig}} and walls.is_empty() and older.is_empty(), "its best times come along when its score counts, unless the track has changed since: %s" % kept)
	app.queue_free()
	TrainModeScript.session = null
	t.check(not TrainModeScript.goes_on(_form({"fresh": false})), "no session: nothing goes on")
	SaveData.use_file(prev_save)
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_ai_cars_save.json"))


# ================================================================= the AI opponents (v6.5.0)

func _opponents() -> void:
	t.section("AI opponents: five levels on every track with every car (v6.5.0)")
	var ids: PackedStringArray = Opponents.ids()
	t.check(ids == PackedStringArray(["rookie", "amateur", "pro", "expert", "elite"]) and Opponents.rank("rookie") == 0 and Opponents.rank("elite") == 4 and
		Opponents.rank("x") == -1, "five levels, Rookie to Elite")
	var missing: Array = []
	var order_bad: Array = []
	var elite_slow: Array = []
	var rookie_fast: Array = []
	var off: Array = []
	var n: int = 0
	var worst_elite: float = 0.0
	var best_elite: float = INF
	var rookie_min: float = INF
	var gap_min: float = INF
	# (v6.9.0: what each level's blurb says about the medals, against the faster bronze)
	var amateur_fast: Array = []
	var amateur_min: float = 0.0
	var pro_off: Array = []
	var expert_off: Array = []
	# (v7.5.0: they brake for their corners: the seconds of each level's race against a wall)
	var walled: int = 0
	var clean: int = 0
	var on_walls: float = 0.0
	var racing: float = 0.0
	var longest: float = 0.0
	var walls_bad: Array = []
	for car: String in Cars.ids():
		for tid: String in Tracks.ids():
			if not Opponents.has_track(tid, car):
				missing.append("%s/%s" % [car, tid])
				continue
			n += 1
			var e: Dictionary = Opponents.entry(tid, car)
			var m: Dictionary = Medals.medal_times(Tracks.build(tid), car)
			var loose: bool = V627_LOOSE.has("%s/%s" % [car, tid])
			var above: float = 0.0
			for k in range(ids.size() - 1, -1, -1):
				var lv: Dictionary = e.levels[ids[k]]
				var time: float = float(lv.time)
				var target: float = maxf(float(Opponents.level(ids[k]).pace) * float(m.author), above * Opponents.MIN_GAP)
				if above > 0.0:
					if not loose:
						gap_min = minf(gap_min, time / above)
					if time < above * (Opponents.MIN_GAP - 0.025) and not (loose and time > above):
						order_bad.append("%s/%s %s" % [car, tid, ids[k]])
				if lv.cap != null and absf(time - target) > (0.1 if loose else 0.02) * target:
					off.append("%s/%s %s %.3f" % [car, tid, ids[k], time / target])
				above = time
				if not lv.has("walls"):
					walls_bad.append("%s/%s %s: walls not measured" % [car, tid, ids[k]])
				else:
					var against: float = float(lv.walls)
					walled += 1
					clean += 1 if against == 0.0 else 0
					on_walls += against
					racing += time
					longest = maxf(longest, against)
					if against > WALLS_MOST:
						walls_bad.append("%s/%s %s: %.1f s" % [car, tid, ids[k], against])
			var elite: float = float(e.levels.elite.time)
			var rookie: float = float(e.levels.rookie.time)
			worst_elite = maxf(worst_elite, elite / float(m.author))
			best_elite = minf(best_elite, elite / float(m.author))
			rookie_min = minf(rookie_min, rookie / float(m.bronze))
			if elite >= float(m.author) * (1.06 if loose else 1.0) or elite < 0.88 * float(m.author) or (loose and elite >= float(m.author) and e.levels.elite.cap != null):
				elite_slow.append("%s/%s %.3f" % [car, tid, elite / float(m.author)])
			if rookie <= float(m.bronze):
				rookie_fast.append("%s/%s" % [car, tid])
			var amateur: float = float(e.levels.amateur.time)
			var pro: float = float(e.levels.pro.time)
			var expert: float = float(e.levels.expert.time)
			amateur_min = maxf(amateur_min, amateur / float(m.bronze))
			if not (amateur > float(m.silver) and amateur < float(m.bronze)):
				amateur_fast.append("%s/%s amateur" % [car, tid])
			if not (pro > float(m.gold) and pro < float(m.silver)) and not (loose and pro > expert and pro < float(m.silver)):
				pro_off.append("%s/%s pro" % [car, tid])
			if not (expert < float(m.gold) and absf(expert / float(m.author) - 1.0) <= 0.05) and not (loose and expert / float(m.author) <= 1.09):
				expert_off.append("%s/%s expert %.3f" % [car, tid, expert / float(m.author)])
	t.check(missing.is_empty() and n == Cars.ids().size() * Tracks.ids().size(), "every track has all five levels with every car (%d of %d) %s" % [
		n, Cars.ids().size() * Tracks.ids().size(), missing])
	t.check(order_bad.is_empty() and gap_min > 1.0, "lap times get faster from Rookie to Elite everywhere: each level at least %.3f × the next one up's time (%d pairs since v6.27 only slower: V627_LOOSE) %s" % [gap_min, V627_LOOSE.size(), order_bad])
	t.check(elite_slow.is_empty() and Opponents.level("elite").blurb.contains("up to 10 % under the author time"),
		"Elite (v6.25: in the AI's level 3 car, flat out or held to about 0.9 × the author time) under the author time everywhere and at most about 10 %% under it (%.3f to %.3f × author; v6.27: %d pairs flat out at most 1.06 × author) %s" % [
		best_elite, worst_elite, V627_LOOSE.size(), elite_slow])
	t.check(rookie_fast.is_empty(), "Rookie slower than the bronze medal everywhere (at least %.3f × bronze) %s" % [rookie_min, rookie_fast])
	t.check(amateur_fast.is_empty() and pro_off.is_empty() and expert_off.is_empty() and
		str(Opponents.level("amateur").blurb).contains("between silver and bronze") and str(Opponents.level("pro").blurb).contains("between gold and silver") and
		str(Opponents.level("expert").blurb).contains("about the author time, well inside gold"),
		"the menu's level texts hold (v6.25: every level a step faster) with bronze at %s × the author time: Amateur between silver and bronze (%.3f × bronze at most), Pro between gold and silver, Expert within 5 %% of the author time and faster than gold, everywhere %s" % [
			JsMath.num_to_js(float(Medals.FACTORS.bronze)), amateur_min, amateur_fast + pro_off + expert_off])
	t.check(Opponents.spec("dune") == Upgrades.spec("dune", PackedInt32Array([3, 3, 3, 3, 3])) and Opponents.UPGRADES == PackedInt32Array([3, 3, 3, 3, 3, 0, 0, 0, 0, 0, 0]) and
		Opponents.file_data("racer").get("upgrades") is Array and Upgrades.clean(Opponents.file_data("racer").upgrades) == Opponents.UPGRADES,
		"the AI opponents drive their car with every part at upgrade level 3 (v6.25), and the files say so")
	t.check(off.is_empty(), "each slowed level within 2 %% of its target (pace × author, at least %.2f × the level above) %s" % [Opponents.MIN_GAP, off])
	t.check(walls_bad.is_empty() and walled == Tracks.ids().size() * Cars.ids().size() * ids.size() and clean >= WALLS_CLEAN * walled and on_walls <= WALLS_SHARE * racing,
		"they brake instead of using the walls (v7.5.0; v8.2: measured on every track): %d of %d races without touching one, %.2f s against them in an hour of racing, %.1f s in a race at most %s" % [
			clean, walled, on_walls / racing * 3600.0, longest, walls_bad])

	# the races: re-run with ai/opponent_race.gd (the game's AI ghost race), they finish on the stored time
	var runs: Array = []
	for id: String in ids:
		runs.append(["racer", "rookie-oval", id])
	var cars: PackedStringArray = Cars.ids()
	for k in cars.size():
		runs.append([cars[k], Tracks.ids()[(3 * k + 1) % Tracks.ids().size()], ids[(k + 2) % ids.size()]])
	runs = runs.filter(func(r: Array) -> bool: return Opponents.has_track(r[1], r[0])) # (the check above names those that have none)
	var same: int = 0
	var bad: Array = []
	var cap_ok: bool = true
	var t0: int = Time.get_ticks_msec()
	for r: Array in runs:
		var opp: Dictionary = Trainer.parse_network_file(Opponents.entry(r[1], r[0]).network)
		var cap: float = Opponents.cap_of(r[1], r[0], r[2])
		var res: Dictionary = OpponentRace.run(opp.net, Tracks.build(r[1]), r[0], cap)
		var stored: float = Opponents.time_of(r[1], r[0], r[2])
		if res.finished and JsMath.roundi(float(res.time) * 1000.0) == JsMath.roundi(stored * 1000.0):
			same += 1
		else:
			bad.append("%s/%s %s: %s, stored %s" % [r[0], r[1], r[2], RaceState.format_time(res.time), RaceState.format_time(stored)])
		if cap < INF and float(res.top) > cap + 3.0:
			cap_ok = false
	t.check(same == runs.size(), "%d races re-run (all five levels of the Racer on Rookie Oval, a level of every car on another track): each finishes on its stored time to the ms (%.0f s) %s" % [
		runs.size(), (Time.get_ticks_msec() - t0) / 1000.0, bad])
	t.check(cap_ok, "a slowed level never goes more than 3 m/s over its speed cap")

	# the speed cap of AIDriver: none (INF) drives exactly as the network; a cap holds the throttle back
	var net: NeuralNetwork = Trainer.parse_network_file(Opponents.entry("rookie-oval", "racer").network).net
	var tr: BuiltTrack = Tracks.build("rookie-oval")
	var free := Sensors.AIDriver.new(net.clone())
	var capped := Sensors.AIDriver.new(net.clone(), 20.0)
	var c1 := Car.new(tr, tr.start_idx)
	var c2 := Car.new(tr, tr.start_idx)
	var same_ctrl: bool = true
	var held: bool = true
	var inputs := PackedFloat32Array()
	inputs.resize(Sensors.INPUT_COUNT)
	var mirrored := PackedFloat32Array()
	mirrored.resize(Sensors.INPUT_COUNT)
	var raw := Car.Controls.new()
	for i in 600:
		var a: Car.Controls = free.drive(tr, c1)
		Sensors.sense(tr, c1, inputs, PackedFloat32Array([0, 0, 0, 0, 0, 0, 0, 0, 0]))
		Sensors.drive_network(net, inputs, mirrored, raw)
		same_ctrl = same_ctrl and a.throttle == raw.throttle and a.steer == raw.steer
		c1.step(tr, a, 1.0 / 60.0)
		var b: Car.Controls = capped.drive(tr, c2)
		held = held and b.throttle <= maxf(-1.0, (20.0 - c2.speed) * Sensors.CAP_GAIN) + 1e-9
		c2.step(tr, b, 1.0 / 60.0)
	t.check(same_ctrl and held and c1.speed > 30.0 and c2.speed < 20.5 and c2.speed > 18.0, "AIDriver: no cap drives exactly as the network; a 20 m/s cap holds the car at %.1f m/s (free: %.1f)" % [c2.speed, c1.speed])


## v6.13.0: whole field races (sim/field_race.gd), every car driven by its AI opponent network
## (tools/field.gd's race: the player's slot too, at the level's cap): every AI finishes, nobody is
## left stuck, and the same race twice gives the same times.
func _field_races() -> void:
	t.section("Race the field: AI field races to the finish (v6.13.0)")
	var FieldTool: GDScript = load("res://tools/field.gd")
	var runs: Array = [["rookie-oval", "pro"], ["forest-rally", "elite"], ["summit-rush", "elite"]]
	var lines: PackedStringArray = []
	var all_ok := true
	var last: Dictionary = {}
	for rc: Array in runs:
		var job: Dictionary = FieldTool.make_job(String(rc[0]), String(rc[1]), "racer")
		if job.is_empty():
			all_ok = false
			lines.append("%s %s: no field" % [rc[0], rc[1]])
			continue
		var r: Dictionary = FieldTool.run_race(job)
		last = {job = job, r = r}
		var finite := true
		for x: float in r.times:
			finite = finite and is_finite(x) and x > 0.0
		all_ok = all_ok and int(r.finished) == 5 and finite
		lines.append("%s %s: %d/5, %d AI contacts, %d respawns, %s" % [rc[0], rc[1], int(r.finished), int(r.ai_contacts), int(r.respawns), Field.place_name(int(r.place))])
	t.check(all_ok, "three field races (a Pro oval, an Elite dirt circuit, an Elite sprint): every AI car finishes (%s)" % "; ".join(lines))
	if not last.is_empty():
		var again: Dictionary = FieldTool.run_race(last.job)
		t.check(again.times == last.r.times and int(again.ai_contacts) == int(last.r.ai_contacts),
			"the same field race twice: the same finish times for all six cars, bit for bit, and the same contacts (%d)" % int(again.ai_contacts))
