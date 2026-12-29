# Track Rush

A Trackmania-style racer, plus a neural-network AI driver that you train yourself with
neuroevolution and can watch learn in real time. Pick one of 9 cars, chase the medal times on
23 tracks, fire the nitro, score points for clean driving, race the ghost of your own best run,
and play with a keyboard or a gamepad.

**Version 8.0.0 is a first look at the new, realistic 3D**: Monaco (its real road, hills, houses, Casino, tunnel, harbour, crowds) and the Racer
are done, everything else looks as before (see [HANDOFF.md](HANDOFF.md#the-3d-redesign-v800-on) and [docs/3d-redesign.md](docs/3d-redesign.md)).

Version 6.0.0 is the game rebuilt in the [Godot](https://godotengine.org) game engine (version
4.7.2). It plays the same as the browser version 5 it was ported from: the same tracks, cars,
physics, points, medals and AI. The browser version is still in the [`web/`](web/) folder and
still playable. Everything runs on your own computer: no accounts, no internet, no cloud.
Version 6.1.0 adds two cars, the Dune buggy and the Vortex hypercar, and new detailed car models
with spinning, steering wheels, working suspension, lights and a driver who steers, leans into the
corners and celebrates at the finish (see [The cars](#the-cars)).
Version 6.2.0 lets you train the AI with any of the six cars: every car keeps its own AI network, which
Watch the AI and Race the AI ghost use when that car is picked (see [Training the AI](#training-the-ai)).
Version 6.3.0 adds road surfaces: stretches of dirt and packed snow on four tracks, with less grip, longer
slides, dust and snow thrown up by the tyres, and a car that suits them, the Dune (see [Road surfaces](#road-surfaces)).
Version 6.4.0 adds three tracks at the end of the list, each in a scenery of its own: **Forest Rally**, a dirt rally
stage through autumn woods; **Northern Lights**, banked bowls of packed snow under the aurora; and **Summit Rush**, a
sprint over a mountain on asphalt, dirt and snow (see [Tracks](#tracks)).
Version 6.5.0 adds a career: medals and wins against five AI opponents (Rookie, Amateur, Pro, Expert and Elite) pay
money and career points, and money buys cars: you start with the Racer and buy the other five on the car page
(see [Money, points and cars](#money-points-and-cars)).
Version 6.6.0 makes the tightest corners of five of the old tracks more forgiving: the hairpins and switchbacks of
Hairpin Valley, Technical Trial, Grand Marathon, Mountain Pass and Canyon Run are rounder (22-25 m instead of 13-19 m)
and their road 2-3 m wider; they are still hairpins, and the tracks keep their shape and their dirt and snow (see
[The reworked corners](#the-reworked-corners-version-660)).
Version 6.7.0 adds a terminal: in Settings (or with the `` ` `` key on the menu) you type commands such as `money 5000`,
`points 200`, `car vortex` or `unlock all` to add money and points, get cars and open everything (see
[The terminal](#the-terminal)).
Version 6.8.0 makes the game more linear: the tracks open one at a time. You start with Rookie Oval; a bronze medal
(or better) on a track, with any car, opens the next one, for good. Watch the AI and Train the AI still work on every
track (see [Unlocking tracks](#unlocking-tracks)).
Version 6.9.0 makes the bronze medal faster: 1.3 × the author time instead of 1.5 × (2:39 instead of 3:03 for the
Racer on Rookie Oval). Tracks you have opened stay open and rewards already paid stay paid (see [Medals](#medals)).
With it, all nine features the owner asked for after the port are done.
Version 6.10.0 polishes dirt and snow: instead of shaking the camera, loose ground now splashes **mud and snow onto the
screen** (round the edges, never over the middle; it slides off on asphalt, and Settings can turn it off); the dirt
and snow roads have **richer, less repetitive textures** (wheel ruts, puddles, pebbles, packed tracks, powder, ice,
glints); the **change from asphalt to dirt or snow is ragged and spread out** instead of a straight line; the
**barriers get dirty** along dirt and crusted with snow and ice along snow, and are **slidier** there; and the **brakes
work better on loose ground** (10-15 % shorter stops, no more spins when braking in a curve). The medal times and AI
opponents of the seven dirt and snow tracks are new; the other eight tracks are unchanged (see
[Road surfaces](#road-surfaces)).
Version 6.11.0 adds **car upgrades**, so money stays useful once all six cars are bought: every car has four parts,
the **engine** (power), the **tyres** (grip on asphalt), the **nitro** tank (bigger, refills faster) and **loose grip**
(grip on dirt and snow), three levels each (ten since 6.16.0), bought on the car page. The stat bars show what they add, the car shows
them too (bigger exhausts, yellow tyre rings, blue nitro bands, mud flaps), and the medal times and AI opponents stay
as they are, so upgrades make medals and wins easier (see [Upgrades](#upgrades)).
Version 6.12.0 adds **sound and music**. Every car's engine is synthesized live from its revs, throttle and gears,
and each of the six sounds like itself: a race V6, a high-revving four, a deep cross-plane V8, a turbo four that hisses
when you lift, a rattly buggy and a screaming V12, with the gear changes, the rev limiter, crackles on a lift and the
nitro's roar. The tyres squeal on asphalt, gravel crunches on dirt and snow on snow, the wind rises with speed, walls
bang and scrape and landings thump; the countdown, checkpoints, laps, the finish, a new medal or best time and an
opened track each have a sound; the menus click and the shop rings. Four music tracks play, one on the menus and three
in the races (by scenery). Settings has volume sliders for Master, Music, Effects and Engines and mutes the game while
its window is in the background (see [Sound and music](#sound-and-music)).
Version 6.13.0 adds **Race the field**: a full race against five AI drivers instead of one see-through car. They line
up ahead of you on a two-wide starting grid (you start last), each with a name, a car and colours of their own, and
the cars are **solid**: they bump, lean on each other and get pushed off line. The HUD shows your place (P3/6), the
gaps to the cars ahead and behind and the standings; at the finish the panel lists everyone's time and gap, the top
three stand on a **podium**, and your place pays money and points, more for a harder field (see
[Grid races](#grid-races)).
Version 6.14.0 adds **championships**: five cups of three tracks each (the Rookie Cup to the Grand Finale), raced back
to back against the same five AI drivers at a level you pick. Each race scores 10-8-6-5-4-3 points, the standings
between the races set the next grid (the leader starts on pole), the top three of the final standings stand on the
podium with **gold, silver and bronze trophies**, and the cup pays a big prize by your final place. The menu's **Cups**
button (or **T**) opens them and shows your **trophy cabinet** (see [Championships](#championships)).
Version 6.15.0 lets **the AI you train use nitro**: it sees its tank, learns where to fire it (out of the corners onto
the straights) and refills it by driving cleanly, as you do; Watch the AI shows its tank. **Races against AI cars have
no nitro** for anyone (Race the AI, Race the field, championships), and the HUD says so (see [Nitro](#nitro) and
[Training the AI](#training-the-ai)); since version 6.31.0 your nitro is back when you race a single AI.
Version 6.16.0 takes **upgrades to level 10**: every part of every car now has seven more levels, each adding a
little less than the one before and costing a lot more, so a fully upgraded car is a late-career goal (see
[Upgrades](#upgrades)).
Version 6.17.0 adds the terminal command **`reset everything`**: it puts the game back to a fresh install (money,
points, cars, upgrades, opened tracks, trophies, best times, medals, ghosts and your trained AI networks) and keeps
your settings. It asks first, and it writes a backup of the old save next to it, so it can be undone (see
[The terminal](#the-terminal) and [Saved data](#saved-data)).
Version 6.18.0 puts that reset on a button: **Settings → Reset all progress** asks twice and then does the same wipe,
no typing needed. In the terminal, a command that asks first now takes a plain `yes` as the answer.
Version 6.19.0 turns the menu around: you pick the **track** and **what to race** first (time trial, Race the AI, Race
the field or a cup), and the **car comes last**, on its own page with its upgrades and the car shop. In a
championship that page comes up before every race, so **you can change cars inside a cup**. The menu itself is
tidier for it: bigger track tiles, one block of race buttons, the AI's tools in one small row.
Version 6.20.0 gives the races a leaderboard in the way of the F1 games: a **timing tower** on the left of the screen
(at the top right since 6.27.0)
(place in a box, the car's colour, the driver's three-letter code, the gap to the leader) whose rows slide when the
order changes, and results and championship tables drawn as the same rows (see [Grid races](#grid-races)).
Version 6.21.0 adds a fifth upgrade, **weight**: every level makes the car 3 % lighter (level 10 about a fifth), so
the same engine, brakes and nitro move less car. It pulls harder, stops shorter and gets more out of the nitro (see
[Upgrades](#upgrades)).
Version 6.22.0 adds a seventh car, the **Apex**: an open-wheel formula car with front and rear wings. It is the
lightest car, with the most grip, the shortest braking and the sharpest steering, and the quickest on nine of the 15
tracks, but its slick tyres and rear-wheel drive make it the slowest on dirt and snow. It costs $40,000 (see
[The cars](#the-cars)).
Version 6.24.0 adds an eighth car, the **Quadra**: a boxy 1980s rally coupe in the style of the Group B cars, with
all-wheel drive and a five-cylinder turbo. It keeps the most grip of all on snow and ice and is the quickest car on
six of the nine tracks with loose road, among them the gravel and the ice stage, but one of the slowest on plain
asphalt. It costs $26,000 (see [The cars](#the-cars)).
Version 6.23.0 adds four **rally stages**, each on a road surface of its own with a new texture and a new scenery:
**Pine Ridge** (gravel through a pine forest), **Dune Sea** (soft sand over desert dunes), **Frozen Lake** (bare ice
and packed snow) and **Monsoon Trail** (deep mud through the jungle). They are point-to-point sprints of 3.2-3.9 km
with no street lamps and almost no asphalt, they come after Summit Rush as tracks 16 to 19, and a sixth championship,
the **Rally Cup**, runs all four (see [Tracks](#tracks) and [Road surfaces](#road-surfaces)). It also fixes a fault
in the physics that had been there since 6.10.0: braking on loose ground at the moment the front wheels went light
over a crest could break the car's state for good.

Version 6.25.0 makes the **AI opponents faster and closer**: every level is a step faster (the Rookie now at about
1.4 × the author time, the Expert at about the author time), the Elite drives flat out and beats the author time by
3-11 %, every AI car has every part at upgrade level 3, the networks were trained further in those cars, a field
race is 4 % from the slowest car to the fastest instead of 8 %, and two new drivers race the Apex and the Quadra
(see [Money, points and cars](#money-points-and-cars) and [Grid races](#grid-races)).

Version 6.26.0 adds a **minimap** to the race screen and splits every track into **three sectors**, in the way of the
F1 games: the minimap at the bottom right shows the track with the sector you are in, the ones you have done (green
when they are the fastest yet) and every car as a dot, with the sector times under it. The menu's new **Records**
button (or **R**) lists the fastest time through each sector of every track, by any car, with the car and its
upgrades (see [The minimap and sector records](#the-minimap-and-sector-records)).

Version 6.27.0 takes the **barriers away on the eleven tracks with dirt, snow, gravel, sand, ice or mud**: orange
**cones** stand along both edges instead, and beside the road there is a **run-off** you can drive on, up to 10 m wide,
of the track's loose ground. Each cone you knock over adds **0.5 s** to your time (the results count them) and
spoils the clean-driving combo; knocked cones fly off and stay down until a restart. The AI opponents on those tracks
were trained again without walls to lean on, and the medal times measured again. The checkpoint gates are gone (only
the start and finish gates stand; the checkpoints still count, and their split times read "SPLIT 1", "SPLIT 2") and
so is the CP counter; the **minimap** moved to the **top left**, under the lap plate, and the field race's **timing
tower** to the **top right**, above your place, best time and medal (see [Cones and run-off](#cones-and-run-off)).

Version 6.28.0 adds three **real grand-prix circuits** as tracks 20 to 22, traced from the real ones at their real
lengths: **Monaco** (3.35 km, between walls through a pastel harbour town, up to the Casino and round the tightest
hairpin in the game), **Silverstone** (5.85 km, the fast airfield circuit in English fields) and **Spielberg** (4.28 km,
the Austrian circuit on a Styrian hillside). Each has a scenery of its own, two laps, medal times and AI opponents for
every car, and together they make a seventh championship, the **Grand Prix Cup** (see
[The grand-prix circuits](#the-grand-prix-circuits-version-6280)).

Version 6.29.0 adds a ninth car, the **Sarthe**: a closed-cockpit Le Mans prototype in the style of the hybrid
endurance cars, with a name of its own (the region of the 24-hour race) and no badges of a real make. It has the
highest top speed of all, the quickest run to 200 km/h and wings that grip harder the faster it goes, and it is the
quickest car on eight tracks, the three grand-prix circuits among them, but long in hairpins and lost on dirt and snow.
It costs $50,000, the dearest car, and has its own engine sound, upgrades, AI opponents and a new driver in the field
races; the car page now shows three cards to a row (see [The cars](#the-cars)).
Version 6.30.0 pays **$1 for every millisecond under the author time**, once per track and car (a faster run later
pays only the extra), and **$1 for every 100 points** of a run's style score, every run (see
[Money, points and cars](#money-points-and-cars)).
Version 6.31.0 gives you **your nitro back in Race the AI**: a full tank, the gauge and clean-driving refills, while
the AI car still has none. Race the field and the cups stay without nitro for everyone (see [Nitro](#nitro)).
Version 6.32.0 keeps **top 10s** on every track: its ten fastest laps and ten fastest times through each sector, by any
car. A time that makes a list earns career points by its place, 25 for 1st down to 1 for 10th, shown on the finish
panel; the **Records** screen shows each track's four lists (see
[Top 10s](#top-10s-the-fastest-laps-and-sectors-version-6320)).
Version 6.33.0 adds **Le Mans**, the 24-hour circuit at its real length (13.63 km a lap, with the 6 km Mulsanne straight
and its two chicanes), as track 23, and **endurance races**: on any circuit, Race the field can be ten cars (you and
nine AI drivers) for **10, 20, 30 or 40 laps**, with a chequered flag that ends everyone's race when the leader finishes
(lapped cars finish a lap or more short), a pause on Esc and pay by place (see [Le Mans](#le-mans-version-6330) and
[Endurance races](#endurance-races-version-6330)).

Versions 6.34.0 to 6.43.0 add six more [upgrades](#upgrades) (the supercharger, the aero tune, the brakes, the
suspension, the wing and the nitro tune), four [tyre compounds](#tyres), [looks](#looks-version-6410) for every car, and a
page of their own for choosing the race and for the garage.

Version 7.0.0 is a **new menu, built again from the ground up**. Every page has the same frame: five tabs on top (**Race**,
**Garage**, **Cups**, **Records**, **AI lab**), photos of the tracks and the cars to pick from, one yellow button for the
next step, and the keys that work right now along the bottom. All of it works with the arrows, the mouse or a gamepad
(see [The menu](#the-menu)). It also repairs a fault that was there since 6.27.0: a best run that had knocked over a cone
saved a ghost that never drove.

Version 7.1.0 gives **the race itself** the same look. The [race display](#the-race-display) keeps to the edges of the
screen, so the road stays free. **Esc** opens a real [pause menu](#the-pause-menu): go on, restart, last checkpoint,
settings or leave. The [results](#the-results) say in big letters how it went, in a sentence or two what comes next, and in
tables what it paid. The gaps in a grid race's standings are now measured to the leader, so they always grow from row to
row.

Version 7.2.0 brings the last old screen into line, [training your AI](#training-the-ai). A page of its own asks how it
trains next, with the tracks as photos to tick and the few settings that matter; the rest waits under **Advanced**. While it
learns, the crowd drives in the middle, with the round, the best so far, the brain of one car and the score around it, and
every key along the bottom. It also repairs what didn't work: pausing with ↑ still down (you were accelerating) sent the
highlight running through the pause menu, in a grid race on a circuit the arrow keys and the gamepad couldn't reach the AI
drivers' level, a click on a car in training missed it, and the view from above showed only haze on the big tracks.
Loading an AI from a file now asks before it replaces the one the car has.

Version 7.3.0 adds [presets](#presets): keep up to three set-ups for each car, its tyres and its wing, under a name, and
load one on any track with one press.

Version 7.4.0 puts the newer upgrades **on the car**: the supercharger, the aero tune, the brakes, the suspension, the wing
and the nitro tune each have a piece of their own now, on all nine cars, and it grows with every level. The car on its stand
in the garage shows a level the moment you buy it (see [What you see on the car](#what-you-see-on-the-car)).

Version 7.5.0 teaches the AI to **brake**. The AI drivers used to take many corners off the outside wall, because a wall
slows a car faster than its brakes and cost them nothing. Now it costs them points while they learn, and they sense in time
how fast they can still be to make every corner ahead. The opponents can drive 540 different races between walls (nine cars,
twelve tracks, five levels): 507 of them now go from start to finish without touching one, it was 68, and they are as quick
as before. In a [grid race](#grid-races) the six cars together spend 2 seconds against the walls instead of 33, and cars side
by side keep more apart: a third of the hard knocks. An AI you train yourself learns to brake the same way
(see [Training the AI](#training-the-ai)); one you have already drives as it did until you train it further.

Version 7.6.0 hands you **the AI's training**: a driving style (Safe, Balanced, Fast), every number of its scoring and of
the rules that take a car out of a round, how it breeds (how far a change goes, how many of the best are kept, new random
cars, how often two parents are mixed), changes that grow smaller as it improves, a little variety at the start and in what
it senses, and stopping by itself after so many rounds. A **Tune** panel (T) changes how it breeds while it trains, and the
AI's file keeps every setting (see [Training the AI](#training-the-ai)).

![The track page: Coastal GP picked, the Vortex driving it at sunset behind the page. On top the tabs Race, Garage, Cups, Records and AI lab, $26,400 and 8,252 points; on the left the track's name, its difficulty and the yellow Race button; on the right the times to beat with the Vortex, bronze the next one, and the map; below, photos of all 23 tracks in two rows with the medals won and padlocks on the last nine, and the keys that work here](docs/screenshots/menu.png)

| Driving at night | After a grid race |
| --- | --- |
| ![Night Highway with the headlights on and the nitro burning, at 196 km/h. At the edges of the screen: lap 1 of 3, the clock with a split of +0.450 in red, the author time to beat with the best time and a score of 10,000 at x5, the map with two sectors done in green, and gear, speed, revs and nitro](docs/screenshots/driving.png) | ![The results of a grid race on Rookie Oval, 1st of 6 on the Pro grid: 2:04.183, a gold medal and New best, the top three cars on the podium with you on the highest step, the result with the gaps on the right, and along the bottom the yellow button Next track beside Retry, Garage and Menu](docs/screenshots/field-podium.png) |

![An AI learning to drive the Vortex on Lighthouse Bay: the crowd of cars on the way out of a bend, the one in the lead far ahead with the rays it measures the road with. On the left generation 29, 80 of 80 still driving, 26 that touched a wall, the best score 1,657 and the best time 0:50.567; on the right that car's brain at work and the score from round to round; along the bottom the speed, the camera and the buttons Done, Race it and Watch it](docs/screenshots/training.png)

## Play it on Windows

### The ready-made game (no installation)

1. Get `TrackRush-7.6.0-windows.zip`. It is made with the export steps in
   [Making the game files](#making-the-game-files-export); it is not stored in the repository
   itself (it is about 40 MB), so it is shared separately, for example attached to a release on
   the repository's GitHub **Releases** page.
2. Unzip it anywhere (right-click, **Extract All...**). You get `TrackRush.exe`,
   `libtrackrush.windows.template_release.x86_64.dll` and a short `README.txt`.
   **Keep the `.dll` file next to `TrackRush.exe`**: it is the fast AI training engine.
   Without it the game still runs, but AI training is about a hundred times slower
   (the game says so while it trains).
3. Double-click `TrackRush.exe`.

The game is not signed with a certificate, so the first time Windows may show a blue
**"Windows protected your PC"** (SmartScreen) box. Click **More info**, then **Run anyway**.

Nothing is installed and nothing is written next to the game: your best times, ghosts,
settings, money, cars and AI networks are kept in one save file (see [Saved data](#saved-data)).
To remove the game, delete the folder (and the save folder, if you want your records gone too).

### From the project, with Godot 4.7.2

This is how you run the game while working on it. Godot runs on Windows, Linux and macOS
(the fast AI training library is only built for Windows and Linux, see
[`native/README.md`](native/README.md); elsewhere training is slower).

1. Download Godot **4.7.2**, the standard version (not ".NET"), from its
   [release page](https://github.com/godotengine/godot/releases/tag/4.7.2-stable)
   (for Windows: `Godot_v4.7.2-stable_win64.exe.zip`). Unzip it; there is nothing to install.
2. Get this repository onto your computer (on GitHub: **Code**, **Download ZIP**, then unzip;
   or `git clone`).
3. Start Godot. In the Project Manager click **Import**, pick the `project.godot` file in the
   repository folder, then **Open**. The first time, Godot spends a few seconds importing the
   fonts and the icon.
4. Press **F5** (or the ▶ "Run Project" button at the top right). The game opens in its own window.

Use the same Godot version (4.7.2): an older one can't run the project, and a newer one may
offer to convert it.

## Playing

| Key | Gamepad | Action |
| --- | --- | --- |
| ↑ / W | RT (analogue) | Accelerate |
| ↓ / S | LT (analogue) | Brake, then reverse once stopped |
| ← → / A D | Left stick (analogue), d-pad ← → | Steer |
| Space | A | Handbrake (start a slide) |
| Shift (either one) | X or RB | Nitro (hold it) |
| R | View (Back on older pads) | Restart the run instantly |
| Enter / Backspace | B | Respawn at the last checkpoint (the timer keeps running) |
| G | Y | Show or hide the ghost of your best run |
| V | LB | The camera: behind the car, on the bonnet, in the cockpit |
| Esc | Menu (Start on older pads) | Pause: go on, restart, settings or leave |

Each run starts with a 3-2-1-GO countdown. Circuits are 3 laps (the grand-prix circuits 2, Le Mans 1), and a lap only
counts when you pass every checkpoint in order (since 6.27.0 the checkpoints have no gates you can see). At each
checkpoint your split comes up under the race time: how far you are ahead of your best run (green) or behind it (red).
Sprints have a long straight after the finish line, so you can brake to a stop. Then the [results](#the-results) come up;
**R** races again and **Esc** goes back to the menu.

**Three cameras:** **V** (**LB**) steps from behind the car to the bonnet and into the cockpit, in every race and in Watch the
AI. In the cockpit you sit where the driver sits, with the steering wheel and the displays working; the view looks a little into
the corners. The game remembers your choice (also **Camera** in the [settings](#settings)); after the finish the camera is behind
the car again.

**Drifting:** pull the handbrake (Space) into a corner to make the rear step out, then countersteer
and use the throttle to hold the slide. Braking hard while turning only tightens the line a little.

**Gamepad:** any controller Windows (or Linux) recognises as a game controller works; the buttons are
named as on an Xbox pad (on a PlayStation pad A is ✕, B is ○, X is □, Y is △ and LB is L1). Plug it in and a
short note confirms it. The stick and both triggers are analogue, with a small dead zone so a worn
stick doesn't drift; half-way on the stick gives about a third of full steering, for fine
corrections. Keyboard and gamepad can be used together (each control takes the stronger of the two).
While the gamepad is the last thing you used, the keys on screen are its buttons.

### The menu

(New in version 7.0.0.) Every page has the same frame. On top are the five tabs, your money and career points, and the
gear for the settings. Along the bottom are the keys that work right now; you can click them too. One button is yellow:
the next step. Enter, Space or **A** does it.

| Key | Gamepad | Action |
| --- | --- | --- |
| Arrows or W A S D | d-pad / left stick | Move around the page. What is picked is yellow; a white frame shows the button you are on |
| Enter or Space | A | The next step, or the button you are on |
| Esc or Backspace | B | Back (from the track page: leave the game, after asking) |
| Q / E | LB / RB | The tab to the left / right |
| C / Shift+C | Y | The next / previous car |
| U, T, R | | Straight to the garage, the cups, the records |
| O | Menu (Start on older pads) | The settings |
| H or ? | View (Back on older pads) | Every key and button of the game (Settings, **Controls**) |
| `` ` `` (the key under Esc) | | [The terminal](#the-terminal) (with a gamepad: Settings, **Game**, Terminal) |
| 1-9, 0, -, = | | On the track page: tracks 1 to 12 |
| 1-4 | | On the race page: the four kinds of race |
| 1-3 | | On the car page: your [presets](#presets) |
| P | X | On the car page: save the set-up as a preset, or edit the one in use |
| Tab | X | In the garage: upgrades or looks |
| Mouse | | A click picks; a click on what is already picked goes on with it |

**A race takes three steps: the track, the kind of race, the car.** Enter three times starts the kind of race you
picked last (at first a time trial) on the picked track with the picked car.

**1. The track.** The photos at the bottom are the 23 tracks: each has its number, the medal your best time with the picked
car has earned, **NEW** when it has just opened, or a padlock while it is still shut (see
[Unlocking tracks](#unlocking-tracks)). The picked one is built behind the page, with your car driving it. On the left are
what it is (circuit or sprint, laps, length and surfaces), its difficulty and what to expect; on the right, for the picked
car, your best time, the four medal times (ticked when won, the next one to win in yellow), your best score and the map.
**C** shows another car's times.

**2. The race.** Four cards, and each says what it pays you now:

- **Time trial**: you against the clock, for medals, records and score. Your best run can drive along as a
  [ghost](#your-ghost).
- **Duel**: one AI car beside you, see-through, so you can't touch it. Under the cards you pick the opponent, **Rookie** to
  **Elite**, each with the time it finishes in, or **My AI**, the one you trained for that car. (Before 7.0.0: Race the AI.)
- **Grid race**: five AI drivers on a starting grid with you, with solid cars. You pick their level and, on a circuit, the
  laps: the usual number, or 10 to 40 in an [endurance race](#endurance-races-version-6330) with ten cars. (Before 7.0.0:
  Race the field.)
- **Watch the AI**: it drives, with its sensors and its network on screen. This one also works on a track that is still
  shut.

**Choose car** goes on.

![The race page for Seaside Stunts, "Choose your race": four cards with a photo each, Time trial (Author pays $5,880), Duel (picked, "Beating Pro pays $2,730"), Grid race ("A win pays $3,150") and Watch the AI; under them the opponents Rookie to Elite with their times and My AI (not trained), and the yellow button Choose car](docs/screenshots/race-page.png)

**3. The car.** The photos are the nine cars, each with its medal and best time on this track, or its price with a padlock.
The picked one turns on its stand; drag it with the mouse to turn it yourself. The bars show what it can do with its
upgrades, and on the right are the [tyres](#tyres) and the [wing](#the-wing) for this track, with the car's
[presets](#presets) under them. **Start** (or **Watch**, or a cup's **Race**) begins; for a car that isn't yours the button
buys it. The **Garage** button (U) opens the garage, and Back returns here.

![The car page before a duel on Seaside Stunts: the yellow Vortex with its magenta underglow on the stand, its six bars from 380 km/h to 3.9 s of nitro, Start and Garage, on the right the set-up with the tyres (Medium), the wing (2 of 5) and the presets All-round (in use), Sprint and an empty place, below the nine cars with their times, medals and prices](docs/screenshots/car-page.png)

#### The garage

The picked car on its stand as it is now, with its paint, livery and underglow and
[a piece for every upgrade](#what-you-see-on-the-car) you bought; drag it to turn it. The list has every part with its levels and the price of the next one: green when you can pay it, grey when not,
**Full** at the top level. The parts that need another one first stand under it with what they need ("Nitro 5"). On the right
is the part you are on: what it does now, what the next level does, the car's bars with the gain in green, and the button
that buys the level. **Tab** (or **X**) changes to the car's [looks](#looks-version-6410), and the photos at the bottom to
another car.

![The garage for the Thunder: the list of eleven parts with their levels and prices (engine and brakes Full, the nitro tune waiting for Nitro 5), the blue Thunder with a cyan underglow on its stand, purple springs in its front wings, red calipers behind the spokes and a second plane on its wing, and on the right the nitro at level 4 of 10, "Now +38 % tank and refill, Level 5 +45 %", the bars and Buy $10,550](docs/screenshots/garage.png)

#### The other tabs

- **Cups**: the [championships](#championships) with their races and your trophies, or the standings of the one you are in.
- **Records**: the [ten fastest laps and sectors](#top-10s-the-fastest-laps-and-sectors-version-6320) of every track.
- **AI lab**: each car's [own AI](#training-the-ai): train it, watch it, race it, save it to a file or load one.
- The gear: the [settings](#settings).

### The race display

(New in version 7.1.0.) What you need while you drive stands at the edges; the middle belongs to the road.

| Where | What it shows |
| --- | --- |
| Top left | The lap, or on a sprint how far it still is. In a grid race also your place (**P3**, in yellow) and the [standings](#grid-races) |
| Top middle | The race time. Under it, for two seconds after each checkpoint, the split against your best run: green when you are faster, red when you are slower. The rest of the time the gaps: ▲ to the car ahead, ▼ to the car behind, or to the AI in a duel. Short notes come under that |
| Top right | What you are driving for: the next medal and its time (struck through once the clock has passed it, ticked when you have it), your best time, and your score with its combo. Under it the drift, jump or wall contact going on, and the points just won or lost. In an endurance race the last and the best lap take the medal's place, and the tyres join them once they wear |
| Bottom left | The [map](#the-minimap-and-sector-records) with its three sectors, their times and every car |
| Bottom right | The gear, the speed, the revs (the red end is where the car changes up) and the [nitro](#nitro) tank in light blue |

Before the start a card at the bottom names the track, the race and the car, with the keys that drive it (or the
gamepad's buttons, when that is what you used last). The mouse pointer hides while you drive. **Interface size** in the
[settings](#settings) makes the whole display smaller.

### The pause menu

**Esc** (**Menu** on a gamepad) stops the race: nothing moves, the clock stands still and the engines go quiet. Pick with
↑ ↓ and Enter, or with the mouse:

- **Resume** goes on where you stopped. Esc again does the same.
- **Restart** starts the race again from the line. **R** does it too, here and while you drive.
- **Last checkpoint** puts the car back there, with the speed it had; the clock runs on.
- **Settings** (**O**) opens the [settings](#settings). What you change counts at once, the graphics too.
- **Quit to the menu** leaves the race. In a cup it is **Quit to the standings**, and the race waits for you there; in a
  race you started while an AI trains it is **Back to training**.

On the right are how the race stands and every key for driving, so you don't have to leave a race to look one up.

![The pause menu on Mountain Pass with the Drifter: Resume lit in yellow, under it Restart, Last checkpoint, Settings and Quit to the menu; on the right the time so far, the best time and the author medal with a tick, and every key for driving, on the keyboard and on the gamepad](docs/screenshots/pause.png)

### The results

A second after the finish the results come up (Enter or Esc brings them at once). Big is what counts: your **time**, your
**place** in a grid race, **You win** or **You lose** in a duel. Under it are the medal, **New best** when it is one, and in
a sentence or two what comes next: how far the next medal is, the track you have just opened, the cones you knocked over,
new sector records. The tables on the right have the rest; **Tab** (**RB** on a gamepad) goes from one to the next:

- **Earned**: what each medal, win, place and top-10 time and the score paid, and what you have now.
- **Score**: where the points came from, and how much nitro they put back.
- **Laps** (on a sprint **Sectors**): every lap with its three sectors, the fastest one in green.
- **Result** (grid races): the order across the line with the gaps, filled in as the others finish.
- **Standings** (after the last race of a cup): the final table with everybody's places.

Along the bottom is what you can do now, the next step in yellow:

| Key | Gamepad | Button |
| --- | --- | --- |
| Enter | A | The yellow one: **Next track** when it went well (a time trial: you have a medal here; a duel: you won it; a grid race: you came in the first three) and that track is open, else **Retry** |
| R | View (Back on older pads) | **Retry** |
| N | X | **Next track** |
| U | Y | **Garage** |
| Esc | B | **Menu** |

In a cup the button is **Standings**: the table so far, and the next race. After [watching the AI](#watching-and-racing-the-ai) the
yellow one is **Race it**, a duel against the AI you just watched.

![The results of a duel on Rookie Oval, You win: 2:02.817, a gold medal and New best, "Hairpin Valley is now open." and records in all three sectors; on the right what it earned, three medals, the win against the Pro AI, the score and twelve top-10 times, $3,342 and 337 points in all; below the yellow button Next track, Retry, Garage and Menu](docs/screenshots/finish.png)

### The cars

There are nine cars. Each handles differently and has its own best times, ghosts, medals and best scores.

- **Racer** (red, the default): the all-rounder. Quick, grippy and stable, never far off the pace anywhere.
- **Kestrel** (yellow): light and nimble. Strong grip, short braking and the quickest launch, but a low
  top speed. Of the first four cars it is the quickest on twisty tracks (Hairpin Valley, Technical Trial, Canyon Run,
  Lighthouse Bay).
- **Thunder** (blue): heavy and brutal. Huge power and the highest top speed; its downforce makes it grip better
  the faster it goes, so slow corners need patience. Of the first four cars it is the quickest where the straights
  are long (Banked Speedway, Grand Marathon, Night Highway).
- **Drifter** (teal): a loose rally car. It slides on demand, holds long drifts and lands jumps without losing
  speed. It is the quickest of the first four cars over the jumps (Ramp Rally, Seaside Stunts) and scores drift
  points easily; on dirt and snow it keeps a little more grip than the Racer.
- **Dune** (green): an open buggy on big tyres. Soft and forgiving: strong grip in slow corners, traction on all
  four wheels, gentle slides that are easy to catch and soft landings, but the lowest top speed, so it is the slowest
  car on tarmac. On dirt it keeps far more grip than any other car (97 % of it; 72 % on snow, where only the Quadra
  keeps more), which makes it the quickest car on Forest Rally, Hairpin Valley, Canyon Run and the mud stage (Monsoon
  Trail), and second to the Quadra on the sand stage (Dune Sea). It is the easiest car to drive cleanly.
- **Vortex** (orange): a mid-engine hypercar. The most power, the highest top speed of the first eight cars and strong grip at
  speed, but light and twitchy at the limit, and its nitro tank lasts only 3 s. In the medal autopilot's hands it is
  third, behind the Sarthe and the Apex, on most tracks with little or no loose road, second to the Sarthe on Banked
  Speedway and the quickest on Mountain Pass (by 0.1 s); on dirt and snow it keeps little of its grip. In your hands it rewards precise driving.
- **Apex** (white and red, version 6.22.0): an open-wheel formula car with front and rear wings, the dearest
  car until the Sarthe ($40,000). At 780 kg it is the lightest, with the most grip (2.05 g in a slow corner), the shortest braking
  (20.7 m from 100 km/h) and the sharpest steering, and its wings press it onto the road harder the faster it goes
  (2.42 g on a 120 m circle, where the next best car holds 1.75 g). Off the line its rear tyres are already at their
  limit, so its nitro is for the straights: from 150 km/h three seconds of it add 20 km/h.
  Its top speed is middling (the wings drag), so the Vortex still beats it on Banked Speedway. It has rear-wheel
  drive and slick tyres: on dirt and snow it keeps the least grip of all (45 % and 34 %) and needs 7 s to reach
  100 km/h on dirt. In the medal autopilot's hands it is the quickest car on Technical Trial, Coastal GP and Lighthouse
  Bay (by 1 to 6 %), second to the Sarthe on the other all-asphalt tracks but Banked Speedway, and the slowest on Forest
  Rally, Summit Rush, Pine Ridge and Dune Sea, 21 to 24 % behind.
- **Quadra** (white and yellow, version 6.24.0): a boxy 1980s rally coupe in the style of the Group B cars: slab
  sides, box wheel arches, a big wing on the boot lid and four rally lamps on the air dam. All four wheels are
  driven, half the drive to each axle, by a five-cylinder turbo with short gears, so it claws out of slow corners on
  any ground and only the Kestrel launches harder. It keeps 84 % of its grip on dirt and 82 % on snow, the most of
  any car there, stops the shortest on snow and lands jumps softly. It is draggy and its top speed is low
  (244.9 km/h), and with all-wheel drive it pulls itself straight, so drifts are short. In the medal autopilot's hands
  it is the quickest car on Ramp Rally, Northern Lights, Summit Rush, Pine Ridge, Dune Sea and Frozen Lake (by 2 to
  7 %) and second to the Dune on Forest Rally (since version 6.27.0, without the barriers to lean on, the Dune is
  quicker on Hairpin Valley and Monsoon Trail too); on the all-asphalt tracks it is about level with the Racer on the
  twisty ones and seventh or eighth of the nine overall. It costs $26,000.
- **Sarthe** (black and lime, version 6.29.0): a closed-cockpit Le Mans prototype, named after the French region
  where the 24-hour race is run; its own design, with no badges of a real make. Long, low and wide, with tall front
  wheel arches, a bubble cockpit and a shark fin down to a wide rear wing. A hybrid: the engine drives the rear wheels
  and an electric motor the front ones (30 % of the drive), so it has the highest top speed of all (335.9 km/h),
  reaches 200 km/h quicker than any other car (5.82 s) and its boost lasts 6 s, as long as the Thunder's. Its wings
  press it down harder the faster it goes (2.34 g on the 120 m circle, second only to the Apex), and it stops almost
  as short (23.7 m from 100 km/h). It is long, so it is slow to turn into hairpins, and on its slick tyres it keeps
  half its grip on dirt and 38 % on snow. In the medal autopilot's hands it is the quickest car on eight tracks
  (Rookie Oval, Banked Speedway, Grand Marathon, Night Highway, Seaside Stunts and the three grand-prix circuits) by
  1 to 2.7 %, second to the Apex on the other three all-asphalt tracks and to the Dune on Canyon Run, and sixth to
  ninth on the tracks with the most loose road (last on Northern Lights, 31 % behind the Quadra). It costs $50,000,
  the dearest car.

| Car | Mass | 0-100 km/h | 0-200 km/h (with nitro) | Top speed (with nitro) | Nitro tank | 100-0 km/h | Cornering grip, 30 m / 120 m circle | Drift held |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Racer | 1,250 kg | 2.70 s | 9.78 s (7.57 s) | 277.7 km/h (291.8) | 5 s | 30.7 m | 1.68 g / 1.58 g | 0.83 s |
| Kestrel | 950 kg | 2.43 s | 11.28 s (9.78 s) | 230.2 km/h (239.8) | 4 s | 27.7 m | 1.78 g / 1.59 g | 0.75 s |
| Thunder | 1,650 kg | 2.68 s | 8.20 s (6.08 s) | 312.7 km/h (328.9) | 6 s | 33.8 m | 1.47 g / 1.56 g | 1.07 s |
| Drifter | 1,150 kg | 2.50 s | 9.23 s (7.57 s) | 264.3 km/h (278.9) | 5 s | 33.1 m | 1.59 g / 1.52 g | 1.63 s |
| Dune | 1,100 kg | 2.87 s | 12.68 s (10.88 s) | 222.4 km/h (232.9) | 5 s | 31.7 m | 1.71 g / 1.43 g | 0.60 s |
| Vortex | 1,150 kg | 2.57 s | 6.22 s (5.47 s) | 321.4 km/h (338.1) | 3 s | 28.8 m | 1.68 g / 1.75 g | 1.22 s |
| Apex | 780 kg | 2.58 s | 6.32 s (6.20 s) | 283.9 km/h (298.0) | 3.5 s | 20.7 m | 2.05 g / 2.42 g | 1.02 s |
| Quadra | 1,090 kg | 2.47 s | 8.93 s (7.58 s) | 244.9 km/h (258.5) | 4.5 s | 31.2 m | 1.62 g / 1.52 g | 0.65 s |
| Sarthe | 950 kg | 2.50 s | 5.82 s (4.40 s) | 335.9 km/h (346.2) | 6 s | 23.7 m | 1.86 g / 2.34 g | 0.93 s |

![The Apex on Coastal GP at dusk: a white formula car with red wings and a red stripe down its nose, open wheels on black wishbones, the driver in a yellow helmet turning in, the lamp in the nose lit](docs/screenshots/apex.png)

![The Quadra on the gravel of Pine Ridge, from the side: a white, boxy rally coupe with a yellow band along the doors and down the bonnet, box wheel arches over white wheels, yellow mud flaps, a big wing on the boot lid and rally lamps at the front](docs/screenshots/quadra.png)

![The Sarthe on Spielberg with snowy peaks behind, from the front: a long, low black endurance prototype with tall front wheel arches and slim lamps, a lime stripe down the nose, a narrow glass bubble cockpit, a shark fin down the tail to a wide rear wing with lime end plates, and the number 24 on its side](docs/screenshots/sarthe.png)

The numbers are measured with the game's own physics (`tools/car_stats.gd`, see [Tests and tools](#tests-and-tools)).
"Drift held" is how long a keyboard driver typically keeps a handbrake slide going. The car page shows the same
as six bars (speed, acceleration, grip, brakes, drift, nitro). The numbers are for asphalt; on dirt and snow every car grips,
brakes and accelerates less (see [Road surfaces](#road-surfaces)). On the 120 m circle the Apex laps at
192 km/h: there it runs out of engine before its tyres run out of grip (better tyres don't raise that number, a
stronger engine or less weight does).

**Picking a car:** it is the last step to a race, on the [car page](#the-menu): ← → go through the nine photos, a click
picks one, and **C** / **Shift+C** (**Y** on a gamepad) change the car on every page. The choice is remembered. A new
player owns only the Racer; the other cars show their price and a padlock, and with one of them picked the yellow button
buys it, after asking (see [Money, points and cars](#money-points-and-cars)). The medals on the track photos, the medal
times and the AI follow the picked car: each car has its own AI network (see [Training the AI](#training-the-ai)).

**The models.** Every car is drawn in detail: tyres with tread grooves, spoked rims in the car's own style, brake
discs and calipers, suspension arms (with coil springs on the Dune and push rods on the Apex) that you can see working, head and tail lights,
mirrors, vents, panel lines, wings and exhausts, and its race number on the doors (on the nose of the Apex). The Quadra has square lamps in a black grille, four round rally lamps, mud flaps and white wheels. The Sarthe has slim LED strips for lamps, a bubble cockpit, a shark fin down to its rear wing, canards and a diffuser. The wheels spin with the car's
speed and the front ones steer; the body squats when you accelerate, dives under braking, leans out of corners and
sinks onto its springs when it lands, while the wheels stay on the road (and hang down in the air). The Vortex's
rear wing tilts up as an air brake. A driver sits in every car: the steering wheel turns with the front wheels and
the arms follow it, the head looks into the corners and leans against the cornering force, the body rocks under
braking and acceleration and bumps on landings, and at the finish the driver pumps a fist. The brake lights glow
brighter when you brake. On night tracks (and at dusk) the headlights light the road ahead: two real lights on
High graphics, one on Medium, and a cheap glow on the road on Low. Each car is a single mesh, so it costs only a
few draw calls; the Low setting uses a lighter version of it, and the AI training fleet a much simpler one.

### Nitro

Hold **Shift** (or **X** / **RB** on a gamepad) to burn nitro: it adds a strong push on top of the engine, with
blue flames from the exhausts and a slight camera kick. A full tank lasts 4-6 s depending on the car and is
worth roughly 0.3-0.5 s on a long straight. Nitro only works on the ground and going forwards: it does nothing in
the air, in reverse, while braking or while the handbrake is held. Holding nitro alone also opens the throttle.

The light-blue **NITRO** bar at the bottom right is the tank: it glows while you boost, its name turns red when it is
low, and it reads NITRO EMPTY when nothing is left. Every run starts with a full tank, and a respawn keeps what
is left. The tank is **refilled by points** (see below): every 16,000 points you bank put one full tank back, so
a clean lap refills about half a tank to a full one, depending on the track, and drifts and jumps fill it faster.
Penalties take nothing out of the tank, and points banked at the finish refill nothing (the race is over).
The nitro upgrade makes the tank last longer and refill faster (see [Upgrades](#upgrades)), and from nitro level 5 the
[nitro tune](#the-nitro-tune) makes the push itself stronger.

**Nitro against a single AI** (version 6.31.0). In a duel, at any level and against My AI, you have your nitro, as in a
time trial: a full tank at the start, and clean driving refills it. The AI car
has none (its tank is empty and nothing refills it), as from version 6.15.0: the opponents' levels were measured
without nitro, so the nitro is your edge.

**No nitro in grid races** (version 6.15.0). In a grid race and in the cups nobody has nitro, you included: every car
starts with an empty tank and nothing refills it. The bar reads "No nitro in grid races" there, and the race page says so
before you start. Your time still counts for medals, records and
opening tracks. Time trials, duels, your own ghost, Watch the AI and training keep the nitro.

### Points for clean driving

Each run you drive scores style points:

| What | Points |
| --- | --- |
| Clean checkpoint (no wall contact or respawn since the last one; the lap line and the finish count too) | 500 × the combo |
| Combo | starts at x1 and goes up by one with every clean checkpoint in a row, up to x5; a wall contact or a respawn puts it back to x1 |
| Drift (a slide of 12° or more above 43 km/h, at least 0.6 s, ending without a wall contact or a spin) | about 600 a second at 30° and 90 km/h, more for more angle and speed, doubling over the first 3 s |
| Air (a jump of 0.5 s or more, landed straight with no wall contact right after) | 500 a second in the air |
| Close call (within 0.5 m of a wall above 108 km/h without touching it) | 250 |
| Clean lap / clean run (no wall contact or respawn) | +2,000 / +5,000 |
| Wall contact | −150, plus 25 for every m/s of speed lost into the wall and 200 a second of scraping after the first 0.5 s, at most −1,500 |
| Respawn | −500 |

Drifts, jumps and close calls only count on new road: after a respawn (or if you turn round and drive back),
the stretch you have already driven scores none of them again until you are past the furthest point you had
reached. The score never goes below zero.

The score stands at the top right of the race display, with the combo before it. The row below shows the drift,
jump or wall contact going on right now, and a short line comes up for every gain and loss. The results' **Score** table
has the total, where it came from and how much nitro it put back. Your **best score is saved for each track and
car** and shown on the track page. Clean driving pays most: one wall hit costs the combo and the clean
lap and clean run bonuses, often 10,000-15,000 points in all.

### The minimap and sector records

Since version 6.26.0 every track is split into **three sectors** of the same length, **S1**, **S2** and **S3**, as in
the F1 games: on a circuit from the start line to a third of the lap, to two thirds and back to the line; on a sprint
from the start to the finish the same way. Each sector is timed as you cross its end, so the three sectors of a lap
add up to the lap time (the first sector of a race starts at GO, from a standstill; later laps start it at full speed).

During a race the **map** at the bottom left shows the track from above: the road you have driven this lap in white, a
sector you drove faster than anyone so far (with any car) in green, and the road to come in grey. Your car is the yellow
dot with a dark rim, the others (the AI's car, or everybody on the grid) are dots in their colours. Along the foot of the
map are the lap's sector times: green for a new record, white for a slower time, and in grey the record to beat for the
sectors still to come (a dash when there is none). After the last sector the lap's times stay up for a few seconds.

Your fastest time through each sector of each track is kept with the car and its upgrades, whatever race you drove it
in (a time trial, a duel, a grid race or a cup), so a record can come from a lap that was not your best overall.
The results say when a run set new ones ("Sector records: S1, S3."). The menu's **Records** tab (or **R**) shows
them at the top of the track's three sector lists (see [Top 10s](#top-10s-the-fastest-laps-and-sectors-version-6320)), and
**Your best sectors together** adds the three up: the lap you could drive. Point at a row for the car's upgrades (a code such
as `E3 T3 N0 L3 W2` for engine, tyres, nitro, loose grip and weight; **stock** for none) and the date. Watch the AI and the
AI's own runs set no records. Like best times, the records stop counting when the physics or the track changes, and
**Start over** in the settings clears them.

![The Apex at 265 km/h on Silverstone: at the bottom left the map with the first two sectors done in green, the third being driven in white and the car as a yellow dot, under it S1 43.300, S2 35.400 and a dash for S3; under the race clock a split of -0.717 in green](docs/screenshots/minimap.png)

### Top 10s: the fastest laps and sectors (version 6.32.0)

Every track keeps **four top-10 lists**: its ten fastest **laps** and the ten fastest times through each of its three
**sectors**, by any car, from every race you drive yourself (a time trial, a duel, a grid race or a cup; Watch the AI
and training don't count). A time that makes a list earns **career points by its place**, as F1 scores a race:

| Place | 1st | 2nd | 3rd | 4th | 5th | 6th | 7th | 8th | 9th | 10th |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Points | 25 | 18 | 15 | 12 | 10 | 8 | 6 | 4 | 2 | 1 |

- **Every lap counts**, the first one (from a standstill) as much as the rest, and one run can put several laps or
  sectors in a list. A sprint's lap is its whole run, start to finish.
- A run's times go in fastest first and each is paid by the place it holds once the run is in: two laps under the
  list's best take 1st and 2nd (25 + 18). A time equal to one already listed goes below it. Times pushed off the
  bottom keep what they earned, and a list never pays twice for the same time.
- The results' **Earned** table has one row for what the lists paid, points only ("Top 10, 12 times, best 1st: +232"; point
  at it for each list). A run you restart or leave counts too (its finished laps and
  sectors): the points are paid there and then, and after a restart the race display says so for a few seconds
  ("Top 10: 1 lap, 2 sector times, +33 points").
- The 1st place of a sector list is that sector's record (see [The minimap and sector records](#the-minimap-and-sector-records)).
- **Your times from before 6.32.0** start the lists, paying nothing: the laps of each car's best run on the track
  and the sector records. So the first run after updating earns points for beating your own earlier laps, not for
  filling empty lists.

The **Records** tab (or **R**) shows the picked track's four lists side by side, each place with its car and time; the
photos below pick another track. A shut track has no records yet. Enter goes to that track's races.

![The Records page for Banked Speedway: the four lists, fastest laps and sectors 1 to 3, with places 1 to 8 taken by the Racer and the Kestrel and 9 and 10 still free, "Your best sectors together 0:40.823" at the top right, the photos of the 23 tracks below, and at the bottom right what the places pay](docs/screenshots/sector-records.png)

### Medals

Every track has four medal times for every car, as in Trackmania: **author**, **gold**, **silver** and **bronze**.
The track page shows the picked track's medal times for the picked car (the ones you have won are ticked, the next one
is yellow) and, on each track's photo, the medal your best time with that car has earned. During a race the next medal to
aim for is the yellow row at the top right: it is struck through once the clock has passed it, and ticked when you beat
it. The results show the medal the run earned and how far you are from the next.

Gold, silver and bronze are 6 %, 20 % and 30 % slower than the author time, rounded up to a whole second (for
example the Racer's Rookie Oval medals are 2:01.867, 2:10, 2:27 and 2:39). Author times:

| Track | Racer | Kestrel | Thunder | Drifter | Dune | Vortex | Apex | Quadra | Sarthe |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Rookie Oval | 2:01.867 | 2:05.550 | 2:01.867 | 2:04.367 | 2:09.683 | 1:52.250 | 1:40.967 | 2:04.367 | 1:39.250 |
| Hairpin Valley | 4:10.050 | 3:50.200 | 4:56.700 | 4:01.650 | 3:48.300 | 4:11.517 | 4:13.083 | 4:18.933 | 4:07.567 |
| Ramp Rally | 3:03.800 | 3:04.050 | 3:15.700 | 3:08.717 | 3:00.333 | 3:15.700 | 3:14.283 | 2:56.583 | 3:04.917 |
| Banked Speedway | 2:01.017 | 2:17.317 | 1:55.450 | 2:04.017 | 2:23.150 | 1:48.600 | 1:54.550 | 2:10.850 | 1:46.333 |
| Technical Trial | 3:50.300 | 3:46.467 | 3:52.567 | 3:50.067 | 3:52.117 | 3:35.650 | 3:26.417 | 3:52.117 | 3:28.500 |
| Grand Marathon | 2:30.667 | 2:33.000 | 2:29.483 | 2:32.283 | 2:39.033 | 2:19.267 | 2:15.117 | 2:33.017 | 2:12.250 |
| Coastal GP | 3:07.950 | 3:09.750 | 3:13.283 | 3:09.533 | 3:16.167 | 2:54.900 | 2:43.417 | 3:10.633 | 2:45.050 |
| Mountain Pass | 1:51.350 | 1:50.533 | 1:57.333 | 1:52.867 | 1:53.317 | 1:49.600 | 1:49.717 | 1:50.150 | 1:52.267 |
| Canyon Run | 4:34.333 | 4:32.617 | 4:59.633 | 4:37.133 | 4:30.383 | 4:42.083 | 4:34.550 | 4:44.717 | 4:31.233 |
| Night Highway | 3:15.450 | 3:19.050 | 3:15.050 | 3:16.367 | 3:24.583 | 2:58.767 | 2:52.467 | 3:17.367 | 2:49.550 |
| Lighthouse Bay | 2:38.067 | 2:37.433 | 2:40.467 | 2:40.817 | 2:43.533 | 2:28.617 | 2:07.350 | 2:41.417 | 2:14.950 |
| Seaside Stunts | 1:08.233 | 1:09.650 | 1:08.617 | 1:07.967 | 1:10.500 | 1:01.433 | 0:58.550 | 1:07.567 | 0:57.200 |
| Forest Rally | 3:20.733 | 3:17.283 | 3:38.517 | 3:17.983 | 3:06.533 | 3:39.583 | 3:51.150 | 3:07.050 | 3:41.767 |
| Northern Lights | 3:17.083 | 3:09.183 | 3:41.067 | 3:09.700 | 3:02.917 | 3:41.917 | 3:41.800 | 2:51.283 | 3:44.467 |
| Summit Rush | 1:50.650 | 1:49.300 | 2:02.200 | 1:49.267 | 1:45.067 | 2:01.183 | 2:03.683 | 1:41.800 | 2:01.617 |
| Pine Ridge | 1:21.883 | 1:22.950 | 1:31.900 | 1:22.400 | 1:18.900 | 1:29.850 | 1:32.800 | 1:16.733 | 1:28.333 |
| Dune Sea | 1:33.383 | 1:31.433 | 1:42.650 | 1:32.033 | 1:28.917 | 1:43.417 | 1:48.450 | 1:27.367 | 1:44.800 |
| Frozen Lake | 1:51.650 | 1:45.983 | 2:42.550 | 1:48.567 | 1:38.050 | 2:08.800 | 2:11.817 | 1:34.750 | 2:12.500 |
| Monsoon Trail | 1:41.733 | 1:38.283 | 2:08.550 | 1:45.683 | 1:35.033 | 1:52.500 | 2:01.350 | 1:43.133 | 1:58.517 |
| Monaco | 3:20.017 | 3:18.717 | 3:21.483 | 3:19.917 | 3:24.083 | 3:07.983 | 3:04.533 | 3:18.183 | 3:01.550 |
| Silverstone | 4:25.533 | 4:26.683 | 4:26.300 | 4:27.033 | 4:34.983 | 4:05.133 | 3:48.633 | 4:28.867 | 3:46.300 |
| Spielberg | 3:11.667 | 3:14.317 | 3:12.367 | 3:12.633 | 3:20.033 | 2:56.000 | 2:52.550 | 3:12.733 | 2:47.950 |

The times are for the full race you drive (3 laps, 2 on the grand-prix circuits, or the whole sprint), from a standing start with a full
nitro tank. The author time is the fastest of 50 runs of a simple autopilot with different cornering
settings, driving each car with the same physics as you: it burns nitro on the straights and its points
refill the tank as yours do (`tools/medals.gd`, see [Tests and tools](#tests-and-tools)). The autopilot only
follows the centre line and uses nitro simply, so a driver with a real racing line and good nitro timing can beat
even the author time. A medal counts to the millisecond the race display shows. (On the six all-asphalt tracks that are still
the browser version's layouts the first four cars' author, gold and silver times are the browser version's; its bronze
is 1.5 × the author time. Hairpin Valley, Ramp Rally,
Mountain Pass and Canyon Run got dirt or snow in version 6.3.0 and new times, 0.8-37 s slower than before depending on
the car: see [Road surfaces](#road-surfaces). Hairpin Valley, Technical Trial, Grand Marathon, Mountain Pass and Canyon
Run got rounder, wider hairpins in version 6.6.0 and new times again: see [Tracks](#tracks). The Dune, the Vortex,
the Apex, the Quadra, the Sarthe, the three tracks of version 6.4.0, the four stages of version 6.23.0 and the three grand-prix
circuits of version 6.28.0 exist only in this version.)

**The faster bronze (version 6.9.0).** Until version 6.8.0 bronze was 1.5 × the author time; it is 1.3 × now, 13 to
54 s faster depending on the track and car. The medals your best times hold are worked out from the times when they
are shown, so the menu, the race display and `status` use the new bronze at once. A best time that was a bronze before and is
slower than the new bronze holds no medal now (the race then aims at the new bronze); nothing else is taken away:

- the tracks it opened stay open (the save file keeps them; from now on a track opens at the new bronze), and
- the money and points it paid stay yours, and a new bronze there pays nothing again (it was paid); silver and better
  pay as before.

A save from version 6.7.0 or older (from before tracks opened one at a time) still opens every track it has a best
time on, but the track after one opens only for a time under today's bronze.

### Unlocking tracks

The tracks open one at a time, in the menu's order. A new career starts with **Rookie Oval**; a **bronze medal or
better** on a track opens the next one. Any car counts (a bronze with the Kestrel opens the next track for every car),
and so does a bronze won while racing an AI opponent. The results say so ("Hairpin Valley is now open."), their yellow
button goes on to it, and on the track page its photo says **NEW** until you pick it or leave the menu.

- **An opened track stays open for good**, even when a later version makes a medal faster or changes the track (the
  save file keeps the list of opened tracks).
- A **shut track** can still be picked. Its photo shows a padlock, the page says what opens it ("Win bronze or better on
  Rookie Oval to open it"), and the yellow button goes to the track where you win that medal. Only **Watch the AI** is on
  offer there.
- **Watch the AI** and training work on every track, open or not (they pay nothing). **Race it** while an AI trains
  needs an open track, **Watch it** works anywhere.
- The terminal's `unlock tracks` (or `unlock all`) opens every track at once (see [The terminal](#the-terminal)).

![Pine Ridge picked while it is still shut: "Win bronze or better on Summit Rush to open it. Northern Lights comes first.", the yellow button Go to Northern Lights and beside it Watch the AI; below, the photos with the padlocks from track 15 on](docs/screenshots/locked.png)

A save from an earlier version (when every track was open) keeps every track you have a best time on, with any car
(including best times kept from an older version of a track), and opens the track after every one where a best time
is bronze or better against today's bronze time.

A save from before version 6.23.0 knows 15 tracks. When the game loads it, the four stages are added after Summit
Rush: if you already hold a bronze or better there, **Pine Ridge is open** straight away; otherwise it opens with
your next bronze on Summit Rush. Dune Sea, Frozen Lake and Monsoon Trail then open one after the other as usual.

### Money, points and cars

Beating medal times and AI opponents pays **money** and **career points**. Money buys cars; points are your career
total (they buy nothing and are not the style score of one run). The bar on top of the menu shows both, the race page says
what each race would pay now, and the [results](#the-results) list what a run earned and why.

| Reward (on Rookie Oval) | Money | Points |
| --- | --- | --- |
| Bronze / silver / gold / author medal | $300 / $500 / $800 / $1,200 | 10 / 20 / 40 / 80 |
| Beat the Rookie / Amateur / Pro / Expert / Elite AI | $200 / $400 / $700 / $1,100 / $1,600 | 5 / 10 / 20 / 40 / 80 |

- **Each reward is paid once** per track, car and medal (or AI level). A better medal later pays only what is new,
  the same result again pays nothing (the results say what was paid before).
- A medal pays the medals below it too (a first gold pays bronze, silver and gold), and beating an AI pays the
  easier levels on that track with that car as well (they are slower).
- **Later tracks pay more**: track 2 pays 10 % more than Rookie Oval, track 15 (Summit Rush) 140 % more, track 19 (Monsoon Trail) 180 % more, track 22 (Spielberg) 210 % more, track 23 (Le Mans) 220 % more.
- **Endurance races pay by place** (version 6.33.0), scaled by their laps (see [Endurance races](#endurance-races-version-6330)).
- Each car earns on its own: a gold with the Kestrel pays again after a gold with the Racer.
- **Under the author time** (version 6.30.0): every millisecond you beat the author time by pays **$1**, once per
  track and car. Beat it by 1.234 s and the run pays $1,234 on top of the medals; beat it later by 1.500 s and that
  run pays the extra $266. The same on any track (no extra for later tracks), in a time trial, a duel, a grid race or a
  cup.
- **Top-10 times pay points** (version 6.32.0): a lap or sector time that makes one of the track's top 10s earns
  25, 18, 15, 12, 10, 8, 6, 4, 2 or 1 points by its place (see [Top 10s](#top-10s-the-fastest-laps-and-sectors-version-6320)).
- **The score pays too** (version 6.30.0): every finished run pays **$1 for every 100 points** of its style score
  (see [Points for clean driving](#points-for-clean-driving)), every time, rounded down: a 23,450-point run pays
  $234. This one adds no career points.

**The AI opponents.** Pick **Duel** on the race page and then one of the five levels: its car drives next to yours
(see-through: you can drive through it) and you win by finishing ahead of it. Every track and car has its own
opponents, driven by AI networks shipped with the game (trained on that track with that car; your own network is
not touched). Since version 6.25.0 every opponent drives its car with every part at upgrade level 3 (see
[Upgrades](#upgrades)), with a network trained on in that car until it stopped getting faster, and every level is a
step faster than before. The levels are the same network held to a lower top speed: Rookie finishes in about 1.4 ×
the author time (slower than bronze; it was 1.6 ×), Amateur 1.25 × (between silver and bronze; was 1.4 ×), Pro 1.1 ×
(between gold and silver; was 1.25 ×), Expert about the author time (faster than gold; was 1.13 ×) and Elite flat
out, 3-11 % under the author time (it was held to about the author time in a stock car); where the network is
faster still (up to a quarter under the author time with the Apex on loose ground), Elite is held to 0.9 × the author
time. Since version 7.5.0 they brake for the corners: those on the twelve tracks with walls learned again, with walls that
cost points. Before, they spent 1.4 seconds of every minute against a wall; now it is less than a hundredth of a second.
Each level's button shows its time on the picked track. **My AI** is the picked car's own
trained network; beating it pays nothing (medals still pay). Watch the AI shows any opponent drive.

![A duel with the Expert AI on Rookie Oval: its see-through purple car is just ahead of the red Racer, the gap (0.20 s) stands under the clock, and on the map the first sector is done in green](docs/screenshots/race-ai.png)

### Grid races

(Version 6.13.0; it was called Race the field until 7.0.0.) Pick **Grid race** on the race page and the AI drivers'
level (**Rookie** to **Elite**; not My AI): five AI drivers race you on the picked track, with solid cars.

- **The drivers.** Eleven drivers take turns (Ada Brandt, Rico Vance, Juno Park, Sol Reyes, Kai Ostrom, Tess Moreau,
  Nils Haugen, Lena Fox, since version 6.25.0 Ines Duarte in an Apex and Otto Lind in a Quadra, and since 6.29.0 Mila
  Achterberg in a Sarthe), each with a car
  and paint of their own; a race takes five of them, the same five every time on the same track and level. Each
  drives the shipped AI opponent network of its car, in the AI's car with every part at upgrade level 3, with a top
  speed of its own: the last AI on the grid at the level's pace with **your** car (beating it is like beating that AI
  opponent), the others 1, 2, 3 and 4 % slower (8 % in all before version 6.25.0), the slowest on pole. A driver whose car can't keep that pace on the track (a
  Dune on a fast oval) drives your car instead.
- **The grid.** Two wide and staggered, 10 m between cars, the AI ahead and you last, on the usual start spot, so the
  race is the same distance as a time trial: **your time counts for medals, records, your ghost and opening tracks** as
  there (your best-run ghost doesn't race along).
- **No nitro** (version 6.15.0): nobody on the grid has nitro, you included (see [Nitro](#nitro)).
- **Solid cars.** Cars push each other apart and lose a little speed when they touch; nothing launches or sticks, and
  a car over a ramp flies over the others. The AI ease off behind a car close ahead and steer to the side with more
  room; they keep apart from a car beside them (on a track with walls the more, the closer it is, since version 7.5.0),
  and an AI stuck or facing the wrong way for a few seconds is put back on the road (it can't be hit for a
  second after). Contacts only exist in grid races and cups: a time trial, a duel, the ghosts, training and the medal
  times know none.
- **The standings.** At the top left the race display has your place and the lap, and under them the **timing tower** in
  the way of the F1 games: one row per car in race order with its place, its colour, the driver's three-letter code and
  the **gap to the leader** ("Leader" for the first, +1.23, +12.3 from ten seconds, OUT for a car that gave up). Your row
  is the yellow one. When the order changes the rows slide to their new places, and a car that gained or lost a place shows
  a green or red arrow for a moment; a chequered square marks a car that has finished. Under the race time are the gaps to
  the car ahead (▲) and the car behind (▼). Mud and snow from any car close ahead reach your screen.
- **The finish.** At your finish your place is final (everyone still racing is behind you). Two seconds later the top three
  stand on a podium on the start straight, and beside them are the [results](#the-results): your place, the finishing order
  with the gaps to the winner (filled in as the others finish) and what the run paid. **R** races again, **Esc** goes back.

**Pay by place** (on Rookie Oval, the Pro grid; the Rookie grid pays 0.6 ×, Amateur 1 ×, Pro 1.5 ×, Expert 2.1 ×, Elite
3 ×, and later tracks more, as for medals):

| Place | 5th | 4th | 3rd | 2nd | 1st | 6th |
| --- | --- | --- | --- | --- | --- | --- |
| Money | $90 | $140 | $230 | $380 | $680 | nothing |
| Points | 2 | 3 | 6 | 12 | 23 | |

Like medals, a place pays the places below it too (a first 3rd pays 5th, 4th and 3rd) and each is paid once per
track, car and level: a better place later pays only the difference. The medal the run's time earns is paid as
in a time trial. A win against the Pro grid on Rookie Oval pays $1,520 and 46 points on top of the medal.

![A grid race on Rookie Oval against the Pro drivers, lap 1 of 3: at the top left P4 in yellow and the standings, FOX the leader, the others with their gaps to that car, your row in yellow; under the clock the gaps to the car ahead (MOR 0.48) and behind (REY 0.31); the map at the bottom left with every car as a dot, and at the bottom right "No nitro in grid races"](docs/screenshots/field-race.png)

### Endurance races (version 6.33.0)

On a circuit (not a sprint), a grid race can also be an **endurance race**: ten cars, you and nine AI drivers,
for **10, 20, 30 or 40 laps**. Pick **Grid race** on the race page, then the AI drivers' level and the **laps** beside
it: the first choice is the usual grid race (six cars, the track's own laps), **10** to **40** are endurance races with
ten cars.

- **The grid.** Nine of the eleven drivers (the usual race's five first), their paces spread as in a grid race:
  the pole sitter 4 % slower than the level, the last AI on the grid at the level's pace with your car. You start
  last on a grid of ten.
- **The chequered flag.** When the leader finishes, the race is over for the others at the line: each car finishes
  the next time it crosses it. A car that was lapped finishes a lap or more short and the results say "+1 lap" ("+2
  laps" ...) instead of a gap, as the standings do. If an AI wins while you are a lap down, your race ends the next time you cross the line.
- **Pause.** **Esc** opens the [pause menu](#the-pause-menu), as in every race. Here **R** only pauses too, with
  **Restart** lit and how many laps it would cost you, so a stray key doesn't throw a long race away. Nothing is saved
  during a race: leaving it or closing the game ends it.
- **No nitro**, as in every grid race.
- **What counts.** An endurance race doesn't count for medals, records, your ghost, your best score or opening tracks
  (those are for the track's own laps), and pays no medal or author money. Every lap and sector counts for the top 10s
  (see [Top 10s](#top-10s-the-fastest-laps-and-sectors-version-6320)), and the score pays its money as in every run.
- **Pay by place.** 9th to 1st pay, scaled like a grid race by the drivers' level and the track and also by the
  race's length against the track's own: 10 laps of Rookie Oval (a 3-lap track) pay 10 / 3 × as much, 10 laps of Le Mans
  (a 1-lap track) 10 ×. A place pays the places below it too, once per track, car, race length and level.

| 10 laps of Rookie Oval, Pro grid | 9th | 8th | 7th | 6th | 5th | 4th | 3rd | 2nd | 1st | 10th |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Money | $100 | $130 | $180 | $230 | $300 | $450 | $750 | $1,250 | $2,250 | nothing |
| Points | 5 | 5 | 5 | 5 | 5 | 10 | 20 | 40 | 75 | |

So a first win there pays $5,640 and 170 points; 40 laps pay four times as much ($22,500), and a 10-lap win against the
Pro grid at Le Mans pays $54,000. The standings on the race display have all ten cars, and the results too, with their
gaps and the laps they are down.

| Choosing it | The finish |
| --- | --- |
| ![The race page for Rookie Oval with Grid race picked, "A win pays $11,250": under the cards the AI drivers' level, Pro, and the laps, 20 of 3, 10, 20, 30 and 40, and the line "Endurance: ten cars, 43 km, tyres wear. No records or medals. No nitro."](docs/screenshots/endurance-race-page.png) | ![The results of a 10-lap endurance race on Rookie Oval: 1st of 10 on the Pro grid in 6:46.133, the top three on the podium, and on the right all ten cars with their gaps, the last five "+1 lap"](docs/screenshots/endurance-finish.png) |

**The car shop.** Pick a car with a padlock, on the car page or in the garage: the yellow button reads its price ("Buy
$10,000", or how much more you need), asks first, and then the car is yours for good.

| Car | Racer | Kestrel | Drifter | Dune | Thunder | Quadra | Vortex | Apex | Sarthe |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Price | owned | $10,000 | $14,000 | $18,000 | $22,000 | $26,000 | $30,000 | $40,000 | $50,000 |

A player who wins gold and beats the Expert on every track with the Racer has $8,400 after two tracks and
$13,200 after three (a second car), $122,400 after 17, enough for the six cars up to the Vortex ($120,000), and
$144,400 after 19 (the four rally stages pay well). The Apex ($40,000) on top of those comes after 21 of the 23
($168,000; the three grand-prix circuits of version 6.28.0 and Le Mans pay the most, $193,200 after all 23), or sooner with the Elite
AI and author times (a career of those earns $328,440), a second car's medals, grid races or the cups, which all pay
as well. The Sarthe ($50,000, version 6.29.0) is the dearest: every car together costs $210,000, more than one gold
and Expert career, so the last car needs money from a second car, the AI races or the cups. Silver and the Pro
everywhere buy the Kestrel after five tracks.

### Championships

(Version 6.14.0.) They are on the menu's **Cups** tab (or **T**). A championship is three
races back to back (four in the Rally Cup) against the same five AI drivers: the standings after each race set the
next grid, and the final standings give trophies and a big payout. The car page comes up before every race of a cup,
showing the car you drove last: pick another car you own and the rest of the cup is driven with it (the AI drivers and
the standings stay as they are).

| | Cup | Tracks | Opens with track |
| --- | --- | --- | --- |
| 1 | **Rookie Cup** | Rookie Oval, Hairpin Valley, Ramp Rally | 03 |
| 2 | **Asphalt Cup** | Night Highway, Banked Speedway, Coastal GP | 10 |
| 3 | **Technical Cup** | Lighthouse Bay, Technical Trial, Seaside Stunts | 12 |
| 4 | **Dirt and Snow Cup** | Forest Rally, Mountain Pass, Canyon Run | 13 |
| 5 | **Grand Finale** | Northern Lights, Grand Marathon, Summit Rush | 15 |
| 6 | **Rally Cup** (version 6.23.0) | Pine Ridge, Dune Sea, Frozen Lake, Monsoon Trail | 19 |
| 7 | **Grand Prix Cup** (version 6.28.0) | Silverstone, Spielberg, Monaco | 22 |

Together they cover the first 22 tracks (Le Mans, track 23, is in none of them). The first five get harder from one to the next; the Rally Cup comes after them and
is the only one of four races: forest gravel, desert sand, a frozen lake and jungle mud, a different road in every race,
so the car that wins one stage may struggle on the next (you can change cars between the races). The Grand Prix Cup
comes last: the three real circuits, two laps each, ending in the Monaco streets. A cup opens when all
of its tracks are open (a shut cup can be picked too: its yellow button goes to the track you need next). Pick a cup from
the photos at the bottom with ← →, go up (↑) to the **AI drivers** for their level (**Rookie** to **Elite**, each with what
winning the cup pays), and press **Start cup**.

- **The races.** Each race is a [grid race](#grid-races) on the cup's next track with its usual pay (medals,
  records, your ghost and opening tracks count as in a time trial), plus points for the championship: **10, 8, 6, 5, 4, 3**
  for 1st to 6th (none for a car out of the race). The results say what the race scored ("Race 1 of 3 in the Rookie Cup:
  +10 points."); **Enter** shows the standings. The cup's five drivers are picked by the cup and level and stay the same in every race.
- **The standings** come between the races, on the Cups page: a row per driver, the leader first, with the place in
  every race run so far (a dot for a race to come) and the points, and over it the cup's races with the next one lit.
  Equal points go to the better best place, then to the better place in the latest race. **Race 2** (Enter) starts the
  next one; **Quit cup** ends the cup (it asks first; the cup pays nothing, the races you ran keep their pay); **Esc**
  goes back to the tracks and keeps the cup, which waits on the Cups page.
- **The grid** follows the standings: the leader on pole, the last last. Race 1 starts as a grid race (you last);
  later you start where the standings put you, still on the usual start spot (so the race stays as long as a time trial),
  with the cars behind you in the standings lined up behind you.
- **In a race** R restarts it before the finish; **Quit to the standings** in the pause menu leaves it without counting it
  (race it again). After your finish the cars still racing keep the order they had when you leave.
- **The end.** After the last race comes the **trophy moment**: the top three of the final standings on the podium with
  gold, silver and bronze trophies and their points, your place in big letters, and in the tables the final standings, the
  last race and what it all paid. Enter goes to the Cups page, which shows your trophy.
- **Saved as you go.** A cup in progress is kept in the save file after every race: close the game and the Cups page
  shows its standings again.

**The cup's pay** by your final place, on top of the races' own pay (the Rookie Cup at Pro; the levels pay 0.6 ×,
1 ×, 1.5 ×, 2.1 × and 3 × as for grid races, and each later cup a quarter more: an Elite win in the Grand Finale pays
$25,200 and 660 points, in the Rally Cup $28,360 and 743 points):

| Final place | 4th | 3rd | 2nd | 1st | 5th, 6th |
| --- | --- | --- | --- | --- | --- |
| Money (in all) | $450 | $1,500 | $3,300 | $6,300 | nothing |
| Points (in all) | 8 | 31 | 76 | 166 | |

As for medals and grid places, each place is paid once per cup and level (whatever car), and a better place later
pays only the difference (a 3rd, then a win, pays $1,500, then $4,800).

**Your trophies.** Every cup has a trophy to win at each of the five levels, 35 in all: the Cups page shows the picked
cup's five in gold, silver or bronze, and each cup's photo has the medal of the best one. `reset career` keeps the trophies
(it makes the cup payouts pay again and drops a cup in progress).

| The Cups page | The standings between the races |
| --- | --- |
| ![The Cups page with the Rookie Cup picked: on the left "3 races", the AI drivers with Pro picked and what winning pays, and the yellow button Start cup; on the right its three tracks as cards and under them the trophies, gold as Rookie, silver as Amateur, bronze as Pro, Expert and Elite still to win; below, the photos of the seven cups with the last three shut](docs/screenshots/cup-picker.png) | ![The Rookie Cup after race 1: "You are 1st after 1 race. Next: Hairpin Valley, where you start 1st on the grid.", the yellow button Race 2 and beside it Quit cup, the three races as cards with Hairpin Valley lit, and the standings: you 1st with 10 points ahead of five AI drivers](docs/screenshots/cup-standings.png) |

![The trophy moment after the Rookie Cup: Champion, 1st of 6 with the gold trophy, the top three on the podium with gold, silver and bronze trophies in front of their cars, the final standings with every place (you 1st in all three races, 30 points), and below Cups in yellow and Menu](docs/screenshots/cup-trophy.png)

### Upgrades

Money also buys **upgrades** for the cars you own: eleven parts per car (weight since version 6.21.0, the
[supercharger](#the-supercharger) since 6.34.0, the [aero tune](#the-aero-tune) since 6.35.0, the [brakes](#the-brakes)
since 6.36.0, the [suspension](#the-suspension) since 6.37.0, the [wing](#the-wing) since 6.38.0, the
[nitro tune](#the-nitro-tune) since 6.40.0), ten levels each (version 6.16.0; three before; the supercharger, the aero
tune, the brakes, the suspension, the wing and the nitro tune five), bought one
level at a time and in order. They are on the menu's **Garage** tab (**U**; see [The garage](#the-garage)): the list has a row per part
with its levels as small blocks and the price of the next one (green when you can pay it, grey when not, **Full** at the top
level). Pick a part with ↑ ↓ or a click, and the yellow button on the right buys its next level. The parts that are fitted
with a trial ask first; the others are bought at once. For a car you don't own the button buys the car.
The bars show the car as it is in white and what the next level would add in green. The `upgrade` and `buy <car> <part>`
commands of [the terminal](#the-terminal) do the same.

Levels 1-3 each add the part's full step (as in versions 6.11-6.15, exactly); levels 4-10 add less and less (0.8,
0.7, 0.6, 0.5, 0.4, 0.3 and 0.2 of a step), so level 10 is 6.5 steps over the stock car.

| Part | What a level does (1-3; 4-10 less) | The Racer: stock → everything at 3 → everything at 10 |
| --- | --- | --- |
| **Engine** | +5 % power: about 4-8 % quicker to 200 km/h and 1-2 % more top speed per level; level 10 +32.5 % | 0-200 km/h 9.78 → 8.33 → 7.22 s, top speed 277.7 → 289.5 → 297.2 km/h |
| **Tyres** | +4 % grip on asphalt: about 3-5 % more cornering grip per level, slightly shorter stops (the grip on dirt and snow is the loose grip part's); level 10 +26 % | 1.68 / 1.58 g → 1.89 / 1.73 g → 2.13 / 1.83 g on the 30 m / 120 m circles |
| **Nitro** | +10 % on the tank's length and +10 % refill from points per level; level 10 +65 % | 5.0 → 6.5 → 8.25 s of nitro, 145 → 223 → 326 m covered on one tank |
| **Loose grip** | +5 % grip on dirt and snow per level, never above the car's grip on asphalt; level 10 +32.5 % | about +15 % and +33 % on dirt and snow (1.15 → 1.32 → 1.52 g on dirt); the Dune, which already keeps 97 % of its grip on dirt, gains 2 % there at any level and 15 % / 33 % on snow |
| **Weight** (6.21.0) | -3 % weight per level (the yaw inertia with it, so the car turns in as before); level 10 -19.5 %. Nothing else is changed: the same engine, brakes, nitro and wings move less car | 1,250 → 1,137 → 1,006 kg; alone: 0-200 km/h 9.78 → 8.93 → 7.98 s, 100-0 km/h in 30.7 → 28.9 → 26.9 m, the nitro's 0-200 km/h 7.57 → 6.80 → 6.00 s; cornering grip and top speed stay within 1 % |

The numbers are measured with the game's own physics (`tools/upgrades.gd`, see [Tests and tools](#tests-and-tools)).
Everything at level 3 takes 5-9 % off a race for every car on Rookie Oval, Technical Trial, Ramp Rally and Hairpin
Valley (the medal autopilot's best of 10 settings; the Racer on Rookie Oval 2:11.4 → 2:01.5, on Ramp Rally 3:09.2 →
2:52.5). Everything at level 10 takes 8-18 % off (the Racer on Rookie Oval 1:51.6, on Ramp
Rally 2:40.6): about 1-5 % from the engine at 10, 2-11 % from the tyres, up to 6 % from loose grip on dirt and snow,
up to 1.4 % from the nitro and up to 4 % from the weight. The weight helps most where a heavy car spends its time
accelerating and braking (the Thunder on Rookie Oval 4.1 %, the Racer 3 % there and on Ramp Rally) and least on
twisty tracks (under 1.5 % on Technical Trial and Hairpin Valley; the autopilot's Vortex was even 1.6 % slower on
Hairpin Valley, arriving at the hairpins faster than its stock settings expect: brake a little earlier in a lighter
car).
One part at level 3: the tyres 3-5 % on asphalt tracks, the engine 1-2 %, loose grip 1-4 % on dirt and snow tracks,
the nitro under 1 %. Each car keeps its character: no car spins or bounces more when fully upgraded (tested at level
10 on jumps, braking in a curve on asphalt, dirt and snow, and holding a lane with the keyboard), though a car at
level 10 drifts a little less readily (more grip: the Racer holds a keyboard drift 0.67 s instead of 0.83 s). Every
part works on every car by the same share, so with the same upgrades the Kestrel is still the nimble one, the Thunder
the brute and the Dune the dirt specialist. The top speed stops growing around engine level 7 on most cars (the gears
run out), so the last engine levels mostly add acceleration.

| Car | Engine (levels 1 / 2 / 3 ... 8 / 9 / 10) | Tyres | Nitro | Loose grip | Weight | Levels 1-7 | Levels 8-10 | Every level |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Racer | $1,500 / $3,000 / $5,250 ... $27,750 / $34,500 / $42,000 | $1,200 ... $33,600 | $700 ... $20,150 | $900 ... $25,200 | $1,300 ... $36,950 | $256,500 | $391,900 | $648,400 |
| Kestrel | $1,250 / $2,500 / $4,400 ... $23,150 / $28,750 / $35,000 | $1,000 ... $28,000 | $600 ... $16,800 | $750 ... $21,000 | $1,100 ... $30,800 | $214,000 | $326,700 | $540,700 |
| Thunder | $2,750 / $5,500 / $9,600 ... $50,900 / $63,250 / $77,000 | $2,200 ... $61,600 | $1,300 ... $36,950 | $1,650 ... $46,200 | $2,400 ... $67,750 | $470,400 | $718,600 | $1,189,000 |
| Drifter | $1,750 / $3,500 / $6,150 ... $32,400 / $40,250 / $49,000 | $1,400 ... $39,200 | $850 ... $23,500 | $1,050 ... $29,400 | $1,550 ... $43,100 | $299,600 | $457,300 | $756,900 |
| Dune | $2,250 / $4,500 / $7,900 ... $41,650 / $51,750 / $63,000 | $1,800 ... $50,400 | $1,100 ... $30,250 | $1,350 ... $37,800 | $2,000 ... $55,450 | $385,200 | $588,100 | $973,300 |
| Vortex | $3,750 / $7,500 / $13,150 ... $69,400 / $86,250 / $105,000 | $3,000 ... $84,000 | $1,800 ... $50,400 | $2,250 ... $63,000 | $3,300 ... $92,400 | $641,700 | $980,000 | $1,621,700 |
| Apex | $5,000 / $10,000 / $17,500 ... $92,500 / $115,000 / $140,000 | $4,000 ... $112,000 | $2,400 ... $67,200 | $3,000 ... $84,000 | $4,400 ... $123,200 | $855,400 | $1,306,600 | $2,162,000 |
| Quadra | $3,250 / $6,500 / $11,400 ... $60,150 / $74,750 / $91,000 | $2,600 ... $72,800 | $1,550 ... $43,700 | $1,950 ... $54,600 | $2,850 ... $80,100 | $556,100 | $849,400 | $1,405,500 |
| Sarthe | $6,250 / $12,500 / $21,900 ... $115,650 / $143,750 / $175,000 | $5,000 ... $140,000 | $3,000 ... $84,000 | $3,750 ... $105,000 | $5,500 ... $154,000 | $1,069,400 | $1,633,300 | $2,702,700 |

Prices follow the car's price (the Racer counts as a $12,000 car). Levels 1-3 of the four older parts cost what they
did before version 6.16.0 ($248,200 for the six cars of that version, $519,700 for today's nine; $678,400 with the weight); from there each level's price rises by more than the one before
(level k costs 0.1, 0.2, 0.35, 0.55, 0.8, 1.1, 1.45, 1.85, 2.3, 2.8 × the car's price × the part's share). A player who
wins gold and beats the Expert on every track earns $193,200 per car driven (author and the Elite everywhere
$328,440): the Racer at level 7 everywhere costs less than one author-and-Elite career with it ($256,500), and its levels
8-10 another $391,900, so a fully upgraded car is a late-career goal (money from other cars, grid races and cups
counts too). Every level of every part of every car costs $19,908,850 ($12,000,200 of it for the five parts in the
table, the rest for [the supercharger](#the-supercharger), [the aero tune](#the-aero-tune), [the brakes](#the-brakes),
[the suspension](#the-suspension), [the wing](#the-wing) and [the nitro tune](#the-nitro-tune)).

- **Medal times stay stock, the AI opponents have their own upgrades.** The medal times were set by the stock cars,
  so an upgraded car makes medals easier. Since version 6.25.0 the AI opponents always drive their car with every
  part at level 3, whatever you have bought (before, they drove stock cars; they have no supercharger, aero tune or nitro tune), so beating
  the Elite takes upgrades of your own or a very good run. Each reward is still paid only once.
- **Where they count:** every race you drive and, with your own network (My AI), its duels, Watch the AI and
  its training all use the car with its upgrades. The AI opponents keep their own level 3 car.
- **Records and ghosts** remember the levels of the run (they are kept in the save file with it); a ghost replays the
  run exactly whatever the car has now, since it stores where the car was. Older records and ghosts count as stock.
- **reset career** (in the terminal) makes every car stock again.
- **On the car:** every part has a piece of its own that grows with its level, see
  [below](#what-you-see-on-the-car).
- **A lighter car in a pack.** Contacts between cars are shared by weight, so a lightened car is pushed about a
  little more by a heavier one in grid races and the cups.

#### What you see on the car

(The first five parts since versions 6.11.0 and 6.21.0, the other six since 7.4.0.) Every part you buy shows on the car, a
little bigger with each level: on its stand in the garage and on the car page, on its photo among the cars, and in the race.

| Part | On the car |
| --- | --- |
| **Engine** | polished exhaust tips, bigger and a little further out each level |
| **Supercharger** | a ribbed blower with a pulley, a belt and a scoop in the car's paint: up through the bonnet of the Kestrel, the Thunder, the Drifter and the Quadra, behind the cabin of the others; longer, taller and with one more rib each level |
| **Nitro** | blue bands round the tail pipes, one more each level up to four, then thicker |
| **Nitro tune** | blue nitro bottles strapped to the body, bigger each level, a second pair from level 4 |
| **Tyres** | a yellow ring on every tyre, wider each level |
| **Loose grip** | mud flaps behind the rear wheels (not on the Drifter and the Quadra, which have their own, nor on the open-wheeled Dune and Apex) |
| **Suspension** | purple springs over the wheels, thicker each level, with a brass gas bottle from level 3; on the Dune round its own dampers |
| **Brakes** | bright drilled discs behind the spokes, bigger each level, in red calipers that reach further round them |
| **Weight** | carbon covers over the wheels' hubs, bigger each level |
| **Aero tune** | skirts along the sills with small upright fins, one more each level |
| **Wing** | one more plane above the car's own wing, higher and steeper each level (on the Kestrel and the Dune, which have none, on posts); in a race it is the wing you picked in the [set-up](#the-wing), so with the wing off it isn't there |

They are drawn only: how a car drives comes from the numbers in this chapter. Ghosts and the AI drivers' cars in a grid race
stay plain.

#### The supercharger

Version 6.34.0 adds a sixth part, the **supercharger**: forced induction on top of the engine. Its row reads
"Engine 5" (greyed) until the car's engine is at level 5, then it has **five levels**, each **+6 % power** on top of
the engine's (level 5: +30 %; the torque is the stock curve × (1 + engine) × (1 + supercharger)). That is much more
than the engine's last levels add: from engine 5, the five supercharger levels take 14-25 % off the time to 200 km/h
(the Apex, held back by its tyres, 9 %), where engine levels 6-10 take 3-9 %.

| Car | Supercharger levels 1 / 2 / 3 / 4 / 5 | All five | 0-200 km/h: engine 5 → engine 5 + supercharger 5 (engine 10 alone) | Top speed (km/h) |
| --- | --- | --- | --- | --- |
| Racer | $16,500 / $21,750 / $27,750 / $34,500 / $42,000 | $142,500 | 7.80 → 6.20 s (7.22 s) | 294 → 297 (the gears run out) |
| Kestrel | $13,750 / $18,150 / $23,150 / $28,750 / $35,000 | $118,800 | 8.58 → 6.52 s (7.83 s) | 241 → 246 |
| Thunder | $30,250 / $39,900 / $50,900 / $63,250 / $77,000 | $261,300 | 6.82 → 5.65 s (6.38 s) | 334 → 335 |
| Drifter | $19,250 / $25,400 / $32,400 / $40,250 / $49,000 | $166,300 | 7.52 → 6.07 s (7.00 s) | 281 → 286 |
| Dune | $24,750 / $32,650 / $41,650 / $51,750 / $63,000 | $213,800 | 9.47 → 7.10 s (8.62 s) | 235 → 239 |
| Vortex | $41,250 / $54,400 / $69,400 / $86,250 / $105,000 | $356,300 | 5.17 → 4.43 s (4.92 s) | 351 → 384 |
| Apex | $55,000 / $72,500 / $92,500 / $115,000 / $140,000 | $475,000 | 5.63 → 5.13 s (5.45 s; its tyres hold it back) | 302 → 310 |
| Quadra | $35,750 / $47,150 / $60,150 / $74,750 / $91,000 | $308,800 | 7.17 → 5.83 s (6.68 s) | 260 → 262 |
| Sarthe | $68,750 / $90,650 / $115,650 / $143,750 / $175,000 | $593,800 | 4.72 → 3.90 s (4.42 s) | 363 → 377 |

The prices are those of engine levels 6-10. Most cars hit the rev limiter in top gear before the extra power adds
much top speed (the aero tune below is for that); the Vortex and the Sarthe, whose gearing leaves room, gain 14-33 km/h.
The measurements were made on engine level 5 (`tools/upgrades.gd`); the garage scales them to the car's engine.

**Fitting it takes a trial.** Each level asks first (what it does, the price, the trial), then a row of arrows appears
over the garage. It shows for a moment ("Get ready"), then the bar starts to run: press the arrows in the order
shown before it runs out, with the arrow keys, W A S D, the d-pad, or a click on the four arrow buttons. Each right
press lights its arrow green. Every level is harder: more arrows and less time for each.

| Level | Arrows | Time | Per arrow |
| --- | --- | --- | --- |
| 1 | 4 | 3.6 s | 0.9 s |
| 2 | 5 | 3.75 s | 0.75 s |
| 3 | 6 | 3.72 s | 0.62 s |
| 4 | 7 | 3.64 s | 0.52 s |
| 5 | 8 | 3.6 s | 0.45 s |

A wrong arrow, the bar running out, Esc (B on the pad) or the Give up button is a **miss**: the level isn't fitted
and **half the price comes back** (the other half is gone). You can try again straight away, paying the full price
again. The row is new every time and never has the same arrow three times in a row. The result shows for a moment
(Enter, Space or A skips it). Presses before the bar starts are ignored, so there is no penalty for jumping the gun.
`buy <car> supercharger` in the terminal doesn't fit it (it says to use the garage); `upgrade <car> supercharger <0-5>`
sets it for free, on engine 5 or above (an engine set below 5 takes the supercharger off). The
[aero tune](#the-aero-tune) and the [nitro tune](#the-nitro-tune) are fitted the same way.

| The supercharger's trial (level 5: eight arrows, half of them pressed) |
| --- |
| ![The trial over the garage: Fit the supercharger, a line with the level, the price and what a miss gives back, a row of eight slanted arrow plates with the first four green and the fifth yellow, GO, four arrow buttons and Give up, and the time bar with a quarter gone](docs/screenshots/supercharger-trial.png) |

#### The aero tune

Version 6.35.0 adds a seventh part, the **aero tune**: a slipperier body for a higher top speed. Its row reads
"Weight 5" (greyed) until the car's weight part is at level 5, then it has **five levels**, each **-6 % drag** (level 5:
-30 %). Less drag alone would add little on most cars, which already hit the rev limiter in top gear, so the tune also
makes the top gear longer, by the cube root of the drag's share (level 5: 0.888 × the ratio): that is how much the speed
where the engine's power meets the drag rises, so the new top speed is reachable. Nothing else changes: the power, the
other gears, the downforce, the grip and the brakes stay as they were. It is fitted with the same
[trial of arrows](#the-supercharger) (4 to 8 arrows, a miss gives half back) and priced like weight levels 6-10.

| Car | Aero tune levels 1 / 2 / 3 / 4 / 5 | All five | Top speed (km/h): weight 5 → weight 5 + aero 5 | 0-200 km/h | Everything at its top: without → with the aero tune |
| --- | --- | --- | --- | --- | --- |
| Racer | $14,500 / $19,150 / $24,400 / $30,350 / $36,950 | $125,350 | 278 → 312 (+12 %) | 8.52 → 8.03 s | 297 → 335 km/h |
| Kestrel | $12,100 / $15,950 / $20,350 / $25,300 / $30,800 | $104,500 | 231 → 259 (+13 %) | 9.88 → 8.67 s | 246 → 277 km/h |
| Thunder | $26,600 / $35,100 / $44,750 / $55,650 / $67,750 | $229,850 | 313 → 350 (+12 %) | 7.27 → 7.03 s | 335 → 377 km/h |
| Drifter | $16,950 / $22,350 / $28,500 / $35,400 / $43,100 | $146,300 | 265 → 298 (+12 %) | 8.20 → 7.68 s | 286 → 322 km/h |
| Dune | $21,800 / $28,700 / $36,650 / $45,550 / $55,450 | $188,150 | 223 → 251 (+12 %) | 11.18 → 9.53 s | 239 → 269 km/h |
| Vortex | $36,300 / $47,850 / $61,050 / $75,900 / $92,400 | $313,500 | 322 → 360 (+12 %) | 5.43 → 5.30 s | 392 → 440 km/h |
| Apex | $48,400 / $63,800 / $81,400 / $101,200 / $123,200 | $418,000 | 284 → 318 (+12 %) | 5.88 → 5.63 s | 310 → 349 km/h |
| Quadra | $31,450 / $41,450 / $52,900 / $65,800 / $80,100 | $271,700 | 245 → 276 (+12 %) | 7.95 → 7.25 s | 262 → 295 km/h |
| Sarthe | $60,500 / $79,750 / $101,750 / $126,500 / $154,000 | $522,500 | 336 → 374 (+11 %) | 5.05 → 4.93 s | 377 → 425 km/h |

Every level adds 4-9 km/h at the top, and the time to 200 km/h drops 2-15 % too (less drag to push through; most on
the slower, draggier cars like the Dune and the Kestrel). The
measurements were made on weight level 5 (`tools/upgrades.gd`); the last column measures each car with every part at
its top (as of version 6.35.0: [the wing](#the-wing) at 5 takes 1.5-5 % off again, so turn it down on a fast track). The nitro can't push the top speed further with the tune fitted: the longer top gear runs into the rev limiter
at the new top speed. `buy <car> aero` points at the garage; `upgrade <car> aero <0-5>` sets it for free on weight 5
or above (a weight set below 5 takes it off).

With every part at its top (the supercharger and the aero tune at 5 too) the cars stay as steady as before in the
stability tests (holding a lane at 120-240 km/h, braking hard in a curve, the jumps of every track), with one
exception that suits its name: the **Drifter**, rear-driven and built to slide, can spin after a landing when it lands
crooked. In the tests it spun after 7 of its 50 landings, 6 of them with a steer key held through the whole flight:
land straight and it stays straight. With [the brakes](#the-brakes) at 5 as well (version 6.36.0) the Drifter spun
after 6 of 52 landings, every one with the steer key held through the flight, and the **Dune** once: on Dune Sea,
landing crooked (the steer held) and braking hard on the sand straight away. With [the suspension](#the-suspension) at
5 too (version 6.37.0) no car spins after a landing any more, the steer held or not.

#### The brakes

Version 6.36.0 adds an eighth part, the **brakes**: five levels, open from the start (no trial: they are bought like
the first five parts), each **+8 % brake force** (level 5: +40 %), with the front/rear balance as it was. They cost about
what the first five levels of a ten-level part do (0.15, 0.3, 0.55, 0.85, 1.25 × the car's price × 0.8). The tyres
still decide how much braking each axle can take, so the gain shrinks as a car's brakes come near that limit:

| Car | Brakes levels 1 / 2 / 3 / 4 / 5 | All five | 100-0 km/h: stock → brakes 5 | 200-0 km/h: stock → brakes 5 |
| --- | --- | --- | --- | --- |
| Racer | $1,450 / $2,900 / $5,300 / $8,150 / $12,000 | $29,800 | 30.7 → 25.5 m (-17 %) | 120.0 → 97.7 m (-19 %) |
| Kestrel | $1,200 / $2,400 / $4,400 / $6,800 / $10,000 | $24,800 | 27.7 → 23.5 m (-15 %) | 108.9 → 92.1 m (-15 %) |
| Thunder | $2,650 / $5,300 / $9,700 / $14,950 / $22,000 | $54,600 | 33.8 → 28.1 m (-17 %) | 132.9 → 103.9 m (-22 %) |
| Drifter | $1,700 / $3,350 / $6,150 / $9,500 / $14,000 | $34,700 | 33.1 → 27.6 m (-17 %) | 126.2 → 106.3 m (-16 %) |
| Dune | $2,150 / $4,300 / $7,900 / $12,250 / $18,000 | $44,600 | 31.7 → 26.8 m (-15 %) | 121.2 → 103.6 m (-15 %) |
| Vortex | $3,600 / $7,200 / $13,200 / $20,400 / $30,000 | $74,400 | 28.8 → 24.6 m (-15 %) | 110.8 → 88.5 m (-20 %) |
| Apex | $4,800 / $9,600 / $17,600 / $27,200 / $40,000 | $99,200 | 20.7 → 20.7 m (±0 %) | 70.3 → 64.9 m (-8 %) |
| Quadra | $3,100 / $6,250 / $11,450 / $17,700 / $26,000 | $64,500 | 31.2 → 26.2 m (-16 %) | 116.6 → 98.4 m (-16 %) |
| Sarthe | $6,000 / $12,000 / $22,000 / $34,000 / $50,000 | $124,000 | 23.7 → 22.7 m (-4 %) | 87.2 → 73.9 m (-15 %) |

Most cars stop 15-17 % shorter from 100 km/h at level 5. The **Apex** already brakes harder than its tyres can hold at
100 km/h, so its brakes only help from higher speeds, where its wings press the tyres down harder (8 % shorter from
200 km/h); the **Sarthe**'s reach that limit after level 2 at 100 km/h but keep gaining from 200 (15 %). With the
weight part the stops are shorter still (less car for the same brakes). `buy <car> brakes` buys the next level;
`upgrade <car> brakes <0-5>` sets it for free. The AI opponents keep stock brakes.

#### The suspension

Version 6.37.0 adds a ninth part, the **suspension**: five levels, open from the start and bought like the brakes (no
trial; 0.15, 0.3, 0.55, 0.85, 1.25 × the car's price × 0.75). Each level does three things:

- **-6 % nose dive** (level 5: -30 %): when the car slows, less of its weight moves onto the front wheels, so the rear
  tyres keep more grip and can brake harder. Under power the car squats as it always did, so the launch is untouched.
- **Softer landings**: a landing has to be 10 % harder a level before it costs speed (level 5: 1.5 ×), and then
  costs 10 % less a level (level 5: half).
- **Steadier landings**: with the rear planted while braking, a car that lands crooked straightens up instead of
  spinning. With every other part at its top, the Drifter spun after 6 of its 52 landings (steer held through the
  flight) and the Dune once on Dune Sea; at suspension 5 neither spins (levels 1-4: 5, 4, 3, 2 Drifter spins).

| Car | Suspension levels 1 / 2 / 3 / 4 / 5 | All five | 100-0 km/h: stock → suspension 5 |
| --- | --- | --- | --- |
| Racer | $1,350 / $2,700 / $4,950 / $7,650 / $11,250 | $27,900 | 30.7 → 30.2 m (-2 %) |
| Kestrel | $1,150 / $2,250 / $4,150 / $6,400 / $9,400 | $23,350 | 27.7 → 26.2 m (-5 %) |
| Thunder | $2,500 / $4,950 / $9,100 / $14,050 / $20,650 | $51,250 | 33.8 → 33.6 m (-1 %) |
| Drifter | $1,600 / $3,150 / $5,800 / $8,950 / $13,150 | $32,650 | 33.1 → 31.0 m (-6 %) |
| Dune | $2,050 / $4,050 / $7,450 / $11,500 / $16,900 | $41,950 | 31.7 → 29.5 m (-7 %) |
| Vortex | $3,400 / $6,750 / $12,400 / $19,150 / $28,150 | $69,850 | 28.8 → 28.8 m (±0 %) |
| Apex | $4,500 / $9,000 / $16,500 / $25,500 / $37,500 | $93,000 | 20.7 → 20.6 m (±0 %) |
| Quadra | $2,950 / $5,850 / $10,750 / $16,600 / $24,400 | $60,550 | 31.2 → 29.2 m (-6 %) |
| Sarthe | $5,650 / $11,250 / $20,650 / $31,900 / $46,900 | $116,350 | 23.7 → 22.9 m (-3 %) |

It adds up with the brakes (the stops above are on stock brakes). The cars whose front tyres already do nearly all
the braking (the Vortex, the Apex, the Thunder) gain little in a straight stop. The trade-off: with less weight on the
front wheels while braking, the car turns in a little less eagerly on the brakes, so on a lap it is about as quick as
before (within about 1 % on most tracks for the medal autopilot; the exception was the Drifter on Hairpin Valley's
packed snow, 7 % slower, as it was 10 % slower there with the brakes at 5); it is bought for the jumps. There is no bounce on dirt to
take out: the bumps on rough ground are drawn, not simulated. `buy <car> suspension` buys the next level; `upgrade <car>
suspension <0-5>` sets it for free. The AI opponents keep the stock suspension.

#### The wing

Version 6.38.0 adds a tenth part, the **wing**: five levels, open from the start and bought like the brakes (no trial;
0.15, 0.3, 0.55, 0.85, 1.25 × the car's price × 0.9). Each level adds downforce worth **5 % of
the car's weight at 180 km/h** (level 5: 25 %; downforce grows with the square of the speed, so at 90 km/h it is a
quarter of that), 70 % of it on the rear wheels, and **2 % more drag**. With the wing pressing mostly on the back the car
stays as steady at speed as before (with the car's own front/rear split the fully upgraded Thunder weaved under the
keyboard at 240 km/h). It is the opposite trade to [the aero tune](#the-aero-tune): grip in fast
corners for a little top speed.

| Car | Wing levels 1 / 2 / 3 / 4 / 5 | All five | Grip in a fast corner (120 m circle): stock → wing 5 | Top speed: stock → wing 5 |
| --- | --- | --- | --- | --- |
| Racer | $1,600 / $3,250 / $5,950 / $9,200 / $13,500 | $33,500 | 1.58 → 1.70 g (+8 %) | 278 → 266 km/h (-4 %) |
| Kestrel | $1,350 / $2,700 / $4,950 / $7,650 / $11,250 | $27,900 | 1.59 → 1.68 g (+6 %) | 230 → 224 km/h (-3 %) |
| Thunder | $2,950 / $5,950 / $10,900 / $16,850 / $24,750 | $61,400 | 1.56 → 1.64 g (+5 %) | 313 → 299 km/h (-4 %) |
| Drifter | $1,900 / $3,800 / $6,950 / $10,700 / $15,750 | $39,100 | 1.52 → 1.64 g (+8 %) | 264 → 255 km/h (-4 %) |
| Dune | $2,450 / $4,850 / $8,900 / $13,750 / $20,250 | $50,200 | 1.43 → 1.55 g (+8 %) | 222 → 215 km/h (-3 %) |
| Vortex | $4,050 / $8,100 / $14,850 / $22,950 / $33,750 | $83,700 | 1.75 → 1.92 g (+10 %) | 321 → 317 km/h (-1.5 %) |
| Apex | $5,400 / $10,800 / $19,800 / $30,600 / $45,000 | $111,600 | 2.42 → 2.33 g (see below) | 284 → 272 km/h (-4 %) |
| Quadra | $3,500 / $7,000 / $12,850 / $19,900 / $29,250 | $72,500 | 1.52 → 1.63 g (+7 %) | 245 → 236 km/h (-4 %) |
| Sarthe | $6,750 / $13,500 / $24,750 / $38,250 / $56,250 | $139,500 | 2.34 → 2.63 g (+12 %) | 336 → 320 km/h (-5 %) |

Slow corners change less (the 30 m circle: 2-4 % more grip at level 5) and the stops get a little shorter (up to 3 %).
The cars with little power lose some acceleration at high speed: the Dune takes 14.1 s to 200 km/h instead of 12.7,
the Kestrel 12.1 instead of 11.3; the others 1-4 % longer. The **Apex**'s number doesn't rise: on the 120 m circle
its steering, not its grip, is the limit (2.42 g stock), and the wing's weight on the rear wheels makes it run a
little wider there; its grip on the slow circle rises 4 %, and it is quicker with the wing on twisty tracks.

**Set it for each track.** The car page's set-up panel has the **wing** for the race's track: **Off**, or how many of the
levels you have bought the car uses there, and under it what that does to the grip in fast corners and the top speed. (With
the keys: ↑ from the cars, then ← →.) It is free and kept for each car and track (in the save file); where you haven't turned it down a car
uses all its wing, levels bought later included. Every race uses the setting (time trials, duels, grid races, the
cups, and My AI's runs); training uses the whole wing. Records and ghosts remember the levels the run used.
On a lap (the medal autopilot, every car with the wing at 5 against none): 1.5-4.5 % quicker on Rookie Oval (the
Apex 0.7 % slower: its steering is its limit there too), 1-3 % on Technical Trial, 1-2 % on Silverstone and 1-1.5 % in
Monaco. On Banked Speedway, flat out round the banking, most cars are up to 3 % slower with it (the Thunder, which
needs the grip there, 1.5 % quicker): turn it down or off there. `buy <car> wing` buys the next level; `upgrade <car> wing <0-5>` sets it for free. The AI opponents
have no wing, and the medal times stay stock.

#### Tyres

Version 6.39.0 adds **tyre compounds**. The car page's set-up panel picks what the car races
on at that race's track: **Soft**, **Medium** (the stock tyre), **Hard** or **Rally**. Like the wing it is free and kept
for each car and track, and the line under the choice says what the compound does.

| Compound | Grip on asphalt | Grip on dirt, gravel, snow, ice, sand, mud | Wear | A race on asphalt, new (Rookie Oval, Technical Trial, Silverstone) |
| --- | --- | --- | --- | --- |
| **Soft** | +5 % | as Medium | from 10 km: 0.25 % a km, down to 88 % of new (Medium's grip after 29 km) | 1.5-3 % quicker (the Apex 0.7-3 %) |
| **Medium** | stock | stock | from 60 km: 0.1 % a km, down to 94 % | the stock car |
| **Hard** | -3 % | -3 % | never | 0.6-2 % slower |
| **Rally** | -8 % | +10 % | as Medium | 2.5-5 % slower |

Tyres wear with the distance the car drives in that race, from a new set at the start (a restart fits a new set too).
Every time trial and normal race is shorter than 30 km (Le Mans, the longest lap, is 13.6 km), so Soft is the quick
choice there and Medium never wears. In an endurance race (10 to 40 laps, 33 km at Monaco up to 545 km at Le Mans)
the choice matters: worn-out Soft tyres lap 2-5 % slower than new Medium ones (the medal autopilot on the same three
tracks), worn-out Medium ones 1.5-4 %. Over a whole race, Soft is ahead of Medium up to about 55 km, and Hard ahead
of Medium beyond about 160 km (Le Mans from 20 laps, Silverstone from 30, Spielberg 40). Once the tyres start to
wear, the race display shows at the top right how much grip is left ("Soft tyres 93 %").

**Rally** tyres are for loose ground. In the medal autopilot's races most cars were 2-7 % quicker on them on Forest
Rally (dirt), 3.5-6 % on Pine Ridge (gravel), 1-8.5 % on Northern Lights (packed snow) and 4-6 % on Frozen Lake
(snow and ice). On tracks with less loose ground (Ramp Rally, Hairpin Valley) they lose on the asphalt about what they
gain off it, so it depends on the car; on asphalt they are 2.5-5 % slower. The Dune, which already keeps almost all of
its grip on dirt, gains least.

The AI opponents race on Medium (in an endurance race theirs wear as yours do), training uses Medium
without wear, and the medal times stay stock. Records and ghosts note the car's levels but not its tyres.

#### Presets

(New in version 7.3.0.) A set-up you like, the tyres and the wing together, can be kept under a name and loaded on any
other track. Every car has three places for that, at the bottom of the car page's set-up panel, each with its name and what
is in it ("Sprint", "Soft, wing 3"). The yellow one is the set-up the car has on this track now.

- **Save**: pick the tyres and the wing, then **Save preset** at the top of the panel (**P**, or **X** on a gamepad). A name
  that suits the set-up is written in already: Enter takes it, typing replaces it, and a few more stand under it to pick
  from. It goes to the first empty place; the row **Place** puts it somewhere else, also over a preset you no longer need.
  A click on an empty place saves there.
- **Load**: click a preset or press **1**, **2** or **3**. The car takes its tyres and its wing for this track, and the other
  tracks keep theirs.
- **Rename or delete**: with a preset in use the button reads **Edit preset**. A second click on the preset does the same.

A preset saved with all the wing the car has goes on using all of it when you buy another level. Presets cost nothing. They
are in the save file with the rest of the career, and starting over clears them.

![The window over the car page that saves a set-up, "Hard tyres, no wing. The Vortex can load it on every track.": the name Long race written in and marked, the names Long race, Top speed, Rally and Corners to pick from, the places All-round, Sprint and an empty one, which is picked, and the buttons Save and Cancel](docs/screenshots/preset.png)

#### The nitro tune

Version 6.40.0 adds an eleventh part, the **nitro tune**: a stronger nitro push. The [Nitro](#nitro) part makes the
tank bigger and the refill faster; the tune makes what comes out of it hit harder. Its row reads "Nitro 5" (greyed)
until the car's nitro part is at level 5, then it has **five levels**, each **+12 % nitro push** (level 5: +60 %, at
low speed and at speed alike). The tank lasts as long as before, and the push still fades out at the same speed just
under the car's top speed with nitro (most cars hit the rev limiter in top gear there anyway), so it is harder
acceleration while the nitro burns, not more top speed. Each level is fitted with the same
[trial of arrows](#the-supercharger) as the supercharger (a miss fits nothing and gives half the price back), and
costs what nitro levels 6-10 do (the Racer: $7,900 to $20,150, $68,350 for all five).

| Car | 0-200 km/h with nitro from a full tank: nitro 5 → nitro 5 + tune 5 | Everything at its top: without → with the tune |
| --- | --- | --- |
| Racer | 6.52 → 5.60 s | 3.93 → 3.65 s |
| Kestrel | 8.52 → 6.40 s | 4.00 → 3.70 s |
| Thunder | 6.05 → 5.42 s | 3.78 → 3.60 s |
| Drifter | 6.60 → 5.77 s | 3.95 → 3.68 s |
| Dune | 8.93 → 6.73 s | 4.52 → 4.18 s |
| Vortex | 4.92 → 4.32 s | 3.00 → 2.92 s |
| Apex | 5.55 → 5.13 s | 3.45 → 3.38 s |
| Quadra | 6.35 → 5.62 s | 3.93 → 3.70 s |
| Sarthe | 4.40 → 4.00 s | 2.68 → 2.60 s |

The light cars with a small engine (the Kestrel, the Dune) gain most: the push is a bigger share of what moves them.
On a lap the nitro only burns for a few seconds at a time, so the tune is worth less there: with the medal autopilot
(which uses its nitro on the straights), nitro 5 + tune 5 is 0.6-1 % quicker than nitro 5 alone on Rookie Oval and
0.1-1.3 % on Silverstone, and with every other part at its top 0.3-0.6 % and 0.1-0.4 %. Where it shows is the
moment you fire it: out of a slow corner, after a respawn, at the start.
`buy <car> nitrotune` points to the garage; `upgrade <car> nitrotune <0-5>` sets it for free, on nitro 5 or above
(a nitro part set below 5 takes the tune off). The AI opponents have no nitro tune, and the medal times stay stock.

| The garage, every part of the Racer bought | Where each part sits |
| --- | --- |
| ![The garage with the Racer fully upgraded: all eleven parts Full, "80 of 80 upgrade levels" at the bottom right, the red Racer from behind on its stand with blue bands on its exhausts, two planes over its own wing and skirts with white fins, and on the right the engine at level 10 of 10, "Now +33 % power", over the bars](docs/screenshots/upgrades.png) | ![The red Racer with every part at its top, seen from the front, each piece named: purple springs for the suspension, blue bottles for the nitro tune, a ribbed blower with a scoop for the supercharger, one more plane on the wing, discs with red calipers for the brakes, skirts with fins for the aero tune, carbon hub covers for the weight, yellow rings for the tyres; in a small picture from behind the bigger exhausts of the engine, the blue bands of the nitro and the mud flaps of the loose grip](docs/screenshots/upgrades-car.png) |

### Looks (version 6.41.0)

Version 6.41.0 lets you dress up every car you own: in the garage, **Looks** at the top (**Tab**, or **X** on a gamepad).

- **Paint**: the car's factory colour or one of 13 others (Red, Orange, Yellow, Lime, Green, Teal, Blue, Navy, Purple,
  Pink, White, Silver, Black).
- **Livery**: a pattern painted over the body: Factory (the car's own stripes), **Stripes** (twin racing stripes over
  the top, nose to tail), **Two-tone** (the lower body in the car's accent colour), **Sash** (a broad diagonal band
  across the sides), **Chequer** (a chequered band along the sides) or **Fade** (the paint fading into the accent
  colour towards the tail). The stripes and the sash are white on a dark paint and near-black on a light one.
- **Glow**: an underglow, a coloured light on the road under the car: Off, Cyan, Magenta, Lime, Amber, Red, Blue or
  White. It shows best at night, on Night Highway or Northern Lights.

Pick with the arrows or a click; the car on its stand changes at once. The looks are free, kept for each car on every
track, and shown on its photo and on the car in every race you drive, grid races and cups included, and when you watch
your own AI drive that car.
They are looks only: the car drives exactly the same, and the AI opponents' cars and the ghosts stay as they
come.

| The garage's looks | The Thunder at night |
| --- | --- |
| ![The garage's looks for the Thunder: the fourteen paints as colours with Blue picked, the six liveries with Stripes picked, the underglows with Cyan picked, and on the stand the blue Thunder with white stripes and a cyan light under it](docs/screenshots/looks.png) | ![The blue Thunder from behind on Night Highway at 185 km/h with the nitro burning, a cyan underglow lighting the road round it](docs/screenshots/looks-race.png) |

### Your ghost

When you set a personal best, the run is saved as the **ghost** of that track and car: from the next restart a
see-through light-blue car (the same model as yours, with flames where you used nitro) drives your best run
alongside you, so you can see where you gain or lose time. It is only drawn: you can drive through it, and it
never affects your race. It fades out while it is right on top of your car (every race starts that way) and
disappears once it has finished. **G** (or **Y** on a gamepad) shows or hides it during a race, and **Your best
run as a ghost** on the race page and **Race your best run** in the settings are the same choice; it is remembered. The race page
says so when the picked car has no run saved on the track yet. Duels and grid races save a ghost too; it drives along in
time trials only.

A ghost stores the car's position, angles, wheel speed and nitro 30 times a second (plus the moments of landings,
wall hits and respawns) and replays within a few centimetres of the original run. It stores where the car was, not
which keys were pressed, so it can't drift off when replayed. Best times and ghosts only count for the physics
version they were set with.

### How the cars drive

The Racer is a 1,250 kg, all-wheel-drive sports car: 0-100 km/h in about 2.7 s, a top speed of about 277 km/h,
and around 1.6-1.7 g of cornering grip. The other cars use the same physics with their own weight, engine,
gearing, tyres, downforce, brakes and steering. In plain words, the physics (`sim/car.gd`, the cars in
`sim/cars.gd`) works like this:

- **Tyres** grip more as they start to slide sideways, peak at about 8° of slip, then lose a little grip.
  Braking or accelerating uses up some of that grip, so you can't brake flat out and turn at full grip at the same time.
- **Weight moves** when you brake (onto the front tyres) or accelerate (onto the rear), and downforce
  presses the car onto the road more the faster it goes.
- **Gearbox**: automatic, 6 speeds, with an engine that has a real torque curve and a rev limiter. The HUD shows gear and revs.
- **Steering** has a speed-sensitive lock, so a keyboard can't overdrive the front tyres at high speed,
  and a stability control (like a road car's ESC) stops quick left-right key presses from building
  up a fishtail. Stability control switches off while you use the handbrake, so you can still drift.
- **Hills and banking** matter: banked corners push the car into the turn and add grip, and the car
  stays planted over crests unless the road really drops away (kicker ramps).
- **Jumps**: in the air the car keeps the rotation it took off with; steering only nudges it a little.
  Landings don't bounce.
- **Walls** cost time, so the racing line matters: a hit takes away the speed going into the wall and
  also speed along it, far more for a hard hit than for a graze. A 5° touch at 150 km/h costs about
  15-20 km/h, a 15° hit at 200 km/h about half the speed, and a 30° hit at 180 km/h (or anything
  steeper) stops the car. Rubbing along a wall slows the car further: grinding along a barrier at full
  throttle settles at about 90 km/h. Walls don't bounce you back across the road, and the car lines up
  with the wall as it slides. Pinned nose-first against a wall, full throttle with the wheels turned away
  slides it off within about 2 s; at part throttle a steep nose-in needs reversing (or Enter). Hits throw
  sparks and give the camera a short shake. Every car has the same size for collisions and the same walls.

The physics runs at a fixed 60 steps per second everywhere (the screen draws the cars in between steps), so
it doesn't depend on the frame rate, and an AI trained at Max speed drives exactly the same when you watch it.

### Road surfaces

Most of the road is asphalt. Since version 6.3.0 four tracks also have stretches of **dirt** and **packed snow**, and
the three tracks of version 6.4.0 are mostly dirt or snow. The four rally stages of version 6.23.0 run on four more
surfaces, **gravel**, **sand**, **ice** and **mud** (see [The rally surfaces](#the-rally-surfaces-version-6230)
below).
You see them coming: a brown gravel road or a white one of packed snow, no painted lines or kerbs, and (since
version 6.27.0) cones and a run-off alongside instead of muddy or snow-crusted barriers. You also feel them:

| The Dune jumping on Ramp Rally's dirt | The Racer sliding on Hairpin Valley's packed snow |
| --- | --- |
| ![The Dune buggy in the air at 147 km/h over the brown dirt of Ramp Rally between two rows of cones, the jump of 0.8 s so far counted at the top right](docs/screenshots/dirt.png) | ![The red Racer sliding out of a hairpin on Hairpin Valley's packed snow between cones, snowy pines and mountains behind](docs/screenshots/snow.png) |

| Surface | Grip | Rolling resistance | Slides | Where |
| --- | --- | --- | --- | --- |
| Asphalt | all of it | normal | as before | every track |
| Dirt | 45-97 % of the car's tarmac grip, depending on the car | 3 × asphalt | start sooner and are easier to hold | Forest Rally (88 % of a lap), Ramp Rally (47 %), Summit Rush (30 %), Canyon Run (14 %), Mountain Pass (11 %) |
| Packed snow | 34-72 % | 2.2 × asphalt | as on dirt, on even less grip | Northern Lights (79 %), Frozen Lake (31 %), Hairpin Valley (27 %), Summit Rush (21 %), Mountain Pass (19 %) |
| Gravel (6.23.0) | 48-100 % | 2.4 × asphalt | as on dirt, with a little more grip | Pine Ridge (85 %), Dune Sea (19 %), Monsoon Trail (18 %) |
| Sand (6.23.0) | 38-81 % | 4.4 × asphalt | long and slow: the sand drags the car down | Dune Sea (68 %) |
| Ice (6.23.0) | 27-56 % | 1.2 × asphalt | start at once and go on and on | Frozen Lake (54 %) |
| Mud (6.23.0) | 36-78 % | 4 × asphalt | as on sand, on a narrower road | Monsoon Trail (67 %) |

Since version 6.10.0 the brakes do more on loose ground (dirt × 1.24, snow × 1.28) with a gentler anti-lock limit, and
the barriers along it are slidier (wall friction × 0.55 on dirt, × 0.45 on snow).

#### The rally surfaces (version 6.23.0)

| Surface | What you see | Grip kept (Racer / Dune / Apex) | Brakes | Barriers |
| --- | --- | --- | --- | --- |
| **Gravel** | grey crushed stone with loose stones of many shades, pale dust behind the car | 74 / 100 / 48 % | × 1.2 | slidier (friction × 0.6) |
| **Sand** | pale, soft sand with deep wheel ruts, a sand-coloured plume behind the car | 59 / 81 / 38 % | × 1.34 | a little slidier (× 0.75) |
| **Ice** | clear blue ice with white cracks, dark deep patches and snow blown over it, shiny in the light; the lanes scuffed dull | 43 / 56 / 27 % | × 1.12 | snow banks that grab the car (× 2) |
| **Mud** | dark, wet earth with ruts and puddles; clumps fly up and the car and the screen get dirty | 56 / 78 / 36 % | × 1.2 | a little slidier (× 0.75) |

- A car has **no grip number of its own** for them: gravel, sand and mud take the car's share on dirt (× 1.06, × 0.84
  and × 0.8), ice its share on packed snow (× 0.78). So the cars keep their order, the **Dune** is the car for all
  four (the quickest on every stage), and the **loose grip** upgrade works on all of them.
- **Sand and mud drag**: rolling resistance is 4.4 × and 4 × that of asphalt, so every car is slower to speed up, has
  a lower top speed and slows down by itself when you lift. **Ice hardly drags at all** (1.2 ×): only the brakes and
  the little grip there is slow the car, so brake early and steer with the throttle.
- **Each stage carries two of the surfaces** besides its asphalt start and finish (Dune Sea: sand and gravel, Frozen
  Lake: ice and packed snow, Monsoon Trail: mud and gravel; Pine Ridge is all gravel), and the road changes from
  one to the other without asphalt between them.
- Every surface has **its own generated texture** (`world/textures.gd`) and one of three looks in the road shader
  (earth, snow, ice). The dust, the spray, the tyre marks and the dirt on the car take the surface's colour.
- The frozen lake's banks cost far more speed than a barrier does, so that the walls are never the quick way round
  on ice. The medal autopilot plans its corners there with 72 % of the grip (a car holds well under its tyres' peak
  through a long icy bend).

How the physics handles it (`sim/surfaces.gd` holds the table, `sim/car.gd` uses it):

- Each car keeps **its own share of its grip** on each surface, for cornering, braking and traction alike. The Dune's
  big tyres lose almost nothing on dirt; the Quadra keeps the most on snow and ice; the slick tyres of the Vortex and
  the Apex lose the most.
- On loose ground the tyres build up their force more slowly as they start to slide, so **slides start sooner and
  last longer**, and the stability control can only do 60 % of its work. Drifts score points as usual.
- **Rolling resistance** is higher, so the top speed and the acceleration drop a little.
- The front and rear tyres each feel the road under them, and the change from one surface to the next is **blended
  over about 10 m**: the grip never jumps, and on the way onto dirt the front tyres lose grip a moment before the rear.
- **Brakes on loose ground (version 6.10.0).** Braking used to lock up and run wide there: in a curve most cars spun
  when braking hard on snow. Now the brakes press harder (× 1.24 on dirt, × 1.28 on snow) while an anti-lock limit
  keeps the tyres just short of locking (90 % of their grip instead of 97 %), and a braked front tyre keeps more of
  its cornering grip (a friction ellipse instead of a circle). Every car stops 12-14 % shorter from 100 km/h on dirt
  and 15 % shorter on snow, and braking flat out in a 120 m curve from 0.45 g leaves at most 2.5° of sideslip. The
  cars keep their order: the Dune stops shortest on snow and, with the Kestrel, on dirt; the Thunder and Vortex
  longest. On dirt the Racer, Kestrel, Drifter and Dune now stop about as short as on asphalt (the dirt's rolling drag
  helps the brakes); snow is still longer for every car but the Dune.
- **Walls along loose ground (version 6.10.0)** are slidier: the friction of a wall hit and of rubbing along it is ×
  0.55 on dirt and × 0.45 on snow (the speed going into the wall still goes). Scraping a wall at 108 km/h for 2 s, the
  Racer loses 11.3 m/s on asphalt, 7.1 on dirt and 5.4 on snow. Walls still cost time: the medal autopilot's lap beats
  never braking (riding the walls) on every dirt and snow track with the Racer (see Known limits in `HANDOFF.md` for
  the Vortex and Thunder on Northern Lights).

What that does to each car (measured with `tools/car_stats.gd --surface=dirt` and `--surface=snow`):

| Car | Grip kept on dirt / snow | 100-0 km/h: asphalt / dirt / snow | Cornering grip on a 30 m circle: asphalt / dirt / snow | Top speed: dirt / snow (asphalt) | Drift held on dirt / snow |
| --- | --- | --- | --- | --- | --- |
| Racer | 70 % / 55 % | 30.7 / 29.8 / 36.6 m (6.9.0: 34.0 / 43.0) | 1.68 / 1.15 / 0.91 g | 266.7 / 271.1 km/h (277.7) | 1.08 / 1.47 s |
| Kestrel | 72 % / 58 % | 27.7 / 27.3 / 32.8 m (31.2 / 38.5) | 1.78 / 1.26 / 1.02 g | 225.9 / 227.6 km/h (230.2) | 0.93 / 1.13 s |
| Thunder | 62 % / 48 % | 33.8 / 37.7 / 47.1 m (43.0 / 55.2) | 1.47 / 0.90 / 0.68 g | 294.0 / 301.3 km/h (312.7) | 2.42 / 0.90 s |
| Drifter | 74 % / 60 % | 33.1 / 30.0 / 34.5 m (34.8 / 40.5) | 1.59 / 1.15 / 0.93 g | 256.7 / 259.7 km/h (264.3) | 2.95 / 4.00 s |
| Dune | 97 % / 72 % | 31.7 / 27.4 / 28.7 m (31.2 / 33.8) | 1.71 / 1.63 / 1.21 g | 217.6 / 219.5 km/h (222.4) | 0.58 / 0.63 s |
| Vortex | 55 % / 42 % | 28.8 / 37.2 / 47.1 m (42.4 / 55.2) | 1.68 / 0.89 / 0.67 g | 315.8 / 320.3 km/h (321.4) | 3.10 / 3.35 s |
| Apex (6.22.0) | 45 % / 34 % | 20.7 / 37.9 / 48.3 m | 2.05 / 0.79 / 0.58 g | 268.5 / 274.7 km/h (283.9) | none (the test driver can't hold one) |
| Quadra (6.24.0) | 84 % / 82 % | 31.2 / 27.6 / 27.3 m | 1.62 / 1.33 / 1.30 g | 238.1 / 240.8 km/h (244.9) | 0.92 / 0.93 s |
| Sarthe (6.29.0) | 50 % / 38 % | 23.7 / 37.8 / 48.1 m | 1.86 / 0.86 / 0.65 g | 309.2 / 319.5 km/h (335.9) | 0.73 s / none |

Why these tracks:

- **Ramp Rally** (desert) is a rally stage now: from the first jump's run-out to the third jump, the S-bend, the dune
  and the banked left are dirt, and the big 7 m jump takes off from it.
- **Canyon Run**: the double-left turnaround between the two canyons is a gravel track, a place to slide the car
  round instead of braking to a crawl.
- **Mountain Pass** (alpine): the fast valley sweepers at the start are a dirt road, and the summit ridge is packed
  snow; the asphalt comes back 60 m before the first hairpin down, so you brake for it on tarmac.
- **Hairpin Valley** (alpine): packed snow from the third switchback up and over the ridge, the highest and coldest part.

The three tracks of version 6.4.0 were made for the surfaces: see [Tracks](#tracks). The other eight tracks are all
asphalt and unchanged. On loose ground the tyres throw up **dust** on dirt and **snow spray** (blue-grey, so it shows
on the white road) on snow (more when you slide; fewer particles at Medium and Low graphics; the AI opponent you race
throws them up too), leave **tyre tracks in the colour of the surface** (faint ones even without sliding). The
track page names a track's surfaces ("Circuit · 3 laps · 2.37 km a lap · Asphalt, dirt").

**How they look (version 6.10.0).**

- **Mud and snow on the screen.** On dirt, splats of mud hit the screen (some run down in a drip) and a film of dried
  mud and specks creeps in from the corners and the bottom; on snow, flecks of snow land and melt into clear drops and
  frost grows in from the corners; a few clods or flakes fly past close to the camera. It builds up with speed, with
  sliding and when you follow the AI car close behind on loose ground, and on asphalt it slides off and fades within
  about two seconds. It always stays out of an oval around the middle of the screen, so the road ahead stays clear;
  there are fewer splats at lower graphics quality, and **Mud and snow on the screen** in [Settings](#settings) turns it off.
  (It replaces version 6.3's camera rumble on loose ground; hitting or scraping a wall still shakes the camera.)
- **The roads.** Dirt has two worn wheel ruts in each lane (darker and packed, fewer stones), damp patches, small dark
  puddles in the ruts, pebbles and cracks, and a colour that drifts over 50-200 m; snow has packed grey tyre tracks in
  the lanes, loose white powder at the sides, glints that twinkle as you move, glossy blue-grey ice in places and
  bluish shade in the hollows. The detail is mixed from two samples at different scales and angles, so no tile repeats
  at driving height.
- **Where the surface changes** the road is no longer cut by a straight line: the dirt reaches onto the asphalt in big
  ragged patches and tongues carried along the wheel tracks, snow drifts in from the edges, scattered clumps lie a
  little before and after, and the tarmac next to it is dusty or frosted. The look spreads over about ±20 m while the
  grip still changes over about 10 m, and the middle of the look's change follows the grip's, so what you see and what
  you feel agree.
- **The barriers** along dirt are darker low down with smears and drops of mud, wet mud at the foot and grime
  streaks running down; along snow they have a crust of snow on top, snow piled at the foot, rime and flecks of snow
  low down and a glossy glaze of ice in places. It fades in and out with the surface.

| Mud on the screen on Ramp Rally | Snow and frost on Hairpin Valley |
| --- | --- |
| ![The Dune at 150 km/h on the rutted, pebbly dirt of Ramp Rally between cones, splats and specks of mud at the edges of the screen, the middle clear](docs/screenshots/screen_mud.png) | ![The Racer on Hairpin Valley's packed snow between cones, flecks of snow and melting drops at the edges of the screen and a haze of frost in its top corners](docs/screenshots/screen_snow.png) |

| The change onto dirt, version 6.9.0 | The same spot in version 6.10.0 |
| --- | --- |
| ![Ramp Rally: the asphalt ends at a straight line across the road and the dirt begins](docs/screenshots/border_old.png) | ![Ramp Rally: tongues and patches of dirt reach onto the asphalt along the wheel tracks, dusty tarmac round them](docs/screenshots/border_new.png) |

The four tracks are **new versions** of themselves: best times, best scores and ghosts set on them before 6.3.0 no
longer count (the menu shows none and the medals are new), and so do the AI's best laps there. They are not deleted:
the save file keeps them under `"archive"` (see [Saved data](#saved-data)). The new author times compared with the
old all-asphalt ones:

| Track | Racer | Kestrel | Thunder | Drifter | Dune | Vortex |
| --- | --- | --- | --- | --- | --- | --- |
| Hairpin Valley (snow) | +20.65 s | +18.22 s | +30.07 s | +19.95 s | +11.10 s | +36.55 s |
| Ramp Rally (dirt) | +13.22 s | +9.32 s | +19.40 s | +11.90 s | +1.77 s | +28.95 s |
| Mountain Pass (dirt and snow) | +5.58 s | +4.08 s | +7.37 s | +4.77 s | +1.60 s | +8.80 s |
| Canyon Run (dirt) | +8.62 s | +7.95 s | +6.65 s | +9.25 s | +0.77 s | +14.23 s |

**Version 6.10.0** changed the brakes and walls on loose ground, so the medal times of the seven dirt and snow tracks
were worked out again (`tools/medals.gd --update`; the eight asphalt tracks keep theirs to the millisecond) and their
AI opponents recalibrated. Best times, scores and ghosts set before stay (a record set under the old brakes may be a
little easier or harder to beat now), and so do tracks opened and rewards paid. The author times, against 6.9.0:

| Track | Racer | Kestrel | Thunder | Drifter | Dune | Vortex |
| --- | --- | --- | --- | --- | --- | --- |
| Hairpin Valley | -3.68 s | -4.10 s | -3.27 s | -4.33 s | -1.82 s | -3.73 s |
| Ramp Rally | -1.48 s | -1.57 s | -2.57 s | -2.17 s | +0.03 s | -3.87 s |
| Mountain Pass | -0.70 s | -0.12 s | -1.27 s | -0.50 s | -0.05 s | -0.98 s |
| Canyon Run | -0.42 s | -0.95 s | -1.52 s | -0.15 s | +1.78 s | -0.93 s |
| Forest Rally | -3.45 s | -2.33 s | -7.73 s | -1.35 s | +2.00 s | -8.28 s |
| Northern Lights | -2.53 s | -1.35 s | -6.22 s | -0.53 s | -0.25 s | -9.32 s |
| Summit Rush | -1.88 s | -1.57 s | -2.85 s | -2.62 s | +0.67 s | -3.80 s |

(Mostly faster: braking later and sliding along walls saves time. The Dune, which already braked best on loose
ground, gains little, and its fastest autopilot run came out up to 2 s slower on four tracks.)

### Cones and run-off

Since version 6.27.0 the eleven tracks with loose ground (every track with dirt, snow, gravel, sand, ice or mud:
Hairpin Valley, Ramp Rally, Mountain Pass, Canyon Run, Forest Rally, Northern Lights, Summit Rush and the four rally
stages) have **no barriers**. Instead:

- **Cones** stand 0.45 m beyond both edges of the road, every 12 m on the straights and closer in the bends (down to
  5 m in a tight one): 400 to 930 on a track. Touch one and it flies off the way you hit it, tumbles and stays down
  for the rest of the race; a restart stands them all up again. **Each cone adds 0.5 s** to your race time, which the
  time on the screen and every split include, and it spoils the clean-driving combo like a wall contact, but costs no
  points. A line at the top right says what it cost ("Cone +0.5 s", "3 cones +1.5 s") and the results count them ("4 cones
  knocked over: +2 s, in the time."). Every car in the race knocks the same cones, the AI's too.
- Beyond them is a **run-off** of the track's loose ground (snow, dirt, gravel, sand or mud), up to **10 m** wide where
  no other road is near: from the road's edge it slopes down to the level of the land around in 1.5 to 6 m, then
  stays flat. It works like a gravel trap: half of that surface's grip and a drag of about 0.4 g (a car coasting
  from 108 km/h is down to 68 km/h in 2 s; on the road it would still do 95), so cutting across it or running wide
  costs more time than it saves, even before the cones. Below 29 km/h the drag eases off, so you can always drive
  back out, even on ice. At its far end the car is held back softly (no wall hit, no sparks); the camera follows you
  out.
- At the very ends of a sprint's road, behind the start and past the finish, the old walls still stop the car. A
  track definition can keep all its barriers with `"edges": "walls"`. The lamp posts, banners and arrow boards that
  stood on the barriers are gone with them; the grandstand moved back beyond the run-off.
- The AI opponents on these tracks were **trained again** without the walls (`tools/opponents.gd --train --retrain`):
  in training a car that goes out over the cone line pays one cone's penalty, so the networks learn to stay on the
  road, and their races (with real cones) set the levels. The medal times were measured again with the cones.
- Your records, ghosts, medals and trained networks on these tracks stay: the tracks are the same roads.

| Cones instead of barriers | Off the road |
| --- | --- |
| ![The start of Pine Ridge with the Racer on the asphalt: orange cones stand along both edges where the barriers used to be, a grey run-off beside the road and the grandstand set back beyond it; at the bottom the card with the track, the race, the car and the keys](docs/screenshots/cones.png) | ![The Racer out on the grey run-off of Pine Ridge, right of the gravel road and its cones, one of them flying, with "Cone +0.5 s" three times in red under the score](docs/screenshots/runoff.png) |

### Tracks

| # | Track | Type | Length | Scenery | Surface | Difficulty | What it asks of you |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | Rookie Oval | 3 laps | 2.17 km/lap | meadow | asphalt | ★ | Learn the car, carry speed through sweepers |
| 2 | Hairpin Valley | 3 laps | 2.44 km/lap | alpine | asphalt, packed snow over the ridge | ★★ | Five switchbacks over a ridge: brake early, power out |
| 3 | Ramp Rally | 3 laps | 2.37 km/lap | desert | asphalt, dirt from the first jump to the third | ★★★ | Four kicker jumps of 4-7 m: hit each ramp straight |
| 4 | Banked Speedway | 3 laps | 2.84 km/lap | dusk | asphalt | ★★★ | Steep banked bowls (24-28°): trust the banking |
| 5 | Technical Trial | 3 laps | 2.70 km/lap | canyon | asphalt | ★★★★ | A 10 m chicane, a jump, banked sweepers and a switchback climb |
| 6 | Grand Marathon | Sprint | 7.20 km | meadow | asphalt | ★★★★★ | Everything from 1-5 in one long point-to-point run |
| 7 | Coastal GP | 3 laps | 2.90 km/lap | dusk | asphalt | ★★★ | Fast grand-prix circuit: big braking zones, quick esses |
| 8 | Mountain Pass | Sprint | 4.64 km | alpine | asphalt, a dirt valley road, packed snow on the summit | ★★★★ | Banked switchbacks up to the summit and a twisting descent |
| 9 | Canyon Run | 3 laps | 2.90 km/lap | canyon | asphalt, a dirt turnaround at the far end | ★★★★★ | Narrow road, jumps, blind crests and tight S-bends |
| 10 | Night Highway | 3 laps | 3.12 km/lap | night | asphalt | ★★ | Kilometre-long straights and slow corners under the lights: brake hard, then fire the nitro |
| 11 | Lighthouse Bay | 3 laps | 2.35 km/lap | seaside | asphalt | ★★★ | Long sweeping bends round a bay, past a lighthouse: hold the drift |
| 12 | Seaside Stunts | Sprint | 3.02 km | seaside | asphalt | ★★★★ | Six kickers down the coast road, with step-downs and a 7.5 m launch |
| 13 | Forest Rally | 3 laps | 2.54 km/lap | autumn | dirt, but for the start and finish straight | ★★★ | A rally stage through autumn woods: flowing bends to slide through, crests and two jumps |
| 14 | Northern Lights | 3 laps | 2.83 km/lap | arctic | packed snow, two asphalt stretches | ★★★★ | Banked snow bowls (20-24°), a jump and long slides at night under the aurora: smooth hands win |
| 15 | Summit Rush | Sprint | 4.38 km | highland | asphalt, a dirt forest climb, packed snow on the summit, dirt again on the way down | ★★★★★ | The finale: two jumps, sweeping switchbacks up to 18 m, the snow, and a flying descent |
| 16 | Pine Ridge | Sprint | 3.35 km | pinewood | gravel, but for the start and the finish | ★★★ | A fast gravel stage through the pine forest: flowing bends, blind crests and two jumps |
| 17 | Dune Sea | Sprint | 3.92 km | dunes | soft sand, a gravel lake bed, asphalt at the start and the finish | ★★★★ | Long slides over the dunes, a flat-out dry lake bed and a jump off a dune |
| 18 | Frozen Lake | Sprint | 3.21 km | frozen | bare ice out on the lake, packed snow along the shore | ★★★★ | Brake early and steer with the throttle: on the bare ice a car keeps a quarter to a half of its grip, and there is a jump off the bank |
| 19 | Monsoon Trail | Sprint | 3.21 km | jungle | deep mud, a gravel climb | ★★★★★ | A narrow (11 m) jungle track in the rains: two hairpins up a gravel climb and a drop off the ridge |
| 20 | Monaco | 2 laps | 3.35 km/lap | riviera | asphalt | ★★★★★ | The real harbour street circuit, 12 m wide between walls: the climb to the Casino, the Grand Hotel hairpin (10.5 m), the long bend along the sea and the swimming pool |
| 21 | Silverstone | 2 laps | 5.85 km/lap | parkland | asphalt | ★★★ | The real airfield circuit: Copse, the Maggotts-Becketts sweepers, the Hangar and Wellington straights, the Loop |
| 22 | Spielberg | 2 laps | 4.28 km/lap | styria | asphalt | ★★★ | The real Austrian circuit: a long climb to the hairpin at the top (18 m up), then fast sweepers down the hill |
| 23 | Le Mans | 1 lap | 13.63 km/lap | sarthe | asphalt | ★★★ | The 24-hour circuit: the 6 km Mulsanne straight through the woods with two chicanes, the Mulsanne and Arnage hairpins, the Porsche curves |

#### The grand-prix circuits (version 6.28.0)

Monaco, Silverstone and Spielberg (the circuit called the Red Bull Ring; the game names it by its town, as it keeps
sponsors' names and logos out) are the real circuits. Their shapes are traced from the centre lines of the
[bacinger/f1-circuits](https://github.com/bacinger/f1-circuits) data set (MIT licence, © Tomislav Bacinger): each line
was split into straights and turns, and the lengths and radii were fitted until the track sits within about 10 m of the
real one on average (Monaco 9 m, Silverstone 7 m, Spielberg 3 m); `tools/gen_tracks.gd` has the result as turtle
programs, like every other track. The laps are the real length (3.35, 5.85 and 4.28 km against 3.34, 5.89 and
4.32 km) and start on the real start straight in the real direction, so north is up on the minimap. The physics allows
heights of 0-18 m only, so the climbs are lower than the real ones: Monaco rises 15 m from Sainte Devote to the
Casino, Spielberg 15 m from turn 1 to the hairpin. The corners are the real ones too, which makes Monaco the tightest
track in the game: 12 m between the walls and a hairpin of 10.5 m.

Each has a scenery of its own: Monaco a pastel town that lines both sides of the streets (the houses are boxes drawn
with windows, shutters and shop fronts, `world/shaders/town.gdshader`), the sea to the south-east with boats, and palms;
Silverstone flat green English fields with copses and fair-weather clouds; Spielberg green hills with spruce woods and
the Alps behind. Real laps are long (the medal autopilot takes about 1:40 a lap at Monaco and 2:13 at Silverstone), so
the three run two laps each. They come after Monsoon Trail, open one after the other with a bronze as usual, and make
the seventh championship, the **Grand Prix Cup** (Silverstone, Spielberg, then Monaco).

| Monaco | Silverstone | Spielberg |
| --- | --- | --- |
| ![Monaco: the red Racer climbing a curving street between barriers with red and white kerb boards, pastel houses with rows of windows on both sides](docs/screenshots/monaco.png) | ![Silverstone: the Racer on a wide, flat straight between barriers with blue boards, green fields and copses on both sides](docs/screenshots/silverstone.png) | ![Spielberg: the Racer on the start straight between barriers, spruce woods and green hills, snowy Alps behind](docs/screenshots/spielberg.png) |

#### Le Mans (version 6.33.0)

Le Mans is the Circuit de la Sarthe, the circuit of the 24-hour race, at its real length: one lap is 13.63 km (the real
one 13.626 km), more than twice a lap of Silverstone and longer than the Grand Marathon. No traced outline of it was at
hand (the grand-prix circuits' data set has no Le Mans, and the map services were out of reach where it was built), so
it is laid out by hand from its known corners and their lengths: the pit straight up to the Dunlop curve and the chicane
under the bridge, the esses down the hill, Tertre Rouge, the Mulsanne straight through the woods (6 km with its two
chicanes and the kink), the Mulsanne corner, the fast road back with its kinks, Indianapolis and Arnage, the Porsche
curves through the woods and the two chicanes before the pits. It looks like the real one on the minimap, though not to
the metre. It is 14 m wide between walls, runs one lap a race (the medal autopilot takes 3:23 with the Sarthe and 4:25
with the Dune) and opens with a bronze on Spielberg. Its scenery (sarthe) is a June evening: a low golden sun and long
shadows, pine and oak woods close along the straights and farmland beyond, with the headlights just starting to matter.
It is in no championship; its long lap is the place for the [endurance races](#endurance-races-version-6330).

![Le Mans: the red Racer on nitro at 239 km/h down the long straight between barriers, the road running dead straight to the horizon past pines and oaks and open fields, the map of the whole circuit at the bottom left](docs/screenshots/le-mans.png)

#### The reworked corners (version 6.6.0)

Version 6.6.0 opened up the corners that caught cars out the most on five tracks. Every hairpin (a turn of about
180°) is now at least 24 m round, the road through it 2-3 m wider, and the straights next to each corner were
shortened by as much as the corner grew, so each track keeps its shape, its start and its dirt and snow where they
were. Radius and road width, before and after:

| Track | What changed | Length |
| --- | --- | --- |
| Hairpin Valley | the six switchback corners 16 → 22 m and the two hairpins down 17 → 24 m, on a 15 m road (was 13); the snowy left at the end of the ridge keeps its 40 m but is 15 m wide and banked 12° (it was flat) | 2.42 → 2.44 km/lap |
| Technical Trial | the two hairpins of the switchback climb 15 → 24 m, on a 16 m road (14); the 10 m chicane stays | 2.59 → 2.70 km/lap |
| Grand Marathon | the hairpin of the switchback climb 16 → 24 m and the corners either side of it 20 → 24 m, on a 17 m road (15) | 7.18 → 7.20 km |
| Mountain Pass | the six banked hairpins 18 → 24 m going up and 19 → 25 m coming down, on a 15 m road (13) | 4.50 → 4.64 km |
| Canyon Run | the hairpin of the far tongue 13 → 24 m and the rights either side 20 → 26 m, on a 13 m road (10); the gravel turnaround's two lefts 22 → 28 m on a 12 m road (10); the narrow canyons stay narrow | 2.85 → 2.90 km/lap |

How much it helps, measured with the medal autopilot (`tools/corners.gd`, all 50 settings of the medal sweep with
each of the six cars): it touches a wall on these five tracks 6-41 % less per lap (Hairpin Valley 140 → 82 steps of
wall contact a lap, Technical Trial 104 → 92, Grand Marathon 147 → 138, Mountain Pass 148 → 133, Canyon Run 159 →
139), and it is 10-17 km/h faster through the hairpins at their slowest point (Technical Trial's hairpins 14 → 27
km/h, Canyon Run's 13 → 30, Mountain Pass's 49-51 → 60-63). The new author times are 10.7 s faster to 5.2 s slower
than the old ones, depending on the track and car (the tracks got 18-142 m longer).

| Technical Trial's first hairpin in 6.5.0 (15 m) | The same hairpin in 6.6.0 (24 m), from the same camera |
| --- | --- |
| ![Technical Trial's first hairpin before version 6.6.0: a tight 15 m U-turn in the desert, the red Racer in it](docs/screenshots/corners-before.png) | ![The same hairpin after version 6.6.0: a much rounder 24 m U-turn on a wider road, a checkpoint gate on the way in](docs/screenshots/corners-after.png) |

These five tracks are **new versions**: best times, best scores and ghosts set on them before 6.6.0 no longer count
(the menu shows none, and the medal times and AI opponents are new). They are not deleted: the save file keeps them
under `"archive"` (see [Saved data](#saved-data)). Money and points already paid for medals and AI wins on them stay
paid and are not paid a second time: a track pays each medal and each AI level once per car, whatever its version.

Tracks 13-15 (version 6.4.0) come after the twelve of the browser version, harder from one to the next, and each
has a scenery of its own: **autumn** (a golden afternoon in mixed woods that grow close to the road: orange oaks, red
maples, birches and pines), **arctic** (a polar night with the northern lights rippling over the sky, snowy pines,
moonlight, lit barriers and headlights) and **highland** (bright and cold: larch and pine forest below, and above it
snow on the ground beside the snowy road, where the trees carry snow too).

Tracks 16-19 (version 6.23.0) are the **rally stages**: point-to-point sprints on gravel, sand, ice and mud (see
[The rally surfaces](#the-rally-surfaces-version-6230)), with no street lamps beside the road and a scenery each:
**pinewood** (a northern summer day in a forest of tall pines and green birches), **dunes** (the open desert at
midday: pale sand hills in the haze, a few palms and dry scrub), **frozen** (a winter morning on a lake, a low rosy
sun and snowy pines along the shore) and **jungle** (the rainy season: a low grey sky, mist between palms and
broad-leaved trees, ferns by the road, headlights on).

| Pine Ridge | Dune Sea |
| --- | --- |
| ![Pine Ridge: the Racer turning into a gravel bend lined with cones, a grey run-off beside it, pines and green hills behind](docs/screenshots/pine-ridge.png) | ![Dune Sea: the Dune buggy sliding on rippled sand between cones, a dust cloud behind it, red rocks and palms out to the horizon](docs/screenshots/dune-sea.png) |

| Frozen Lake | Monsoon Trail |
| --- | --- |
| ![Frozen Lake: the Racer on cracked blue ice between cones, snow-covered pines and a low sun](docs/screenshots/frozen-lake.png) | ![Monsoon Trail: the Dune buggy on wet, rutted mud with puddles between cones, broad-leaved trees and palms on both sides under a grey sky](docs/screenshots/monsoon-trail.png) |

| Forest Rally | Northern Lights | Summit Rush |
| --- | --- | --- |
| ![The Racer with nitro on Forest Rally's dirt road between cones, golden, orange and red autumn trees and dark pines on both sides, specks of mud at the edges of the screen](docs/screenshots/forest-rally.png) | ![The Racer on Northern Lights at night, its headlights on the packed snow between cones, green and blue northern lights over the mountains](docs/screenshots/northern-lights.png) | ![The Racer sliding through a dirt bend of Summit Rush between cones, dust behind it, green and golden larches beside the road and snowy peaks behind](docs/screenshots/summit-rush.png) |

Roads vary in width (10 to 22 m) and height (up to about 18 m of climb). A map of the first twelve tracks is in
[web/docs/tracks-overview.svg](web/docs/tracks-overview.svg) (their layouts are the browser version's, except the
corners reworked in 6.6.0; the browser version has no dirt or snow, and not tracks 13-19).

## Training the AI

(New pages in version 7.2.0.)

1. Open the menu's **AI lab** tab, pick a car (**C** takes the next one) and press **Train one**, or **Train more** when it
   has an AI already.
2. The next page says what will happen. The highlight is on **START TRAINING**, so **Enter** starts with everything as it is.
   What you can change first:
   - **The tracks**, along the bottom: click a photo to tick it (with the keys: ↓, then Enter). With several, every car
     drives each of them in turn and its score is the average, which gives a driver that copes better with a road it doesn't
     know. An AI comes with the tracks it trained on last ticked; leave one out, and the page warns you that it may forget it.
   - **Start with**: **Its AI** goes on from what this car's AI knows, **Beginners** know nothing. Before beginners take the
     place of an AI the car has, the game asks.
   - **A car that hits a wall**: **Drives on** goes on racing, but loses points for every touch, more the harder it hits
     and the longer it scrapes along, so the AI learns to brake. **Is out** takes the car out of the round the moment it
     touches a wall, or a cone where there are no walls.
   - **Driving style** (version 7.6.0): **Safe** makes walls and cones cost twice as much and the bonus for a quick finish
     smaller, **Balanced** is the usual scoring, **Fast** makes walls and cones cost half and the finish bonus bigger. Move
     any number on **Scoring** and it is **Your own**.
   - **Advanced** (**Tab**, X on the gamepad; Tab goes on through all four parts) has the rest. **Cars at once**: 20 to 400,
     normally 80; more find the way in fewer rounds, but each round takes longer. **Laps of a circuit**: 1 is quickest; an AI
     trained on one lap can still race three. **How much changes** from round to round: the chance that each connection in
     a brain is nudged, normally 10 %. **Brain cells**: how many sit between what it senses and what it does, 12 or for
     example two layers of 16 and 8. An AI keeps the brain it has. Since version 7.6.0 also, each a slider:
     **How far a change goes** (0.50: how far a nudged connection moves), **Best kept as they are** (5 %), **New random
     cars** (3 %), **Two parents mixed** (70 %: how often a new car mixes two good ones instead of copying one), **Stop
     after** so many rounds and **Stop with no new best for** so many rounds (both Never at first: it then pauses by
     itself and keeps the best), **Changes follow progress** (off: when on, a new best makes the next changes smaller and
     five rounds without one bigger, between a quarter and twice How much changes) and **Variety** (off: when on, each car
     starts up to 1.5 m aside and a little turned, and its distance sensors are up to 4 % off, so it copes with more, but
     learns slower).
   - **Scoring** (version 7.6.0): the points for getting far (1000 for the whole distance), for the checkpoints (200), for
     finishing quickly (500 at 180 km/h on average, up to half as much again when quicker) and for the speed of a car that
     doesn't finish (50); what each second against a wall (4 s) and each m/s of speed a wall takes (0.2 s) cost, and the
     seconds for going out over the cones (0.5 s).
   - **Rules** (version 7.6.0): when a car is out of the round: stuck for 3 s, 20 m the wrong way, slower than 29 km/h
     from checkpoint to checkpoint with 10 s extra for each and 20 s for the race, or still driving when the winner's time
     has gone by 1.25 times (and 5 s).
   - Every slider has a white mark at its usual value, its number turns white when it differs, and the panel scrolls where
     they don't all fit (the arrows go row by row). **BACK TO USUAL**, beside START TRAINING, puts every setting back.
3. The crowd sets off, and the page around it shows how it goes. What you can do:

| Key | Gamepad | |
| --- | --- | --- |
| Space | Menu | Pause, and go on |
| 1, 2, 3 | ← → on **Speed** | The speed: **1×** is real time, **6×** six times as fast, **Max** as fast as your PC can |
| V | Y | The camera: behind the car, or the whole track from above with a dot for each car |
| Tab, Shift + Tab | RB, LB | Look at the next car, or the one before. A click on a car works too |
| F | View | Back to the car in the lead |
| Enter | A | **Watch it**: the best one so far drives alone |
| N | X | **Race it**: you race it, on a track that is open to you |
| T | | (version 7.6.0) **Tune**: how it breeds, changed while it trains (below) |
| O | | The settings |
| Esc | B | **Done**: back to the AI lab. The training waits, and **Train more** with the same settings goes on where it was |

![The page before the training: "Train the Vortex", generation 28 so far, "80 cars start together, all with its AI, each a little different", on 3 tracks, and the yellow button Start training. On the right the basic settings: start with its AI or with beginners, and what happens to a car that hits a wall. Along the bottom the photos of all 23 tracks with a box each, Coastal GP, Lighthouse Bay and Seaside Stunts ticked](docs/screenshots/training-setup.png)

| The advanced settings | From above |
| --- | --- |
| ![The same page with Advanced picked: how many cars at once, the laps of a circuit, how much changes from round to round, and the brain cells, greyed out with the note that its AI keeps the 12 it has](docs/screenshots/training-advanced.png) | ![An AI training on Silverstone seen from above: the whole circuit as a line, with white dots for the cars strung out along it, a yellow one for the car in the lead and a grey one for a car that got stuck](docs/screenshots/training-above.png) |

**Tune** (version 7.6.0) opens a panel over the cars with How much changes, How far a change goes, Best kept as they are,
New random cars, Two parents mixed, Stop after, Stop with no new best for and Changes follow progress. What you set counts
from the next round on, and a thin yellow line on the score chart marks the round. The scoring, the rules and variety stay as
they were when it started: a score is only worth comparing with scores earned by the same rules. When **Changes follow
progress** is on (or you changed How much changes) the chart also shows how much changes, round by round, as a thin yellow
line of its own scale. When it **stops by itself** it pauses at the start of the next round, the best is saved and the line
under the generation says why; pick a speed to go on.

**Max** draws none of the 3D view: the track's photo stands there, with how many times faster than real time it goes. It runs on
a background thread with the native trainer (FleetSim, a small C++ library in `bin/` that steps the whole crowd on
several CPU cores), so the screen stays smooth, and the scores and the saving go on. With 80 cars it ran about 120-150 times
faster than real time in the game on a 4-core test PC (Linux, nothing else running; the browser version managed 30-40×).
If the native library is missing or doesn't load, training runs in GDScript instead, at only about real time with 80
cars, and the page says so. Pause, another speed, Watch it or Race it go on exactly where it was.

What the page shows while it learns:

- **Generation**: the round being driven. The line under it says what happened last: a new best, saved at once, or which
  round the best one is from. After 25 rounds without a new best it says what may help.
- **This round**: how many cars still drive, have finished or are out, and why; and how many touched a wall or knocked over a
  cone.
- **Best so far**: the score and the best time on each track.
- **The car you look at**: its speed, and its brain at work. On the left what it senses, on the right what it does; blue
  connections are positive weights, red ones negative, thicker means stronger, and the cells light up as they fire. The rays
  it measures the road with are drawn in the 3D view (green: the wall is far, red: it is close).
- **Score**: the best and the average of every round. Point at it for the numbers of any round.

**Nitro** (version 6.15.0). The AI has a nitro button and sees how full its tank is, and it learns when to fire it
like everything else: a network that burns it where it gains time finishes faster and scores better. Its tank
refills by the same rule as yours, from the points a clean run would bank: 500 × the combo (x1 to x5) for each
clean checkpoint and 2,000 for a clean lap, 16,000 to a full tank (× the nitro upgrade's refill); a wall contact
spoils the checkpoint and the lap as it does for you (drifts and jumps refill nothing for the AI, and it scores no
points). Training and Watch the AI use nitro; the AI cars you race
don't (see [Nitro](#nitro)). New networks start with the nitro output switched off (its weights at zero) and evolve
it from there, so a population of random drivers doesn't burn nitro into the walls.
Measured in version 6.15.0 with 80 cars, seed 1 and 150 generations at Max: on Rookie Oval the AI learned to fire nitro coming out of
the corners onto the straights (in a 3-lap race 13 burns, 9 % of the race, 86 % of it with a straight road ahead,
using its whole tank and the 1.2 tanks its clean checkpoints refilled); its race takes 2:02.817 with nitro and
2:04.533 with an empty tank. On Night Highway: 21 burns, 3:12.483 against 3:14.217. The same training run without
nitro (`--no-nitro`) ended with a best lap of 43.150 against 42.383 with nitro (Night Highway 1:07.500 against
1:05.550).

**Cars.** Every car has its own AI: training the Thunder's saves the Thunder's and leaves the Racer's alone. A training
belongs to its car, with the upgrades it has, and to its settings; when you start another one, the one that waits ends
(what it learned is saved). Each car learns its own
driving: a network trained with one car may get round with another (on Rookie Oval with cars that hit a wall out, the six
networks trained 20 generations each finished a lap with 14 of their 30 other cars, mostly slower than that car's
own network) or crash out in the first corner, so train each car's AI with that car.

**Braking** (version 7.5.0). With **Drives on** the AI used to keep full throttle and turn its corners off the outside wall:
a wall slows a car faster than its tyres do, and all it cost was the speed. Now walls cost points, and the AI has a
sense that tells it in time when to brake, the [braking margin](#how-the-ai-works). Beginners learn it within some 40
generations and are hardly slower for it. Whole races of the best one after 100 generations, 80 cars, one lap a round, two
runs each (the time against the author time, the time spent against a wall, the touches):

| | Before (7.4.0) | Now |
| --- | --- | --- |
| Technical Trial, Racer | 0.98 / 0.98 × author, 21.5 / 14.7 s, 58 / 58 touches | 0.99 / 0.97 × author, 0.1 / 0.2 s, 2 / 2 touches |
| Monaco, Vortex | 0.96 / 0.97 × author, 13.4 / 5.3 s, 42 / 30 touches | 1.03 / 0.99 × author, 0 / 0.1 s, 0 / 1 touch |
| Coastal GP, Thunder | 0.94 / 0.97 × author, 2.6 / 3.6 s, 15 / 18 touches | 0.99 / 0.98 × author, 0.2 / 1.7 s, 2 / 4 touches |
| Rookie Oval, Racer | 1.01 / 1.00 × author, 1.1 / 0.7 s, 5 / 3 touches | 1.01 / 1.00 × author, 1.0 / 0 s, 2 / 0 touches |

What is left is mostly the second lap: a round of one lap starts from a standstill, so the AI has never seen the first
corner at full speed. **Laps of a circuit** (Advanced) at 2 teaches it that too. With **Is out** the first touch ends the
round for that car: it learns to brake as well, but it takes longer until the first one gets round at all (Technical Trial
in generation 17, Monaco in generation 70, against generation 1 with **Drives on**).

### How the AI works

- **Network** (`ai/network.gd`): a small fully connected network with tanh activations.
  - 20 inputs (`ai/sensors.gd`): 9 distance rays fanning out from the nose (-90° to +90°, 100 m range),
    speed, side slip, yaw rate, two "aim" angles to points on the road ahead (further ahead at higher speed),
    how much the road turns 25-60 m ahead, three **corner margins**: how much faster than its current
    speed the car could take the tightest corner 0-50 m, 50-110 m and 110-200 m ahead, (version 6.15.0)
    the **nitro tank** (0 empty to 1 full) and (version 7.5.0) the **braking margin**.
  - The **braking margin** is what a driver knows who has walked the track: how much faster than now this car could be
    here and still slow down for every corner to come, however far away it is. Above zero there is room, below zero it is
    time to brake. The game works it out once for each track and car, from the bends of the road and what the car's tyres,
    brakes and downforce can do. The corner margins alone look no further than 200 m, too short for a car at 300 km/h.
  - Speed and corner margins are measured against the car's own top speed, so "1" means flat out for every
    car and a corner the car can take flat out reads the same in each. For the Racer the inputs are exactly those of earlier versions, so Racer
    networks from version 6.0-6.1 and from the browser drive exactly as before.
  - 3 outputs: steering (left/right), throttle (positive = accelerate, negative = brake/reverse) and (version
    6.15.0) **nitro** (above 0 burns nitro, as much as the output says; at 0 or below it doesn't).
  - The network is also run on the mirror image of its inputs and the two answers are combined, so it
    drives left and right corners the same way.
- **Evolution** (`ai/genetic.gd`): the top 5 % survive unchanged, parents are picked by tournament
  selection, children mix their parents neuron by neuron (70 % of them; the others copy one parent) and are then mutated.
  A few random newcomers (3 %) keep diversity up. Since version 7.6.0 each of these numbers is a setting.
- **Fitness** (`ai/trainer.gd`; the game calls it the **score**): 1000 × share of the race distance covered, + 200 × share of checkpoints reached,
  + a bonus for finishing that grows the faster the car finishes, - (version 7.5.0) what walls cost: every second against one
  counts like 4 s lost on the finish, every 1 m/s of speed a wall takes like 0.2 s (cars that drive on; 0 at the least).
  A car is out of the round when it touches a wall
  (only when a car that hits one **is out**), stalls, drives backwards, is too slow to reach the next checkpoint, falls far
  behind the first car to finish, or runs out of time. Time limits scale with the length of the track. Since version
  7.6.0 every number here is a setting (Scoring and Rules on the training page).

### Saving and loading a network

- The best network is **saved by itself in the save file** as the car's AI whenever it improves, so it survives closing the
  game. **Done** also saves a car of the round under way that is already better. **Train more** in the AI lab goes on with it.
- **Save to a file** in the AI lab writes a copy of the picked car's AI wherever you choose, named for example
  `ai-thunder-gen40.json`.
- **Load a file** in the AI lab makes the AI in such a file the picked car's; when the car has one already, the game asks
  first. Training then goes on from it (the new crowd is made of the loaded network plus mutated
  copies). A network trained with another car loads too, with a note saying which car it learned; it then drives
  the picked car, so expect it to brake too early or too late until it has been trained with that car.

The files are the same format as the browser version's: a network trained in the browser loads here. Since
version 7.5.0 a saved network has 20 inputs and 3 outputs (`"sensorVersion": 4`), which the browser version
can't read (it calls it a version 1 network). Files from the browser and from versions 6.0-6.14 (18 inputs, 2
outputs) and those of versions 6.15-7.4 (19 inputs, 3 outputs) load here and drive exactly as they did: what they
lack is added at zero weight, so they learn to use the braking margin (and the oldest ones nitro) when they are
trained further. A score from before version 7.5.0 was earned while walls cost nothing, so the first round of further
training sets a new one. The file contains the weights, the layer sizes, the sensor version,
the car it was trained with (`"car": "thunder"`; a file without it, like every browser file and those of versions
6.0-6.1, is a Racer network), the generation count, the fitness history, the tracks and wall rule it was trained
with and the AI's best times. Since version 7.6.0 it keeps every setting of the training page too (`"settings"`, for
example `"scoreFinish": 650`), and the page opens with them again; its score only counts as the best so far when the
scoring, the rules and variety are the same as now (a file from before had the usual ones). Networks from version 1 of the game (11 inputs) can't be used with these sensors
and are refused with a message.

### Watching and racing the AI

The AI lab shows the picked car's AI: how many generations it has learned, on which tracks, and its network. **Watch it**
and **Race it** open the race page with **My AI** picked. The race page offers it too, next to the **AI opponents** (Rookie
to Elite, shipped with the game, see [Money, points and cars](#money-points-and-cars)).

- **Watch the AI** (race page) or **Watch it** (while it trains): the AI drives a full race on the picked track
  with its car (from the menu the car you pick next, from the training the car it learns with), with its network and
  sensor rays shown live. If it gets stuck for 3 s it is put back at its last checkpoint.
- **Duel** (race page) or **Race it** (while it trains): you race the
  AI with the car you picked; the AI is a see-through copy of its car you can drive through. Under the race time you see all
  the way how far ahead or behind it is, and the results say who won and by how much. You race only on an
  open track ([Unlocking tracks](#unlocking-tracks)); watching works on every track.
- A car without a network of its own shows **My AI** as "not trained" until you train one in the AI lab or load a file.

![The AI lab for the Vortex: "Vortex AI", generation 120, trained on Rookie Oval, the yellow button Train more with Watch it and Race it beside it, the car on its stand, and on the right its network: what it senses on the left, what it does on the right, with Save to a file and Load a file under it](docs/screenshots/ai-lab.png)

### Training without the game window (optional)

For long runs you can train from the command line with the same code, then load the result in the game
(Godot's console executable on Windows is `Godot_v4.7.2-stable_win64_console.exe`; run these from the
repository folder, after opening the project in Godot once):

```bash
godot --headless --path . --script res://tools/headless_train.gd -- hairpin-valley,technical-trial 100 my-driver.json
# continue later from that file:
godot --headless --path . --script res://tools/headless_train.gd -- hairpin-valley,technical-trial 100 my-driver-2.json my-driver.json
# options: --pop 80  --hidden 16,8  --mutation 0.1  --laps 1  --walls ride|crash  --stop-after 10  --quiet
#          --threads 4  --seed 1  --car racer|kestrel|thunder|drifter|dune|vortex  --gdscript  --no-nitro
```

`--car` picks the car to train (default the Racer); the file records it. `--no-nitro` trains with empty tanks (the
way the shipped AI opponents were trained, since they race without nitro); such a network never saw a full tank
and may drive worse with one (Watch the AI gives it one: on Rookie Oval 2:17.083 instead of 2:02.800). To use the network in the game, pick
that car in the AI lab and press **Load a file**. The physics is deterministic, so a network trained from the command
line drives exactly the same in the game.

## Sound and music

(Version 6.12.0.) What you hear in a race:

- **Your engine**, made live from the car's revs, throttle and gear, so its pitch is exactly the revs: it drops at
  every upshift and picks up again, bounces off the **rev limiter**, burbles and **crackles** when you lift from high
  revs, and the **nitro** makes it harder and brighter with a whoosh on top. Before GO, holding the throttle revs it.
  Each car has its own engine: the **Racer** a smooth race V6, the **Kestrel** a light, high-revving four with a loud
  intake, the **Thunder** a deep cross-plane V8 that burbles, the **Drifter** a turbo four whose turbo whistles as it
  spools and **hisses (blow-off) when you lift**, the **Dune** a rough, rattly air-cooled buggy engine, the
  **Vortex** a high-pitched V12 scream, the **Apex** a shrieking V10 that revs to 11,500, the **Quadra** a
  warbling five-cylinder with the loudest turbo whistle and the most crackle when you lift, and the **Sarthe** a
  muffled, uneven turbo V4 under the rising whine of its electric motor.
- **The tyres and the ground**: squeal on asphalt when the tyres slide (louder the harder they slide), gravel crunch
  and hiss on dirt and crunching snow on snow (with your speed and slide), road roar, and **wind** rising with speed.
- **Hits**: a wall hit is light, medium or heavy by how fast you hit it, scraping along a barrier grinds, a landing
  thumps by how hard you come down; the nitro lighting and respawning have their own sounds.
- **The race**: three countdown beeps and GO, a chime at every checkpoint and lap, the finish, then a fanfare for a new
  medal (or a jingle for a new best time) and a sound for a track you just opened. The music goes down under the finish
  panel.
- **Other cars**: the AI car you race is heard from where it is (quieter, left or right, nearer or farther); your
  best-run ghost is silent (it would double your own engine).

The **music** is electronic: a laid-back track on the menus and three race tracks chosen by the track's scenery
(**Overdrive** on the green and coastal tracks, **Neon Rush** at night, dusk and on the arctic track, **Dust Devil** on
the desert, canyon, mountain and autumn tracks; of the rally stages Pine Ridge plays Overdrive, Frozen Lake Neon Rush,
Dune Sea and Monsoon Trail Dust Devil). The menus click as you move and pick, the shop rings when you buy, the
terminal's keys click as you type.

**Settings → Sound** has four volumes (**Everything**, **Music**, **Engines** and **Effects**, in steps of 10 %; 0 is
off) and **Quiet in the background** (on by default: no sound while another window is in front).

Every sound is made by the project itself: the engines are synthesized while you play (`audio/engine_voice.gd`) and the
effects and music were generated by `tools/gen_sounds.py` (no recordings or sound packs; see
[assets/audio/CREDITS.md](assets/audio/CREDITS.md)). They add about 6 MB to the game (music 3.4 MB, effects 3.0 MB as
files; less inside the exported game, which compresses the effects).

## Settings

The gear at the top right, or **O** (**Menu** on a gamepad), opens the settings: four parts on the left, their settings on
the right. In a race they are in the [pause menu](#the-pause-menu).

| Part | Setting | Choices | What it does |
| --- | --- | --- | --- |
| Display | Fullscreen | On / Off | Fills the whole screen instead of a window. |
| | Graphics | Ultra / High (default) / Medium / Low | The level you pick, and a level lower by itself when frames get slow (never higher). **Ultra** is for strong graphics cards: finer and longer shadows, bounced light, and on tracks with a real place more plants, grass and reflections. **High** has everything a mid-range card draws at 60 frames a second. **Medium** has shorter shadows and less scenery. **Low** stays low: less scenery, fewer sparks and shorter nitro trails, no scenery shadows or grass, and a lower rendering resolution. |
| | Vertical sync | On (default) / Off | Matches the monitor's refresh rate: no tearing, a little more input lag. |
| | Interface size | Full (default), 90 %, 80 %, 70 % | The size of the menus and the race display. They grow with the window by themselves; a smaller size leaves more room around them. |
| | Mud and snow on the screen | On (default) / Off | On dirt and snow, mud and snow splash onto the screen around its edges (never over the middle) and slide off on asphalt. |
| Sound | Everything | 0-100 % (default 100 %) | The whole game's volume. |
| | Music | 0-100 % (default 70 %) | The menu and race music. |
| | Engines | 0-100 % (default 80 %) | Your car's engine and the AI cars'. |
| | Effects | 0-100 % (default 80 %) | Tyres, ground, walls, wind, the race's sounds and the menus' clicks. |
| | Quiet in the background | On (default) / Off | No sound while another window is in front. |
| Controls | | | Every key and gamepad button, for driving and for the menus. |
| Game | Camera | Behind the car (default) / Bonnet / Cockpit | Where you see the race from. **V** steps through them while you drive. |
| | Race your best run | On (default) / Off | The same as the ghost on the race page and **G** in a race. |
| | Terminal | Open | Opens [the terminal](#the-terminal) (also the `` ` `` key). |
| | Start over | Reset | Puts the game back to a fresh install: money, points, cars, upgrades, best times, medals, ghosts, opened tracks, trophies and trained AI networks all go; the settings stay. It asks twice (Cancel is lit both times, so a stray Enter never wipes a career), writes a backup of the save first and then says where the backup is. The same as `reset everything` in the terminal. |

↑ ↓ pick a part or a setting, → or Enter goes from the part to its settings, ← → change one, Enter flips a switch or takes
the next choice. The mouse clicks the choices and clicks or drags a volume. A change counts and is saved straight away.

![The settings: the parts Display, Sound, Controls and Game on the left, and Display's five settings with their choices on the right, the picked ones yellow](docs/screenshots/settings.png)

### The terminal

The terminal is a small console for changing your career by typing. The `` ` `` key (the key under Esc) opens it on every
page of the menu, and so does **Terminal** in Settings, Game; it never opens during a race (`` ` `` does
nothing there). Type a command and press **Enter**; it prints what it did and the new value, saves at once, and the menu
behind it shows the new money, points and cars straight away.

![The terminal under the tabs of the menu after points 200, a typing mistake ("Did you mean money?"), a bad number and status](docs/screenshots/terminal.png)

| Command | What it does |
| --- | --- |
| `help` / `help <command>` | Lists the commands / explains one (`help money`) |
| `money <n>` | Adds n dollars (`money 5000`); a minus takes money away (`money -2000`), never below $0. Commas are fine (`5,000`) |
| `money set <n>` | Sets your money to exactly n (`money set 12000`). `money` alone shows it |
| `points <n>` / `points set <n>` | The same for career points (`points 200`, `points set 1000`) |
| `car <name>` / `car all` | Gives you a car without paying (`car vortex`, names in any case), or every car. `car` alone lists the cars and their prices |
| `buy <name>` | Buys a car with your money, as the car page does (`buy kestrel`) |
| `buy <name> <part>` | Buys the next level of a part of a car you own with your money, as the garage does (`buy dune engine`; parts: `engine`, `tyres`, `nitro`, `loose`, `weight`, `brakes`, `suspension`, `wing`; the `supercharger`, the `aero` tune and the `nitrotune` are fitted in the garage, with their trial) |
| `upgrade <name> <part> <level>` | Sets a part of a car you own to a level, 0 to 10 (the supercharger 0 to 5 on engine 5 or above, the aero tune 0 to 5 on weight 5 or above, the nitro tune 0 to 5 on nitro 5 or above, the brakes, the suspension and the wing 0 to 5), without paying (`upgrade dune tyres 7`, `upgrade dune super 3`, `upgrade dune aero 2`, `upgrade dune nitrotune 4`); `upgrade dune max` puts every part at its top (the supercharger, the aero tune, the brakes, the suspension, the wing and the nitro tune at 5), `upgrade dune stock` back to 0, `upgrade all max` / `upgrade all stock` every car you own; `upgrade dune` shows its levels and next prices, `upgrade` alone every car's |
| `unlock all` | Every car is yours and every track is open, for good (`unlock cars` / `unlock tracks`: only those) |
| `cup` / `cup <cup> <level> <place>` | Lists the trophy cabinet (your best place in each cup at each level) / records a place without racing and without pay (`cup rookie pro 1`: a gold in the Rookie Cup at Pro; place 0 takes it away). Cups: `rookie`, `asphalt`, `technical`, `dirt-snow`, `finale` |
| `status` | Your money, points, the cars you own and their upgrades, how many medals you hold, how many tracks are open (and what opens the next one) and how many cup trophies you have |
| `reset career` | Starts the career over: $0, 0 points, only the Racer (stock), and every medal and AI win pays again (best times, ghosts, AI networks and settings stay). The tracks medals opened stay open; those only `unlock tracks` opened lock again. It asks first and changes nothing until you answer: type `yes` (or the whole line again with `confirm` at the end, `reset career confirm`) |
| `reset everything` | Puts the game back to a fresh install: $0, 0 points, only the Racer (stock), only Rookie Oval open, and no paid rewards, trophies, cup in progress, best times, medals, ghosts, scores, archived records or trained AI networks. Your settings (graphics, sound, display) stay. First it writes a backup of the save next to it, `trackrush_save.backup.json`, and prints where it is (see [Saved data](#saved-data) to undo it). It asks first and changes nothing until you answer: type `yes` (or `reset everything confirm`). **Start over** in Settings, Game does the same without typing |
| `clear` | Clears the terminal (Ctrl+L too) |
| `exit` | Closes the terminal (Esc or `` ` `` too) |

**Tab** completes a command's name and its first word (`unl` Tab gives `unlock `, `car v` Tab gives `car vortex `;
with several matches it lists them), **Up** / **Down** bring back the lines you typed before, and a typing mistake
gets a short message saying what to type instead (`mony 5000`: "Did you mean money?"). Typing needs a keyboard; a
gamepad can open the terminal from Settings, Game and close it (B).

## Saved data

Everything is kept in one file, `trackrush_save.json`:

| System | Folder |
| --- | --- |
| Windows | `%APPDATA%\TrackRush\` (paste that into the address bar of a File Explorer window), usually `C:\Users\<you>\AppData\Roaming\TrackRush\` |
| Linux | `~/.local/share/TrackRush/` |
| macOS | `~/Library/Application Support/TrackRush/` |

The same folder is used whether you run the exported game or the project from the Godot editor. It holds your
best time and splits, the ghost of that run and your best score for every track and car, the settings (since 6.12.0
also the volumes), the
trained AI network of every car (a save file from version 6.0-6.1 had one network, the Racer's: it stays the Racer's),
and the career: money, points, the cars you own and their upgrades, the rewards already paid, the tracks medals have
opened (and, since 6.23.0, how many tracks the game had when they were last checked, so tracks added later can open),
whether the terminal's `unlock all` opened every track, and (6.14.0) the cup trophies, the cup payouts
and a cup in progress, and (6.26.0) the sector records of every track with the car and upgrades that set them, and (6.32.0) its top 10s, and (6.38.0-6.39.0) each car's wing and tyres on every track, and (6.41.0) each car's looks. Next to it are `networks\` (the copies **Save best network** writes) and `logs\`
(Godot's log files, useful when something goes wrong).

The file is written safely (to a temporary file first, then swapped in), so a crash can't leave half a save. If
it can't be read, it is kept as `trackrush_save.json.bad` and the game starts fresh. To start over, press
**Start over** in Settings, Game, or type `reset everything` and then `yes` in the terminal (or close the game and
delete the file).

`reset everything` first copies the save to `trackrush_save.backup.json` in the same folder (an older backup there is
kept, renamed with its date: `trackrush_save.backup-2026-11-10-16-27-56.json`). To undo the reset, close the game,
then rename the backup to `trackrush_save.json`, replacing the new one. If the backup can't be written, nothing is
reset. The networks the **Save best network** button wrote to `networks\` are files of their own and stay. Best times and ghosts made with another version of the physics are not used. Best times, best
scores and ghosts also remember the version of the track they were set on: when a track changes (as four did in
6.3.0, when they got dirt and snow, and five in 6.6.0, when their tight corners were opened up), the old ones stop
counting and are moved to an `"archive"` section of the file (the next time the game saves anything), where they are
kept but not shown. A save file from an older version is
upgraded when it is loaded. A save from before 6.5.0 is paid once for the medals its best times hold (a message says
how much); it owns only the Racer, like a new player. Rewards already paid stay paid when a track changes: a
track pays each medal and AI level once per car, whatever its version. A save from before 6.8.0 opens the tracks
its best times earn (see [Unlocking tracks](#unlocking-tracks)); opened tracks stay open when a track or a medal
time changes. A save from before 6.11.0 starts with every car stock (no upgrades); its records and ghosts count as
stock runs.

Saves from the browser version (kept in the browser's storage) can't be carried over; AI networks can (save the
network in the browser, then use **Load a file** in the AI lab here).

## The browser version (`web/`)

The [`web/`](web/) folder is Track Rush 5.0.0, the original browser game (JavaScript and Three.js), kept as it was:
it is the reference the Godot version was checked against, and it still works. To play it you need
[Node.js](https://nodejs.org); in the `web` folder run `npx serve` and open the address it prints (usually
http://localhost:3000), or use any static web server. [web/README.md](web/README.md) and
[web/HANDOFF.md](web/HANDOFF.md) describe it. Godot ignores the folder (it holds a `.gdignore` file).

## Making the game files (export)

The project has two export presets (`export_presets.cfg`): **Windows Desktop** (`build/windows/TrackRush.exe`)
and **Linux** (`build/linux/TrackRush.x86_64`). The game data is packed inside the executable; the AI training
library (`bin/`) is copied next to it and must stay there. The `build/` folder is not stored in git.

In the Godot editor:

1. Once: **Editor → Manage Export Templates… → Download and Install** (the 4.7.2 templates, about 1 GB).
2. **Project → Export…**, pick **Windows Desktop**, click **Export Project…**, untick **Export With Debug**,
   and save as `build/windows/TrackRush.exe`.
3. For a zip to share: put `TrackRush.exe` and `libtrackrush.windows.template_release.x86_64.dll` (plus a short
   README) in a zip, like `TrackRush-7.6.0-windows.zip`.

From the command line (the same presets; delete the `.godot` folder first for a clean build):

```bash
godot --headless --path . --import
godot --headless --path . --export-release "Windows Desktop" build/windows/TrackRush.exe
godot --headless --path . --export-release "Linux" build/linux/TrackRush.x86_64
```

`tools/release.sh 7.6.0` (bash; `GODOT=/path/to/godot` picks the binary) does all of it from a clean copy of the
project and writes `build/TrackRush-7.6.0-windows.zip` with `docs/windows-readme.txt` as its `README.txt`.

The Windows build can be made on Linux and the other way round. The Linux build's training library needs a
recent Linux (glibc 2.38, as in Ubuntu 24.04 or newer); on an older one the game runs and trains in GDScript.

## Tests and tools

Run these from the repository folder (`godot` is the Godot 4.7.2 executable; on Windows use the `_console.exe`
one to see the output). Run `godot --headless --path . --import` once first (after a fresh checkout, or after
adding a script with a new `class_name`), and keep a time limit around headless runs (`timeout 1500 godot ...`
on Linux): a script error at start-up leaves Godot waiting instead of exiting.

| Command | What it does |
| --- | --- |
| `godot --headless --path . --script res://tests/run_tests.gd` | The test suite, about 6 minutes: `sim` (tracks, physics, road surfaces, race, points, ghosts, medals, save file, money and points, unlocking tracks, the faster bronze, car upgrades, the cups: points, standings, grids, payouts; the numbers are compared with the browser version's on the browser's versions of the tracks: all asphalt, and the five reworked in 6.6.0 as they were before), `ui`, `menu` (every page of the menu with keys, mouse and gamepad, and that nothing overlaps in six window shapes), `race_ui` (the same for the race display, the pause menu and the results of every kind of race), `world` (3D building, no window; the engine sounds and a car's sounds from the physics), `game` (the game shell, input, modes, the car shop, races against the AI opponents, the terminal's commands, locked tracks, upgrades, sound: buses, volumes, the background mute and the sounds of a race and the shop, grid races, endurance races, championships) and `ai` (network, sensors, FleetSim against the GDScript simulation with every car, stock and upgraded, training with every car, the page while an AI trains, the AI opponents' levels, whole AI field races). Add `-- sim ai` to run only some. It also runs on GitHub Actions for every push (`.github/workflows/test.yml`). |
| `xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . --resolution 1280x720 --script res://tests/e2e/game_e2e.gd -- scenario=races save=/tmp/e2e.json gfx=low` | End-to-end tests of the real game in a window (Linux with a virtual display; on Windows leave out `xvfb-run ...`). Scenarios: `races`, `modes` (a duel, Watch the AI, restart and respawn, the ghost, the pause menu with keys, mouse and gamepad), `training` (an AI's training with the mouse, the keys and the gamepad: its settings, the speeds, the cameras, another car, watch it, race it and back, beginners in its place), `cars` (an AI network per car: train one, watch it, race it), `menu` (every page of the menu by keys, mouse and gamepad), `garage` (buying levels and picking looks, then a race that shows them), `views` (the cameras: behind the car, on the bonnet, in the cockpit), `cones`, `settings1` then `settings2` (same save file), `shots` (the README screenshots), `economy` (money, points, races against the AI opponents, buying a car), `surfaces` (dirt and snow: the track page's surface line, dust, snow spray, tyre-mark colours, mud and snow on the screen and gone again on asphalt; give `gfx=high`, for its screenshots and its snow-spray check, which `gfx=low` thins out to a coin flip; since 6.23.0 also the four rally stages with the Racer: gravel, sand, ice and mud, `stages=only` runs only them and `stages=0` leaves them out), `terminal` (the terminal: open it with `` ` `` and from Settings, type commands, add money, buy cars with it, close it; `` ` `` in a race does nothing), `unlock` (a new career: a shut track offers only Watch the AI, training works there, a bronze on Rookie Oval opens Hairpin Valley), `upgrades` (a new career: buying every level of every part of the Racer in the garage, a faster race with the same autopilot, the upgraded run's ghost), `audio` (sound and music: the menu music, the settings' sliders and the background mute, two races with the engine's pitch measured against the revs, the cues heard when they play, gravel and snow, a wall hit, the AI car's sound; it records the sound and logs every frame; run it with `--write-movie out.avi` (Movie Maker) so the sound is mixed in step with the frames, and with `--audio-driver Dummy` on a machine without a sound card), `field` (a grid race: the grid, the race, the podium), `endurance` (version 6.33.0: the race page's laps, a 10-lap race of ten cars fast-forwarded, the pause, the chequered flag, the results and the podium; `laps=20` for another length), `cup` (a championship: the Cups page, its races driven by the autopilot, the standings between them, the trophy moment and the trophies; `cup=rally` picks another cup, `races=1` drives only the first race), `perf`. Always give `save=` so your own save file is left alone. See the top of `tests/e2e/game_e2e.gd`. |
| `godot --headless --path . --script res://tools/headless_train.gd -- ...` | Trains the AI without the game window (see above) |
| `godot --headless --path . --script res://tools/gen_tracks.gd` | Regenerates `data/tracks.json` from the track designs in the same file and checks the design rules (`-- --check` only compares) |
| `godot --headless --path . --script res://tools/medals.gd` | Works out the medal times of every track and car and writes `data/medals.json`: about 45 minutes on 3 cores for eight cars (one car on all 22 tracks: 11 minutes on 4 threads; `-- --check` only compares, `-- --jobs=N` threads, `-- --update --tracks=a,b` sweeps only those tracks and keeps the others' times: 17 minutes for four tracks; `-- --factors` works gold, silver and bronze out again from the author times already in the file after a factor in `sim/medals.gd` changes, in a second, as version 6.9.0 did for bronze; `-- --js=<file>` compares with the browser version's times, author, gold and silver only since 6.9.0) |
| `godot --headless --path . --script res://tools/opponents.gd` | The AI opponents in `data/opponents/`: `-- --train` trains a network per track and car with FleetSim (about 70 minutes for all 90 on 3 threads; `--cars=a,b --tracks=a,b` for some, `--retrain` to replace), `-- --tune` (version 6.25.0) trains every stored network on in the AI's level 3 car, since version 7.5.0 with the help of the other cars' networks on that track, until 80 generations bring no race 0.3 % better, its walls counted (on tracks with walls it also practises at the speed of two of the slower levels; `--flat-out` leaves that out, a third of the work; `--pass=1`, then `2`, ... goes on where a stopped round was; `--share=1/4` to `4/4` with `--threads=1` splits the work between four of them side by side: about 70 minutes for 60 generations of the 108 on the tracks with walls with `--flat-out`), then without `--train` it sets each level's speed cap and stores its race time and its seconds against a wall (`--missing`: only where there are none yet; about 25 minutes for all on 3 threads); `-- --check` re-runs every stored race and compares them |
| `godot --headless --path . --script res://tools/corners.gd` | Lists the tight corners of every track (radius, road width, banking) and how the medal autopilot takes them with each car: its lowest speed and its wall contacts per lap there, from the author runs in `data/medals.json` (`-- --tracks=a,b`, `--max-r=40` for corners tighter than 40 m, `--sweep` for the wall contacts over all 50 settings of the medal sweep, as long as the medal sweep: about 16 minutes for five tracks on 3 threads; `--tracks-json=` and `--medals=` read older files, `--json=` writes the numbers). Made for version 6.6.0's corner rework |
| `godot --headless --path . --script res://tools/car_stats.gd` | Measures every car's stats with the real physics and prints the `stats` lines for `sim/cars.gd` (`-- --check` only compares; about a minute; `-- --surface=dirt` or `snow` measures the cars on that surface instead, the numbers in [Road surfaces](#road-surfaces)) |
| `godot --headless --path . --script res://tools/upgrades.gd` | Measures what the upgrades do with the real physics: every car stock and with each part's levels (`tools/car_stats.gd`'s numbers), the grip on dirt and snow with loose grip, and prints the `MEASURED` lines for `sim/upgrades.gd` (the engine's, the tyres' and the weight's levels: about 25 minutes on 4 threads; `--parts=weight` measures only some parts and prints the others as stored, about 9 minutes a part; `-- --check` only compares; `-- --laps` the medal autopilot's best lap times on four tracks stock and upgraded, `--quick` on 10 settings instead of 50, `--tracks=a,b --cars=a,b --sets=W10,all10`) |
| `godot --headless --path . --script res://tools/bench.gd` | Measures how fast the GDScript physics runs |
| `godot --headless --path . --script res://tools/field.gd` | Measures the grid races without the game: whole field races with every car (yours too) driven by its AI on five tracks at every level; prints whether every AI finished, the contacts, the respawns, how often the finishing order follows the drivers' paces and the script time per step (`-- --tracks=a,b --levels=a,b --car=racer --threads=3`, `--solo` also races each AI alone to compare; about 4 minutes for 15 races on 3 threads with `--solo`) |
| `xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . --resolution 640x360 --script res://tools/photos.gd` | Takes the menu's pictures of the tracks in the game's own world into `assets/photos/` (`-- tracks=a,b` only some, `cars=1` the cars, `events=1` the kinds of race). Run it after a track's layout or theme or a car's shape changes; on Windows leave out `xvfb-run ...` |
| `python3 tools/gen_sounds.py` | Makes every sound effect (`assets/audio/sfx/`) and music track (`assets/audio/music/`) from code (needs Python 3 with numpy, and ffmpeg for the music; `--only sfx` or `music`, `--names a,b` for some; about a minute). The same run writes the same files |
| `godot --headless --path . --script res://tools/engine_preview.gd -- cars=thunder out=/tmp/engines` | Renders each car's engine to WAV files (a rev sweep and a medal-autopilot lap with the sim's own revs and gears) and prints its levels, the firing frequency it carries and what it costs |
| `tools/parity/` | The scripts that compared this version with the browser version number by number (they need Node.js and `web/`; each file says how to run it) |

Run `tools/medals.gd` after changing the physics, a car, the scoring rules, a track or its laps, then
`tools/opponents.gd` (the opponents' levels follow the author times; after a change to the physics, a car, the
sensors or a track's layout, `--train --retrain` the affected networks first, then `--tune` them), and `tools/car_stats.gd` (then paste
its lines into `sim/cars.gd`) and `tools/upgrades.gd` (its `MEASURED` lines into `sim/upgrades.gd`) after changing a
car or an upgrade. Screenshot and preview scripts
for the 3D world and the interface are in `tests/visual/`; for the car models: `car_studio.gd` (any car from any
side, steering, cornering, braking, in the air or celebrating, `noglass=1` to see the driver, `up=3,3,3,3` with its
upgrades), `car_corner.gd` (a
car driven by the autopilot on a real track, stopped mid-corner, close up or from the chase camera), `world_cars.gd`
(every car on a start grid) and `car_cost.gd` (each car's draw calls and triangles at each quality level, and the AI
fleet's). Each file says how to run it. The native training library is built as described in
[`native/README.md`](native/README.md).

### Adding a track

Tracks are designed in `tools/gen_tracks.gd` with a "turtle" (`tools/turtle.gd`) that you drive around with
commands like `S(200)` (straight), `L(90, 40, {bank = 12})` (left turn, 90°, radius 40 m, 12° banking), hairpins,
S-bends, climbs, crests and self-sizing kicker ramps; `.surface("dirt")` (or `"snow"`, `"gravel"`, `"sand"`, `"ice"`,
`"mud"`) makes the road from there on dirt until `.surface("asphalt")` or the next surface; a track can carry two
surfaces besides asphalt (the generator refuses a third: the road's look has two slots). Add a `_circuit(...)` or `_sprint(...)` entry there, run
`tools/gen_tracks.gd` (it refuses a track that breaks the design rules: overlaps, too-tight corners, too-steep
grades, short landing zones, sprints without a run-off, dirt or snow patches under 60 m or on the start grid) and then
`tools/medals.gd`. A new surface is an entry in `sim/surfaces.gd` (since 6.23.0 that is all it takes): its physics
numbers (FleetSim gets the table as data, so the native library needs no rebuild), which of the car's two grip shares
it uses and its `scale` of it, its colours, a `look` (one of the road shader's three: earth, snow, ice), four `style`
numbers for that look, the `slot` it likes and a detail texture (`tex`: a generator in `world/textures.gd`
`surface()`). Add new surfaces at the end of the table (the tracks store their index). The menu, minimaps, scenery
and AI pick a new track up by themselves; the strip of photos holds 24 tracks in its two rows of twelve, with the keys
1-9, 0, - and = for the first twelve. A new track needs a photo: `tools/photos.gd` takes them in the game's own world and
writes `assets/photos/` (its first lines say how to run it). A circuit runs 3 laps unless its design sets `laps` (6.28.0: the
grand-prix circuits run 2). A track added after the others opens for an old save when the track before it
already has a bronze (`Unlocks.catch_up`, run when the save's `tracks_known` is not the number of tracks). A track's scenery is a theme in `world/themes.gd` (sky, light, fog, ground
colours, mountains and scenery species, all data; since 6.4.0 also `woods` for a forest close to the road,
`sky.aurora` for the northern lights and `ground.roadSnow` for snowy land beside snowy road; since 6.23.0 `posts:
false` for a road without street lamps; since 6.28.0 `town` for houses along the streets); add its name to
`THEMES` in `tools/gen_tracks.gd`. The tests in `tests/test_sim.gd` check every track against the design rules and
that the tracks, their signatures and their medal times stay exactly as they are (the five tracks reworked in 6.6.0
against what their corners must be now). To rework a corner of an existing track, shorten the straights next to it by
as much as it grows (a 90° turn of radius r moves the road 1.4244 × r forward and sideways, a hairpin 2.053 × r
sideways) so the rest of the track stays put, run `tools/corners.gd` before and after (`--tracks-json=` and
`--medals=` read the old files), then `tools/medals.gd --update --tracks=<id>` and `tools/opponents.gd --train
--tracks=<id>` and the levels; the old records move to the archive by themselves when the track's length changes.

## Project layout

```
project.godot           the Godot project (Forward+, 1280x720 base size, main scene main.tscn)
main.tscn               the main scene: one node with game/app.gd
game/                   the game shell: modes, threaded track loading, quality, settings, AI network files (app.gd),
                        keyboard and gamepad (input.gd), the AI link (ai_link.gd), messages, the terminal's
                        commands (terminal.gd: one table of commands)
modes/                  menu (menu_drive.gd: the car that drives behind the track page), play (time trials, duels), field (grid
                        races, cups), watch (Watch the AI) and train (an AI while it trains)
sim/                    game logic without any graphics: tracks, road surfaces, car physics and nitro, the nine cars,
                        collisions, race timing, points, ghosts, medals, the save file, the autopilot, money and
                        points (economy.gd: the reward table and the shop), the AI opponents' levels (opponents.gd),
                        car upgrades (upgrades.gd: the parts, their levels, prices and the upgraded specs), grid
                        races (field.gd: the drivers, paces and grid; field_race.gd: the race; car_contact.gd: solid cars),
                        championships (cups.gd: the cups, points, standings and grids; cup_run.gd: a cup in progress),
                        the three sectors of a lap and their clock (sectors.gd), the top-10 lists (top_lists.gd)
ai/                     the AI: network, evolution, sensors and driver, trainer, an opponent's race (opponent_race.gd)
native/                 the C++ source of FleetSim, the fast training simulation (built into bin/)
bin/                    the built FleetSim libraries for Windows and Linux (trackrush.gdextension names them)
world/                  3D: track mesh, terrain and scenery, sky and themes, car models (car_shapes.gd: the bodies;
                        car_build.gd + car_kit.gd: one skinned mesh per car with its driver; car_parts.gd: a piece for
                        every upgrade; car_model.gd: the skeleton's animation and lights), effects (smoke, dust, snow spray, skids, sparks, nitro),
                        chase camera, the AI fleet and sensor rays, the podium (podium.gd) and its trophies (trophy.gd); shaders/ (road_surface: dirt
                        and snow roads)
ui/                     the interface, built in code: the menu's frame (main_menu.gd), all it knows about the game (ui_data.gd),
                        colours, type and sizes (ui_style.gd), the car on its stand (car_stand.gd), the trial of arrows, the
                        terminal, the drawing of an AI's network (network_view.gd), ui_sound.gd (the
                        interface's sounds, without depending on audio/)
ui/kit/                 the parts every page is made of (v7.0.0): the bar with the tabs, the bar with the keys, the leaning buttons,
                        photo strips, cards, choices, sliders, tables, a chart, a car's bars, messages; page.gd: how a page moves
ui/pages/               the menu's pages: track_page, race_page, car_page, garage_page, cup_page, records_page, ai_page, train_page (how an
                        AI trains next), settings_page; and train_run_page, over the 3D view while it trains
ui/race/                the race (v7.1.0): the race display (race_hud.gd) and its six blocks (timing_tower, race_clock, race_goals,
                        race_minimap, race_speed, start_card), and the pages over it (race_menu.gd): pause_page, results_page
audio/                  sound (v6.12.0): the buses, volumes, pooled players and music (game_audio.gd), every sound
                        file as data (sound_bank.gd), the live engine synthesizer (engine_voice.gd) and a car's
                        sounds from its physics (car_audio.gd)
assets/audio/           the effects (sfx/, WAV) and music (music/, Ogg Vorbis) made by tools/gen_sounds.py; CREDITS.md
assets/fonts/           Barlow and Barlow Condensed (SIL Open Font License, OFL.txt)
assets/photos/          the menu's pictures of the tracks, cars and kinds of race, taken in the game by tools/photos.gd
data/                   tracks.json, medals.json and opponents/ (an AI opponent network per track and car, with its
                        levels; made by tools/)
tools/                  track generator, turtle, medal times, AI opponents, car stats, upgrades' effects, field races, photos, headless
                        trainer, benchmark, parity checks, the sound generator (gen_sounds.py) and engine preview
tests/                  run_tests.gd and test_*.gd (headless), e2e/ (the real game), visual/ (screenshots: ui_preview.gd draws
                        every page and race screen and says where something overlaps), fixtures/
docs/screenshots/       the pictures in this file (Godot ignores docs/: it holds a .gdignore file)
web/                    the browser version 5.0.0 (ignored by Godot)
export_presets.cfg      Windows and Linux export settings
.github/workflows/      CI: the Godot tests and the browser version's self-test
HANDOFF.md              status, how the port was checked, conventions, known limitations and what comes next
LICENSE                 the MIT licence
```

## Licence

Track Rush is under the [MIT licence](LICENSE): anyone may use, change and share it, the code as well as the tracks, the
sounds and the pictures made for it, as long as the copyright notice stays with it.

What others made keeps its own licence. Godot Engine is © the Godot Engine contributors, MIT licence
(https://godotengine.org/license); the exported game contains it. The Barlow and Barlow Condensed fonts in
`assets/fonts/` are © 2017 The Barlow Project Authors (https://github.com/jpt/barlow), SIL Open Font License 1.1
([assets/fonts/OFL.txt](assets/fonts/OFL.txt)); the files are subsets (Latin letters, digits and punctuation) of
the originals. The sound effects and music in `assets/audio/` and the engine sounds are made by the project itself
(`tools/gen_sounds.py`, `audio/engine_voice.gd`): no third-party audio ([assets/audio/CREDITS.md](assets/audio/CREDITS.md)).
The browser version in `web/` includes Three.js, © three.js authors, MIT licence
([web/vendor/three.LICENSE](web/vendor/three.LICENSE)). FleetSim (`native/`) is built with godot-cpp, MIT licence.
The shapes of Monaco, Silverstone and Spielberg are traced from [bacinger/f1-circuits](https://github.com/bacinger/f1-circuits),
© 2019-2025 Tomislav Bacinger, MIT licence ([data/CREDITS.md](data/CREDITS.md)).
