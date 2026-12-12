// Ending prac: the Origins ending from Gen 5, Odin's head eject or the Crazy Place
// to the Freedom split.

#include maps\mp\_utility;
#include common_scripts\utility;
#include maps\mp\zombies\_zm_utility;

#include scripts\zm\utility_core\menu_base;
#include scripts\zm\utility_core\menu_utility;
#include scripts\zm\utility_core\rounds;
#include scripts\zm\utility_core\splits;
#include scripts\zm\origins_menu\origins;
#include scripts\zm\origins_menu\segmentutil;
#include scripts\zm\origins_menu\staffutil;
#inline scripts\zm\origins_menu\oprac;

/*##############################################################################
                              Setup
##############################################################################*/
// All four staffs upgraded, every generator captured, the Maxis drone crafted.
// Round 15 or 16 with the chosen zombies left. Start Locations:
//   Mound    as Gen 5, on the Mound, a little earlier
//   Gen 5    before the fire link, the robot cycle under way at the start time
//            mid-walk, the next a three robot round
//   eject    ejected from Odin's head onto the Rain fire hatch foot, EE hole open
//   upgrade  Staff kills in the Crazy Place, every staff in its charger: Ice, Wind
//            and Fire with their souls rows (default Ice and Wind full, Fire none),
//            Lightning with none
//   leave    Crazy Place leave, every staff charged, Fire staff carried, Boomhilda
//            in hand, at the exit

#define ENDING_GEN5_ORIGIN  (-2618.15, 547.033, 213.615) // Gen 5 start, facing the generator.
#define ENDING_GEN5_ANGLES  (0, 180, 0)
#define ENDING_MOUND_ORIGIN (139, 234, 320) // Mound start, facing the Gen 5 start spot.
// Rain fire hatch feet, where the head eject lands the player.
#define ENDING_FOOT_LEFT_ORIGIN   (-1621.96, 655.648, 273.856)
#define ENDING_FOOT_RIGHT_ORIGIN  (-2494, -358.133, 303.68)
// ending_spawn values. A saved EXIT loads as LEAVE.
#define ENDING_SPAWN_GEN5  0
#define ENDING_SPAWN_HEAD  1
#define ENDING_SPAWN_EXIT  2
#define ENDING_SPAWN_STAFF_KILLS  3
#define ENDING_SPAWN_LEAVE        4
#define ENDING_SPAWN_MOUND        5
#define ENDING_STAFF_KILLS_ORIGIN (9705, -8654, -420) // Staff kills start, faces the exit portal.
#define ENDING_SCORE       100000
// Eject start: run clock at the head exit press for the fast and slow foot. Robot
// cycle 15 (a trio, Odin 4.90 s in) plus the foot's step and F4B_EXIT_DELAY.
#define ENDING_EJECT_FAST  "30:17"
#define ENDING_EJECT_SLOW  "30:21"
#define ENDING_EJECT_CYCLE 15
// Robot walk lengths: a single cycle, and what a trio adds (shared_robot_cycle_start_ms).
#define ENDING_WALK_MS       116850
#define ENDING_TRIO_EXTRA_MS 9900
// zombie_powerup_drop_increment for the ending (drops are zombie blood until the
// drone is retrieved, see endingprac_get_next_powerup).
#define ENDING_DROP_INCREMENT  7414.44

