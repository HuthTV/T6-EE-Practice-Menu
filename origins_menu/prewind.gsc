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
                              Pre-Wind
##############################################################################*/
// Ice completed and placed with "Ice prefills" souls (0 by default). The player
// starts on round 12 (user, 2026-11-23, fresh round) carrying the Wind crystal, with Wind uncrafted, by Start
// Location (wind_spawn). Windstart was split in two on 2026-11-04 (user): the
// locations after the craft are Post-Wind.
//   Craft faces the Wind staff, Exit is in the Crazy Place at the Wind exit, STG is
//   STG_START_ORIGIN with the dials as scrambled. Craft and STG start the clock on
//   the craft, each with its own Start Time. Exit offers "Clock starts": on leaving
//   through the exit, or on the craft (the same Start Time as the Craft location).

// A Panzer due on the start round (Panzer 2 a 4 rounder, round 12) is already
// out and waiting here when the player comes out of the portal, as in a run
// (user, 2026-10-20).
#define WIND_PANZER_SPOT   (1664, 873, 126)

// Start Location (wind_spawn).
#define PREWIND_LOC_CRAFT  0
#define PREWIND_LOC_STG    1
#define PREWIND_LOC_EXIT   2

prewind_initialize()
{
    // Start Times, every 5 seconds: the Wind craft's. Exit, on leaving the Crazy
    // Place, has it too until its real time is known (user, 2026-11-05).
    shared_start_time_add("craft", "craft", "craft", WIND_CRAFT_MIN, WIND_CRAFT_MAX, 5, WIND_CRAFT_DEFAULT);
    shared_start_time_add("stg", "craft", "craft", WIND_CRAFT_MIN, WIND_CRAFT_MAX, 5, WIND_CRAFT_DEFAULT);
    shared_start_time_add("exit", "exit", "exit", WIND_CRAFT_MIN, WIND_CRAFT_MAX, 5, WIND_CRAFT_DEFAULT);
    level.start_time_choices = ::prewind_start_time_choices;
    puzzle_rng_install(PUZZLE_RNG_WIND);
    level.puzzle_rng_visit_labels = puzzle_rng_route_visit_labels();
    mode_cfg_load("prewind", prewind_default_cfg());
    // Crazy Place Walls: every location starts at visit 4, Wind puzzle (user,
    // 2026-11-02). Exit releases the player inside the
    // Crazy Place, a stay that counts as visit 3.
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
    segment.round = 12;
    segment.tank_trips = 1; // One setup trip (church to bunkers), parked at the bunker (user, 2026-11-02).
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

    shared_plane_option(segment); // Plane Shot, Plane Part and Plane Spawn (user, 2026-12-10)
    return segment;
}

prewind_setup()
{
    self shared_staff_setup_start();
    self shared_portals_begin(WIND, level.segment.use_exit, false);
    souls = get_cfg_int("ice_souls");
    if(souls > ICE_SOULS_MAX) souls = ICE_SOULS_MAX;
    self shared_complete_staff(ICE, souls);
    self shared_get_staff_pieces(WIND);
    self shared_portals_wait();
}

/*##############################################################################
                              Menu
##############################################################################*/
prewind_build_menu(root)
{
    location = get_cfg_int("wind_spawn");
    settings = add_submenu(root, "mapsettings", "Settings", level.mode.label);
        shared_add_location_choice(settings, prewind_locations());
        self shared_start_time_menu(settings);

    self shared_build_categories(root);
    shared_add_stg_choice("loadout");
    self shared_boomhilda_menu("loadout");
    self shared_add_item_rows("loadout");
    shared_add_ice_souls_row("puzzles");
    // No Trio skip: Craft, STG and Exit always use the round 12 trio.
    // Disc Turn is for the Craft start: Exit keeps the normal scramble, STG
    // leaves the dials as scrambled.
    self shared_build_segment_menus(location == PREWIND_LOC_CRAFT, location != PREWIND_LOC_STG);
}

prewind_default_cfg()
{
    settings_ar = [];

    settings_ar["wind_spawn"] = prewind_locations().default_value; // Start Location (PREWIND_LOC_*): Exit by default (user 2026-10-20).
    settings_ar["dt_start"] = 1;
    settings_ar["stg_start"] = STG_NO; // STG acquired: STG_NO, STG_YES or STG_PAPPED.
    settings_ar = shared_boomhilda_defaults(settings_ar);
    settings_ar["ice_souls"] = 0;  // "Ice prefills" (0 to ICE_SOULS_MAX).
    settings_ar["skip_first_disc"] = 0;
    settings_ar["last_disc"] = 0; // Craft start disc turn: 0 random, 1 = 0 turns, 2 = 1 turn...
    settings_ar = shared_start_time_defaults(settings_ar);
    settings_ar = shared_part_defaults(settings_ar);
    settings_ar = shared_segment_item_defaults(settings_ar);
    settings_ar = shared_plane_defaults(settings_ar, 1); // shot, its part collected
    settings_ar["headshot_reward"] = 0;

    settings_ar = shared_schedule_defaults(settings_ar);
    settings_ar = shared_relay_defaults(settings_ar, true);
    settings_ar = shared_robot_defaults(settings_ar, FOOT_LEFT);
    settings_ar = shared_disc_defaults(settings_ar, 2);
    settings_ar = puzzle_rng_defaults(settings_ar);
    return settings_ar;
}

// Start Location (its Settings row and its tag in Practice Modes): cfg key, values and labels in row order, default.
prewind_locations()
{
    return mode_location_info("wind_spawn", array(PREWIND_LOC_CRAFT, PREWIND_LOC_STG, PREWIND_LOC_EXIT), array("craft", "STG", "exit"), PREWIND_LOC_EXIT);
}
