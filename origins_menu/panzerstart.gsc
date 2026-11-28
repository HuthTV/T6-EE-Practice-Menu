#include maps\mp\_utility;
#include common_scripts\utility;
#include maps\mp\zombies\_zm_utility;
#include maps\mp\gametypes_zm\_hud_util;

#include scripts\zm\utility_core\menu_base;
#include scripts\zm\utility_core\menu_utility;
#include scripts\zm\origins_menu\origins;
#include scripts\zm\origins_menu\segmentutil;
#include scripts\zm\origins_menu\puzzlerng;
#include scripts\zm\origins_menu\staffutil;
#inline scripts\zm\origins_menu\oprac;

/*##############################################################################
                              Panzerstart
##############################################################################*/
// The end of round 7 with 1 zombie left, before Panzer 1 on round 8 (user, 2026-11-26: was a round 8 start). Auto
// Round End (as Pre-Ice) kills what is left a few seconds after release. The run clock starts at the start time when
// round 7 ends (user, 2026-11-28: a run holds round 7 for 8:45 so round 8 has no trio), and the robot cycle due then
// walks from it. The soul boxes, the mound and the gramophone are set up from
// the settings, not from a fixed route (user, 2026-11-02), and everything after
// the start stays native, so the run can be played on to Freedom (splits Ice to
// Freedom). Was Panzer Practice (panzprac), an open-doors drill.
// Start Location (user, 2026-11-23, start_loc), each with its own saved settings
// (keys end in the location id, panzerstart_key): the run's box fills by then.
//   Gen 4            Mound and Gen 5 full, Gen 4 5-15 souls, church 1-5 (default 1, user 2026-11-28)
//   Gen 5            Mound and Gen 4 full, Gen 5 5-15, church 1-5 (default 1, user 2026-11-28)
//   Mound            Gen 4 and Gen 5 full, Mound 5-10 (guess), church 1-5 (default 1)
//   Fast 4 Box       Mound and Gen 4 full, church 10-20, Gen 5 empty. Robots
//                    Thor, Thor, Freya, Odin, Freya walked, round 8 starts after
//                    leaving Odin at Gen 5 (release spot a placeholder at the Gen 5
//                    box until the user checks footage)
// A ranged box row is a fixed count or random within its range.
// Every location (user, 2026-11-28): Ice and Wind staff parts and the ice gem collected, no Fire part, the R2L
// lightning part with the R2L Route, the Ice route's doors (R2L Route, Cycle 1 Foot), the dirty tablet carried
// (No Man's Land is open), Gens 1, 2 and 3 captured (Gen 5 too on the Gen 5 start), the gramophone in hand. Kept
// from Panzer Practice: perks by spawn box, 10000 points, claymore, Hud Info. Not set up: plane, tank, challenges.
// After release, native: Panzer 1 on round 8 (it drops the Fire staff's lower part), the Templar schedule from round
// 10. Filling the last box gives the One Inch Punch and the Boxes split, as in a run.
// Robots (user, 2026-11-28): 4 cycles walked (Thor, Thor, Freya, Odin, Fast 4 Box v2 Thor last), 5th Robot (per
// location: random on the standard starts, Freya on both Fast 4 Box ones) walks from the clock start at 8:45 (really
// 8:44.40, Robot Intervals.xlsx, robot_snap_ms). The standard starts (Gen 4, Gen 5, Mound) never get round 8's trio.
// Fast 4 Box keeps vanilla's (user: to look at).

// Three of the four soul boxes and Panzer Practice's spots for them. The fourth,
// the church box (nearest Gen 6), is found at run time (panzerstart_boxes).
#define PANZERSTART_BOX_GEN4_ORIGIN   (2752.62, -88.68, 151)
#define PANZERSTART_BOX_GEN5_ORIGIN   (-2138.38, -300.07, 176)
#define PANZERSTART_BOX_MOUND_ORIGIN  (667.01, 640.63, 66)
#define PANZERSTART_SPOT_GEN4         (2895, -246, 166)
#define PANZERSTART_SPOT_GEN5         (-2501, -368, 195)
#define PANZERSTART_SPOT_MOUND        (540, 795, 83)
#define PANZERSTART_BOX_SOULS  30     // vanilla box_footprint_think, also "full" in the box settings
#define PANZERSTART_ROUND      8      // Panzer 1's round
#define PANZERSTART_START_ROUND 7     // the start, with PANZERSTART_LEFT zombies of it left
#define PANZERSTART_LEFT       1
#define PANZERSTART_SOULS_RANDOM  -1  // a ranged box row: random within its range

// Start Location (start_loc), the order of panzerstart_loc_ids.
#define PANZERSTART_LOC_GEN4   0
#define PANZERSTART_LOC_GEN5   1
#define PANZERSTART_LOC_MOUND  2
#define PANZERSTART_LOC_FAST4  3
#define PANZERSTART_LOC_CHURCH 4
#define PANZERSTART_SCORE      10000  // Panzer Practice's points

#define PANZERSTART_TIME_FIRST  "8:45"
#define PANZERSTART_TIME_LAST   "10:45"
#define PANZERSTART_TRIO_ROUND  8     // the round of Panzer 1, a round divisible by 4
#define PANZERSTART_ROBOT_SNAP_MS 5000 // a cycle starting this close to the clock start walks from it
#define PANZERSTART_FIFTH_CYCLE 5     // 5th Robot: the cycle walking from the clock start at 8:45