endingprac_initialize()
{
    // Fire link Start Time entries, 28:00 to 30:30 every 5 s. The clock starts at
    // release, on the fire link button in Odin's head, or on entering Odin's
    // fastest or second fastest hatch foot. Defaults are estimates.
    shared_start_time_add("release", "release", "release", "28:00", "30:30", 5, "29:00");
    shared_start_time_add("button", "button", "button", "28:00", "30:30", 5, "29:00");
    shared_start_time_add("foot1", "foot", "Odin foot 1st", "28:00", "30:30", 5, "29:00");
    shared_start_time_add("foot2", "foot", "Odin foot 2nd", "28:00", "30:30", 5, "29:00");
    // Mound: the same four, 10 s earlier by default (the run from the Mound to Gen 5).
    shared_start_time_add("mound_release", "release", "release", "28:00", "30:30", 5, "28:50");
    shared_start_time_add("mound_button", "button", "button", "28:00", "30:30", 5, "28:50");
    shared_start_time_add("mound_foot1", "foot", "Odin foot 1st", "28:00", "30:30", 5, "28:50");
    shared_start_time_add("mound_foot2", "foot", "Odin foot 2nd", "28:00", "30:30", 5, "28:50");
    // Crazy Place entries: Staff kills at release, Crazy Place leave on leaving
    // through the exit. Defaults are estimates.
    shared_start_time_add("staff_kills", "release", "release", "26:30", "28:30", 5, "27:30");
    shared_start_time_add("chamber_leave", "exit", "exit", "27:15", "29:15", 5, "28:15");
    level.start_time_forced = ::endingprac_forced_start_time;
    level.start_time_choices = ::endingprac_start_time_choices;
    mode_cfg_load("endingprac", endingprac_default_cfg());
    // Exit and Crazy Place leave are the same start.
    if(get_cfg_int("ending_spawn") == ENDING_SPAWN_EXIT) level.mode_cfg["ending_spawn"] = ENDING_SPAWN_LEAVE;
    shared_quote_lock_no_full();
    // No Trio skip setting: a saved value is ignored.
    level.mode_cfg["trioskip"] = 0;
    shared_segment_install(endingprac_segment());
    shared_held_start_install();
    replacefunc( maps\mp\zombies\_zm_powerups::get_next_powerup, ::endingprac_get_next_powerup );
}

endingprac_segment()
{
    segment = shared_segment();
    // The gramophone goes to the Wind portal or the chosen exit's.
    segment.required_items = shared_required_items(array(WIND, LIGHTNING));
    segment.split = SPLIT_FREEDOM;
    segment.round = get_cfg_int("ending_round");
    segment.round_zombies_keys = array("ending_round", "ending_zombies"); // Counted once the player is in.
    if(get_cfg_int("ending_spawn") == ENDING_SPAWN_HEAD)
    {
        segment.start_split_label = "^8EJECT ^7";
        segment.start_seconds_func = ::endingprac_eject_clock;
        // The Rain Fire trio the run rode up is behind: the next cycle is 9.90 s later and this round has no other trio.
        segment.robot_trio_cycle = ENDING_EJECT_CYCLE;
        segment.no_trio_round = segment.round;
    }
    segment.staffs = array(ICE, WIND, FIRE, LIGHTNING);
    segment.gems = array(ICE, FIRE, WIND, LIGHTNING);
    // ending_exit: 0 Lightning exit, 1 Wind exit. The player waits frozen on the
    // Lightning Craft spot during setup.
    exit_origin = EXIT_LIGHTNING_ORIGIN;
    exit_angles = EXIT_LIGHTNING_ANGLES;
    if(get_cfg_int("ending_exit") == 1)
    {
        exit_origin = EXIT_WIND_ORIGIN;
        exit_angles = EXIT_WIND_ANGLES;
    }
    segment.spots = shared_start_spots(CRAFT_LIGHTNING_ORIGIN, CRAFT_LIGHTNING_ANGLES, exit_origin, exit_angles);
    segment.use_exit = get_cfg_int("ending_spawn") == ENDING_SPAWN_EXIT || get_cfg_int("ending_spawn") == ENDING_SPAWN_LEAVE;
    // Every relay is solved by this point of the route.
    segment.solved_relays = shared_relay_keys();
    segment.drone_option = true;
    segment.score = ENDING_SCORE;
    segment.setup = ::endingprac_setup;
    segment.place_player = ::endingprac_place_player;
    return segment;
}

