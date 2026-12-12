// F4B Church mode: round 9 after the F4B Panzer round, the player ejected from Freya's head onto her foot at the
// church, between Panzer Start and Pre-Ice.

#include maps\mp\_utility;
#include common_scripts\utility;
#include maps\mp\zombies\_zm_utility;

#include scripts\zm\utility_core\menu_base;
#include scripts\zm\utility_core\menu_utility;
#include scripts\zm\utility_core\splits;
#include scripts\zm\origins_menu\origins;
#include scripts\zm\origins_menu\segmentutil;
#include scripts\zm\origins_menu\puzzlerng;
#include scripts\zm\origins_menu\staffutil;
#inline scripts\zm\origins_menu\oprac;

/*##############################################################################
                              F4B Church
##############################################################################*/
// Synthetic, no robot walks: Freya's left foot at the church box in round 8's trio (cycle 5, her hatch), every soul
// box full, round 9 with Zombies Left 1-5, Panzer 1 dead (its Fire lower part given). At release the player is ejected
// from Freya's head (shared_robot_head_eject) and lands on that foot. The clock reads the moment a run presses the exit:
// cycle 5's start, the foot's stomp offset and F4B_EXIT_DELAY. The next cycle is computed from it.
// Stamin-Up and Jugg. The rest as Panzer Start: Ice and Wind parts (the Ice crystal waits on its plinth), no other Fire part, the R2L
// lightning part with the R2L Route row (and Cycle 1 Foot), the Ice route's doors, the dirty tablet, Gens 1-5 captured
// (never Gen 6), the gramophone in hand, Early Gram row, the Ice and Wind discs collected, Primary Weapon row, 10000 points,
// claymore, the Double Tap challenge at 5 generators and both perks (shared_points_spent).

#define F4BCHURCH_FOOT         (328.672, -1989.32, 275.909)  // Freya's left foot, +63.85 s, zone_village_0
#define F4BCHURCH_FOOT_OFFSET  63.85
#define F4BCHURCH_ROUND        9
#define F4BCHURCH_TRIO_CYCLE   5      // round 8's trio, Freya's hatch
#define F4BCHURCH_SCORE        10000  // as Panzer Start
#define F4BCHURCH_ROBOT_SNAP_MS 5000  // as Panzer Start
#define F4BCHURCH_PLANE_SPAWN  "7:20" // an F4B run's round 7 end, when the plane spawns

f4bchurch_initialize()
{
    // The clock starts at the eject, at a time computed from Freya's walk (the entry only gives the release condition).
    shared_start_time_add("release", "release", "", "5:30", "10:30", 5, "7:45");
    puzzle_rng_install(PUZZLE_RNG_ICE);
    mode_cfg_load("f4bchurch", f4bchurch_default_cfg());
    shared_segment_install(f4bchurch_segment());
    // No Gen 6 skip at setup: Templars come on round 10 unless the player does it.
    shared_schedules_init(10);
    shared_held_start_install();
    level.segment.upgrade_mauser = false; // No Pack-a-Punch before every generator is captured.
}

f4bchurch_segment()
{
    segment = shared_segment();
    segment.split = SPLIT_ICE; // every box is full at setup: the Boxes split is behind
    segment.start_split_label = "^8EJECT ^7"; // the clock starts at the eject
    segment.round = F4BCHURCH_ROUND;
    segment.round_zombies = get_cfg_int("church_left");
    segment.primary_weapon = array("mp40_zm", "scar_zm", "raygun_mark2_zm")[get_cfg_int("f4b_weapon")];
    segment.place_player = ::f4bchurch_eject;
    segment.start_seconds_func = ::f4bchurch_eject_seconds;
    segment.robot_trio_cycle = F4BCHURCH_TRIO_CYCLE;
    segment.gems = [];
    shared_ice_route_doors(segment);    // The Ice route's doors and AK chalk.
    segment.generators = ::f4bchurch_generators;
    segment.tablet = ::shared_tablet_carried_dirty;
    segment.leave_gramophone = false;   // in hand
    segment.open_mound = get_cfg_int("early_gram");
    segment.robot_last = ROBOT_FREYA;   // the trio's hatch the run rode up
    segment.robot_snap_ms = F4BCHURCH_ROBOT_SNAP_MS;
    segment.robot_menu_first_cycle = F4BCHURCH_TRIO_CYCLE + 1;
    segment.no_trio_round = 8;          // round 8's trio is behind the start
    segment.box_rewards = false;        // f4bchurch_fill_boxes fills the boxes natively instead.
    segment.tank_trips = 0;
    segment.kill_plane = false;
    segment.plane_sync = true;          // flying at the start, Plane Spawn row
    segment.plane_spawn_base = F4BCHURCH_PLANE_SPAWN;
    segment.claymore = get_cfg_int("clay");
    segment.perks = array("specialty_longersprint", "specialty_armorvest");
    if(get_cfg_int("dt_start")) segment.perks[segment.perks.size] = "specialty_rof"; // Fizz DT
    segment.score = F4BCHURCH_SCORE;
    segment.use_exit = false;
    segment.setup = ::f4bchurch_setup;
    return segment;
}

f4bchurch_setup()
{
    // Read the church box before the fill deletes it. The church box (the one nearest Gen 6) is the soul box nearest
    // Freya's left foot.
    box = shared_nearest_soul_box(F4BCHURCH_FOOT);
    if(isdefined(box))
    {
        level.f4bchurch_spot = shared_soul_box_node(box.origin);
        level.f4bchurch_angles = (0, vectortoangles(box.origin - level.f4bchurch_spot)[1], 0);
        level.segment.spots = shared_start_spots(level.f4bchurch_spot, level.f4bchurch_angles, level.f4bchurch_spot, level.f4bchurch_angles);
        shared_setup_trace("church soul box at " + box.origin + ", spot " + level.f4bchurch_spot);
    }
    self f4bchurch_get_parts();
    self f4bchurch_fill_boxes();
    self shared_points_spent(5);
}