// F4B starts (user, 2026-11-28): synthetic, no robot walks for them. At release the player is ejected from the
// robot's head (vanilla init_player_eject_logic, from one of that head's exit tubes) and lands on the foot a run rode
// up from. The clock reads the moment a run presses the exit: the foot's stomp (cycle start plus the step offset,
// notes/research_notes/Origins robot steps.md) plus PANZERSTART_F4B_EXIT_DELAY. The next cycle is computed from it.
//   F4B Gen 5    Odin's fast (right) foot at Gen 5, cycle 4, round 8 on with nothing killed, the Panzer native
//                (held, no spawn spot while in the air).
// Both have a Primary Weapon row (f4b_weapon): MP40, SCAR or Mk II.
//   F4B Church   Freya's left foot at the church box in round 8's trio (cycle 5, her hatch), every box full,
//                round 9 with 1-5 zombies left, Panzer 1 done (its Fire part given).
#define PANZERSTART_F4B_EXIT_DELAY    6.2   // stomp to the exit press: the footage's 9.2 s (stomp 7:35.25, white screen 7:47.5, 3 s after the press) less 3 s to line up (user, 2026-11-28)
#define PANZERSTART_F4B_GEN5_FOOT     (-2505.67, -357.79, 231.681)  // Odin's right foot, +52.70 s, zone_nml_farm
#define PANZERSTART_F4B_GEN5_OFFSET   52.70
#define PANZERSTART_F4B_CHURCH_FOOT   (328.672, -1989.32, 275.909)  // Freya's left foot, +63.85 s, zone_village_0
#define PANZERSTART_F4B_CHURCH_OFFSET 63.85
#define PANZERSTART_F4B_ROUND         8
#define PANZERSTART_CHURCH_ROUND      9
#define PANZERSTART_F4B_TRIO_CYCLE    5     // round 8's trio, Freya's hatch

panzerstart_initialize()
{
    // Start time presets 8:45 to 10:45 every 5 seconds, 8:45 by default, custom the same range (user, 2026-11-28).
    // The clock starts when round 7 ends (round_end), the entry key stays "release" for saved cfgs. F4B Gen 5 starts
    // it at the eject, at a time computed from Odin's walk (its entry only gives the release condition).
    shared_start_time_add("release", "round_end", "", PANZERSTART_TIME_FIRST, PANZERSTART_TIME_LAST, 5, PANZERSTART_TIME_FIRST);
    shared_start_time_custom_end("release", PANZERSTART_TIME_LAST);
    shared_start_time_add("f4b", "release", "", "5:30", "10:30", 5, "7:45");
    level.start_time_forced = ::panzerstart_start_time_key;
    level.start_time_choices = ::panzerstart_start_time_choices;
    puzzle_rng_install(PUZZLE_RNG_ICE);
    level.puzzle_rng_visit_labels = puzzle_rng_route_visit_labels();
    mode_cfg_load("panzerstart", panzerstart_default_cfg());
    // 5th Robot is saved per location, shared_robot_cycling reads cycle_5 (in memory, not a saved choice). F4B Church
    // starts after cycle 5.
    if(panzerstart_loc() != PANZERSTART_LOC_CHURCH)
        level.mode_cfg["cycle_" + PANZERSTART_FIFTH_CYCLE] = get_cfg_int(panzerstart_key("robot5"));
    shared_segment_install(panzerstart_segment());
    // No Gen 6 skip at setup: Templars come on round 10 unless the player does it.
    shared_schedules_init(10);
    shared_held_start_install();
    level.segment.upgrade_mauser = false; // No Pack-a-Punch before every generator is captured.

    // Hud Info: Panzer health rows, a vanilla copy with the HUD added.
    if(get_cfg_int("hud")) replacefunc( maps\mp\zombies\_zm_ai_mechz::mechz_spawn, ::panzerstart_mechz_spawn );
    level thread panzerstart_auto_round_end();
}

// Auto Round End (as Pre-Ice's): the delay after release, every zombie still alive dies if round 7 is still on
panzerstart_auto_round_end()
{
    if(!get_cfg_int("auto_round_end")) return;
    while(!isdefined(level.flag) || !isdefined(level.flag[level.segment.story_release])) wait 0.05;
    flag_wait(level.segment.story_release);
    wait get_cfg_int("auto_round_end_delay");
    if(level.round_number != PANZERSTART_START_ROUND) return;
    foreach(zombie in getaiarray(level.zombie_team))
        if(isdefined(zombie)) zombie dodamage(zombie.health + 666, zombie.origin);
}

