// Post-Lightning practice mode: every staff crafted, Lightning in hand, the piano
// and the last Crazy Place exit ahead.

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
                              Segment setup
##############################################################################*/
// Ice and Wind filled with souls, Fire with none, the gramophone at the Lightning
// portal, every Lightning relay solved. Start Location (lightning_spawn): piano,
// in the Lightning tunnel with the chosen zombies left in round 14, about to go
// through the portal for the piano, or exit, the piano solved and round 15
// starting, in the Crazy Place in front of the open exit (Exit Portal row), the
// clock starting on the hop out.

// Start Location (lightning_spawn).
#define POSTLIGHTNING_LOC_PIANO  0
#define POSTLIGHTNING_LOC_EXIT   1

postlightning_initialize()
{
    // Start Times use the Lightning craft range in 5 s steps. Piano starts in the
    // Lightning portal's teleport, exit on leaving the Crazy Place.
    shared_start_time_add("piano", "portal", "portal", LIGHTNING_CRAFT_MIN, LIGHTNING_CRAFT_MAX, 5, LIGHTNING_CRAFT_DEFAULT);
    shared_start_time_add("exit", "exit", "exit", LIGHTNING_CRAFT_MIN, LIGHTNING_CRAFT_MAX, 5, LIGHTNING_CRAFT_DEFAULT);
    level.start_time_choices = ::postlightning_start_time_choices;
    puzzle_rng_install(PUZZLE_RNG_CHAMBER);
    level.puzzle_rng_visit_labels = puzzle_rng_route_visit_labels();
    mode_cfg_load("postlightning", postlightning_default_cfg());
    // Crazy Place Walls: visits 1 to 7 (up to the Fire place) are behind, Piano is
    // next. Exit is released inside visit 8 (Piano) and starts at 9.
    if(postlightning_is_exit_start()) puzzle_rng_set_first_visit(9, true);
    else puzzle_rng_set_first_visit(8, false);
    shared_segment_install(postlightning_segment());
    shared_held_start_install();
}

// True when the Start Location is Exit.
postlightning_is_exit_start()
{
    return get_cfg_int("lightning_spawn") == POSTLIGHTNING_LOC_EXIT;
}

// level.start_time_choices: each location has its own time.
postlightning_start_time_choices()
{
    if(postlightning_is_exit_start()) return array("exit");
    return array("piano");
}

// Element of the exit the Exit start leaves by: lightning_exit 0 Lightning, 1 Wind.
postlightning_exit_element()
{
    if(get_cfg_int("lightning_exit") == 1) return WIND;
    return LIGHTNING;
}

postlightning_segment()
{
    segment = shared_segment();
    segment.required_items = shared_required_items(array(LIGHTNING));
    // Every staff is crafted, so no staff split starts the run clock (the portal or
    // exit does) and the only split row is Freedom.
    segment.split = SPLIT_FREEDOM;
    segment.round = 14;
    zombies = get_cfg_int("lightning_zombies"); // 0: the full round
    if(zombies > 0) segment.round_zombies = zombies;
    // Exit: round 14 just over, released into a full round 15.
    if(postlightning_is_exit_start())
    {
        segment.round = 15;
        segment.round_zombies = undefined;
    }
    segment.staffs = array(ICE, WIND, FIRE);
    segment.gems = array(ICE, FIRE, WIND, LIGHTNING);
    // Replaced at the end of the setup: only a missing portal spot leaves this one.
    segment.spots = shared_start_spots(CRAFT_LIGHTNING_ORIGIN, CRAFT_LIGHTNING_ANGLES, CRAFT_LIGHTNING_ORIGIN, CRAFT_LIGHTNING_ANGLES);
    segment.use_exit = postlightning_is_exit_start();
    // Every Lightning relay is solved by this point of the route.
    segment.solved_relays = shared_relay_keys();
    segment.first_scramble = 4;
    segment.disc_shortcut_gem = "crypt_gem_elec";
    segment.drone_option = true;
    segment.setup = ::postlightning_setup;
    return segment;
}

postlightning_setup()
{
    self shared_staff_setup_start();
    exit = postlightning_is_exit_start();
    // The gramophone at the Lightning portal, Exit with the chosen exit open too.
    self shared_portals_begin(LIGHTNING, exit, false, postlightning_exit_element());
    self shared_complete_staff(ICE, 20);
    self shared_complete_staff(WIND, 20);
    self shared_complete_staff(FIRE, 0);
    self shared_craft_and_take_staff(LIGHTNING);
    if(exit)
    {
        shared_setup_trace("lightning: piano");
        shared_piano_solve();
    }
    self shared_portals_wait();
    if(exit)
    {
        level.segment.spots = shared_chamber_exit_spots(postlightning_exit_element());
        return;
    }
    spots = shared_tunnel_portal_spots(LIGHTNING);
    if(isdefined(spots)) level.segment.spots = spots;
}

/*##############################################################################
                              Menu
##############################################################################*/
postlightning_build_menu(root)
{
    settings = add_submenu(root, "mapsettings", "Settings", level.mode.label);
        shared_add_location_choice(settings, postlightning_locations());
        self shared_start_time_menu(settings);
        if(postlightning_is_exit_start())
            add_cfg_choice(settings, "Exit Portal", "lightning_exit", array("Lightning", "Wind"));
        else
            create_option(settings, "Zombies Left: ^3" + shared_zombies_left_text("lightning_zombies"), ::cfg_increment_int, "lightning_zombies", array(0, 24));

    self shared_build_categories(root);
    shared_add_stg_choice("loadout");
    self shared_boomhilda_menu("loadout");
    self shared_add_item_rows("loadout");
    add_cfg_toggle("special_ai", "Trio Skip", "trioskip");
    self shared_build_segment_menus(false, true);
}

postlightning_default_cfg()
{
    settings_ar = [];

    settings_ar["lightning_spawn"] = postlightning_locations().default_value; // Start Location (POSTLIGHTNING_LOC_*).
    settings_ar["lightning_exit"] = 0; // Exit start's exit: 0 Lightning, 1 Wind.
    settings_ar["stg_start"] = STG_NO; // STG acquired: STG_NO, STG_YES or STG_PAPPED.
    settings_ar = shared_boomhilda_defaults(settings_ar);
    settings_ar["lightning_zombies"] = 0; // Zombies left in round 14, 0 the full round.
    settings_ar["skip_first_disc"] = 0;
    settings_ar["trioskip"] = 0; // 1: non-standard "No trios" robot timing.
    settings_ar = shared_start_time_defaults(settings_ar);
    settings_ar = shared_part_defaults(settings_ar);
    settings_ar = shared_segment_item_defaults(settings_ar);
    settings_ar["headshot_reward"] = 0;

    settings_ar = shared_schedule_defaults(settings_ar);
    settings_ar = shared_relay_defaults(settings_ar, true);
    settings_ar = shared_robot_defaults(settings_ar, FOOT_LEFT);
    settings_ar = shared_disc_defaults(settings_ar, 4);
    settings_ar = puzzle_rng_defaults(settings_ar);
    return settings_ar;
}

// Start Location for its Settings row and Practice Modes tag: cfg key, values, labels, default.
postlightning_locations()
{
    return mode_location_info("lightning_spawn", array(POSTLIGHTNING_LOC_PIANO, POSTLIGHTNING_LOC_EXIT), array("piano", "exit"), POSTLIGHTNING_LOC_PIANO);
}
