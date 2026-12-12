// Post-Wind practice mode: Wind crafted and in hand, Crazy Place rings solved,
// the overground smoke puzzle ahead.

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
// Ice completed, each smoke blown into place or not by its setting. Start Location
// (wind_spawn): the mound, or the Wind tunnel in front of the open portal with the
// clock starting on the jump in. Wind is behind, so the next split is Fire.

// Mound start spot, outside the portal. The player waits frozen on the Wind Craft
// spot while the setup runs.
#define BULBS_MOUND_ORIGIN  (386, -912, 73)
#define BULBS_MOUND_ANGLES  (0, 180, 0)

// Start Location (wind_spawn).
#define POSTWIND_LOC_MOUND  0
#define POSTWIND_LOC_ENTER  1

postwind_initialize()
{
    // Start Times use the Wind craft range in 5 s steps. Mound starts at the
    // release, portal enter in the Wind portal's teleport.
    shared_start_time_add("bulbs_mound", "release", "spawn", WIND_CRAFT_MIN, WIND_CRAFT_MAX, 5, WIND_CRAFT_DEFAULT);
    shared_start_time_add("bulbs_enter", "portal", "portal", WIND_CRAFT_MIN, WIND_CRAFT_MAX, 5, WIND_CRAFT_DEFAULT);
    level.start_time_choices = ::postwind_start_time_choices;
    puzzle_rng_install(PUZZLE_RNG_WIND);
    level.puzzle_rng_visit_labels = puzzle_rng_route_visit_labels();
    mode_cfg_load("postwind", postwind_default_cfg());
    // Crazy Place Walls: every location starts at visit 4, the Wind puzzle.
    puzzle_rng_set_first_visit(4, false);
    shared_segment_install(postwind_segment());
    shared_held_start_install();
}

// level.start_time_choices: each location has its own time.
postwind_start_time_choices()
{
    if(get_cfg_int("wind_spawn") == POSTWIND_LOC_ENTER) return array("bulbs_enter");
    return array("bulbs_mound");
}

postwind_segment()
{
    segment = shared_segment();
    segment.required_items = shared_required_items(array(WIND));
    segment.split = SPLIT_FIRE;
    segment.round = get_cfg_int("bulbs_round");
    segment.round_zombies_keys = array("bulbs_round", "bulbs_zombies"); // Counted once the player is in.
    segment.tank_trips = 1; // One setup trip, parked at the bunkers.
    segment.staffs = array(ICE);
    segment.gems = array(ICE, FIRE, WIND);
    segment.spots = shared_start_spots(CRAFT_WIND_ORIGIN, CRAFT_WIND_ANGLES, EXIT_WIND_ORIGIN, EXIT_WIND_ANGLES);
    segment.use_exit = false;
    // Scramble II is the Ice orb's, and postwind_align_discs overrides it.
    segment.first_scramble = 3;
    segment.drone_option = true;
    segment.setup = ::postwind_setup;
    segment.place_player = ::postwind_place_player;
    shared_plane_option(segment); // Plane Shot, Plane Part and Plane Spawn rows.
    return segment;
}

postwind_setup()
{
    self shared_staff_setup_start();
    self shared_portals_begin(WIND, level.segment.use_exit, false); // Opens while the rest of the setup runs.
    souls = get_cfg_int("ice_souls");
    if(souls > ICE_SOULS_MAX) souls = ICE_SOULS_MAX;
    self shared_complete_staff(ICE, souls);

    // The Wind staff, crafted and taken the way shared_complete_staff does it.
    self shared_get_staff_pieces(WIND);
    staff = shared_staff_names(WIND);
    self shared_craft_staff(staff.craftable);
    self shared_take_staff(staff.craftable, staff.weapname);

    self postwind_solve_rings();
    self postwind_solve_smokes();
    self postwind_align_discs();
    self shared_portals_wait();
    // Portal enter: in front of the Wind portal, facing it (found once it is open).
    if(get_cfg_int("wind_spawn") == POSTWIND_LOC_ENTER)
    {
        spots = shared_tunnel_portal_spots(WIND);
        if(isdefined(spots)) level.segment.spots = spots;
    }
}

// Turns the crypt discs to the Wind gem, as they stand when the Wind orb is ready
// to go up. Lights are refreshed at the release (shared_refresh_disc_lights).
postwind_align_discs()
{
    flag_waitopen("disc_rotation_active");
    position = maps\mp\zm_tomb_quest_crypt::chamber_disc_get_gem_position("crypt_gem_air");
    discs = getentarray("crypt_puzzle_disc", "script_noteworthy");
    foreach(disc in discs)
        if(!isdefined(disc.targetname) || disc.targetname != "crypt_puzzle_disc_main") disc.position = position;
    shared_set_discs_silent(discs);
    level notify("crypt_disc_rotation");
}