panzerstart_segment()
{
    segment = shared_segment();
    segment.split = SPLIT_BOXES; // the Boxes split first (user, 2026-11-28)
    segment.round = PANZERSTART_START_ROUND;
    segment.round_zombies = PANZERSTART_LEFT;
    loc = panzerstart_loc();
    if(loc == PANZERSTART_LOC_FAST4)
    {
        // Round 8 on with nothing killed. The Panzer stays native: held until release, then no spawn spot while the
        // player is in the air, so it comes once they have landed.
        segment.round = PANZERSTART_F4B_ROUND;
        segment.round_zombies = undefined;
    }
    if(loc == PANZERSTART_LOC_CHURCH)
    {
        segment.round = PANZERSTART_CHURCH_ROUND;
        segment.round_zombies = get_cfg_int("church_left");
        segment.split = SPLIT_ICE; // every box is full at setup: the Boxes split is behind
    }
    if(panzerstart_is_f4b(loc))
    {
        segment.primary_weapon = array("mp40_zm", "scar_zm", "raygun_mark2_zm")[get_cfg_int("f4b_weapon")];
        segment.place_player = ::panzerstart_f4b_eject;
        segment.start_seconds_func = ::panzerstart_f4b_clock;
        segment.robot_trio_cycle = PANZERSTART_F4B_TRIO_CYCLE;
    }
    segment.panzer_health_hud = true;
    segment.gems = [];
    shared_ice_route_doors(segment);    // The Ice route's doors and AK chalk.
    segment.generators = ::panzerstart_generators;
    segment.tablet = ::shared_tablet_dirty;
    segment.leave_gramophone = false;   // in hand (user, 2026-11-28)
    // Early Gram (user, 2026-11-28, every start, default yes): the mound is open, else closed and the gramophone in
    // hand to place later.
    segment.open_mound = get_cfg_int("early_gram");
    // The last walked robot: Odin (cycle 4 on the standard starts, the F4B Gen 5 ride), Freya after F4B Church's trio.
    segment.robot_last = ROBOT_ODIN;
    if(loc == PANZERSTART_LOC_CHURCH) segment.robot_last = ROBOT_FREYA;
    segment.robot_snap_ms = PANZERSTART_ROBOT_SNAP_MS;
    segment.robot_menu_first_cycle = PANZERSTART_FIFTH_CYCLE + 1; // the 5th is a Settings row
    // No round 8 trio on the standard starts, F4B Church has had it, F4B Gen 5 gets it live.
    if(loc != PANZERSTART_LOC_FAST4) segment.no_trio_round = PANZERSTART_TRIO_ROUND;
    segment.box_rewards = false;        // panzerstart_soul_boxes fills the boxes natively instead.
    segment.tank_trips = 0;
    segment.kill_plane = false;
    segment.claymore = get_cfg_int("clay");
    segment.perks = panzerstart_perks();
    segment.score = PANZERSTART_SCORE;
    // The spawn spot is set by panzerstart_setup from the location.
    segment.use_exit = false;
    segment.setup = ::panzerstart_setup;
    return segment;
}

panzerstart_setup()
{
    spawn = panzerstart_boxes()[panzerstart_spawn_box()];
    level.segment.spots = shared_start_spots(spawn.spot, spawn.angles, spawn.spot, spawn.angles);
    self panzerstart_get_parts();
    self panzerstart_soul_boxes();
    if(get_cfg_int("hud")) self thread panzerstart_slowed_hud();
}

/*##############################################################################
                              F4B starts
##############################################################################*/
panzerstart_is_f4b(loc)
{
    if(!isdefined(loc)) loc = panzerstart_loc();
    return loc == PANZERSTART_LOC_FAST4 || loc == PANZERSTART_LOC_CHURCH;
}

// place_player (timescale 1, released): vanilla's eject from one of the robot head's exit tubes (their script_int is
// the robot, giant_robot_head_teleport_timeout), landing on the foot a run rode up from.
panzerstart_f4b_eject()
{
    robot = ROBOT_ODIN;
    foot = PANZERSTART_F4B_GEN5_FOOT;
    if(panzerstart_loc() == PANZERSTART_LOC_CHURCH)
    {
        robot = ROBOT_FREYA;
        foot = PANZERSTART_F4B_CHURCH_FOOT;
    }
    tube = undefined;
    foreach(s in getstructarray("giant_robot_head_exit_trigger", "script_noteworthy"))
        if(!isdefined(tube) && isdefined(s.script_int) && s.script_int == robot && isdefined(s.unitrigger_stub)) tube = s;
    if(!isdefined(tube))
    {
        shared_setup_trace("F4B: no exit tube for robot " + robot);
        return;
    }
    self.teleport_initial_origin = foot;
    self.in_giant_robot_head = robot;
    tube.unitrigger_stub.is_available = 0;
    level thread maps\mp\zm_tomb_giant_robot::init_player_eject_logic(tube.unitrigger_stub, self);
    shared_setup_trace("F4B: ejected from robot " + robot + ", landing at " + foot);
    if(robot == ROBOT_FREYA) self thread panzerstart_f4b_church_landing();
}

// Vanilla's footprint safe spot after the church landing let the player fall through the floor (live 2026-11-28):
// once the eject sequence ends they stand on the church soul box's spot instead.
panzerstart_f4b_church_landing()
{
    self endon("disconnect");
    self waittill("gr_eject_sequence_complete");
    box = panzerstart_boxes()[3];
    self setorigin(box.spot);
    self setplayerangles(box.angles);
    shared_setup_trace("F4B: church landing moved to " + box.spot);
}

// The clock at the eject: the cycle start, the foot's step offset and the exit press delay.
panzerstart_f4b_clock()
{
    cycle = 4;
    offset = PANZERSTART_F4B_GEN5_OFFSET;
    if(panzerstart_loc() == PANZERSTART_LOC_CHURCH)
    {
        cycle = PANZERSTART_F4B_TRIO_CYCLE; // Freya walks at the trio's start
        offset = PANZERSTART_F4B_CHURCH_OFFSET;
    }
    return shared_robot_cycle_start_ms(cycle, true) / 1000.0 + offset + PANZERSTART_F4B_EXIT_DELAY;
}