// The Exit setting's element (ending_exit 0 Lightning, 1 Wind).
endingprac_exit_element()
{
    if(get_cfg_int("ending_exit") == 1) return WIND;
    return LIGHTNING;
}

// True for the Crazy Place locations (Staff kills, leave).
endingprac_in_chamber()
{
    spawn = get_cfg_int("ending_spawn");
    return spawn == ENDING_SPAWN_STAFF_KILLS || spawn == ENDING_SPAWN_LEAVE;
}

endingprac_setup()
{
    self shared_staff_setup_start();
    spawn = get_cfg_int("ending_spawn");
    // Gramophone: Exit and leave at the exit's portal, open. Staff kills at that
    // portal, the exit closed. Otherwise in hand or at the Wind portal (Gram row).
    // Portals open first and finish while the staffs are completed.
    if(level.segment.use_exit || spawn == ENDING_SPAWN_STAFF_KILLS)
        self shared_portals_begin(endingprac_exit_element(), level.segment.use_exit, false);
    else if(get_cfg_int("ending_gram"))
        self shared_portals_begin(WIND, false, false);
    else
        flag_set("segment_portals_open");
    // Every staff charged, except Staff kills: Ice, Wind and Fire from their souls
    // rows, Lightning with no souls.
    if(spawn == ENDING_SPAWN_STAFF_KILLS)
    {
        self shared_complete_staff(ICE, shared_staff_souls(ICE));
        self shared_complete_staff(WIND, shared_staff_souls(WIND));
        self shared_complete_staff(FIRE, shared_staff_souls(FIRE));
        self shared_complete_staff(LIGHTNING, 0);
    }
    else
    {
        self shared_complete_staff(ICE, 20);
        self shared_complete_staff(WIND, 20);
        self shared_complete_staff(FIRE, 20);
        self shared_complete_staff(LIGHTNING, 20);
    }
    self shared_portals_wait();
    self maps\mp\zombies\_zm_weap_beacon::player_give_beacon();
    if(spawn == ENDING_SPAWN_STAFF_KILLS)
    {
        origin = groundpos(ENDING_STAFF_KILLS_ORIGIN + (0, 0, 30));
        portal = level.a_teleport_exits[endingprac_exit_element()].origin;
        angles = (0, vectortoangles(portal - origin)[1], 0);
        level.segment.spots = shared_start_spots(origin, angles, origin, angles);
    }
    else
        self shared_take_upgraded_staff(FIRE);
    if(spawn == ENDING_SPAWN_LEAVE)
    {
        level.segment.spots = shared_chamber_exit_spots(endingprac_exit_element());
        // The Fire staff carried, Boomhilda in hand, as a run walks out
        if(self hasweapon("c96_upgraded_zm")) self switchtoweaponimmediate("c96_upgraded_zm");
    }

    // Gen 5, Mound and eject: EE step 2 (staffs placed in the robot heads) is done.
    // The Crazy Place starts precede it: the head pedestals rise once every staff
    // is upgraded and the player places the staffs. Gen 5 and Mound set it as
    // their robots start.
    if(spawn == ENDING_SPAWN_GEN5 || spawn == ENDING_SPAWN_MOUND)
        endingprac_robots_in_progress();
    else if(!endingprac_in_chamber())
        flag_set("ee_all_staffs_placed");
    if(spawn == ENDING_SPAWN_HEAD) shared_open_ee_hole();
}