// Sets each Crazy Place ceiling ring one turn short of solved and turns it with
// the vanilla rotate, which also checks for completion.
postwind_solve_rings()
{
    while(!isDefined(level.a_ceiling_rings)) wait 0.05;
    foreach(ring in level.a_ceiling_rings)
    {
        ring.position = (ring.script_int + 3) % 4;
        ring thread maps\mp\zm_tomb_quest_air::ceiling_ring_rotate();
    }
    flag_wait("air_puzzle_1_complete");
}

// Blows each smoke set as completed to its destination through the vanilla damage
// handler. Settings 1, 2 and 3 are structs 1, 2 and 0.
postwind_solve_smokes()
{
    destination = getstruct("puzzle_smoke_dest", "targetname");
    smokes = getstructarray("puzzle_smoke_origin", "targetname");
    order = array(1, 2, 0);
    for(setting = 1; setting <= 3; setting++)
    {
        if(!get_cfg_int("bulbs_smoke_" + setting)) continue;
        smoke = smokes[order[setting - 1]];
        while(!isDefined(smoke.e_fx) || !isDefined(smoke.solved)) wait 0.05;
        direction = vectornormalize(destination.origin - smoke.origin);
        smoke.detector_brush notify("damage", 1, self, direction, smoke.origin, "MOD_PROJECTILE", "", "", "", "staff_air_zm");
        wait 0.1;
    }
}

// Called by the held start when the setup is done, before the player is released.
postwind_place_player()
{
    switch(get_cfg_int("wind_spawn"))
    {
        case POSTWIND_LOC_ENTER:
            // Outside the portal, not through it: the clock starts when the player jumps in.
            self shared_teleport_to_start(level.segment.spots, false);
            break;
        default:
            self setorigin(BULBS_MOUND_ORIGIN);
            self setplayerangles(BULBS_MOUND_ANGLES);
            break;
    }
}

/*##############################################################################
                              Menu
##############################################################################*/
postwind_build_menu(root)
{
    settings = add_submenu(root, "mapsettings", "Settings", level.mode.label);
        shared_add_location_choice(settings, postwind_locations());
        self shared_start_time_menu(settings);
        create_option(settings, "Round: ^3" + get_cfg_int("bulbs_round"), ::cfg_increment_int, "bulbs_round", array(11, 12));
        shared_add_round_zombies_option(settings, "bulbs_round", "bulbs_zombies");

    self shared_build_categories(root);
    shared_add_stg_choice("loadout");
    self shared_boomhilda_menu("loadout");
    self shared_add_item_rows("loadout");
    shared_add_ice_souls_row("puzzles");

    // Setup solves the rings, so Wind Rings holds only the smokes here.
    level.puzzle_rng_solved["wind"] = true;
    wind = add_submenu("puzzles", "wind_rings", "Wind Rings");
        add_cfg_toggle(wind, "Smoke 1", "bulbs_smoke_1", "^2completed", "^3incomplete");
        add_cfg_toggle(wind, "Smoke 2", "bulbs_smoke_2", "^2completed", "^3incomplete");
        add_cfg_toggle(wind, "Smoke 3", "bulbs_smoke_3", "^2completed", "^3incomplete");

    add_cfg_toggle("special_ai", "Trio Skip", "trioskip");
    self shared_build_segment_menus(false, true);
}

postwind_default_cfg()
{
    settings_ar = [];

    settings_ar["wind_spawn"] = postwind_locations().default_value; // Start Location (POSTWIND_LOC_*).
    settings_ar["stg_start"] = STG_NO; // STG acquired: STG_NO, STG_YES or STG_PAPPED.
    settings_ar = shared_boomhilda_defaults(settings_ar);
    settings_ar["ice_souls"] = 0;  // "Ice prefills" (0 to ICE_SOULS_MAX).
    settings_ar["skip_first_disc"] = 0;
    settings_ar["bulbs_round"] = 12;
    settings_ar["bulbs_zombies"] = 20; // Zombies left in the round.
    settings_ar["bulbs_smoke_1"] = 1; // 1: smoke blown into place.
    settings_ar["bulbs_smoke_2"] = 0;
    settings_ar["bulbs_smoke_3"] = 0;
    settings_ar["trioskip"] = 0; // 1: non-standard "No trios" robot timing.
    settings_ar = shared_start_time_defaults(settings_ar);
    settings_ar = shared_part_defaults(settings_ar);
    settings_ar = shared_segment_item_defaults(settings_ar);
    settings_ar = shared_plane_defaults(settings_ar, 1); // Plane shot, its part collected.
    settings_ar["headshot_reward"] = 0;

    settings_ar = shared_schedule_defaults(settings_ar);
    settings_ar = shared_relay_defaults(settings_ar, true);
    settings_ar = shared_robot_defaults(settings_ar, FOOT_LEFT);
    settings_ar = shared_disc_defaults(settings_ar, 3);
    settings_ar = puzzle_rng_defaults(settings_ar);
    return settings_ar;
}

// Start Location for its Settings row and Practice Modes tag: cfg key, values, labels, default.
postwind_locations()
{
    return mode_location_info("wind_spawn", array(POSTWIND_LOC_MOUND, POSTWIND_LOC_ENTER), array("mound bulbs", "portal enter"), POSTWIND_LOC_MOUND);
}