panzerstart_f4b_time_text()
{
    seconds = panzerstart_f4b_clock();
    return shared_seconds_to_time_text(int(seconds)) + "." + int((seconds - int(seconds)) * 10 + 0.5) % 10;
}

// Start time entry per location: F4B Gen 5 starts at release (the eject), the others at round 7's end.
panzerstart_start_time_key()
{
    if(panzerstart_is_f4b()) return "f4b";
    return "release";
}

panzerstart_start_time_choices()
{
    return array(panzerstart_start_time_key());
}

// The mound opening needs the gramophone and the master disc in hand, whatever
// their location settings say. Then the Wind and Ice staff parts and the ice gem (as shared_get_parts), the R2L
// lightning part with the R2L Route, never a Fire part, and the discs and Maxis and shield parts whose location is
// "collected".
panzerstart_get_parts()
{
    self maps\mp\zombies\_zm_craftables::player_get_craftable_piece("gramophone", "vinyl_player");
    self maps\mp\zombies\_zm_craftables::player_get_craftable_piece("gramophone", "vinyl_master");
    // F4B Church: Panzer 1 died at Gen 5 in round 8, its Fire staff part was picked up
    if(panzerstart_loc() == PANZERSTART_LOC_CHURCH)
        self maps\mp\zombies\_zm_craftables::player_get_craftable_piece("elemental_staff_fire", "lower_staff");

    // Taking a crystal deletes its model: let the native plinth watcher store it first.
    plinth = getent("crystal_plinth4", "targetname");
    while(!isDefined(plinth.v_staff)) wait 0.05;
    foreach(name in array("upper_staff", "middle_staff", "lower_staff"))
        self maps\mp\zombies\_zm_craftables::player_get_craftable_piece("elemental_staff_air", name);
    self maps\mp\zombies\_zm_craftables::player_get_craftable_piece("elemental_staff_water", "gem");
    foreach(name in array("upper_staff", "middle_staff", "lower_staff"))
    {
        self maps\mp\zombies\_zm_craftables::player_get_craftable_piece("elemental_staff_water", name);
        // Out of vanilla's dig list, so a snow dig cannot turn it up again.
        if(!isdefined(level.ice_staff_pieces)) continue;
        foreach(piece in arraycopy(level.ice_staff_pieces))
            if(isdefined(piece.piecename) && piece.piecename == name) arrayremovevalue(level.ice_staff_pieces, piece);
    }
    if(get_cfg_int("r2l"))
        self maps\mp\zombies\_zm_craftables::player_get_craftable_piece("elemental_staff_lightning", "upper_staff");
    self shared_give_collected_items();
}

// Gens 1 (start bunker), 2 (tank trench) and 3 (mid trench) captured, plus the generator of every full box (Gen 4
// nml_right, Gen 5 nml_left, genprac's numbering). The start's own generator stays off: the player ends the round,
// then turns it on (user, 2026-11-28). Gen 6 is never set up here. The rest stays native.
panzerstart_generators()
{
    names = array("generator_start_bunker", "generator_tank_trench", "generator_mid_trench");
    loc = panzerstart_loc();
    if(panzerstart_box_range(loc, 0)[0] >= PANZERSTART_BOX_SOULS) names[names.size] = "generator_nml_right";
    if(panzerstart_box_range(loc, 1)[0] >= PANZERSTART_BOX_SOULS) names[names.size] = "generator_nml_left";
    foreach(gen in getstructarray("s_generator", "targetname"))
    {
        if(!isinarray(names, gen.script_noteworthy)) continue;
        gen maps\mp\zm_tomb_capture_zones::set_player_controlled_area();
        gen.n_current_progress = 100;
        gen maps\mp\zm_tomb_capture_zones::generator_state_power_up();
        level setclientfield( gen.script_noteworthy, gen.n_current_progress / 100 );
    }
}

// 5th Robot (per location): random, Thor, Freya, Odin, random. Applies on the next restart. Thor on the standard
// starts by default (user, 2026-11-28), Freya on F4B Gen 5 (its trio's hatch).
panzerstart_robot5_step()
{
    key = panzerstart_key("robot5");
    values = array(ROBOT_RANDOM, ROBOT_THOR, ROBOT_FREYA, ROBOT_ODIN);
    next = values[0];
    for(i = 0; i + 1 < values.size; i++)
        if(get_cfg_int(key) == values[i]) next = values[i + 1];
    self cfg_set_int(key, next);
}

panzerstart_robot5_text()
{
    robot = get_cfg_int(panzerstart_key("robot5"));
    if(robot == ROBOT_THOR) return "Thor";
    if(robot == ROBOT_FREYA) return "Freya";
    if(robot == ROBOT_ODIN) return "Odin";
    return "random";
}

// Panzer Practice's perks per box it started at: Stamin-Up at Gen 4, Jugg at
// Gen 5 (Fast 4 Box too, released there), both at the Mound.
panzerstart_perks()
{
    switch(panzerstart_spawn_box())
    {
        case 0:  return array("specialty_longersprint");
        case 1:  return array("specialty_armorvest");
        default: return array("specialty_longersprint", "specialty_armorvest");
    }
}

