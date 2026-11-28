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
                              Quote Skip: Church
##############################################################################*/
// Maxis quote skip on the zone capture (church, Gen 6) clue (user, 2026-11-26, footage for ..\T6-Origins-Video): a
// quiet rig, Quote Skip: Plane/Panzer's state in round 9 (plane shot down) with nothing spawning and the round held, at Gen 6
// with Gen 6 not captured. Vanilla zone_capture_clue sends sam_clue_zonecap every 5 s while a player is in the zone of
// the Gen 6 staff part (zm_tomb_main_quest 764-778), and the capture of that zone ends the clue (staff_piece_capture_complete,
// 807). Capture zombies are off, so a solo capture fills in about 12 s from standing in it. The first dig gives
// zombie blood (village dig spots out at release), and the ice clue is closed first so a dig never starts it.

quoteskipchurch_initialize()
{
    replacefunc( maps\mp\zm_tomb_main_quest::zone_capture_clue, ::quoteskipchurch_zone_capture_clue );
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
    segment.round = 9; // user, 2026-11-26
    segment.round_zombies = 1; // held: nothing spawns, so round 9 never ends (no Panzer, no plane round change)
    segment.gems = [];
    segment.tank_trips = 0;
    segment.kill_plane = true; // shot down at setup: its clue cannot take story VO (user)
    segment.box_rewards = false;
    segment.tablet = ::shared_tablet_dirty;
    segment.generators = ::shared_quoteskip_generators; // Gens 1, 2, 3 and 5: Gen 6 stays to capture
    segment.perks = array("specialty_longersprint");
    segment.score = 3000;
    // every door open (user, 2026-11-26)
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

// OVERRIDE: maps\mp\zm_tomb_main_quest::zone_capture_clue, vanilla's loop, keeping its poll for the church clue panel
quoteskipchurch_zone_capture_clue( str_zone )
{
    level endon( "staff_piece_capture_complete" );

    while ( true )
    {
        shared_story_clue_poll("sam_clue_zonecap", 5000, true);
        wait 5.0;
        // Then every 1 s until a player is in the zone
        while ( !level.zones[str_zone].is_occupied )
        {
            shared_story_clue_poll("sam_clue_zonecap", 1000, false);
            wait 1.0;
        }

        a_players = getplayers();

        foreach ( e_player in a_players )
            level notify( "sam_clue_zonecap", e_player );
    }
}

// OVERRIDE: maps\mp\zm_tomb_capture_zones::monitor_capture_zombies, no capture zombies (a quiet rig, user)
quoteskipchurch_no_capture_zombies()
{
    self.capture_zombies = [];
}

/*##############################################################################
                              Menu
##############################################################################*/
quoteskipchurch_build_menu(root)
{
    settings = add_submenu(root, "mapsettings", level.mode.label + " Settings", level.mode.label);
        add_cfg_toggle(settings, "Infinite Sprint", "qs_sprint");
        self shared_start_time_menu(settings);

    self shared_build_categories(root);
    self shared_build_segment_menus();
}

quoteskipchurch_default_cfg()
{
    settings_ar = shared_quoteskip_defaults();
    settings_ar["cycle_5"] = ROBOT_THOR; // as Quote Skip: Plane/Panzer
    settings_ar["oopa"] = 0; // no out-of-playable-area death in this mode (user, 2026-11-26)
    return settings_ar;
}