/*##############################################################################
                              Robot head eject
##############################################################################*/
// place_player (timescale 1, released): out of Freya's head onto the foot a run rode up from.
f4bchurch_eject()
{
    if(self shared_robot_head_eject(ROBOT_FREYA, F4BCHURCH_FOOT)) self thread f4bchurch_landing();
}

// Vanilla's footprint safe spot after the church landing drops the player through the floor: once the eject sequence
// ends they stand on the church soul box's spot instead.
f4bchurch_landing()
{
    self endon("disconnect");
    self waittill("gr_eject_sequence_complete");
    if(!isdefined(level.f4bchurch_spot)) return;
    self setorigin(level.f4bchurch_spot);
    self setplayerangles(level.f4bchurch_angles);
    shared_setup_trace("church landing moved to " + level.f4bchurch_spot);
}

// The clock at the eject: Freya walks at the trio's start, then the foot's step offset and the exit press delay.
f4bchurch_eject_seconds()
{
    return shared_robot_cycle_start_ms(F4BCHURCH_TRIO_CYCLE, true) / 1000.0 + F4BCHURCH_FOOT_OFFSET + F4B_EXIT_DELAY;
}

/*##############################################################################
                              Map state
##############################################################################*/
// The mound opening needs the gramophone and the master disc in hand, whatever their location settings say. Panzer 1
// died at Gen 5 in round 8 and its Fire staff part was picked up. Then the Wind and Ice staff parts without the Ice gem,
// the R2L lightning part with the R2L Route, and the discs and Maxis and shield parts whose location is "collected".
f4bchurch_get_parts()
{
    self maps\mp\zombies\_zm_craftables::player_get_craftable_piece("gramophone", "vinyl_player");
    self maps\mp\zombies\_zm_craftables::player_get_craftable_piece("gramophone", "vinyl_master");
    self maps\mp\zombies\_zm_craftables::player_get_craftable_piece("elemental_staff_fire", "lower_staff");

    self shared_give_wind_ice_parts(array("upper_staff", "middle_staff", "lower_staff"), false);
    if(get_cfg_int("r2l"))
        self maps\mp\zombies\_zm_craftables::player_get_craftable_piece("elemental_staff_lightning", "upper_staff");
    self shared_give_collected_items();
}

// Gens 1 to 5 captured (every box is full, so Gen 4 and Gen 5 too). Gen 6 is never set up here.
f4bchurch_generators()
{
    shared_power_generators(array("start_bunker", "tank_trench", "mid_trench", "nml_right", "nml_left"));
}

// Every soul box full before the release.
f4bchurch_fill_boxes()
{
    boxes = getentarray("foot_box", "script_noteworthy");
    self shared_fill_soul_boxes(boxes);
    shared_setup_trace(boxes.size + " soul boxes filled");
}

/*##############################################################################
                              Menu
##############################################################################*/
f4bchurch_build_menu(root)
{
    settings = add_submenu(root, "mapsettings", "Settings", level.mode.label);
        create_option(settings, "Start Time: ^3" + shared_clock_tenths_text(f4bchurch_eject_seconds()) + " ^7(eject)", ::menu_no_action);
        add_cfg_choice(settings, "Primary Weapon", "f4b_weapon", array("MP40", "SCAR", "Mk II"));
        create_option(settings, "Zombies Left: ^3" + get_cfg_int("church_left"), ::cfg_increment_int, "church_left", array(1, 5));
        create_option(settings, "Gen 4, Gen 5, Mound, Church: ^3full", ::menu_no_action);
        add_cfg_toggle(settings, "Early Gram", "early_gram");
        shared_add_r2l_rows(settings);

    self shared_build_categories(root);
    add_cfg_toggle("loadout", "Claymore", "clay");
    add_cfg_toggle("loadout", "Fizz DT", "dt_start");
    shared_add_plane_spawn_row("loadout");
    self shared_build_segment_menus();
}

f4bchurch_default_cfg()
{
    settings_ar = [];
    settings_ar["r2l"] = 1;
    settings_ar["trench_path"] = 0;
    settings_ar["clay"] = 1;
    settings_ar["dt_start"] = 0;    // Fizz DT: Double Tap from the Wunderfizz
    settings_ar["f4b_weapon"] = 0;  // Primary Weapon: 0 MP40, 1 SCAR, 2 Mk II
    settings_ar["church_left"] = 1; // zombies of round 9 left, 1 to 5
    settings_ar["early_gram"] = 1;  // the mound open at the start, else closed with the gramophone in hand
    settings_ar["stg_start"] = STG_NO;
    settings_ar["trioskip"] = 0;    // The start is before the round 12 trio cycle.
    settings_ar = shared_start_time_defaults(settings_ar);
    settings_ar = shared_part_defaults(settings_ar);
    settings_ar = shared_plane_defaults(settings_ar);
    // The Ice and Wind discs collected, the Lightning one not (as Panzer Start's every start but Gen 5).
    settings_ar["vinyl_ice"] = shared_part_collected_value("vinyl_ice");
    settings_ar["vinyl_air"] = shared_part_collected_value("vinyl_air");
    return shared_segment_tail_defaults(settings_ar, false, FOOT_LEFT, 1);
}