/*##############################################################################
                              Soul boxes
##############################################################################*/
// The four soul boxes in menu order: Gen 4, Gen 5, Mound, Church. The church box
// (user, 2026-11-02: the one nearest Gen 6) is the foot_box none of the known
// origins matches, the player on a path node next to it (traced, so its origin
// and spot can be hardcoded later). Read once, before setup fills and deletes
// any box. Entries: key (its souls setting), label, ent, origin, spot, angles.
panzerstart_boxes()
{
    if(isdefined(level.panzerstart_boxes)) return level.panzerstart_boxes;

    boxes = [];
    boxes[0] = panzerstart_box_entry("souls_gen4", "Gen 4", PANZERSTART_BOX_GEN4_ORIGIN, PANZERSTART_SPOT_GEN4);
    boxes[1] = panzerstart_box_entry("souls_gen5", "Gen 5", PANZERSTART_BOX_GEN5_ORIGIN, PANZERSTART_SPOT_GEN5);
    boxes[2] = panzerstart_box_entry("souls_mound", "Mound", PANZERSTART_BOX_MOUND_ORIGIN, PANZERSTART_SPOT_MOUND);

    foreach(ent in getentarray("foot_box", "script_noteworthy"))
    {
        known = undefined;
        foreach(box in boxes)
            if(distancesquared(ent.origin, box.origin) < 64 * 64) known = box;
        if(isdefined(known))
        {
            known.ent = ent;
            continue;
        }
        church = panzerstart_box_entry("souls_church", "Church", ent.origin, panzerstart_box_node(ent.origin));
        church.ent = ent;
        boxes[boxes.size] = church;
        shared_setup_trace("church soul box at " + ent.origin + ", spot " + church.spot);
    }

    level.panzerstart_boxes = boxes;
    return boxes;
}

panzerstart_box_entry(key, label, origin, spot)
{
    box = spawnstruct();
    box.key = key;
    box.label = label;
    box.origin = origin;
    box.spot = spot;
    box.angles = (0, vectortoangles(origin - spot)[1], 0);
    return box;
}

/*##############################################################################
                              Start Location
##############################################################################*/
// F4B Church took the old Fast 4 Box v2 slot (v2's swapped fills were dropped, user 2026-11-28).
panzerstart_loc_ids()
{
    return array("gen4", "gen5", "mound", "fast4", "church");
}

panzerstart_loc_labels()
{
    return array("Gen 4", "Gen 5", "Mound", "F4B Gen 5", "F4B Church");
}

// Start Location row: stepping onto a location presets its discs (user, 2026-11-28): Gen 5 has the Lightning disc
// and not the Wind one, every other start the Wind disc and not the Lightning one. The Parts menu can change them.
panzerstart_location_step()
{
    count = panzerstart_loc_ids().size;
    next = (panzerstart_loc() + 1) % count;
    self cfg_set_int("start_loc", next);
    air = shared_part_collected_value("vinyl_air");
    elec = PART_RANDOM;
    if(next == PANZERSTART_LOC_GEN5)
    {
        air = PART_RANDOM;
        elec = shared_part_collected_value("vinyl_elec");
    }
    self cfg_set_int("vinyl_air", air);
    self cfg_set_int("vinyl_elec", elec);
}

panzerstart_loc()
{
    loc = get_cfg_int("start_loc");
    if(loc < 0 || loc >= panzerstart_loc_ids().size) loc = PANZERSTART_LOC_GEN4;
    return loc;
}

// A per-location setting's key: name plus the location id.
panzerstart_key(name, loc)
{
    if(!isdefined(loc)) loc = panzerstart_loc();
    return name + "_" + panzerstart_loc_ids()[loc];
}

// The box (index into panzerstart_boxes) the player is released at, facing it.
panzerstart_spawn_box(loc)
{
    if(!isdefined(loc)) loc = panzerstart_loc();
    if(loc == PANZERSTART_LOC_GEN4) return 0;
    if(loc == PANZERSTART_LOC_MOUND) return 2;
    return 1; // Gen 5, and Fast 4 Box's placeholder at the Gen 5 box
}

// (lo, hi) souls of box i (0 Gen 4, 1 Gen 5, 2 Mound, 3 Church) at a location.
// lo == hi is a fixed fill (PANZERSTART_BOX_SOULS full, 0 untouched), else a row.
panzerstart_box_range(loc, i)
{
    full = PANZERSTART_BOX_SOULS;
    if(loc == PANZERSTART_LOC_GEN4) ranges = array(array(5, 15), array(full, full), array(full, full), array(1, 5));
    else if(loc == PANZERSTART_LOC_GEN5) ranges = array(array(full, full), array(5, 15), array(full, full), array(1, 5));
    else if(loc == PANZERSTART_LOC_MOUND) ranges = array(array(full, full), array(full, full), array(5, 10), array(1, 5));
    else if(loc == PANZERSTART_LOC_FAST4) ranges = array(array(full, full), array(0, 0), array(full, full), array(10, 20));
    else if(loc == PANZERSTART_LOC_CHURCH) ranges = array(array(full, full), array(full, full), array(full, full), array(full, full));
    else ranges = array(array(10, 20), array(0, 0), array(full, full), array(full, full));
    return ranges[i];
}

