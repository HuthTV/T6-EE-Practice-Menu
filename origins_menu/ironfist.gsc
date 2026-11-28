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
                              Iron Fist (EE step 6)
##############################################################################*/
// Easter egg step 6, Wield a Fist of Iron (user, 2026-11-28). Every step before it is done, as in Raise Hell
// (hundredkills.gsc): all four staffs upgraded and in their Crazy Place chargers, the hole opened and the mech fight
// won, the Maxis drone retrieved and back on its craft table off cooldown (user, 2026-11-28), the gramophone at the
// Wind portal or in hand (Gram Moved row). Not done: the upgraded Iron Fist,
// vanilla zm_tomb_ee_main_step_6 runs and waits for it. The player starts at the start of round 17 at the STG with the
// upgraded Fire staff in hand: the punch takes the element of the staff held when its tablet is picked up
// (spawn_punch_upgrade_tablet), the route's is Fire.

#define FIST_SCORE         100000
#define FIST_ROUND         17
// Templars I..III are behind by round 17 (as Raise Hell).
#define FIST_TEMPLARS_BEHIND  3
// Crazy Place Walls: Raise Hell's visit is still ahead.
#define FIST_WALLS_VISIT   10

ironfist_initialize()
{
    // Start time presets 29:00 to 33:00 every 5 seconds, 31:00 by default: a guess, before Raise Hell's 33:00.
    shared_start_time_add("release", "release", "release", "29:00", "33:00", 5, "31:00");
    puzzle_rng_install(PUZZLE_RNG_CHAMBER);
    level.puzzle_rng_visit_labels = puzzle_rng_route_visit_labels();
    mode_cfg_load("ironfist", ironfist_default_cfg());
    level.mode.no_slots = true;
    if(get_cfg_int("stg_start") == STG_NO) level.mode_cfg["stg_start"] = STG_YES;
    level.mode_cfg["trioskip"] = 0;
    shared_quote_lock_no_full();
    puzzle_rng_set_first_visit(FIST_WALLS_VISIT, false);
    shared_segment_install(ironfist_segment());
    templar_round = 999;
    if(get_cfg_int("fist_templar")) templar_round = FIST_ROUND;
    shared_schedules_init(templar_round);
    level.templar_schedule.count = FIST_TEMPLARS_BEHIND;
    shared_held_start_install();
}

ironfist_segment()
{
    segment = shared_segment();
    segment.required_items = shared_required_items(array(WIND));
    segment.split = SPLIT_FREEDOM;
    segment.round = FIST_ROUND; // a fresh round: round_zombies stays undefined
    segment.staffs = array(ICE, WIND, FIRE, LIGHTNING);
    segment.gems = array(ICE, FIRE, WIND, LIGHTNING);
    segment.spots = shared_start_spots(STG_START_ORIGIN, CRAFT_LIGHTNING_ANGLES, STG_START_ORIGIN, CRAFT_LIGHTNING_ANGLES);
    segment.use_exit = false;
    segment.solved_relays = shared_relay_keys();
    segment.drone_option = true;
    segment.score = FIST_SCORE;
    segment.drone_on_table = true;
    segment.setup = ::ironfist_setup;
    return segment;
}

ironfist_setup()
{
    self shared_staff_setup_start();
    // Gram Moved: the gramophone at the Wind portal (it opens while the staffs are completed), else in hand
    if(get_cfg_int("fist_gram")) self shared_portals_begin(WIND, false, false);
    else flag_set("segment_portals_open");
    self shared_complete_staff(ICE, 20);
    self shared_complete_staff(WIND, 20);
    self shared_complete_staff(FIRE, 20);
    self shared_complete_staff(LIGHTNING, 20);
    self shared_portals_wait();
    self shared_take_upgraded_staff(FIRE);
    self ironfist_complete_ee_steps();
}

// Steps 1 to 5, each finished while its vanilla stage is running (as Raise Hell's hundredkills_complete_ee_steps),
// then step 6 is left running.
ironfist_complete_ee_steps()
{
    shared_setup_trace("EE: waiting all staffs upgraded");
    flag_wait("ee_all_staffs_upgraded");
    ironfist_wait_stage("step_2");
    flag_set("ee_all_staffs_placed");
    ironfist_wait_stage("step_3");
    shared_open_ee_hole();
    ironfist_wait_stage("step_4");
    flag_set("ee_mech_zombie_fight_completed");
    flag_set("ee_quadrotor_disabled");
    ironfist_wait_stage("step_5");
    flag_clear("ee_quadrotor_disabled");
    flag_set("ee_maxis_drone_retrieved");
    level thread ironfist_remove_biplane();
    ironfist_wait_stage("step_6");
    shared_setup_trace("EE: step 6 running");
}

ironfist_wait_stage(stage)
{
    shared_setup_trace("EE: waiting " + stage);
    while(!isdefined(level._cur_stage_name) || level._cur_stage_name != stage) wait 0.05;
}

// Step 5 sends out its zombie blood biplane even with the drone already retrieved: gone by this point of a run.
ironfist_remove_biplane()
{
    for(i = 0; i < 100; i++)
    {
        biplane = getent("zombie_blood_biplane", "targetname");
        if(isdefined(biplane))
        {
            biplane delete();
            return;
        }
        wait 0.05;
    }
    shared_setup_trace("EE: zombie blood biplane not found");
}

/*##############################################################################
                              Menu
##############################################################################*/
ironfist_build_menu(root)
{
    settings = add_submenu(root, "mapsettings", level.mode.label + " Settings", level.mode.label);
        self shared_start_time_menu(settings);
        create_option(settings, "Round: ^3" + FIST_ROUND, ::ironfist_no_action);

    shared_add_stg_choice(settings, true);
    self shared_boomhilda_menu(settings);
    add_cfg_toggle(settings, "Gram Moved", "fist_gram");
    add_cfg_toggle(settings, "Templars", "fist_templar", "^3round 17", "^3none");
    shared_add_quote_lock_row(settings, true);
}

ironfist_no_action()
{
}

ironfist_default_cfg()
{
    settings_ar = [];

    settings_ar["stg_start"] = STG_PAPPED;
    settings_ar["fist_templar"] = 0; // Templars IV: 0 none, 1 on round 17
    settings_ar["fist_gram"] = 1;    // Gram Moved: 1 at the Wind portal, 0 in hand
    settings_ar = shared_boomhilda_defaults(settings_ar);
    settings_ar = shared_start_time_defaults(settings_ar);
    settings_ar = shared_part_defaults(settings_ar);
    settings_ar = shared_segment_item_defaults(settings_ar);
    settings_ar["headshot_reward"] = 0;

    settings_ar = shared_schedule_defaults(settings_ar);
    settings_ar = shared_relay_defaults(settings_ar, true);
    settings_ar = shared_robot_defaults(settings_ar, FOOT_RANDOM);
    settings_ar = puzzle_rng_defaults(settings_ar);
    return settings_ar;
}
