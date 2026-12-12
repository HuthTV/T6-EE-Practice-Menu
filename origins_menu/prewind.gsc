// Pre-Wind practice mode: Ice placed, the player on round 11 or 12 (fresh, or with
// Zombies Killed) carrying the Wind crystal, Wind uncrafted.

#include maps\mp\_utility;
#include common_scripts\utility;
#include maps\mp\zombies\_zm_utility;

#include scripts\zm\utility_core\menu_base;
#include scripts\zm\utility_core\menu_utility;
#include scripts\zm\origins_menu\origins;
#include scripts\zm\origins_menu\segmentutil;
#include scripts\zm\origins_menu\puzzlerng;
#include scripts\zm\origins_menu\staffutil;
#inline scripts\zm\origins_menu\oprac;

/*##############################################################################
                              Segment setup
##############################################################################*/
// Ice placed with "Ice prefills" souls. Start Location (wind_spawn):
//   Craft faces the Wind staff, Exit is in the Crazy Place at the Wind exit, STG is
//   STG_START_ORIGIN with the dials as scrambled. Craft and STG start the clock on
//   the craft, each with its own Start Time. Exit offers "Clock starts": on leaving
//   through the exit, or on the craft (the same Start Time as the Craft location).

// Where a Panzer due on the start round (Panzer 2 as a 4 rounder) waits when the
// player comes out of the portal.
#define WIND_PANZER_SPOT   (1664, 873, 126)

// Start Location (wind_spawn).
#define PREWIND_LOC_CRAFT  0
#define PREWIND_LOC_STG    1
#define PREWIND_LOC_EXIT   2

// Round row (wind_round).
#define PREWIND_ROUND_FIRST  11
#define PREWIND_ROUND_LAST   12

prewind_initialize()
{
    // Start Times use the Wind craft range in 5 s steps, Exit (on leaving the
    // Crazy Place) included.
    shared_start_time_add("craft", "craft", "craft", WIND_CRAFT_MIN, WIND_CRAFT_MAX, 5, WIND_CRAFT_DEFAULT);
    shared_start_time_add("stg", "craft", "craft", WIND_CRAFT_MIN, WIND_CRAFT_MAX, 5, WIND_CRAFT_DEFAULT);
    shared_start_time_add("exit", "exit", "exit", WIND_CRAFT_MIN, WIND_CRAFT_MAX, 5, WIND_CRAFT_DEFAULT);
    level.start_time_choices = ::prewind_start_time_choices;
    puzzle_rng_install(PUZZLE_RNG_WIND);
    mode_cfg_load("prewind", prewind_default_cfg());
    // Crazy Place Walls: every location starts at visit 4, the Wind puzzle. Exit
    // releases the player inside the Crazy Place, a stay that counts as visit 3.
    puzzle_rng_set_first_visit(4, get_cfg_int("wind_spawn") == PREWIND_LOC_EXIT);
    shared_segment_install(prewind_segment());
    shared_held_start_install();
}

// level.start_time_choices: the Exit location picks exit or craft.
prewind_start_time_choices()
{
    switch(get_cfg_int("wind_spawn"))
    {
        case PREWIND_LOC_EXIT: return array("exit", "craft");
        case PREWIND_LOC_STG:  return array("stg");
        default:               return array("craft");
    }
}