// Gen 5 and Mound: the robot cycle under way at the start time walks from the
// held setup, which ends when it is as far into its walk as at the start time
// less the 500 ms before release. Cycle ENDING_EJECT_CYCLE is the Rain Fire
// trio and the start round's one: the single before it walks as a single, and
// EE step 2 is set once it has begun. A start time between two walks leaves the
// robots to endingprac_start_robots. Only the release entries: the other clock
// starts set the clock later, so endingprac_start_robots schedules from release.
endingprac_robots_in_progress()
{
    if(shared_start_time_entry().condition != "release")
    {
        flag_set("ee_all_staffs_placed");
        return;
    }
    start_ms = int(shared_start_time_seconds() * 1000);
    cycle = shared_robot_first_cycle(start_ms / 1000.0, true) - 1;
    if(cycle < 1)
    {
        flag_set("ee_all_staffs_placed");
        return;
    }
    trio = cycle == ROUND12_TRIO_CYCLE || cycle >= ENDING_EJECT_CYCLE;
    cycle_ms = shared_robot_cycle_start_ms(cycle, true);
    into_ms = start_ms - cycle_ms;
    walk_ms = ENDING_WALK_MS;
    if(trio) walk_ms += ENDING_TRIO_EXTRA_MS;
    if(into_ms >= walk_ms)
    {
        flag_set("ee_all_staffs_placed");
        return;
    }

    // Every other release gate first, so the release follows the walk.
    while(!(flag("segment_round_ready") && flag("segment_panzer_ready") && flag("shared_tank_setup_done")) && !flag("segment_ready")) wait 0.05;
    if(flag("segment_ready"))
    {
        // Released on the setup deadline: endingprac_start_robots schedules them.
        flag_set("ee_all_staffs_placed");
        return;
    }

    level.segment_next_robot_cycle = cycle;
    level.segment_robot_wait = 0;
    level.segment_three_robot_round = 12;
    // A single: the start round's trio is still to come (cycle ENDING_EJECT_CYCLE).
    if(!trio) level.segment_three_robot_round = level.segment.round;
    if(trio) flag_set("ee_all_staffs_placed");
    level.endingprac_cycle = cycle;
    level.endingprac_trio = trio;
    level.endingprac_into_ms = into_ms;
    level.endingprac_cycle_start = gettime() - into_ms; // game time the cycle would have started
    shared_setup_trace("robot cycle " + cycle + " walks from setup, " + into_ms + " ms in at the start time");
    flag_set("start_robots");
    if(!trio)
    {
        wait 0.05;
        while(!isdefined(level.robot_cycle) || level.robot_cycle < cycle) wait 0.05;
        flag_set("ee_all_staffs_placed");
    }
    while(gettime() - level.endingprac_cycle_start < into_ms - 500) wait 0.05;
}

// Release of a walk started in setup: the cycle display line at the cycle's
// start time, and how far the walk is against the start time.
endingprac_robots_release()
{
    if(!isdefined(level.endingprac_cycle)) return;
    shared_setup_trace("robot cycle " + level.endingprac_cycle + " at release " + (gettime() - level.endingprac_cycle_start) + " ms in, start time " + level.endingprac_into_ms + " ms in");
    robot = "Trios";
    if(!level.endingprac_trio)
    {
        names = array("Odin", "Thor", "Freya");
        for(id = 0; id < 3; id++)
        {
            ai = getent("giant_robot_walker_" + id, "targetname");
            if(isdefined(ai) && is_true(ai.is_walking)) robot = names[id];
        }
    }
    cycle_ms = shared_robot_cycle_start_ms(level.endingprac_cycle, true);
    shared_robot_projected_cycle_report(level.endingprac_cycle, "Start", cycle_ms, robot);
}

/*##############################################################################
                          Release, clock and drops
##############################################################################*/
// Called by the held start when the setup is done, before the player is released.
endingprac_place_player()
{
    // Powerup drops for the ending: the mech drops one and zombie blood is first.
    level.mechz_should_drop_powerup = 1;
    level.zombie_vars["zombie_powerup_drop_increment"] = ENDING_DROP_INCREMENT;
    endingprac_start_robots();
    endingprac_robots_release();

    switch(get_cfg_int("ending_spawn"))
    {
        case ENDING_SPAWN_GEN5:
            self setorigin(ENDING_GEN5_ORIGIN);
            self setplayerangles(ENDING_GEN5_ANGLES);
            break;
        case ENDING_SPAWN_MOUND:
            self setorigin(ENDING_MOUND_ORIGIN);
            self setplayerangles((0, vectortoangles(ENDING_GEN5_ORIGIN - ENDING_MOUND_ORIGIN)[1], 0));
            break;
        case ENDING_SPAWN_HEAD:
            self endingprac_eject_from_head();
            break;
        default: // Staff kills and leave: the spots the setup set.
            self shared_teleport_to_start(level.segment.spots, true);
            break;
    }
}

