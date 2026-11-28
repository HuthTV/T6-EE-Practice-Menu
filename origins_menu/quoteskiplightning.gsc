#include maps\mp\_utility;
#include common_scripts\utility;
#include maps\mp\zombies\_zm_utility;

#include scripts\zm\utility_core\menu_base;
#include scripts\zm\utility_core\menu_utility;
#include scripts\zm\origins_menu\origins;
#include scripts\zm\origins_menu\segmentutil;
#include scripts\zm\origins_menu\storyvo;
#include scripts\zm\origins_menu\staffutil;
#include scripts\zm\origins_menu\puzzlerng;
#inline scripts\zm\origins_menu\oprac;

/*##############################################################################
                              Quote Skip: Lightning
##############################################################################*/
// Maxis quote skip on the tank (lightning) clue (user, 2026-11-26, footage for ..\T6-Origins-Video first): a copy of
// Post-Fire's torches start (round 12 with 1 zombie left, Fire crafted, in the Crazy Place at the open Ice exit, the
// R2L lightning part collected, the mound and church parts still out). Vanilla zm_tomb_tank tank_drop_powerups: every
// 2 s while the tank moves within 500 units (2D) of one of its three powerup drop nodes with a rider zombies may target
// (get_players_on_tank(1): zombie blood sets ignoreme, so a rider in zombie blood never counts), it sends
// sam_clue_tank. The clue checks 10 s later for zombie blood, and the last lightning part pickup ends it. Panzer row:
// native, or spawned at Gen 5 while the setup runs (as Pre-Wind's exit start does on its Panzer round), so it comes to
// meet you near the tank. The first zombie killed after release drops zombie blood. The pinned clue panel shows the tank's trigger state.
// Post-Fire's own setup is copied, not called (a mode never calls another's setup).

#define QSLIGHTNING_PANZER_NATIVE   0
#define QSLIGHTNING_PANZER_GEN5     1
#define QSLIGHTNING_PANZER_SPOT     (-2501, -368, 195) // Panzer start's Gen 5 spot

quoteskiplightning_initialize()
{
    shared_start_time_add("torches", "exit", "exit", FIRE_CRAFT_MIN, FIRE_CRAFT_MAX, 5, FIRE_CRAFT_DEFAULT);
    puzzle_rng_install(PUZZLE_RNG_FIRE);
    level.puzzle_rng_visit_labels = puzzle_rng_route_visit_labels();
    mode_cfg_load("quoteskiplightning", quoteskiplightning_default_cfg());
    // As Post-Fire's torches start: released inside visit 6 (Fire kills), walls start at 7
    puzzle_rng_set_first_visit(7, true);
    shared_segment_install(quoteskiplightning_segment());
    shared_held_start_install();
    shared_quoteskip_sprint();
    level thread quoteskiplightning_first_kill_blood();
}

quoteskiplightning_segment()
{
    segment = shared_segment();
    segment.required_items = shared_required_items(array(LIGHTNING));
    segment.split = SPLIT_LIGHTNING;
    segment.round = 12;
    segment.round_zombies = 1;
    segment.tank_trips = 1;
    segment.staffs = array(ICE, WIND);
    segment.gems = array(ICE, FIRE, WIND);
    segment.spots = shared_start_spots(CRAFT_FIRE_ORIGIN, CRAFT_FIRE_ANGLES, CRAFT_FIRE_ORIGIN, CRAFT_FIRE_ANGLES);
    segment.use_exit = false;
    segment.solved_relays = array("relay_air");
    segment.first_scramble = 3;
    segment.disc_shortcut_gem = "crypt_gem_fire";
    segment.drone_option = true;
    if(get_cfg_int("qs_panzer") == QSLIGHTNING_PANZER_GEN5)
    {
        // shared_panzer_flow spawns it during the held setup, whatever wave is due (panzer_spot_force)
        segment.panzer_spot = QSLIGHTNING_PANZER_SPOT;
        segment.panzer_spot_force = true;
    }
    segment.setup = ::quoteskiplightning_setup;
    return segment;
}

quoteskiplightning_setup()
{
    self shared_staff_setup_start();
    self shared_portals_begin(LIGHTNING, true, false, ICE);
    souls = get_cfg_int("ice_souls");
    if(souls > ICE_SOULS_MAX) souls = ICE_SOULS_MAX;
    self shared_complete_staff(ICE, souls);
    self shared_complete_staff(WIND, 0);
    self shared_craft_and_take_staff(FIRE);
    shared_setup_trace("fire: sacrifices");
    shared_fire_sacrifices();
    self shared_portals_wait();
    level.segment.spots = shared_chamber_exit_spots(ICE);
    shared_story_pin("sam_clue_tank");
}

/*##############################################################################
                              Blood
##############################################################################*/
// The first zombie a player kills after release drops zombie blood where it dies (user, 2026-11-26). The tank only
// triggers with a rider out of zombie blood and the check 10 s later needs it, so: leave the blood lying, ride to
// trigger, then pick it up before the check.
quoteskiplightning_first_kill_blood()
{
    level endon("end_game");
    while(!isdefined(level.flag) || !isdefined(level.flag[level.segment.story_release])) wait 0.05;
    flag_wait(level.segment.story_release);
    level thread shared_kill_watch();
    level thread shared_blood_on_kill(1);
}

/*##############################################################################
                              Menu
##############################################################################*/
quoteskiplightning_build_menu(root)
{
    settings = add_submenu(root, "mapsettings", level.mode.label + " Settings", level.mode.label);
        add_cfg_choice(settings, "Panzer", "qs_panzer", array("native", "spawned at Gen 5"));
        add_cfg_toggle(settings, "Infinite Sprint", "qs_sprint");
        self shared_start_time_menu(settings);

    self shared_build_categories(root);
    shared_add_stg_choice("loadout");
    self shared_boomhilda_menu("loadout");
    self shared_add_item_rows("loadout");
    shared_add_ice_souls_row("puzzles");
    add_cfg_toggle("special_ai", "Trio Skip", "trioskip");
    self shared_build_segment_menus(false, true);
}

quoteskiplightning_default_cfg()
{
    settings_ar = [];
    settings_ar["qs_panzer"] = QSLIGHTNING_PANZER_GEN5;
    settings_ar["qs_sprint"] = 1;
    settings_ar["stg_start"] = STG_NO;
    settings_ar = shared_boomhilda_defaults(settings_ar);
    settings_ar["ice_souls"] = 0;
    settings_ar["skip_first_disc"] = 0;
    settings_ar["trioskip"] = 0;
    settings_ar = shared_start_time_defaults(settings_ar);
    settings_ar = shared_part_defaults(settings_ar);
    settings_ar = shared_segment_item_defaults(settings_ar);
    settings_ar["quote_lock"] = undefined; // the lock is what this mode practises (shared_quote_lock_option)
    settings_ar["headshot_reward"] = 0;

    settings_ar = shared_schedule_defaults(settings_ar);
    settings_ar = shared_relay_defaults(settings_ar, true);
    settings_ar = shared_robot_defaults(settings_ar, FOOT_LEFT);
    settings_ar = shared_disc_defaults(settings_ar, 3);
    settings_ar = puzzle_rng_defaults(settings_ar);
    return settings_ar;
}