prewind_segment()
{
    segment = shared_segment();
    segment.required_items = shared_required_items(array(WIND));
    segment.split = SPLIT_WIND;
    segment.round = prewind_round();
    // Zombies Killed, counted once the player is in. Round 11 is always under way (Post-Ice's round), round 12 is
    // fresh with none killed.
    kills = get_cfg_int("wind_kills");
    if(kills < 0) kills = 0;
    if(kills > 0 || segment.round == PREWIND_ROUND_FIRST) segment.round_kills = kills;
    segment.tank_trips = 1; // One setup trip (church to bunkers), parked at the bunkers.
    segment.staffs = array(ICE);
    segment.gems = array(ICE, FIRE, WIND);
    segment.spots = shared_start_spots(CRAFT_WIND_ORIGIN, CRAFT_WIND_ANGLES, EXIT_WIND_ORIGIN, EXIT_WIND_ANGLES);
    segment.use_exit = get_cfg_int("wind_spawn") == PREWIND_LOC_EXIT;
    segment.panzer_spot = WIND_PANZER_SPOT;
    segment.panzer_spot_wave = 2; // Only Panzer 2, and only when it is due on the start round.
    segment.early_teleport = true; // Round 12 may have the Panzer waiting.
    segment.first_scramble = 2;
    if(!segment.use_exit) segment.disc_shortcut_gem = "crypt_gem_air";
    if(get_cfg_int("wind_spawn") == PREWIND_LOC_STG) shared_segment_stg(segment, CRAFT_WIND_ANGLES);
    segment.drone_option = true;
    segment.setup = ::prewind_setup;

    shared_plane_option(segment); // Plane Shot, Plane Part and Plane Spawn rows.
    return segment;
}

// The Round setting, PREWIND_ROUND_FIRST or PREWIND_ROUND_LAST.
prewind_round()
{
    round = get_cfg_int("wind_round");
    if(round < PREWIND_ROUND_FIRST || round > PREWIND_ROUND_LAST) round = PREWIND_ROUND_LAST;
    return round;
}

prewind_setup()
{
    self shared_staff_setup_start();
    self shared_portals_begin(WIND, level.segment.use_exit, false);
    self shared_complete_staff(ICE, shared_ice_souls());
    self shared_get_staff_pieces(WIND);
    self shared_portals_wait();
}

/*##############################################################################
                              Menu
##############################################################################*/
prewind_build_menu(root)
{
    location = get_cfg_int("wind_spawn");
    settings = self shared_add_mode_settings(root, prewind_locations());
        create_option(settings, "Round: ^3" + prewind_round(), ::cfg_increment_int, "wind_round", array(PREWIND_ROUND_FIRST, PREWIND_ROUND_LAST));
        shared_add_round_kills_option(settings, "wind_round", "wind_kills");
    self shared_add_loadout_rows(root);
    shared_add_ice_souls_row("loadout");
    // No Trio skip: Craft, STG and Exit always use the round 12 trio. From a round 11
    // start past cycle 10's start, cycle 10 walked as a single and the trio is still ahead (shared_robot_schedule).
    // Disc Turn is for the Craft start: Exit keeps the normal scramble, STG
    // leaves the dials as scrambled.
    self shared_build_segment_menus(location == PREWIND_LOC_CRAFT, location != PREWIND_LOC_STG);
}

prewind_default_cfg()
{
    settings_ar = [];

    settings_ar["wind_spawn"] = prewind_locations().default_value; // Start Location (PREWIND_LOC_*).
    settings_ar["dt_start"] = 1;
    settings_ar["stg_start"] = STG_NO; // STG acquired: STG_NO, STG_YES or STG_PAPPED.
    settings_ar["wind_round"] = PREWIND_ROUND_LAST; // Round: 11 or 12
    settings_ar["wind_kills"] = 0;     // Zombies Killed in the start round
    settings_ar = shared_boomhilda_defaults(settings_ar);
    settings_ar["ice_souls"] = 0;  // "Ice prefills" (0 to ICE_SOULS_MAX).
    settings_ar["skip_first_disc"] = 0;
    settings_ar["last_disc"] = 0; // Craft start disc turn: 0 random, 1 = 0 turns, 2 = 1 turn...
    settings_ar = shared_plane_defaults(settings_ar, 1); // Plane shot, its part collected.
    settings_ar = shared_segment_defaults(settings_ar, true, FOOT_LEFT, 2);
    settings_ar["maxis_drone_crafted"] = 0; // crafted only from Pre-Fire on
    return settings_ar;
}

// Start Location for its Settings row and Practice Modes tag: cfg key, values, labels, default.
prewind_locations()
{
    return mode_location_info("wind_spawn", array(PREWIND_LOC_CRAFT, PREWIND_LOC_STG, PREWIND_LOC_EXIT), array("craft", "STG", "exit"), PREWIND_LOC_EXIT);
}