// Souls box i gets at setup: the fixed fill, the row's count, or a roll within its range.
panzerstart_box_souls(i)
{
    range = panzerstart_box_range(panzerstart_loc(), i);
    if(range[0] == range[1]) return range[0];
    souls = get_cfg_int(panzerstart_key(panzerstart_boxes()[i].key));
    if(souls < range[0] || souls > range[1]) souls = randomintrange(range[0], range[1] + 1);
    return souls;
}

// A ranged box row steps random, lo, ..., hi, random.
panzerstart_souls_step(key, range)
{
    value = get_cfg_int(key);
    if(value < range[0] || value > range[1]) next = range[0];
    else if(value == range[1]) next = PANZERSTART_SOULS_RANDOM;
    else next = value + 1;
    self cfg_set_int(key, next);
}

panzerstart_full_box_left(boxes, souls)
{
    for(i = 0; i < souls.size; i++)
        if(souls[i] >= PANZERSTART_BOX_SOULS && isdefined(boxes[i].ent)) return true;
    return false;
}

panzerstart_souls_row_text(key, range)
{
    value = get_cfg_int(key);
    if(value < range[0] || value > range[1]) return "^3random ^7(" + range[0] + "-" + range[1] + ")";
    return "^3" + value;
}

panzerstart_fill_text(souls)
{
    if(souls >= PANZERSTART_BOX_SOULS) return "full";
    if(souls <= 0) return "empty";
    return "" + souls;
}

// The fixed fills line only lists the location's boxes.
panzerstart_no_action()
{
}

// The nearest path node at least 64 units from the box, else a spot above it.
panzerstart_box_node(origin)
{
    nodes = getnodesinradiussorted(origin, 256, 64, 128, "pathnodes");
    if(!nodes.size) nodes = getnodesinradiussorted(origin, 512, 64, 128, "pathnodes");
    if(nodes.size) return nodes[0].origin;
    return origin + (0, 0, 40);
}

// The full boxes first, one frame apart (vanilla counts them in that order, no
// box's place in it is observable), then the partly filled ones.
panzerstart_soul_boxes()
{
    boxes = panzerstart_boxes();
    souls = [];
    for(i = 0; i < boxes.size && i < 4; i++) souls[i] = panzerstart_box_souls(i);

    for(i = 0; i < souls.size; i++)
    {
        if(!isdefined(boxes[i].ent) || souls[i] < PANZERSTART_BOX_SOULS) continue;
        boxes[i].ent panzerstart_fill_box(self);
        wait 0.05;
    }
    // A full box finishes natively (rise, stat, Richtofen's line, deleted) about 5 s later: before the release
    for(t = 0; t < 200 && panzerstart_full_box_left(boxes, souls); t++) wait 0.05;
    for(i = 0; i < souls.size; i++)
    {
        if(!isdefined(boxes[i].ent) || souls[i] <= 0 || souls[i] >= PANZERSTART_BOX_SOULS) continue;
        boxes[i].ent thread panzerstart_prefill_box(self, souls[i]);
        shared_setup_trace(boxes[i].label + " box prefilled with " + souls[i] + " souls");
    }
}

// Vanilla box_footprint_think counts one soul per notify and finishes at
// PANZERSTART_BOX_SOULS, so one notify after one short of it runs the box's own
// completion (removal, challenge stat, VO).
panzerstart_fill_box(player)
{
    self.n_souls_absorbed = PANZERSTART_BOX_SOULS - 1;
    self notify("soul_absorbed", player);
}

// The first soul opens the box (vanilla), then the count jumps to souls.
panzerstart_prefill_box(player, souls)
{
    self notify("soul_absorbed", player);
    wait 0.05;
    self.n_souls_absorbed = souls;
}

/*##############################################################################
                              Hud Info (from Panzer Practice)
##############################################################################*/
panzerstart_slowed_hud()
{
    level.slew = self createFontString("default", 1.3);
    level.slew setpoint("LEFT", "LEFT", 0, -105);
    level.slew.label = &"Slowed: ^6";
    level.slew.alpha = 1;

    while(true)
    {
        level.slew setvalue(self.is_player_slowed);
        wait 0.05;
    }
}

// self is the Panzer.
panzerstart_mechz_hud()
{
    level.comp = createServerFontString("default", 1.3);
    level.comp setpoint("LEFT", "LEFT", 0, -120);
    level.comp.label = &"Complex AI: ^6";
    level.comp.alpha = 1;

    level.p_hp = createServerFontString("default", 1.3);
    level.p_hp setpoint("LEFT", "LEFT", 0, -15);
    level.p_hp.label = &"HP: ^6";
    level.p_hp.alpha = 1;

    level.p_mask = createServerFontString("default", 1.3);
    level.p_mask setpoint("LEFT", "LEFT", 0, 0);
    level.p_mask.label = &"Mask: ^6";
    level.p_mask.alpha = 1;

    level.p_power = createServerFontString("default", 1.3);
    level.p_power setpoint("LEFT", "LEFT", 0, 15);
    level.p_power.label = &"Power Cover: ^6";
    level.p_power.alpha = 1;

    level.p_power_d = createServerFontString("default", 1.3);
    level.p_power_d setpoint("LEFT", "LEFT", 0, 30);
    level.p_power_d.label = &"Power: ^6";
    level.p_power_d.alpha = 1;

    while(self.health > 0)
    {
        level.comp setvalue(1 - self.disable_complex_behaviors);
        level.p_hp setvalue(max(self.health, 0));
        level.p_mask setvalue(max(self.helmet_dmg_for_removal - self.helmet_dmg, 0));
        level.p_power setvalue(max(self.powerplant_cover_dmg_for_removal - self.powerplant_cover_dmg, 0));
        level.p_power_d setvalue(max(self.powerplant_dmg_for_destroy - self.powerplant_dmg, 0));
        wait 0.05;
    }

    level.p_hp setvalue(0);
    level.p_mask setvalue(0);
    level.p_power setvalue(0);
    level.p_power_d setvalue(0);
}