// The clock at the eject, by the Foot row.
endingprac_eject_time_text()
{
    if(get_cfg_int("ending_head_foot")) return ENDING_EJECT_SLOW;
    return ENDING_EJECT_FAST;
}

endingprac_eject_clock()
{
    return practice_time_text_to_seconds(endingprac_eject_time_text());
}

// Runs vanilla's eject from one of Odin's head tubes at release, landing on the
// Foot row's hatch foot (fast right, slow left).
endingprac_eject_from_head()
{
    foot = ENDING_FOOT_RIGHT_ORIGIN;
    if(get_cfg_int("ending_head_foot")) foot = ENDING_FOOT_LEFT_ORIGIN;
    self shared_robot_head_eject(ROBOT_ODIN, foot);
}

// Robots walk from release whatever starts the run clock (a foot or the button
// needs them walking): the first cycle starts at once, scheduled on the chosen
// Start Time. Eject: none, shared_start_clock schedules the next cycle from the
// eject clock. Gen 5 and Mound: none when a walk started in setup.
endingprac_start_robots()
{
    if(get_cfg_int("ending_spawn") == ENDING_SPAWN_HEAD) return;
    if(flag("start_robots")) return;
    shared_robot_schedule(shared_start_time_seconds(), true);
    level.segment_robot_wait = 0;
    flag_set("start_robots");
}

// level.start_time_forced: the eject and Crazy Place starts have one fixed entry.
// The eject clock starts at release (no button or foot is left).
endingprac_forced_start_time()
{
    switch(get_cfg_int("ending_spawn"))
    {
        case ENDING_SPAWN_HEAD:        return "release";
        case ENDING_SPAWN_STAFF_KILLS: return "staff_kills";
        case ENDING_SPAWN_LEAVE:       return "chamber_leave";
    }
    return undefined;
}

// level.start_time_choices: Gen 5 and Mound pick from their four fire link entries.
endingprac_start_time_choices()
{
    if(get_cfg_int("ending_spawn") == ENDING_SPAWN_MOUND) return array("mound_release", "mound_button", "mound_foot1", "mound_foot2");
    return array("release", "button", "foot1", "foot2");
}

// Vanilla get_next_powerup, except every drop is zombie blood until the drone is
// retrieved (the biplane step needs it).
endingprac_get_next_powerup() // OVERRIDE: maps\mp\zombies\_zm_powerups::get_next_powerup
{
    if(flag("ee_maxis_drone_retrieved"))
    {
        powerup = level.zombie_powerup_array[level.zombie_powerup_index];
        level.zombie_powerup_index++;

        if(level.zombie_powerup_index >= level.zombie_powerup_array.size)
        {
            level.zombie_powerup_index = 0;
            maps\mp\zombies\_zm_powerups::randomize_powerups();
        }

        return powerup;
    }
    return "zombie_blood";
}

