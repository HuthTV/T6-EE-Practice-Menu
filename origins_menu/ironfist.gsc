// Iron Fist mode: Easter egg step 6 (Wield a Fist of Iron) with every earlier step done, from the STG or from Gen 5
// at the end of the mech fight.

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
// Done at the start: all four staffs upgraded and in their Crazy Place chargers, the hole opened and the mech fight
// won, the Maxis drone retrieved and back on its craft table off cooldown, the gramophone at the Wind portal or in hand
// (Gram Moved row). Not done: the upgraded Iron Fist, vanilla zm_tomb_ee_main_step_6 runs and waits for it.
// Start Location (fist_spawn):
//   STG: round 17 starts with the upgraded Fire staff in hand. The punch takes the element of the staff held when its
//   tablet is picked up (spawn_punch_upgrade_tablet), the route's is Fire.
//   Gen 5: round 16 ends at Gen 5 with step 4 down to the last of its eight Panzers, alive near the player. It dies
//   2 s after the release (the eighth kill: its nuke and the fight done). Half a zombie blood is left, so step 5's
//   zombie blood plane is seen spawning in. The Maxis drone is down the hole (ee_quadrotor_disabled), not on its table.

// Start Location (fist_spawn).
#define FIST_LOC_STG   0
#define FIST_LOC_GEN5  1
#define FIST_GEN5_ROUND        16
#define FIST_GEN5_PANZER_DIST  350   // the last Panzer lands this far in front of the player
#define FIST_GEN5_PANZER_DIES  2     // seconds after the release
#define FIST_GEN5_BLOOD        15    // zombie blood seconds left at the release (half of vanilla's 30)

#define FIST_SCORE         100000
#define FIST_ROUND         17
#define FIST_TEMPLARS_BEHIND  3      // Templars I to III are behind by round 17
#define FIST_WALLS_VISIT   10        // first Crazy Place Walls visit ahead (Raise Hell's)