panzerstart_mechz_spawn() // OVERRIDE: maps\mp\zombies\_zm_ai_mechz::mechz_spawn (Hud Info only)
{
    self maps\mp\zombies\_zm_ai_mechz_ffotd::spawn_start();
    self endon( "death" );
    level endon( "intermission" );
    self maps\mp\zombies\_zm_ai_mechz::mechz_attach_objects();
    self maps\mp\zombies\_zm_ai_mechz::mechz_set_starting_health();
    self maps\mp\zombies\_zm_ai_mechz::mechz_setup_fx();
    self maps\mp\zombies\_zm_ai_mechz::mechz_setup_snd();
    level notify( "sam_clue_mechz", self );
    self.closest_player_override = maps\mp\zombies\_zm_ai_mechz::get_favorite_enemy;
    self.animname = "mechz_zombie";
    self.has_legs = 1;
    self.no_gib = 1;
    self.ignore_all_poi = 1;
    self.is_mechz = 1;
    self.ignore_enemy_count = 1;
    self.no_damage_points = 1;
    self.melee_anim_func = maps\mp\zombies\_zm_ai_mechz::melee_anim_func;
    self.meleedamage = 75;
    self.custom_item_dmg = 2000;
    recalc_zombie_array();
    self setphysparams( 20, 0, 80 );
    self setcandamage( 0 );
    self.zombie_init_done = 1;
    self notify( "zombie_init_done" );
    self.allowpain = 0;
    self animmode( "normal" );
    self orientmode( "face enemy" );
    self maps\mp\zombies\_zm_spawner::zombie_setup_attack_properties();
    self.completed_emerging_into_playable_area = 1;
    self notify( "completed_emerging_into_playable_area" );
    self.no_powerups = 0;
    self setfreecameralockonallowed( 0 );
    self notsolid();
    self thread maps\mp\zombies\_zm_spawner::zombie_eye_glow();
    level thread maps\mp\zombies\_zm_spawner::zombie_death_event( self );
    self thread maps\mp\zombies\_zm_spawner::enemy_death_detection();

    if ( level.zombie_mechz_locations.size )
        spawn_pos = self maps\mp\zombies\_zm_ai_mechz::get_best_mechz_spawn_pos();

    if ( !isdefined( spawn_pos ) )
    {
        self delete();
        return;
    }

    if ( isdefined( level.mechz_force_spawn_pos ) )
    {
        spawn_pos = level.mechz_force_spawn_pos;
        level.mechz_force_spawn_pos = undefined;
    }

    if ( !isdefined( spawn_pos.angles ) )
        spawn_pos.angles = ( 0, 0, 0 );

    self thread maps\mp\zombies\_zm_ai_mechz::mechz_death();
    self forceteleport( spawn_pos.origin, spawn_pos.angles );
    self playsound( "zmb_ai_mechz_incoming_alarm" );

    if ( !isdefined( spawn_pos.angles ) )
        spawn_pos.angles = ( 0, 0, 0 );

    self animscripted( spawn_pos.origin, spawn_pos.angles, "zm_spawn" );
    self maps\mp\animscripts\zm_shared::donotetracks( "jump_anim" );
    self setfreecameralockonallowed( 1 );
    self solid();
    self set_zombie_run_cycle( "walk" );

    if ( isdefined( level.mechz_find_flesh_override_func ) )
        level thread [[ level.mechz_find_flesh_override_func ]]();
    else
        self thread maps\mp\zombies\_zm_ai_mechz::mechz_find_flesh();

    self thread maps\mp\zombies\_zm_ai_mechz_booster::mechz_jump_think( spawn_pos );
    self setcandamage( 1 );
    self maps\mp\zombies\_zm_ai_mechz::init_anim_rate();
    self maps\mp\zombies\_zm_ai_mechz_ffotd::spawn_end();

    //MODIFIED: Hud Info
    self thread panzerstart_mechz_hud();
}

