#include maps\mp\_utility;
#include common_scripts\utility;
#include maps\mp\zombies\_zm_utility;

#include scripts\zm\utility_core\menu_base;
#include scripts\zm\utility_core\menu_utility;
#include scripts\zm\origins_menu\origins;
#include scripts\zm\origins_menu\segmentutil;
#include scripts\zm\origins_menu\staffutil;
#include scripts\zm\origins_menu\puzzlerng;
#inline scripts\zm\origins_menu\oprac;

/*##############################################################################
                              Quote Skip: Ice
##############################################################################*/
// Maxis quote skip on the dig (ice) clue (user, 2026-11-26, footage for ..\T6-Origins-Video first): Pre-Ice's state
// (round 10 with 1 zombie alive, the Ice route's doors, perks and parts) with a held start at the Ice tunnel, facing
// out, and the bunker (spawn) and village (church) ice parts collected (user, vanilla staff_ice_dig_pieces: [0] lower
// in the bunker, [1] middle in No Man's Land, [2] upper in the village). The NML part stays in its digs: vanilla's dig part check
// (dig_spot_get_staff_piece, which also sends sam_clue_dig) runs on every dig, snow is forced (no part turns up
// without it, Snow row), and every NML and village dig spot is out at release. The first dig gives zombie blood (Blood
// Dig row: the second). Any dig starts the clue's 10 s timer, the last ice part pickup ends it.

#define QSICE_SPOT_FALLBACK  (-46.571, 172.697, -751.875) // Pre-Ice's floor spot, if the tunnel landing is not found

quoteskipice_initialize()
{
    shared_start_time_add("release", "release", "release", ICE_CRAFT_MIN, ICE_CRAFT_MAX, 5, ICE_CRAFT_DEFAULT);
    puzzle_rng_install(PUZZLE_RNG_ICE);
    level.puzzle_rng_visit_labels = puzzle_rng_route_visit_labels();
    mode_cfg_load("quoteskipice", quoteskipice_default_cfg());
    puzzle_rng_set_first_visit(2, false);
    shared_segment_install(quoteskipice_segment());
    shared_held_start_install();
    shared_quoteskip_sprint();
    level.shared_dig_staff_pieces = true;
    level.shared_dig_zombie_blood = true;
    level.shared_dig_blood_on = get_cfg_int("qs_blood_dig") + 1;
    level thread quoteskipice_release();
}

quoteskipice_segment()
{
    segment = shared_segment();
    segment.split = SPLIT_ICE;
    segment.round = 10;
    segment.round_zombies = 1;
    segment.gems = array(ICE);
    shared_ice_route(segment);
    segment.leave_gramophone = !get_cfg_int("early_gram");
    segment.tank_trips = 0; // the tank stays where the game starts it (user, 2026-11-26)
    segment.tablet = ::shared_tablet_in_birdbath; // charged, clean in the church birdbath: pick it up (user)
    segment.ice_parts = array("lower_staff", "upper_staff"); // bunker (spawn) and village (church): NML stays in the digs (user)
    segment.use_exit = false;
    segment.setup = ::quoteskipice_setup;
    return segment;
}

quoteskipice_setup()
{
    self shared_get_parts();
    spots = shared_tunnel_portal_spots(ICE);
    if(isdefined(spots))
    {
        // Leaving the tunnel: the landing spot, facing the tunnel mouth (portal yaw 127 + 133 = 260, picked from
        // screenshots at 187 to 277, live 2026-11-26)
        yaw = spots.craft_angles[1] + 133;
        level.segment.spots = shared_start_spots(spots.craft_origin, (0, yaw, 0), spots.craft_origin, (0, yaw, 0));
    }
    else
        level.segment.spots = shared_start_spots(QSICE_SPOT_FALLBACK, (0, 99, 0), QSICE_SPOT_FALLBACK, (0, 99, 0));
    if(get_cfg_int("qs_hud")) self thread shared_story_vo_hud();
}

