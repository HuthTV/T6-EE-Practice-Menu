// Quote Skip: Church. Maxis quote skip practice on the zone capture (church, Gen 6) clue.

#include maps\mp\_utility;
#include common_scripts\utility;
#include maps\mp\zombies\_zm_utility;

#include scripts\zm\utility_core\menu_base;
#include scripts\zm\utility_core\menu_utility;
#include scripts\zm\origins_menu\origins;
#include scripts\zm\origins_menu\segmentutil;
#include scripts\zm\origins_menu\storyvo;
#include scripts\zm\origins_menu\puzzlerng;
#include scripts\zm\origins_menu\staffutil;
#inline scripts\zm\origins_menu\oprac;

/*##############################################################################
                              Setup
##############################################################################*/
// A quiet start: Quote Skip: Plane / Panzer's state in round 9 (plane shot down) with nothing spawning and the round
// held, at Gen 6 with Gen 6 not captured. Vanilla zone_capture_clue sends sam_clue_zonecap every 5 s while a player
// is in the zone of the Gen 6 staff part, and capturing that zone ends the clue (staff_piece_capture_complete).
// Capture zombies are off, so a solo capture fills in about 12 s of standing in it. The first dig gives zombie blood
// (village dig spots are out at release), and the ice clue is closed first so a dig never starts it.

quoteskipchurch_initialize()
{
    replacefunc( maps\mp\zm_tomb_capture_zones::monitor_capture_zombies, ::quoteskipchurch_no_capture_zombies );
    shared_start_time_add("release", "release", "release", "8:00", "9:00", 5, "8:30");
    mode_cfg_load("quoteskipchurch", quoteskipchurch_default_cfg());
    shared_segment_install(quoteskipchurch_segment());
    shared_schedules_init(10);
    shared_held_start_install();
    level.segment.upgrade_mauser = false;
    level.shared_dig_zombie_blood = true;
    shared_quoteskip_sprint();
    level thread quoteskipchurch_release();
}

quoteskipchurch_segment()
{
    segment = shared_segment();
    segment.split = SPLIT_ICE;
    segment.round = 9;
    segment.round_zombies = 1; // Held: nothing spawns, so round 9 never ends (no Panzer, no plane round change)
    segment.gems = [];
    segment.tank_trips = 0;
    segment.kill_plane = true; // Shot down at setup: its clue cannot take story VO
    segment.box_rewards = false;
    segment.tablet = ::shared_tablet_carried_dirty;
    segment.generators = ::shared_quoteskip_generators; // Gens 1, 2, 3 and 5: Gen 6 stays to capture
    segment.perks = array("specialty_longersprint");
    segment.score = 3000;
    // Every door open (no excluded_doors)
    segment.use_exit = false;
    segment.setup = ::quoteskipchurch_setup;
    return segment;
}

quoteskipchurch_setup()
{
    spot = shared_gen_spot("generator_church");
    level.segment.spots = shared_start_spots(spot.origin, spot.angles, spot.origin, spot.angles);
    self shared_quoteskip_items();
    self maps\mp\zombies\_zm_craftables::player_get_craftable_piece("elemental_staff_air", "upper_staff");
    self maps\mp\zombies\_zm_craftables::player_get_craftable_piece("elemental_staff_air", "middle_staff");
    self maps\mp\zombies\_zm_craftables::player_get_craftable_piece("elemental_staff_air", "lower_staff");
    shared_story_pin("sam_clue_zonecap");
}

// At the release: spawning off with the round held, the ice clue closed (a dig sends its trigger), the village digs out
quoteskipchurch_release()
{
    level endon("end_game");
    while(!isdefined(level.segment) || !isdefined(level.flag) || !isdefined(level.flag[level.segment.story_release])) wait 0.05;
    flag_wait(level.segment.story_release);
    flag_clear("spawn_zombies");
    level.zombie_total = 1;
    foreach(zombie in getaiarray(level.zombie_team))
        zombie dodamage(zombie.health + 666, zombie.origin);
    // Ends vanilla's ice watch_one_shot_samantha_clue (its endon), nothing else waits for it
    level notify("elemental_staff_water_all_pieces_found");
    foreach(spot in level.a_dig_spots)
    {
        if(!isdefined(spot.str_zone) || isdefined(spot.m_dig) || !issubstr(spot.str_zone, "village")) continue;
        spot.dug = undefined;
        spot thread maps\mp\zm_tomb_dig::dig_spot_spawn();
        wait_network_frame();
    }
}

// OVERRIDE: maps\mp\zm_tomb_capture_zones::monitor_capture_zombies, spawns no capture zombies
quoteskipchurch_no_capture_zombies()
{
    self.capture_zombies = [];
}

/*##############################################################################
                              Menu
##############################################################################*/
quoteskipchurch_build_menu(root)
{
    settings = add_submenu(root, "mapsettings", "Settings", level.mode.label);
        add_cfg_toggle(settings, "Infinite Sprint", "qs_sprint");
        self shared_start_time_menu(settings);

    self shared_build_categories(root);
    self shared_build_segment_menus();
}

quoteskipchurch_default_cfg()
{
    settings_ar = shared_quoteskip_defaults();
    settings_ar["cycle_5"] = ROBOT_THOR; // The 8:44 single robot is never Odin
    settings_ar["oopa"] = 0; // No out-of-playable-area death
    return settings_ar;
}