/*##############################################################################
                              Menu and cfg
##############################################################################*/
endingprac_build_menu(root)
{
    settings = add_submenu(root, "mapsettings", "Settings", level.mode.label);
        shared_add_location_choice(settings, endingprac_locations());
        if(get_cfg_int("ending_spawn") == ENDING_SPAWN_HEAD) add_cfg_toggle(settings, "Foot", "ending_head_foot", "^3slow (left)", "^3fast (right)");
        spawn = get_cfg_int("ending_spawn");
        if(spawn == ENDING_SPAWN_HEAD) create_option(settings, "Start Time: ^3" + endingprac_eject_time_text() + " ^7(eject)", ::menu_no_action);
        else self shared_start_time_menu(settings);
        if(spawn == ENDING_SPAWN_EXIT || spawn == ENDING_SPAWN_LEAVE || spawn == ENDING_SPAWN_STAFF_KILLS) add_cfg_choice(settings, "Exit Portal", "ending_exit", array("lightning", "wind"));
        create_option(settings, "Round: ^3" + get_cfg_int("ending_round"), ::cfg_increment_int, "ending_round", array(15, 16));
        shared_add_round_zombies_option(settings, "ending_round", "ending_zombies");
        // Exit and the Crazy Place locations always have it at that exit's portal (Lightning or Wind).
        if(get_cfg_int("ending_spawn") != ENDING_SPAWN_EXIT && !endingprac_in_chamber()) add_cfg_choice(settings, "Gram", "ending_gram", array("in hand", "wind portal"));

    self shared_build_categories(root);
    shared_add_stg_choice("loadout");
    self shared_boomhilda_menu("loadout");
    add_cfg_toggle("loadout", "Maxis Drone", "maxis_drone_crafted", "^2crafted", "^3not crafted");
    if(get_cfg_int("ending_spawn") == ENDING_SPAWN_STAFF_KILLS)
    {
        shared_add_staff_souls_row("loadout", ICE);
        shared_add_staff_souls_row("loadout", WIND);
        shared_add_staff_souls_row("loadout", FIRE);
    }
    shared_add_quote_lock_row("puzzles", true);
    self shared_build_ai_menus(false);
}

endingprac_default_cfg()
{
    settings_ar = [];

    settings_ar["ending_spawn"] = endingprac_locations().default_value;
    settings_ar["ending_exit"] = 0;     // Exit Portal: 0 Lightning, 1 Wind.
    settings_ar["ending_round"] = 16;
    settings_ar["ending_zombies"] = 30; // Zombies left in the round (1 to the round's maximum).
    settings_ar["ending_gram"] = 1;     // 0 in hand, 1 placed at the Wind portal.
    settings_ar["ending_head_foot"] = 0; // Eject: 0 fast (right) hatch foot, 1 slow (left).
    settings_ar["stg_start"] = STG_PAPPED; // STG acquired: STG_NO, STG_YES or STG_PAPPED.
    settings_ar = shared_boomhilda_defaults(settings_ar);
    settings_ar = shared_start_time_defaults(settings_ar);
    settings_ar = shared_part_defaults(settings_ar);
    settings_ar = shared_segment_item_defaults(settings_ar);
    settings_ar["maxis_drone_crafted"] = 1;
    settings_ar["headshot_reward"] = 0;
    settings_ar["ice_souls"] = STAFF_SOULS_FULL; // Staff kills: placed staffs' souls, 0 to STAFF_SOULS_FULL.
    settings_ar["wind_souls"] = STAFF_SOULS_FULL;
    settings_ar["fire_souls"] = 0;

    settings_ar = shared_schedule_defaults(settings_ar);
    settings_ar = shared_relay_defaults(settings_ar, true);
    settings_ar = shared_robot_defaults(settings_ar, FOOT_RANDOM);
    return settings_ar;
}

// Start Location (its Settings row and its tag in Practice Modes): cfg key, values and labels in row order, default.
endingprac_locations()
{
    return mode_location_info("ending_spawn", array(ENDING_SPAWN_MOUND, ENDING_SPAWN_GEN5, ENDING_SPAWN_HEAD, ENDING_SPAWN_STAFF_KILLS, ENDING_SPAWN_LEAVE), array("Mound", "Gen 5", "eject", "upgrade", "leave"), ENDING_SPAWN_HEAD);
}