// At the release: snow (each round, when the Snow row forces it) and every NML and village dig spot out
quoteskipice_release()
{
    level endon("end_game");
    while(!isdefined(level.segment) || !isdefined(level.flag) || !isdefined(level.flag[level.segment.story_release])) wait 0.05;
    flag_wait(level.segment.story_release);
    // The NML part's misses have built up in a run: more than 3 makes the next NML dig give it for sure (vanilla
    // dig_spot_get_staff_piece, user 2026-11-26: first NML dig in the rig gave a weapon)
    foreach(piece in level.ice_staff_pieces)
        if(isdefined(piece.zone_substr) && piece.zone_substr == "nml") piece.num_misses = 4;
    foreach(spot in level.a_dig_spots)
    {
        if(!isdefined(spot.str_zone) || isdefined(spot.m_dig)) continue;
        if(!issubstr(spot.str_zone, "village") && !issubstr(spot.str_zone, "nml")) continue;
        spot.dug = undefined;
        spot thread maps\mp\zm_tomb_dig::dig_spot_spawn();
        wait_network_frame();
    }
    if(!get_cfg_int("qs_snow")) return;
    while(true)
    {
        quoteskipice_snow();
        level waittill("end_of_round");
        wait 2.5; // after vanilla weather_manager rolled the next round's weather
    }
}

// As vanilla's force_weather_snow devgui command (zm_tomb_dig)
quoteskipice_snow()
{
    level.weather_snow = 5;
    level.weather_rain = 0;
    level.weather_vision = 2;
    level setclientfield("rain_level", level.weather_rain);
    level setclientfield("snow_level", level.weather_snow);
    foreach(player in getplayers())
        player setclientfieldtoplayer("player_weather_visionset", level.weather_vision);
}

/*##############################################################################
                              Menu
##############################################################################*/
quoteskipice_build_menu(root)
{
    settings = add_submenu(root, "mapsettings", level.mode.label + " Settings", level.mode.label);
        add_cfg_choice(settings, "Blood Dig", "qs_blood_dig", array("first", "second"));
        add_cfg_toggle(settings, "Snow", "qs_snow", "^2forced", "^3native");
        add_cfg_toggle(settings, "Story VO HUD", "qs_hud");
        add_cfg_toggle(settings, "Infinite Sprint", "qs_sprint");
        self shared_start_time_menu(settings);
        add_cfg_toggle(settings, "R2L Route", "r2l");
        if(get_cfg_int("r2l")) add_cfg_choice(settings, "Cycle 1 Foot", "trench_path", array("random", "Gen 2", "Gen 3"));
        add_cfg_toggle(settings, "Gram", "early_gram", "^2in hand", "^3placed");

    self shared_build_categories(root);
    self shared_add_item_rows("loadout");
    self shared_build_segment_menus(true, true);
}

quoteskipice_default_cfg()
{
    settings_ar = [];
    settings_ar["qs_blood_dig"] = 0; // 0 first dig, 1 second
    settings_ar["qs_snow"] = 1;
    settings_ar["qs_hud"] = 1;
    settings_ar["qs_sprint"] = 1;
    settings_ar["dt_start"] = 0;
    settings_ar["trench_path"] = 0;
    settings_ar["kill_plane"] = 1;
    settings_ar["plane_part"] = 1;
    settings_ar["r2l"] = 1;
    settings_ar = shared_start_time_defaults(settings_ar);
    settings_ar["last_disc"] = 0;
    settings_ar["skip_first_disc"] = 0;
    settings_ar = shared_part_defaults(settings_ar);
    settings_ar = shared_segment_item_defaults(settings_ar);
    settings_ar["quote_lock"] = undefined; // the lock is what this mode practises (shared_quote_lock_option)
    settings_ar["headshot_reward"] = 0;
    settings_ar["early_gram"] = 1;

    settings_ar = shared_schedule_defaults(settings_ar);
    settings_ar = shared_relay_defaults(settings_ar, false);
    settings_ar = shared_robot_defaults(settings_ar, FOOT_LEFT);
    settings_ar = shared_disc_defaults(settings_ar, 1);
    settings_ar = puzzle_rng_defaults(settings_ar);
    return settings_ar;
}