ironfist_initialize()
{
    // Start Time presets 29:00 to 33:00 every 5 seconds, 31:00 by default.
    shared_start_time_add("release", "release", "release", "29:00", "33:00", 5, "31:00");
    // Gen 5: round 16's end, a minute before round 17's start.
    shared_start_time_add("gen5", "release", "release", "28:00", "32:00", 5, "30:00");
    level.start_time_choices = ::ironfist_start_time_choices;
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

ironfist_is_gen5_start()
{
    return get_cfg_int("fist_spawn") == FIST_LOC_GEN5;
}

// level.start_time_choices: each location has its own time.
ironfist_start_time_choices()
{
    if(ironfist_is_gen5_start()) return array("gen5");
    return array("release");
}

// Start Location (its Settings row and its tag in Practice Modes).
ironfist_locations()
{
    return mode_location_info("fist_spawn", array(FIST_LOC_STG, FIST_LOC_GEN5), array("STG", "Gen 5"), FIST_LOC_STG);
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
    if(ironfist_is_gen5_start())
    {
        segment.round = FIST_GEN5_ROUND;
        segment.round_zombies = 1; // held at one owed, then ended at the release (ironfist_gen5_release)
        segment.drone_option = false; // the drone went down the hole in step 4
        segment.drone_on_table = false;
    }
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
    if(ironfist_is_gen5_start())
    {
        spot = shared_gen_spot("generator_nml_left");
        level.segment.spots = shared_start_spots(spot.origin, spot.angles, spot.origin, spot.angles);
        self ironfist_gen5_ee_steps(spot);
        return;
    }
    self ironfist_stg_ee_steps();
}

/*##############################################################################
                              Gen 5 start
##############################################################################*/
// Steps 1 to 3 done, step 4 down to its last Panzer, which lands in front of the player during the held setup.
ironfist_gen5_ee_steps(spot)
{
    shared_setup_trace("EE: waiting all staffs upgraded");
    flag_wait("ee_all_staffs_upgraded");
    ironfist_wait_stage("step_2");
    flag_set("ee_all_staffs_placed");
    ironfist_wait_stage("step_3");
    shared_open_ee_hole();
    ironfist_wait_stage("step_4");
    // Seven of the eight killed, none left to spawn: step 4's stage_logic only waits for the fight to end.
    level.ee_mech_zombies_spawned = 8;
    level.ee_mech_zombies_killed = 7;
    level.ee_mech_zombies_alive = 1;
    flag_set("ee_quadrotor_disabled");
    forward = anglestoforward(spot.angles);
    self ironfist_gen5_panzer(groundpos(spot.origin + forward * FIST_GEN5_PANZER_DIST + (0, 0, 40)));
    self thread ironfist_gen5_release();
}

// The last mech fight Panzer, landed natively (mechz_spawn at a forced spot, as shared_prespawn_panzer does) and
// left out of the round's count, as the fight's are.
ironfist_gen5_panzer(origin)
{
    spot = spawnstruct();
    spot.origin = origin;
    spot.angles = (0, 0, 0);
    level.mechz_force_spawn_pos = spot;
    if(level.zombie_mechz_locations.size < 1) level.zombie_mechz_locations = array(spot);
    ai = spawn_zombie(level.mechz_spawners[0]);
    if(!isdefined(ai))
    {
        level.mechz_force_spawn_pos = undefined;
        shared_setup_trace("EE: last Panzer spawn failed");
        return;
    }
    ai thread maps\mp\zombies\_zm_ai_mechz::mechz_spawn();
    ai.ignore_enemy_count = 1;
    level.ironfist_last_panzer = ai;
    ai thread ironfist_gen5_panzer_death();
    shared_setup_trace("EE: last Panzer spawned at " + origin);
    for(i = 0; i < 200 && !shared_panzer_landed(); i++) wait 0.05;
    level.mechz_force_spawn_pos = undefined;
}

// The eighth kill, as vanilla mechz_death_ee: its nuke where it fell, then the fight is won and step 5 starts.
ironfist_gen5_panzer_death()
{
    self waittill("death");
    level.ee_mech_zombies_killed = 8;
    level.ee_mech_zombies_alive = 0;
    level thread maps\mp\zombies\_zm_powerups::specific_powerup_drop("nuke", self.origin);
    flag_set("ee_mech_zombie_fight_completed");
    shared_setup_trace("EE: last Panzer dead, step 4 done");
}

// At the release round 16 ends, so the whole round change plays, half a zombie blood is given, and the Panzer dies
// FIST_GEN5_PANZER_DIES later to scripted damage with no attacker (the player does not kill it).
ironfist_gen5_release()
{
    self endon("disconnect");
    release = level.segment.story_release;
    while(!isdefined(level.flag) || !isdefined(level.flag[release])) wait 0.05;
    flag_wait(release);
    level.zombie_total = 0;
    foreach(zombie in getaiarray(level.zombie_team))
        if(isdefined(zombie) && isalive(zombie) && !is_true(zombie.is_mechz)) zombie dodamage(zombie.health + 666, zombie.origin);
    self thread maps\mp\zombies\_zm_powerup_zombie_blood::zombie_blood_powerup(undefined, self);
    wait 0.05;
    self.zombie_vars["zombie_powerup_zombie_blood_time"] = FIST_GEN5_BLOOD;
    wait FIST_GEN5_PANZER_DIES;
    // mechz_damage_override scales damage without a player attacker down to level.mechz_damage_percent: repeat it.
    ai = level.ironfist_last_panzer;
    for(i = 0; i < 40 && isdefined(ai) && isalive(ai); i++)
    {
        ai dodamage(ai.health * 20 + 10000, ai.origin);
        wait 0.05;
    }
    if(!isdefined(ai) || !isalive(ai)) flag_set("ee_mech_zombie_fight_completed");
}

/*##############################################################################
                              STG start
##############################################################################*/
// Steps 1 to 5, each finished while its vanilla stage is running, then step 6 is left running.
ironfist_stg_ee_steps()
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

// Step 5 sends out its zombie blood biplane even with the drone already retrieved. A run has none by this point.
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
    settings = add_submenu(root, "mapsettings", "Settings", level.mode.label);
        shared_add_location_choice(settings, ironfist_locations());
        self shared_start_time_menu(settings);
        round = FIST_ROUND;
        if(ironfist_is_gen5_start()) round = FIST_GEN5_ROUND;
        create_option(settings, "Round: ^3" + round, ::menu_no_action);

    shared_add_stg_choice(settings, true);
    self shared_boomhilda_menu(settings);
    add_cfg_toggle(settings, "Gram Moved", "fist_gram");
    add_cfg_toggle(settings, "Templars", "fist_templar", "^3round 17", "^3none");
    shared_add_quote_lock_row(settings, true);
}

ironfist_default_cfg()
{
    settings_ar = [];

    settings_ar["fist_spawn"] = ironfist_locations().default_value; // Start Location (FIST_LOC_*)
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