/*##############################################################################
                              Menu
##############################################################################*/
panzerstart_build_menu(root)
{
    boxes = panzerstart_boxes();
    loc = panzerstart_loc();
    ids = panzerstart_loc_ids();
    values = [];
    for(i = 0; i < ids.size; i++) values[i] = i;

    settings = add_submenu(root, "mapsettings", level.mode.label + " Settings", level.mode.label);
        set_menu_tag(settings, panzerstart_loc_labels()[loc]);
        create_option(settings, "Start Location: ^3" + panzerstart_loc_labels()[loc], ::panzerstart_location_step);
        f4b = panzerstart_is_f4b(loc);
        if(f4b)
            create_option(settings, "Start Time: ^3" + panzerstart_f4b_time_text() + " ^7(eject)", ::panzerstart_no_action);
        else
            self shared_start_time_menu(settings, true);
        if(f4b) add_cfg_choice(settings, "Primary Weapon", "f4b_weapon", array("MP40", "SCAR", "Mk II"));
        if(loc == PANZERSTART_LOC_CHURCH) create_option(settings, "Zombies Left: ^3" + get_cfg_int("church_left"), ::cfg_increment_int, "church_left", array(1, 5));
        // Ranged boxes get a row, the fixed ones one row per fill: "Gen 4, Mound: full", "Gen 5: empty".
        full = "";
        empty = "";
        for(i = 0; i < boxes.size && i < 4; i++)
        {
            range = panzerstart_box_range(loc, i);
            if(range[0] == range[1])
            {
                if(range[0] >= PANZERSTART_BOX_SOULS)
                {
                    if(full != "") full = full + ", ";
                    full = full + boxes[i].label;
                }
                else
                {
                    if(empty != "") empty = empty + ", ";
                    empty = empty + boxes[i].label;
                }
                continue;
            }
            key = panzerstart_key(boxes[i].key);
            create_option(settings, boxes[i].label + " Souls: " + panzerstart_souls_row_text(key, range), ::panzerstart_souls_step, key, range);
        }
        if(full != "") create_option(settings, full + ": ^3full", ::panzerstart_no_action);
        if(empty != "") create_option(settings, empty + ": ^3empty", ::panzerstart_no_action);
        if(loc != PANZERSTART_LOC_CHURCH) create_option(settings, "5th Robot: ^3" + panzerstart_robot5_text(), ::panzerstart_robot5_step);
        add_cfg_toggle(settings, "Early Gram", "early_gram");
        add_cfg_toggle(settings, "R2L Route", "r2l");
        // Cycle 1 Foot picks the second bunker door: only R2L has a choice.
        if(get_cfg_int("r2l")) add_cfg_choice(settings, "Cycle 1 Foot", "trench_path", array("random", "Gen 2", "Gen 3"));
        if(!f4b) add_cfg_toggle(settings, "Auto Round End", "auto_round_end");
        if(!f4b && get_cfg_int("auto_round_end")) create_option(settings, "Auto End Delay: ^3" + get_cfg_int("auto_round_end_delay") + "s", ::cfg_increment_int, "auto_round_end_delay", array(1, 15));

    self shared_build_categories(root);
    add_cfg_toggle("loadout", "Claymore", "clay");
    self shared_build_segment_menus();
}

panzerstart_default_cfg()
{
    settings_ar = [];

    // Start Location (PANZERSTART_LOC_*), then per location (panzerstart_key):
    // each ranged box's souls (PANZERSTART_SOULS_RANDOM or a count in its range,
    // panzerstart_box_range, the church 1 on the standard starts) and the 5th Robot. The old start_box, spawn_box,
    // souls_* and early_gram keys are no longer read.
    settings_ar["start_loc"] = PANZERSTART_LOC_GEN4;
    box_keys = array("souls_gen4", "souls_gen5", "souls_mound", "souls_church");
    for(loc = 0; loc < panzerstart_loc_ids().size; loc++)
    {
        for(i = 0; i < box_keys.size; i++)
        {
            range = panzerstart_box_range(loc, i);
            if(range[0] != range[1]) settings_ar[panzerstart_key(box_keys[i], loc)] = PANZERSTART_SOULS_RANDOM;
        }
        fast4 = panzerstart_is_f4b(loc);
        if(!fast4) settings_ar[panzerstart_key("souls_church", loc)] = 1;
        settings_ar[panzerstart_key("robot5", loc)] = ROBOT_THOR;
        if(fast4) settings_ar[panzerstart_key("robot5", loc)] = ROBOT_FREYA;
    }
    settings_ar["r2l"] = 1;
    settings_ar["trench_path"] = 0;
    settings_ar["clay"] = 1;
    settings_ar["hud"] = 0;         // Slowed and Panzer health rows.
    settings_ar["auto_round_end"] = 1;       // On by default, as Pre-Ice
    settings_ar["auto_round_end_delay"] = 10; // user, 2026-11-28
    settings_ar["f4b_weapon"] = 0;  // F4B Primary Weapon: 0 MP40, 1 SCAR, 2 Mk II
    settings_ar["church_left"] = 1; // F4B Church: zombies of round 9 left, 1 to 5
    settings_ar["early_gram"] = 1;  // the mound open at the start, else closed with the gramophone in hand
    settings_ar["stg_start"] = STG_NO;
    settings_ar["trioskip"] = 0;    // Every start time is before the round 12 trio cycle.
    settings_ar = shared_start_time_defaults(settings_ar);
    settings_ar = shared_part_defaults(settings_ar);
    // The Wind disc is collected by every start (user, 2026-11-28), the Lightning disc on the Gen 5 start
    // (panzerstart_location_step presets it, the default location is Gen 4).
    settings_ar["vinyl_air"] = shared_part_collected_value("vinyl_air");

    settings_ar = shared_schedule_defaults(settings_ar);
    settings_ar = shared_relay_defaults(settings_ar, false);
    settings_ar = shared_robot_defaults(settings_ar, FOOT_LEFT);
    settings_ar = shared_disc_defaults(settings_ar, 1);
    settings_ar = puzzle_rng_defaults(settings_ar);
    return settings_ar;
}
