// Origins segment starts: shared setup (hooks, tank, doors, relays, mound, discs,
// rounds, rewards), the segment timer, plane sync, schedules, items and the
// segment runner every Pre and Post staff mode uses.
#include maps\mp\_utility;
#include common_scripts\utility;
#include maps\mp\zombies\_zm_utility;
#include maps\mp\zm_tomb_utility;
#include maps\mp\gametypes_zm\_hud_util;

#include scripts\zm\utility_core\basegame;
#include scripts\zm\utility_core\menu_base;
#include scripts\zm\utility_core\menu_utility;
#include scripts\zm\utility_core\rounds;
#include scripts\zm\utility_core\splits;
#include scripts\zm\origins_menu\origins;
#include scripts\zm\origins_menu\staffutil;
#include scripts\zm\origins_menu\puzzlerng;
#include scripts\zm\origins_menu\storyvo;
#inline scripts\zm\origins_menu\oprac;
#ifdef PRAC_DEV
#include scripts\zm\origins_menu\dev\pointlog;
#endif

/*##############################################################################
                              Segment replacefuncs
##############################################################################*/
// Hooks every segment start installs (through shared_segment_install).
shared_segment_replacefuncs()
{
    // Tank
    replacefunc( maps\mp\zm_tomb_tank::tank_movement, ::shared_tank_movement );
    replacefunc( maps\mp\zm_tomb_tank::activate_tank_wait_with_no_cost, ::shared_tank_disable_free_ride );

    // Digs
    replacefunc( maps\mp\zm_tomb_dig::dig_spots_respawn, ::shared_dig_spots_respawn );
    replacefunc( maps\mp\zm_tomb_dig::waittill_dug, ::shared_waittill_dug );

    // Templars and Panzers
    replacefunc( maps\mp\zm_tomb_capture_zones::get_recapture_zone, ::shared_get_recapture_zone );
    replacefunc( maps\mp\zm_tomb_capture_zones::recapture_round_tracker, ::shared_recapture_round_tracker );
    replacefunc( maps\mp\zombies\_zm_ai_mechz_ffotd::mechz_round_tracker_loop_start, ::shared_mechz_round_tracker_loop_start );

    // Robots
    replacefunc( maps\mp\zm_tomb_giant_robot::robot_cycling, ::shared_robot_cycling );

    // Items and powerups
    replacefunc( maps\mp\zm_tomb_utility::zone_capture_powerup, ::shared_zone_capture_powerup );
    replacefunc( maps\mp\zombies\_zm_craftables::generate_zombie_craftable_piece, ::shared_generate_zombie_craftable_piece );
    replacefunc( maps\mp\zm_tomb_craftables::randomize_craftable_spawns, ::shared_randomize_craftable_spawns );

    // Out-of-playable-area and despawn checks on a real run's rhythm, timed from
    // the start's clock (start_robots, set by shared_start_clock). Held starts
    // hold them until release (shared_held_start_install), Pre-Ice runs them from
    // the black screen. The out-of-area check is the core monitor.
    practice_check_phasing(undefined, "start_robots");
    replacefunc( maps\mp\zm_tomb_distance_tracking::zombie_tracking_init, ::shared_segment_zombie_tracking_init );
}

/*##############################################################################
                              Tank functions
##############################################################################*/
#define TANK_SETUP_MPH      100 // setup trip speed, vanilla drives at 8 mph
#define TANK_SLOW_DISTANCE  400 // units before a station where a setup trip drops to 8 mph

shared_tank_disable_free_ride() //OVERRIDE: maps\mp\zm_tomb_tank::activate_tank_wait_with_no_cost
{
    return 0;
}

shared_tank_movement() //OVERRIDE: maps\mp\zm_tomb_tank::tank_movement
{
    n_path_start = getvehiclenode( "tank_start", "targetname" );
    self attachpath( n_path_start );
    self startpath();
    self thread maps\mp\zm_tomb_tank::follow_path( n_path_start );
    self setspeedimmediate( 0 );
    self.a_locations = array( "village", "bunkers" );
    n_location_index = 0;
    self.str_location_current = self.a_locations[n_location_index];
    maps\mp\zm_tomb_tank::tank_call_boxes_update();
    
    //MODIFIED
    n_original_max_mph = self getmaxspeed() / 17.6;
    b_setup_trip = level.shared_tank_setup_trips > 0;
    if ( !b_setup_trip ) flag_set( "shared_tank_setup_done" );
    flag_wait( "initial_players_connected" );
    level.tank_boxes_enabled = 1;
    self.t_use setvisibletoall();
    self.t_use sethintstring( &"ZM_TOMB_X2AT", 500 );
    maps\mp\zm_tomb_tank::tank_call_boxes_update();
    if ( b_setup_trip )
    {
        self ent_flag_set( "tank_activated" );
        self ent_flag_set( "tank_moving" );
    }
    //MODIFIED END

    while ( true )
    {
        self ent_flag_wait( "tank_activated" );
        self thread maps\mp\zm_tomb_tank::tank_connect_paths();
        self playsound( "evt_tank_call" );

        //MODIFIED
        if ( b_setup_trip )
        {
            // Setup trips at TANK_SETUP_MPH (vanilla is 8).
            self setvehmaxspeed( TANK_SETUP_MPH );
            self setspeedimmediate( TANK_SETUP_MPH );
            self thread shared_tank_slow_arrival( n_original_max_mph );
        }
        else
            self setspeedimmediate( 8 );
        //MODIFIED END

        self.t_use setinvisibletoall();
        maps\mp\zm_tomb_tank::tank_call_boxes_update();
        self thread maps\mp\zm_tomb_tank::tank_kill_players();
        self thread maps\mp\zm_tomb_tank::tank_cooldown_timer();
        self waittill( "tank_stop" );
        self ent_flag_set( "tank_cooldown" );
        self.t_use setvisibletoall();
        self.t_use sethintstring( &"ZM_TOMB_TNKC" );
        self ent_flag_clear( "tank_moving" );
        self thread maps\mp\zm_tomb_tank::tank_disconnect_paths();
        self setspeedimmediate( 0 );

        //MODIFIED
        if ( b_setup_trip )
        {
            self setvehmaxspeed( n_original_max_mph );
            self playsound( "zmb_tank_stop" );
            self stoploopsound( 0.1 );
        }
        //MODIFIED END

        n_location_index++;

        if ( n_location_index == self.a_locations.size )
            n_location_index = 0;

        self.str_location_current = self.a_locations[n_location_index];
        maps\mp\zm_tomb_tank::tank_call_boxes_update();
        self maps\mp\zm_tomb_tank::wait_for_tank_cooldown();
        self ent_flag_clear( "tank_cooldown" );

        if ( isdefined( self.b_no_cost ) && self.b_no_cost )
            self.t_use sethintstring( &"ZM_TOMB_X2ATF" );
        else
            self.t_use sethintstring( &"ZM_TOMB_X2AT", 500 );

        self ent_flag_clear( "tank_activated" );
        maps\mp\zm_tomb_tank::tank_call_boxes_update();

        //MODIFIED
        if ( b_setup_trip )
        {
            // 1 trip to bunkers. 2 trips to church.
            level.shared_tank_setup_trips--;
            b_setup_trip = level.shared_tank_setup_trips > 0;
            if ( !b_setup_trip )
            {
                shared_setup_trace("tank setup done");
                flag_set( "shared_tank_setup_done" ); // Parked: held starts release now.
            }
            if ( b_setup_trip )
            {
                self ent_flag_set( "tank_activated" );
                self ent_flag_set( "tank_moving" );
            }
        }
        //MODIFIED END
    }
}

// Drops a setup trip to the vanilla 8 mph for the last TANK_SLOW_DISTANCE before
// the next station. follow_path catches one "reached_node" per server frame, so a
// fast tank can pass the station's "tank_stop" node and drive on (400 mph is about
// 350 units a frame, 100 mph about 88). The station is the first "tank_stop" node
// ahead of follow_path's n_next_node.
shared_tank_slow_arrival(n_original_max_mph)
{
    self endon("death");
    self endon("tank_stop");
    while(!isdefined(self.n_next_node)) wait 0.05;

    stop_node = self.n_next_node;
    for(i = 0; i < 1000 && isdefined(stop_node); i++)
    {
        if(isdefined(stop_node.script_noteworthy) && stop_node.script_noteworthy == "tank_stop") break;
        if(!isdefined(stop_node.target)) { stop_node = undefined; break; }
        stop_node = getvehiclenode(stop_node.target, "targetname");
    }
    if(!isdefined(stop_node) || !isdefined(stop_node.script_noteworthy) || stop_node.script_noteworthy != "tank_stop")
    {
        // No station ahead: vanilla speed for the whole trip.
        self setvehmaxspeed(n_original_max_mph);
        self setspeedimmediate(8);
        return;
    }

    while(distancesquared(self.origin, stop_node.origin) > TANK_SLOW_DISTANCE * TANK_SLOW_DISTANCE)
        wait 0.05;
    self setvehmaxspeed(n_original_max_mph);
    self setspeedimmediate(8);
}

/*##############################################################################
                              Door functions
##############################################################################*/
shared_open_doors(excluded_targets)
{
    if(!isdefined(excluded_targets)) excluded_targets = [];
    player = get_players()[0];
    setdvar("zombie_unlock_all", 1);

    foreach(kind in array("zombie_door", "zombie_debris"))
    {
        foreach(trigger in getentarray(kind, "targetname"))
        {
            if(!isdefined(trigger)) continue;
            if(isinarray(excluded_targets, trigger.target)) continue;
            if(isdefined(trigger.has_been_opened) && trigger.has_been_opened) continue;

            trigger notify("trigger", player, 1);
            wait 0.05;
        }
    }
    setdvar("zombie_unlock_all", 0);
}

/*##############################################################################
                              Relay functions
##############################################################################*/
// Every relay in menu order: setting key, menu label, native relay name and solved position.
shared_relay_table()
{
	table = [];
	table[table.size] = shared_relay_entry("relay_start",   "Spawn",      "start",         1); // vanilla 3
	table[table.size] = shared_relay_entry("relay_tank",    "Gen 2",      "tank_platform", 0); // vanilla 1
	table[table.size] = shared_relay_entry("relay_air",     "Gen 4",      "air",           2); // vanilla 0
	table[table.size] = shared_relay_entry("relay_elec",    "Gen 5",      "elec",          0); // vanilla 1
	table[table.size] = shared_relay_entry("relay_ruins",   "Middle",     "ruins",         2); // vanilla 3
	table[table.size] = shared_relay_entry("relay_ice",     "Bot Church", "ice",           3); // vanilla 1
	table[table.size] = shared_relay_entry("relay_village", "Top Church", "village",       2); // vanilla 1
	return table;
}

shared_relay_entry(key, label, name, position)
{
	entry = spawnstruct();
	entry.key = key;
	entry.label = label;
	entry.name = name;
	entry.position = position;
	return entry;
}

shared_apply_relays()
{
	foreach(entry in shared_relay_table())
		if(shared_relay_solved(entry.key)) level.electric_relays[entry.name].position = entry.position;
	foreach(relay in level.electric_relays)  relay thread maps\mp\zm_tomb_quest_elec::update_relay_rotation();
}

// True when the mode's solved_relays lists key: the route has solved it by this start.
shared_relay_forced(key)
{
	if(!isdefined(level.segment) || !isdefined(level.segment.solved_relays)) return false;
	foreach(forced in level.segment.solved_relays)
		if(forced == key) return true;
	return false;
}

// Solved by the route or by the relay setting.
shared_relay_solved(key)
{
	return shared_relay_forced(key) || get_cfg_int(key);
}

// Relays menu row: a toggle, or a fixed row for a relay the start always solves.
shared_add_relay_row(menu, label, key)
{
	if(shared_relay_forced(key))
		create_option(menu, label + ": ^2solved ^7(route)", ::shared_relay_fixed);
	else
		add_cfg_toggle(menu, label, key, "^2solved", "^3unsolved");
}

shared_relay_fixed()
{
	self iprintln("This start always has it solved");
}

// Relay settings in menu order.
shared_relay_keys()
{
	keys = [];
	foreach(entry in shared_relay_table())
		keys[keys.size] = entry.key;
	return keys;
}

shared_build_relays_menu(parent)
{
	table = shared_relay_table();

	// With every relay fixed by the route there is nothing to set.
	has_choice = false;
	foreach(entry in table)
		if(!shared_relay_forced(entry.key)) has_choice = true;
	if(!has_choice) return;

	relays = add_submenu(parent, "relays", "Electric Relays", "Relays");
		foreach(entry in table)
			shared_add_relay_row(relays, entry.label, entry.key);
}

// Spawn, Gen 5, Middle and Top Church solved. Gen 2 (tank_platform) as
// gen2_solved says (every start after Ice).
shared_relay_defaults(settings_ar, gen2_solved)
{
	foreach(key in shared_relay_keys())
		settings_ar[key] = 0;
	settings_ar["relay_start"] = 1;
	settings_ar["relay_tank"] = gen2_solved;
	settings_ar["relay_elec"] = 1;
	settings_ar["relay_ruins"] = 1;
	settings_ar["relay_village"] = 1;
	return settings_ar;
}

// "Zombies left" setting text: 0 is the full round.
shared_zombies_left_text(key)
{
	if(get_cfg_int(key) > 0) return get_cfg_int(key);
	return "full round";
}

// The gramophone stand at an element's portal (the last one with that script_int)
shared_gramophone_pos(element)
{
    gram = undefined;
    foreach(candidate in getstructarray("stargate_gramophone_pos", "targetname"))
        if(candidate.script_int == element) gram = candidate;
    return gram;
}

// Picks the gramophone back up from an element's portal, as a second use does
// (shared_run_gramophone_teleporter): the player carries it on and the portal
// closes. Retries until the teleporter loop takes the use (at most 5 s).
shared_take_gramophone(element)
{
    gram = shared_gramophone_pos(element);
    if(!isdefined(gram)) return;
    for(i = 0; i < 50 && flag("gramophone_placed"); i++)
    {
        gram.setup_trigger notify("trigger", self);
        wait 0.1;
    }
    shared_setup_trace("gramophone in hand: " + !flag("gramophone_placed"));
}

/*##############################################################################
                              Mound functions
##############################################################################*/
// Opens every mound entrance through its gramophone trigger, silently and at once.
// leave_gramophone: the gramophone stays placed instead of going back in hand.
shared_open_mound(leave_gramophone)
{
    if(!isdefined(level.shared_mound_discs_armed)) // the first opening's scramble sets the discs silently
    {
        level.shared_mound_discs_armed = true;
        level.shared_mound_discs_pending = true;
        replacefunc( maps\mp\zm_tomb_quest_crypt::chamber_discs_randomize, ::shared_chamber_discs_randomize );
    }
    foreach(stairs in getentarray("chamber_entrance", "targetname"))
        stairs thread shared_open_mound_stairs(leave_gramophone);
}

shared_open_mound_stairs(leave_gramophone)
{
    position = getstruct(self.targetname + "_position", "targetname");
    while(!isdefined(position) || !isdefined(position.trigger) || !position.has_vinyl)
    {
        wait 0.05;
        position = getstruct(self.targetname + "_position", "targetname");
    }
    self.shared_mound_silent = true; // silences only this opening, see shared_fast_mound_unlock
    flag_clear("gramophone_placed");
    position.trigger notify("trigger", get_players()[0]);
    self waittill("movedone");
    wait 0.05; 
    if(!isdefined(leave_gramophone) || !leave_gramophone) position.trigger notify("trigger", get_players()[0]);
}

shared_fast_mound_unlock( str_vinyl_record ) // OVERRIDE: maps\mp\zm_tomb_main_quest::run_gramophone_door
{
    flag_init( self.targetname + "_opened" );
    trig_position = getstruct( self.targetname + "_position", "targetname" );
    trig_position.has_vinyl = 0;
    trig_position.gramophone_model = undefined;
    trig_position thread maps\mp\zm_tomb_main_quest::watch_gramophone_vinyl_pickup();
    trig_position thread maps\mp\zm_tomb_main_quest::door_watch_open_sesame();
    t_door = tomb_spawn_trigger_radius( trig_position.origin, 60.0, 1 );
    t_door set_unitrigger_hint_string( &"ZOMBIE_BUILD_PIECE_MORE" );
    level waittill_any( "gramophone_vinyl_player_picked_up", "open_sesame", "open_all_gramophone_doors" );
    str_craftablename = "gramophone";
    t_door set_unitrigger_hint_string( &"ZM_TOMB_RU" );
    trig_position.trigger = t_door;

    while ( !trig_position.has_vinyl )
        wait 0.05;

    t_door set_unitrigger_hint_string( &"ZM_TOMB_PLGR" );

    while ( true )
    {
        t_door waittill( "trigger", player );

        if ( !isdefined( trig_position.gramophone_model ) )
        {
            if ( !flag( "gramophone_placed" ) || isdefined( level.b_open_all_gramophone_doors ) && level.b_open_all_gramophone_doors )
            {
                if ( !( isdefined( level.b_open_all_gramophone_doors ) && level.b_open_all_gramophone_doors ) )
                {
                    trig_position.gramophone_model = spawn( "script_model", trig_position.origin );
                    trig_position.gramophone_model.angles = trig_position.angles;
                    trig_position.gramophone_model setmodel( "p6_zm_tm_gramophone" );
                    flag_set( "gramophone_placed" );
                    level setclientfield( "piece_record_zm_player", 0 );
                }

                t_door trigger_off();
                // MODIFIED: setup openings play no song or stairs sound. Player
                // openings keep them.
                if(!isdefined(self.shared_mound_silent) || !self.shared_mound_silent)
                {
                    str_song = trig_position maps\mp\zm_tomb_main_quest::get_gramophone_song();
                    playsoundatposition( str_song, self.origin );
                    self playsound( "zmb_crypt_stairs" );
                }
                wait 0.05;  // MODIFIED: vanilla waits 6
                maps\mp\zm_tomb_main_quest::chamber_blocker();
                flag_set( self.targetname + "_opened" );

                if ( isdefined( trig_position.script_flag ) )
                    flag_set( trig_position.script_flag );

                level setclientfield( "crypt_open_exploder", 1 ); // MODIFIED: stairs drop in 0.05 s, vanilla 10 s
                self movez( -260, 0.05, 0, 0 );
                self waittill( "movedone" );
                self connectpaths();
                self delete();
                t_door trigger_on();
                t_door set_unitrigger_hint_string( &"ZM_TOMB_PUGR" );

                if ( isdefined( level.b_open_all_gramophone_doors ) && level.b_open_all_gramophone_doors )
                    break;
            }
            else
                player door_gramophone_elsewhere_hint();
        }
        else
        {
            trig_position.gramophone_model delete();
            trig_position.gramophone_model = undefined;
            flag_clear( "gramophone_placed" );
            player playsound( "zmb_craftable_pickup" );
            level setclientfield( "piece_record_zm_player", 1 );
            break;
        }
    }

    t_door tomb_unitrigger_delete();
    trig_position.trigger = undefined;
}

#define DISC_FIRST_DIAL 3 // dials index of the disc spun first, the "Top" disc of shared_build_disc_menu

shared_chamber_discs_randomize() // OVERRIDE: maps\mp\zm_tomb_quest_crypt::chamber_discs_randomize
{
    // Vanilla calls this at the mound opening, then after each chamber orb puzzle.
    // Segment starts and Full Game install it.
    //MODIFIED: counts the scrambles for the disc_N presets and waits for every disc's first position.
    level.n_disc_scrambles++;
    scramble = get_cfg_int("disc_" + level.n_disc_scrambles);
    //MODIFIED END
    discs = getentarray("crypt_puzzle_disc", "script_noteworthy");
    //MODIFIED
    foreach(disc in discs)
        while(!isdefined(disc.position)) wait 0.05;
    //MODIFIED END

    //MODIFIED: only the four dials (the discs with levers), as vanilla picks them.
    // The gem disc keeps its position, and the entity array order is not fixed.
    dials = [];
    foreach(disc in discs)
        if(isdefined(disc.target)) dials[dials.size] = disc;
    //MODIFIED END

    //MODIFIED: the disc_N preset (one digit per dial) over the random turns.
    // A segment start rolls every dial even with a preset, Full Game only random ones.
    first_dial_position = dials[DISC_FIRST_DIAL].position;
    positions = undefined;
    if(scramble) positions = shared_scramble_positions(scramble);
    prev_disc_pos = 0;
    for(i = 0; i < dials.size; i++)
    {
        if(isdefined(level.segment) || !scramble) dials[i].position = (prev_disc_pos + randomintrange(1, 3)) % 4;
        if(scramble) dials[i].position = positions[i];
        prev_disc_pos = dials[i].position;
    }
    //MODIFIED END

    //MODIFIED: opening shortcut over the scramble. Every dial shows the start's
    // staff colour except dial 2, turned by last_disc: 0 random, N = N - 1 turns.
    shortcut_gem = shared_disc_shortcut_gem();
    if(isdefined(shortcut_gem))
    {
        aligned = maps\mp\zm_tomb_quest_crypt::chamber_disc_get_gem_position(shortcut_gem); // position that lines a dial up with this gem
        setting = get_cfg_int("last_disc");
        turns = setting - 1;
        if(setting == 0) turns = randomintrange(0, 4);
        // segment.last_disc_aligned: every dial lined up, last_disc ignored.
        if(level.segment.last_disc_aligned) turns = 0;
        dials[0].position = aligned;
        dials[1].position = aligned;
        dials[2].position = (aligned + turns) % 4;
        // Skip First Disc leaves the first dial as the scramble set it.
        if(!get_cfg_int("skip_first_disc")) dials[DISC_FIRST_DIAL].position = aligned;
    }
    //MODIFIED END

    //MODIFIED: Skip First Disc, after the first scramble the first dial keeps its position.
    // Not on a start whose dials were never turned (segment.discs_untouched, STG).
    // Segment starts only, as is the trace below.
    if(isdefined(level.segment))
    {
        if(get_cfg_int("skip_first_disc") && !level.segment.discs_untouched && level.n_disc_scrambles > 1 && isdefined(first_dial_position))
            dials[DISC_FIRST_DIAL].position = first_dial_position;
        // script_int 1 is the bottom disc.
        for(i = 0; i < dials.size; i++)
            shared_setup_trace("scramble " + level.n_disc_scrambles + " dial " + i + " script_int " + dials[i].script_int + " position " + dials[i].position);
    }
    //MODIFIED END

    //MODIFIED: the first scramble and every scramble during a held start's setup turn the
    // dials at once: each setup orb would otherwise wait out the 4 s animation.
    if(isdefined(level.shared_mound_discs_pending) && level.shared_mound_discs_pending)
    {
        level.shared_mound_discs_pending = false;
        shared_set_discs_silent(discs);
    }
    else if(isdefined(level.segment_setup_running))
        shared_set_discs_silent(discs);
    else
    //MODIFIED END
        maps\mp\zm_tomb_quest_crypt::chamber_discs_move_all_to_position(discs);
}

// The crypt gem the opening shortcut lines the dials up with at this scramble,
// or undefined for a normal scramble. A mode sets segment.disc_shortcut_gem for
// its first scramble (segment.first_scramble):
//   Ice:  the mound opening (scramble 1) -> blue (Pre-Ice and Post-Ice).
//   Wind: the setup Ice orb (scramble 2) -> yellow, only for the Craft start.
//   Fire: the setup Wind orb (scramble 3) -> red, only for the Craft start.
//   Lightning: the setup Fire orb (scramble 4) -> purple, only for the Craft start.
//         Exit starts keep the normal scramble.
// Full Game has no segment and no shortcut.
shared_disc_shortcut_gem()
{
    if(!isdefined(level.segment)) return undefined;
    if(level.n_disc_scrambles != level.segment.first_scramble) return undefined;
    return level.segment.disc_shortcut_gem;
}

// Turns the discs to their positions in one frame, without the animation or sound.
shared_set_discs_silent(discs)
{
    flag_set("disc_rotation_active");
    foreach(disc in discs)
        disc rotateto((disc.angles[0], disc.position * 90, disc.angles[2]), 0.05, 0, 0);
    wait 0.05;
    // The client redraws the lights only on a bryce_cake change, and two toggles
    // in one frame change nothing. As vanilla chamber_disc_move_to_position does,
    // toggle again once the dials have settled.
    foreach(disc in discs)
        disc maps\mp\zm_tomb_quest_crypt::bryce_cake_light_update(0);
    wait 0.25;
    foreach(disc in discs)
        disc maps\mp\zm_tomb_quest_crypt::bryce_cake_light_update(0);
    flag_clear("disc_rotation_active");
}

/*##############################################################################
                              Round functions
##############################################################################*/
// Starts on target_round, as a fresh round or with remaining_zombies left in it.
shared_set_round(target_round, remaining_zombies)
{
    if(target_round < 1) target_round = 1;

    // Panzers and Templars planned before the first live round count as done.
    // A fresh target round keeps its own.
    first_live_round = target_round;
    if(isdefined(remaining_zombies)) first_live_round++;
    // A partly played round keeps a Panzer due at the mode's spot (panzer_spot_wave):
    // it came in that round and waits there alive (shared_panzer_flow).
    panzer_live_round = first_live_round;
    if(isdefined(level.segment) && isdefined(level.segment.panzer_spot_wave)) panzer_live_round = target_round;
    shared_schedule_catch_up(level.panzer_schedule, panzer_live_round);
    shared_schedule_catch_up(level.templar_schedule, first_live_round);

    practice_set_round(target_round, remaining_zombies);
}

/*##############################################################################
                              Crazy Place gem functions
##############################################################################*/
// Unlocks the Crazy Place gem and chamber exit of each staff index in gem_array.
shared_unlock_gems(gem_array)
{
    foreach(staff_index in gem_array)
    {
        level thread shared_unlock_gem_staff(int(staff_index));
    }
}

shared_unlock_gem_staff(staff_index)
{
    shared_enable_chamber_exit(staff_index);

    // Waits for the crystal watcher to store the plinth's staff.
    plinth = getent("crystal_plinth" + staff_index, "targetname");
    while(!isdefined(plinth) || !isdefined(plinth.v_staff))
    {
        wait 0.05;
        plinth = getent("crystal_plinth" + staff_index, "targetname");
    }
    wait 0.05;
    level notify("player_teleported", get_players()[0], staff_index);
}

/*##############################################################################
                              Player perks and challenge rewards
##############################################################################*/
shared_perks(perks)
{
    self endon("disconnect");
    level endon("end_game");
    foreach(perk in perks)
    {
        self maps\mp\zombies\_zm_perks::give_perk(perk);
        wait 0.05;
    }
}

// Completes a challenge box reward on the player. consumed: its reward is taken.
shared_give_box_reward(reward_name, consumed)
{
    self endon("disconnect");
    level endon("end_game");
    if(!isdefined(consumed)) consumed = false;
    while(!isdefined(self.characterindex) || !isdefined(level._challenges) || !isdefined(level._challenges.a_players[self.characterindex])) wait 0.05;

    if(reward_name == "zc_boxes_filled")
    {
        // Removes the soul boxes, then waits out the gong delay before the reward.
        wait 10;
        foreach(box in getentarray("foot_box", "script_noteworthy"))
        {
            volume = getent(box.target, "targetname");
            if(isdefined(volume)) volume delete();
            box delete();
        }
        wait 7;
    }
    self shared_box_reward_state(reward_name, consumed);
    if(reward_name == "zc_headshots") self.headshots = 115;
}

// Sets the challenge to its goal and its reward claimed or not, keeping the medal count right.
shared_box_reward_state(name, consumed)
{
    stat = maps\mp\zombies\_zm_challenges::get_stat(name, self);
    self maps\mp\zombies\_zm_challenges::set_stat(name, stat.s_parent.n_goal);
    claimed = stat.b_reward_claimed;
    consume = consumed;
    if(stat.s_parent.b_team)
    {
        category = level._challenges.s_team;
        stat.a_b_player_rewarded[self.characterindex] = consume;
    }
    else
        category = level._challenges.a_players[self.characterindex];

    if(claimed && !consume) category.n_medals_held++;
    else if(!claimed && consume) category.n_medals_held--;
    stat.b_reward_claimed = consume;
    if(isdefined(stat.s_parent.cf_complete))
        self setclientfieldtoplayer(stat.s_parent.cf_complete, !consume);
}

// Sets the Double Tap challenge (zc_points_spent, goal 30000) to what a solo run has spent by a start around Panzer 1:
// doors, captured generators, the first wall gun (AK74u on the R2L route, else MP40), MP40 ammo, the machine perks
// the start gives, a Wunderfizz spin for Fizz DT, claymores, plus SPENT_WIGGLE. Call on the player in the mode's setup.
shared_points_spent(generators)
{
    self endon("disconnect");
    level endon("end_game");
    while(!isdefined(self.characterindex) || !isdefined(level._challenges) || !isdefined(level._challenges.a_players[self.characterindex])) wait 0.05;

    gun = "mp40_zm";
    if(get_cfg_int("r2l")) gun = "ak74u_zm";
    points = SPENT_DOORS;
    points += generators * maps\mp\zm_tomb_capture_zones::get_generator_capture_start_cost();
    points += maps\mp\zombies\_zm_weapons::get_weapon_cost(gun);
    points += SPENT_MP40_REFILLS * maps\mp\zombies\_zm_weapons::get_ammo_cost("mp40_zm");
    if(isinarray(level.segment.perks, "specialty_longersprint")) points += 2000;
    if(isinarray(level.segment.perks, "specialty_armorvest")) points += 2500;
    if(get_cfg_int("dt_start")) points += level._random_zombie_perk_cost;
    if(level.segment.claymore) points += 1000;
    points += SPENT_WIGGLE;
    self maps\mp\zombies\_zm_challenges::set_stat("zc_points_spent", points);
    shared_setup_trace("points spent challenge at " + points);
}

/*##############################################################################
                              Hud timer
##############################################################################*/
// Splits run from start_split to Freedom, each case falls through to the next.
// Without clock_start the run clock (level.game_start_time) is already running.
// With it, the clock starts at the first split or when the start condition is
// met (shared_segment_clock_go): clock_start sets level.game_start_time, then the
// running row appears.
// The segment timer (top) starts only at a staff craft or at the fire link button
// in a robot's head during Rain Fire, never at load or release.
shared_segment_timer(start_split, clock_start)
{
    level endon("end_game");
    level.segment_names = array("^2NML ^7", "^5BOXES ^7", "^4ICE ^7", "^3WIND ^7", "^1FIRE ^7", "^6LIGHTNING ^7", "^3FREEDOM ^7");
    level.segment_clock_start = clock_start;
    // Without clock_start the clock is already running. Tracked here, not by whether
    // the live row exists: that row is destroyed at the end, and a second clock start
    // would reset the run clock just as the final time is recorded.
    level.segment_clock_started = !isdefined(clock_start);
    level.segment_next = start_split;
    // Rows line up across modes: Ice is row 0 and NML shifts nothing.
    level.segment_row = start_split - SPLIT_ICE;
    if(level.segment_row < 0) level.segment_row = 0;

    level.timer["segment"] = createServerFontString("default", 1.3);
    level.timer["segment"] setpoint("CENTER", "TOP", 0, 0);
    level.timer["segment"].sort = 2000;
    timer_segment_hud(level.timer["segment"]);
    level thread shared_segment_end();

    if(!isdefined(clock_start)) level thread shared_segment_live_row();

    // Ending start: every staff is already crafted, so no split starts the
    // clock (its start condition does) and the only row is the live Freedom one.
    if(start_split == SPLIT_FREEDOM)
    {
        level.segment_row = 0;
        shared_segment_ending_timer();
        return;
    }

    switch(start_split)
    {
        case SPLIT_NML:
            flag_wait("activate_zone_nml");
            shared_segment_split(SPLIT_NML);
        case SPLIT_BOXES:
            waittillframeend;
            while(level._challenges.s_team.n_completed < 1)
            {
                wait 0.05;
                waittillframeend;
            }
            shared_segment_split(SPLIT_BOXES);
        case SPLIT_ICE:
            while(level.n_staffs_crafted < 1) wait 0.05;
            shared_segment_split(SPLIT_ICE);
        case SPLIT_WIND:
            while(level.n_staffs_crafted < 2) wait 0.05;
            shared_segment_split(SPLIT_WIND);
        case SPLIT_FIRE:
            while(level.n_staffs_crafted < 3) wait 0.05;
            shared_segment_split(SPLIT_FIRE);
        case SPLIT_LIGHTNING:
            while(level.n_staffs_crafted < 4) wait 0.05;
            shared_segment_split(SPLIT_LIGHTNING);
            shared_segment_ending_timer();
    }
}

// Ending segment is timed from the fire link, or from a portal entry (segment.segment_timer_portal).
shared_segment_ending_timer()
{
    level.timer_segment_paused = true;
    timer_segment_refresh();
    if(isdefined(level.segment) && is_true(level.segment.segment_timer_portal)) shared_wait_portal_enter();
    else flag_wait("fire_link_enabled");
    level.timer_segment_paused = undefined;
    timer_segment_refresh();
    level.segment_start_time = gettime();
    level.timer["segment"] settimerup(0);
}

// Until a player starts a portal teleport into the Crazy Place.
shared_wait_portal_enter()
{
    level endon("end_game");
    while(true)
    {
        foreach(player in get_players())
            if(is_true(player.teleporting) && !player maps\mp\zm_tomb_chamber::is_player_in_chamber()) return;
        wait 0.05;
    }
}

// Starts the run clock and its live row, once: at the first split or when the
// start condition is met. The segment timer waits for a craft, the fire link or
// a portal entry (segment.segment_timer_portal).
shared_segment_clock_go()
{
    if(level.segment_clock_started) return;
    level.segment_clock_started = true;
    [[ level.segment_clock_start ]]();
    level thread shared_segment_live_row();
}

shared_segment_split(split)
{
    shared_segment_clock_go();

    // A split hidden in the Timer menu (split_shown) gets no row.
    if(split_shown(split))
    {
        practice_split_row_hud(level.segment_names[split], level.segment_row);
        level.segment_row++;
    }
    level.segment_next = split + 1;

    // The segment timer only times staff to staff.
    if(split >= SPLIT_ICE && split <= SPLIT_LIGHTNING)
    {
        level.segment_start_time = gettime();
        level.timer["segment"] settimerup(0);
    }
}

/*##############################################################################
                              Plane sync
##############################################################################*/
// Starts from F4B Church to Pre-Fire with the plane still flying: the plane is where a run has it, as if it spawned
// at the Plane Spawn time on the run clock (in a run, when round 7 ends, 8:45). Every lap of its path is the same
// (PLANE_LEAD_MS, PLANE_LOOP_MS), so only the time it has flown counts. A held start spawns it during setup and
// releases once it has flown that long (shared_plane_presync), Pre-Ice spawns it at its release. When the run clock
// starts, a short speed change takes out what is left (shared_plane_correct): the clock of a craft, portal or exit
// start starts a little after release. A Plane Spawn later than the clock start spawns it then, on the clock.

// Offers the Plane Shot, Plane Part and Plane Spawn rows (shared_add_item_rows) and applies Plane Shot. Call in the mode's segment.
shared_plane_option(segment)
{
    segment.plane_rows = true;
    segment.kill_plane = get_cfg_int("kill_plane");
    segment.plane_sync = !segment.kill_plane;
}

// Defaults of the plane rows. shot undefined: the mode has only Plane Spawn (the plane always flies).
shared_plane_defaults(settings_ar, shot)
{
    if(isdefined(shot))
    {
        settings_ar["kill_plane"] = shot;
        settings_ar["plane_part"] = shot;
    }
    settings_ar["plane_spawn"] = PLANE_SPAWN_RANDOM;
    return settings_ar;
}

shared_add_plane_spawn_row(menu)
{
    create_option(menu, "Plane Spawn: " + shared_plane_spawn_text(), ::shared_plane_spawn_step);
}

// Seconds the set Plane Spawn is past the base, or undefined for the base plus the poll's random.
shared_plane_spawn_offset()
{
    value = get_cfg_int("plane_spawn");
    if(value < 1 || value > PLANE_SPAWN_MAX) return undefined;
    if(value < PLANE_SPAWN_ZERO) return 0;
    return value - PLANE_SPAWN_ZERO;
}

// Menu action for Plane Spawn: random, then the base and each second later, back to random after the last.
shared_plane_spawn_step()
{
    self.menu.step_repeats = true;
    offset = shared_plane_spawn_offset();
    value = PLANE_SPAWN_ZERO;
    if(isdefined(offset)) value = PLANE_SPAWN_ZERO + offset + 1;
    if(value > PLANE_SPAWN_MAX) value = PLANE_SPAWN_RANDOM;
    self cfg_set_int("plane_spawn", value);
}

// Plane Spawn row value: the base and the poll's random, or the set time and its offset from the base.
shared_plane_spawn_text()
{
    base = practice_time_text_to_seconds(level.segment.plane_spawn_base);
    offset = shared_plane_spawn_offset();
    if(!isdefined(offset))
        return "^3random ^7(" + practice_seconds_to_time_text(base) + " +0-" + int(PLANE_SPAWN_POLL_MS / 1000) + "s)";
    return "^3" + practice_seconds_to_time_text(base + offset) + " ^7(+" + offset + "s)";
}

// At load: picks the Plane Spawn time. The plane waits for shared_plane_presync instead of a round change
// (shared_staff_biplane_drop_pieces, installed for every mode by the map's initialize hook).
shared_plane_sync_install()
{
    flag_init("shared_plane_go");
    flag_clear("shared_plane_go");
    level.shared_plane_spawn_ms = practice_time_text_to_seconds(level.segment.plane_spawn_base) * 1000;
    offset = shared_plane_spawn_offset();
    if(isdefined(offset))
        level.shared_plane_spawn_ms += offset * 1000;
    else
        level.shared_plane_spawn_ms += randomintrange(0, PLANE_SPAWN_POLL_MS + 1);
    level thread shared_plane_correct();
}

// Ms the run's plane has flown when the run clock starts (0 or less: it spawns after the clock start).
shared_plane_flown_at_clock()
{
    clock_s = shared_start_time_seconds();
    if(isdefined(level.segment.start_seconds_func)) clock_s = [[ level.segment.start_seconds_func ]]();
    return int(clock_s * 1000) - level.shared_plane_spawn_ms;
}

// Ms the plane must have flown when a held start's hold ends: its flight at the clock start, less the release's
// normal-speed wait, a lap less each time it is more than one (the path repeats).
shared_plane_hold_ms()
{
    hold_ms = shared_plane_flown_at_clock() - PLANE_RELEASE_MS;
    if(hold_ms > PLANE_LEAD_MS) hold_ms = PLANE_LEAD_MS + (hold_ms - PLANE_LEAD_MS) % PLANE_LOOP_MS;
    return hold_ms;
}

// Held starts (shared_held_start_install): the plane spawns as soon as the church zone opens, before the black screen,
// instead of after the setup. A run's plane is always on its loop at the clock start, so shared_plane_presync only
// flies it on to the run's spot. Not when the run's plane is still in its lead-in at release (that spot is not on the
// loop): it then spawns after the setup, as before.
shared_plane_spawn_early()
{
    if(!level.segment.plane_sync) return;
    // Installed from the mode's initialize, which can run before vanilla inits the flag.
    while(!isdefined(level.flag) || !isdefined(level.flag["initial_players_connected"])) wait 0.05;
    flag_wait("initial_players_connected");
    if(shared_plane_flown_at_clock() <= 0) return;
    if(shared_plane_hold_ms() < PLANE_LEAD_MS) return;
    shared_setup_trace("plane spawn before the setup");
    flag_set("shared_plane_go");
}

// Spawns the plane. hold (a held start, setup at timescale 10): returns once it is where the run's plane will be when
// the clock starts at release. When that spot is on the loop, the plane (spawned early by shared_plane_spawn_early, or
// now) flies on to it at PLANE_FAST_MPH once it is on its loop: at most half a loop of waiting after the lead-in,
// instead of up to a lead-in and a whole loop.
shared_plane_presync(hold)
{
    if(!level.segment.plane_sync) return;
    flown_ms = shared_plane_flown_at_clock();
    if(flown_ms <= 0)
    {
        shared_setup_trace("plane spawns on the clock, " + (0 - flown_ms) + " ms after its start");
        level thread shared_plane_spawn_on_clock();
        return;
    }
    shared_setup_trace("plane spawn, " + flown_ms + " ms of flight at the clock start");
    flag_set("shared_plane_go");
    if(!hold) return;

    hold_ms = shared_plane_hold_ms();
    deadline = gettime() + 5000;
    while(!isdefined(level.shared_plane_start) && gettime() < deadline) wait 0.05;
    if(!isdefined(level.shared_plane_start)) return;
    if(hold_ms < PLANE_LEAD_MS || !isdefined(level.shared_plane))
    {
        // The run's plane is still in its lead-in at release: wait for it at its own speed.
        while(gettime() - level.shared_plane_start < hold_ms) wait 0.05;
        return;
    }
    // The run's spot is on the loop. A plane still in its lead-in reaches the loop at its own speed first.
    while(gettime() - level.shared_plane_start < PLANE_LEAD_MS) wait 0.05;
    flown = gettime() - level.shared_plane_start;
    // On the loop: the path still to fly to the run's spot, at most one lap, flown at PLANE_FAST_MPH.
    ahead = (hold_ms - flown) % PLANE_LOOP_MS;
    if(ahead < 0) ahead += PLANE_LOOP_MS;
    shared_setup_trace("plane " + ahead + " ms of loop short of the run's plane, flying it fast");
    waited = int(ahead * PLANE_MPH / PLANE_FAST_MPH);
    level.shared_plane setspeedimmediate(PLANE_FAST_MPH);
    wait waited / 1000.0;
    level.shared_plane resumespeed(1000); // back to the path's own speed, as vanilla flies it
    // shared_plane_correct and the Plane Cycle Display read the path flown as the time since the spawn: moved back by
    // the path gained, or the correction makes it up a second time.
    level.shared_plane_start -= ahead - waited;
    level thread shared_plane_check_loop(hold_ms);
}

// Traces how far from the run's plane the plane reaches its next loop start, after the hold (a check for the logs).
shared_plane_check_loop(hold_ms)
{
    plane = level.shared_plane;
    plane endon("death");
    start = gettime();
    due = PLANE_LOOP_MS - (hold_ms - PLANE_LEAD_MS) % PLANE_LOOP_MS;
    plane shared_plane_wait_loop_node();
    shared_setup_trace("plane at its loop start " + (gettime() - start - due) + " ms after the run's plane");
}

// A Plane Spawn after the clock start: the plane spawns when the run clock reaches it.
shared_plane_spawn_on_clock()
{
    level endon("end_game");
    while(!isdefined(level.segment_start_seconds)) wait 0.05;
    while(gettime() - level.game_start_time < level.shared_plane_spawn_ms) wait 0.05;
    flag_set("shared_plane_go");
    level.shared_plane_synced = true; // spawned on the run's time: the Plane Cycle Display shows from its spawn
}

// Once the run clock runs and both the plane and the run's plane are past the lead-in, the gap is how far the plane
// is from where it should be on the loop. It catches up (PLANE_FAST_MPH) or falls back (PLANE_SLOW_MPH), whichever is
// quicker, then flies on at its path's speed. Its loop then stays lined up.
shared_plane_correct()
{
    level endon("end_game");
    while(!isdefined(level.segment_start_seconds) || !isdefined(level.shared_plane_start)) wait 0.05;
    plane = level.shared_plane;
    if(!isdefined(plane)) return;
    plane endon("death");
    while(true)
    {
        flown = gettime() - level.shared_plane_start;
        target = gettime() - level.game_start_time - level.shared_plane_spawn_ms;
        if(flown >= PLANE_LEAD_MS && target >= PLANE_LEAD_MS) break;
        wait 0.05;
    }
    shared_setup_trace("plane " + shared_plane_wrap(target - flown) + " ms behind the run's plane");
    plane shared_plane_shift(shared_plane_wrap(target - flown), 50);
    level.shared_plane_synced = true; // lined up: the Plane Cycle Display shows from here
}

// A gap in ms brought into one lap around 0: positive means behind (catch up), negative ahead (fall back).
shared_plane_wrap(gap_ms)
{
    gap_ms = gap_ms % PLANE_LOOP_MS;
    if(gap_ms < 0) gap_ms += PLANE_LOOP_MS;
    // Catching up runs 1 s per s, falling back 0.5 s per s: catch up as long as that is quicker.
    if(gap_ms * PLANE_MPH / (PLANE_FAST_MPH - PLANE_MPH) > (PLANE_LOOP_MS - gap_ms) * PLANE_MPH / (PLANE_MPH - PLANE_SLOW_MPH))
        gap_ms -= PLANE_LOOP_MS;
    return gap_ms;
}

// Call on the plane: makes up gap_ms of loop (wrapped), unless it is within tolerance_ms.
shared_plane_shift(gap_ms, tolerance_ms)
{
    if(gap_ms < tolerance_ms && gap_ms > 0 - tolerance_ms) return;
    if(gap_ms > 0)
    {
        self setspeedimmediate(PLANE_FAST_MPH);
        wait int(gap_ms * PLANE_MPH / (PLANE_FAST_MPH - PLANE_MPH)) / 1000.0;
    }
    else
    {
        self setspeedimmediate(PLANE_SLOW_MPH);
        wait int((0 - gap_ms) * PLANE_MPH / (PLANE_MPH - PLANE_SLOW_MPH)) / 1000.0;
    }
    self resumespeed(1000); // back to the path's own speed, as vanilla flies it
}

/*##############################################################################
                              Plane Cycle Display
##############################################################################*/
// HUD row Plane Cycle Display (plane_display): right of the cycle display, where the fire staff plane is on its path. "Plane Intro" counts its lead-in down from the spawn (PLANE_LEAD_MS), then "Plane Cycle 1", 2,
// ... each count a loop down (PLANE_LOOP_MS). A cycle starts when the plane reaches biplane_loop, so the display keeps
// to the real plane. With Plane Spawn sync it shows only once the plane is lined up with the run's plane
// (shared_plane_correct, or spawned on the run's time), numbered as the run's plane. Gone when the plane is shot.

// The row and the display: a mode where the plane can fly (its Plane Shot setting decides at load).
shared_plane_display_offered()
{
    if(!shared_mode_has_robot_cycles()) return false;
    return !isdefined(level.segment) || !level.segment.kill_plane;
}

// From the map's run hook, every mode: waits for the plane, then shows it until it is shot.
shared_plane_display()
{
    level endon("end_game");
    if(!shared_plane_display_offered()) return;
    while(!isdefined(level.shared_plane)) wait 0.05;
    plane = level.shared_plane;
    sync = isdefined(level.segment) && level.segment.plane_sync;
    while(sync && !is_true(level.shared_plane_synced) && isdefined(plane)) wait 0.05;
    if(!isdefined(plane)) return;

    // lap.cycle 0 is the lead-in, lap.start the gettime() the current one began.
    lap = spawnstruct();
    lap.cycle = 0;
    lap.start = level.shared_plane_start;
    if(sync)
    {
        run = gettime() - level.game_start_time - level.shared_plane_spawn_ms;
        lap.start = gettime() - run;
        if(run >= PLANE_LEAD_MS)
        {
            lap.cycle = int((run - PLANE_LEAD_MS) / PLANE_LOOP_MS) + 1;
            lap.start = gettime() - (run - PLANE_LEAD_MS) % PLANE_LOOP_MS;
        }
    }
    plane thread shared_plane_display_laps(lap);

    hud = undefined;
    shown = "";
    while(isdefined(plane) && !plane ent_flag("biplane_down"))
    {
        if(get_cfg_int("plane_display"))
        {
            if(!isdefined(hud))
            {
                hud = createServerFontString("default", 1.2);
                hud setpoint("LEFT", "LEFT", shared_plane_display_x(), -233); // level with the cycle display
                hud.alpha = .85;
                shown = "";
            }
            text = shared_plane_display_text(lap);
            if(text != shown) hud setTextUnlimited(text);
            shown = text;
        }
        else if(isdefined(hud))
        {
            hud destroy();
            hud = undefined;
        }
        wait 0.05;
    }
    if(isdefined(hud)) hud destroy();
}

// Call on the plane: each arrival at biplane_loop starts the next cycle. An arrival less than half a lap into the
// current one (a sync display that took the run clock's lap a moment early) only moves its start.
shared_plane_display_laps(lap)
{
    self endon("death");
    while(true)
    {
        self shared_plane_wait_loop_node();
        length = PLANE_LOOP_MS;
        if(lap.cycle == 0) length = PLANE_LEAD_MS;
        if(gettime() - lap.start > length / 2) lap.cycle++;
        lap.start = gettime();
    }
}

// Call on the plane: returns when it reaches biplane_loop, the loop's start
shared_plane_wait_loop_node()
{
    while(true)
    {
        self waittill("reached_node", node);
        if(isdefined(node) && isdefined(node.targetname) && node.targetname == "biplane_loop") return;
    }
}

// "Plane Intro | 9.5", "Plane Cycle 3 | 22.5": what is left of the lead-in or the loop, in tenths, 0.0 at the end.
shared_plane_display_text(lap)
{
    label = "Plane Cycle " + lap.cycle;
    left = PLANE_LOOP_MS - (gettime() - lap.start);
    if(lap.cycle == 0)
    {
        label = "Plane Intro";
        left = PLANE_LEAD_MS - (gettime() - lap.start);
    }
    return label + " | " + shared_story_tenths(left);
}

// Right of the cycle display's longest line in every language: its pipe's spot (shared_cycle_display_x) plus that
// line's width in the language's font.
shared_plane_display_x()
{
    switch(getdvar("language"))
    {
        case "polish":
        case "japanese":
        case "russian":
            return shared_cycle_display_x() + PLANE_DISPLAY_GAP_WIDE;
    }
    return shared_cycle_display_x() + PLANE_DISPLAY_GAP;
}

/*##############################################################################
                              Plane after release
##############################################################################*/
// For a start held in round 7: in a run the church opens in round 7 and the plane spawns when round 7 ends. Doors open
// at connect, so activate_zone_village_0 is set in round 1 and vanilla would spawn the plane on the setup's round skip,
// a round early. This waits for the first round end after the release instead. Install at load time.
shared_plane_after_release_install()
{
    level.shared_plane_after_release = true;
}

// OVERRIDE: maps\mp\zm_tomb_main_quest::staff_biplane_drop_pieces, every mode. Vanilla unless the mode times the
// spawn: Plane Spawn sync (shared_plane_sync_install) or the round end after the release
// (shared_plane_after_release_install). Notes the plane and its path's start for the sync and the Plane Cycle Display.
shared_staff_biplane_drop_pieces( a_staff_pieces )
{
    foreach ( staff_piece in a_staff_pieces )
    {
        staff_piece maps\mp\zm_tomb_craftables::craftable_waittill_spawned();
        staff_piece.origin = staff_piece.piecespawn.model.origin;
        staff_piece.piecespawn.model notify( "staff_piece_glow" );
        staff_piece.piecespawn.model ghost();
        staff_piece.piecespawn.model movez( -500, 0.05 );
    }

    flag_wait( "activate_zone_village_0" );
    //MODIFIED: Plane Spawn sync picks the moment (shared_plane_presync). After release: waits out the round released
    // into, not the one the doors opened in.
    if(isdefined(level.segment) && level.segment.plane_sync)
        flag_wait("shared_plane_go");
    else if(is_true(level.shared_plane_after_release))
    {
        shared_wait_story_release();
        cur_round = level.round_number;

        while ( level.round_number == cur_round )
            wait 1.0;
    }
    else
    {
        cur_round = level.round_number;

        while ( level.round_number == cur_round )
            wait 1.0;
    }
    //MODIFIED END

    s_biplane_pos = getstruct( "air_crystal_biplane_pos", "targetname" );
    vh_biplane = spawnvehicle( "veh_t6_dlc_zm_biplane", "air_crystal_biplane", "biplane_zm", s_biplane_pos.origin, s_biplane_pos.angles );
    vh_biplane ent_flag_init( "biplane_down", 0 );
    vh_biplane thread maps\mp\zm_tomb_main_quest::biplane_clue();
    e_fx_tag = getent( "air_crystal_biplane_tag", "targetname" );
    e_fx_tag moveto( vh_biplane.origin, 0.05 );
    e_fx_tag waittill( "movedone" );
    e_fx_tag linkto( vh_biplane, "tag_origin" );
    vh_biplane.health = 10000;
    vh_biplane setcandamage( 1 );
    vh_biplane setforcenocull();
    vh_biplane attachpath( getvehiclenode( "biplane_start", "targetname" ) );
    vh_biplane startpath();
    //MODIFIED: shared_plane_presync and shared_plane_correct time the flight from here.
    level.shared_plane = vh_biplane;
    level.shared_plane_start = gettime();
    //MODIFIED END
    s_biplane_pos structdelete();
    e_fx_tag setclientfield( "element_glow_fx", 1 );
    vh_biplane ent_flag_wait( "biplane_down" );
    vh_biplane playsound( "zmb_zombieblood_3rd_plane_explode" );

    foreach ( staff_piece in a_staff_pieces )
    {
        staff_piece.e_fx = spawn( "script_model", e_fx_tag.origin );
        staff_piece.e_fx setmodel( "tag_origin" );
        staff_piece.e_fx setclientfield( "element_glow_fx", 1 );
        staff_piece.e_fx moveto( staff_piece.origin, 5.0 );
    }

    playfx( level._effect["biplane_explode"], vh_biplane.origin );
    vh_biplane delete();
    e_fx_tag delete();
    a_staff_pieces[0].e_fx waittill( "movedone" );

    foreach ( staff_piece in a_staff_pieces )
    {
        staff_piece.e_fx delete();
        staff_piece.piecespawn.model show();
        staff_piece.piecespawn.model movez( 500, 0.05 );
        staff_piece.piecespawn.model waittill( "movedone" );
    }
}

/*##############################################################################
                              Segment split rows
##############################################################################*/
// A split row labelled label (segment.start_split_label) showing the run clock's start time. It takes the row of the
// split before the mode's first one, so later rows stay where they are in every mode.
shared_segment_start_row(label)
{
    row = level.segment_row - 1;
    if(row < 0)
    {
        row = level.segment_row;
        level.segment_row++;
    }
    practice_split_row_hud(label, row);
}

// Live time for the next split, one row below the last recorded split.
shared_segment_live_row()
{
    level endon("end_game");
    level.segment_running = practice_split_live_hud();
    while(true)
    {
        level.segment_running hud_set_point("TOPLEFT", "TOPLEFT", -63, 75 + level.segment_row * 16);
        level.segment_running setTextUnlimited(level.segment_names[split_next_shown(level.segment_next)] + game_time_string());
        wait 0.05;
    }
}

// Freezes the timers at game end. Freedom only counts if Samantha was released.
shared_segment_end()
{
    level waittill("end_game");
    // Console log of what the final time is built from.
    offset = 0;
    if(isdefined(level.segment_start_seconds)) offset = level.segment_start_seconds;
    print("O-Prac end of game: run clock " + game_time_string() + ", start offset " + offset + " s, Samantha released " + flag("ee_samantha_released"));
    if(!isdefined(level.segment_start_time)) return;
    segment = gettime() - level.segment_start_time;
    if(flag("ee_samantha_released"))
    {
        level.segment_running destroy();
        shared_segment_split(SPLIT_FREEDOM);
    }
    level.timer["segment"] setTextUnlimited(game_time_string(1, segment));
}

/*##############################################################################
                              Cycle display
##############################################################################*/
// HUD text of level.cycle_string beside the game's Musical Parts title.
shared_cycle_display_create()
{
    // The menu toggle and a mode's start can both create it, keep one.
    if(isdefined(level.cycle_display)) level.cycle_display destroy();
    level.cycle_display = createServerFontString("default", 1.2);
	// Level with the Musical Parts title, a pipe after it.
	level.cycle_display setpoint("LEFT", "LEFT", shared_cycle_display_x(), -233);
	level.cycle_display.alpha = .85;
	level.cycle_display setTextUnlimited(CYCLE_DISPLAY_PIPE + level.cycle_string);
}

// X of the pipe: the localized Musical Parts title's end plus one space of the language's font, so the gaps before and
// after the pipe match. Title ends in hud units at 16:9: English -7.3, French and Spanish 8.0, German -22.0, Italian
// -5.3, Polish 5.0, Japanese 21.3, Russian 37.7. A space is 3.7 units in the Latin font, about 6.5 in the one Polish,
// Japanese and Russian use. Other aspect ratios are unmeasured.
shared_cycle_display_x()
{
	switch(getdvar("language"))
	{
		case "french":   return 12;
		case "spanish":  return 12;
		case "german":   return -18;
		case "italian":  return -1;
		case "polish":   return 12;
		case "japanese": return 28;
		case "russian":  return 44;
	}
	return -3; // english (-4 gives 8 px before the pipe and 11 after at 1440p)
}

shared_toggle_cycle_display()
{
    setting = "cycle_tracker";
    new_status = 1 - get_cfg_int(setting);
    level.mode_cfg[setting] = new_status;
    write_config(level.mode_cfg, level.mode_cfg_str);
    if(new_status) level thread shared_cycle_display_create();
    else if(isdefined(level.cycle_display)) level.cycle_display destroy();
    self refresh_menu();
}

/*##############################################################################
                              Setup helpers
##############################################################################*/
// Shoots down the plane once it has spawned.
shared_kill_plane()
{
    plane = getentarray( "air_crystal_biplane", "targetname" );
    while(plane.size < 2)
    {
        wait 1;
        plane = getentarray( "air_crystal_biplane", "targetname" );
    }

    plane[0] dodamage( 66666, plane[0].origin, self);
    plane[0] ent_flag_set( "biplane_down" );
    level notify( "biplane_down" );
}

// Powers only the named generators (start_bunker, tank_trench, mid_trench, nml_right, nml_left, church) as
// shared_power_all_generators does, with no round 10 hold.
shared_power_generators(keys)
{
    foreach(key in keys)
        level.zone_capture.zones["generator_" + key] shared_power_generator();
}

// Powers generator self fully and hands it to the players
shared_power_generator()
{
    self maps\mp\zm_tomb_capture_zones::set_player_controlled_area();
    self.n_current_progress = 100;
    self maps\mp\zm_tomb_capture_zones::generator_state_power_up();
    level setclientfield( self.script_noteworthy, self.n_current_progress / 100 );
}

// Robot head starts: vanilla's eject from an exit tube of robot's head (tube script_int is the robot), landing on
// foot. False if the robot has no tube.
shared_robot_head_eject(robot, foot)
{
    tube = undefined;
    foreach(s in getstructarray("giant_robot_head_exit_trigger", "script_noteworthy"))
        if(!isdefined(tube) && isdefined(s.script_int) && s.script_int == robot && isdefined(s.unitrigger_stub)) tube = s;
    if(!isdefined(tube))
    {
        shared_setup_trace("robot head: no exit tube for robot " + robot);
        return false;
    }
    self.teleport_initial_origin = foot;
    self.in_giant_robot_head = robot;
    tube.unitrigger_stub.is_available = 0;
    level thread maps\mp\zm_tomb_giant_robot::init_player_eject_logic(tube.unitrigger_stub, self);
    shared_setup_trace("robot head: ejected from robot " + robot + ", landing at " + foot);
    return true;
}

/*##############################################################################
                              Story VO (every segment start)
##############################################################################*/
// Story lines are Samantha's and the narration that take story_vo_playing, mute the players or hold sam_talking.
// A run has heard some of them by the start, and they decide when a later line (a clue, the Maxis drone intro) can
// take the flag, so a segment must not play them again. Two rules cover every start:
//   - Lines from before round 7 never play: game start and round 1 and 2 end narration, Samantha's round 7 intro
//     (the round skip jumps from round 1), the first box sighting. samantha_intro_done waits for the release.
//   - Until the release, a line whose trigger fires is one the route has heard: the setup replays the route (finds,
//     puzzles, crafts, soul boxes, generators, EE steps), so the line is marked played and stays silent. Counters
//     still advance (Samantha's next puzzle line per element is the one the run would hear).
// At the release (segment.story_release) samantha_intro_done is set, as round 7 does in a run, and the one-shot
// lines a run hears without a setup trigger are marked played (first staff piece, soul box Richtofen, chamber when
// the mound is open with the gramophone in hand). No clue is assumed played: the 5 minute clue cooldown starts at 0.
// Clues whose step the route has done are in level.shared_story_heard (set by shared_give_start_items). After the release
// everything is vanilla.
shared_story_segment_install()
{
    level.shared_story_heard = [];
    replacefunc( maps\mp\zm_tomb_vo::game_start_solo_vo, ::shared_story_game_start );
    replacefunc( maps\mp\zm_tomb_vo::round_one_end_solo_vo, ::shared_story_no_line );
    replacefunc( maps\mp\zm_tomb_vo::round_two_end_solo_vo, ::shared_story_no_line );
    replacefunc( maps\mp\zm_tomb_vo::wait_and_play_first_magic_box_seen_vo, ::shared_story_no_line_arg );
    level thread shared_story_release();
}

// Every mode: vanilla's lines, silent while shared_story_live is false, noting who speaks for the Story VO HUD.
// With no segment start they are always live.
shared_story_lines_install()
{
    replacefunc( maps\mp\zm_tomb_vo::watch_one_shot_samantha_line, ::shared_story_find_line );
    replacefunc( maps\mp\zm_tomb_vo::say_puzzle_completion_line, ::shared_story_puzzle_line );
    replacefunc( maps\mp\zm_tomb_vo::run_staff_crafted_vo, ::shared_story_staff_crafted );
    replacefunc( maps\mp\zm_tomb_vo::tomb_drone_built_vo, ::shared_story_drone_built );
    replacefunc( maps\mp\zm_tomb_vo::richtofenrespondvoplay, ::shared_story_richtofen );
    replacefunc( maps\mp\zm_tomb_capture_zones::all_zones_captured_vo, ::shared_story_all_zones );
    replacefunc( maps\mp\zm_tomb_ee_main::ee_samantha_say, ::shared_story_ee_say );
}

// At the release: applies the quote skip lock, marks the one-shot lines played and makes story VO live.
shared_story_release()
{
    shared_wait_story_release();
    // The lock goes in before samantha_intro_done, so no clue or chamber line can take the flag first
    lock = shared_quote_lock();
    if(lock != QUOTE_LOCK_NONE) flag_set("story_vo_playing");
    if(lock != QUOTE_LOCK_NONE) level.shared_story_stuck = true; // the Story VO panel shows STUCK
    if(lock == QUOTE_LOCK_FULL)
    {
        level.shared_story_full = true;
        level.sam_talking = 1;
        maps\mp\zm_tomb_vo::set_players_dontspeak(1);
    }
    level.sam_staff_line_played = 1;
    // Chamber line: heard once the mound is fully open with the gramophone back in hand. Gramophone left at the
    // mound, or a closed mound: still ahead, native.
    if(level.segment.open_mound && !level.segment.leave_gramophone) level.sam_chamber_line_played = 1;
    flag_set("vo_soul_box_intro_played");
    flag_set("vo_soul_box_continue_played");
    level.shared_story_live = true;
    flag_set("samantha_intro_done");
    print("O-Prac story VO live: puzzle lines " + shared_story_puzzle_counts() + ", quote lock " + lock + "\n");
}

// True when the mode offers the quote skip lock as a setting: starts after round 8, where the run's lock (rounds 7
// and 8) may be behind them, choose none, partial or full. A lock leaves the Maxis drone intro waiting forever, so
// maxis_crafted_intro_done stays clear and every maxissay line (step 4 hole, Freedom) is skipped. These starts are
// built from shared_segment_item_defaults, which holds the key (no segment.round: the start skips to round 10 after
// its release). A start on round 8 or earlier performs the lock itself and never has it, whatever its cfg holds.
shared_quote_lock_option()
{
    if(!isdefined(level.segment) || !isdefined(level.mode_cfg) || !isdefined(level.mode_cfg["quote_lock"])) return false;
    return !isdefined(level.segment.round) || level.segment.round > 8;
}

// Read once, at its first use (the drone craft or the release), so a row changed later applies on restart
shared_quote_lock()
{
    if(!isdefined(level.shared_quote_lock))
    {
        level.shared_quote_lock = QUOTE_LOCK_NONE;
        if(shared_quote_lock_option()) level.shared_quote_lock = get_cfg_int("quote_lock");
    }
    return level.shared_quote_lock;
}

// Marks that the mode has the quote lock row (built in Voice Lines by shared_build_voice_menu). no_full: only none or
// partial, the mode clamps a saved full (shared_quote_lock_no_full). menu is unused.
shared_add_quote_lock_row(menu, no_full)
{
    level.shared_quote_lock_row = undefined;
    if(!shared_quote_lock_option()) return;
    level.shared_quote_lock_row = is_true(no_full);
}

// A saved full lock reads as partial (call after mode_cfg_load).
shared_quote_lock_no_full()
{
    if(get_cfg_int("quote_lock") == QUOTE_LOCK_FULL) level.mode_cfg["quote_lock"] = QUOTE_LOCK_PARTIAL;
}

shared_story_puzzle_counts()
{
    text = "";
    for(i = 1; i <= 4; i++)
    {
        count = 0;
        if(isdefined(level.puzzle_completion_lines_count) && isdefined(level.puzzle_completion_lines_count[i])) count = level.puzzle_completion_lines_count[i];
        text = text + count + " ";
    }
    return text;
}

// game_start_solo_vo: start_narrative_vo muted the players 10 s before it, the vanilla line unmutes them
shared_story_game_start()
{
    // A full quote skip lock already in (Pre-Ice releases before its round logic starts) keeps everyone muted
    if(shared_story_live() && shared_quote_lock() == QUOTE_LOCK_FULL) return;
    maps\mp\zm_tomb_vo::set_players_dontspeak(0);
}

shared_story_no_line()
{
}

shared_story_no_line_arg(arg)
{
}

// watch_one_shot_samantha_line (gramophone, master and first record finds): a find during setup was heard
shared_story_find_line(str_line, str_notify)
{
    while(true)
    {
        level waittill(str_notify, e_play_on);
        if(!isdefined(e_play_on)) continue;
        if(!shared_story_live()) return;
        maps\mp\zm_tomb_vo::set_players_dontspeak(1);
        played = maps\mp\zm_tomb_vo::samanthasay(str_line, e_play_on);
        maps\mp\zm_tomb_vo::set_players_dontspeak(0);
        if(played) return;
    }
}

// say_puzzle_completion_line: a puzzle the setup solves counts its line without playing it
shared_story_puzzle_line(n_element_enum)
{
    live = shared_story_live();
    level notify("quest_progressed");
    wait 4;
    if(level.puzzle_completion_lines_count[n_element_enum] >= level.puzzle_completion_lines[n_element_enum].size) return;
    str_line = level.puzzle_completion_lines[n_element_enum][level.puzzle_completion_lines_count[n_element_enum]];
    level.puzzle_completion_lines_count[n_element_enum]++;
    if(!live) return;
    maps\mp\zm_tomb_vo::set_players_dontspeak(1);
    level maps\mp\zm_tomb_vo::samanthasay(str_line, self);
    maps\mp\zm_tomb_vo::set_players_dontspeak(0);
}

// run_staff_crafted_vo (self = the crafter): a staff the setup crafts was heard
shared_story_staff_crafted(str_sam_line)
{
    if(!shared_story_live()) return;
    wait 1;
    while(is_true(self.isspeaking)) wait_network_frame();

    if(level.n_staffs_crafted == 4)
        self maps\mp\zm_tomb_vo::all_staffs_crafted_vo();
    else if(isdefined(str_sam_line))
    {
        shared_vo_take("SAMANTHA");
        maps\mp\zm_tomb_vo::set_players_dontspeak(1);
        shared_vo_story_sam(str_sam_line, self, 1);
        maps\mp\zm_tomb_vo::set_players_dontspeak(0);
        shared_vo_release();
    }
}

// tomb_drone_built_vo (self = the crafter): a drone the setup crafts had its Maxis intro, which maxissay needs
shared_story_drone_built(s_craftable)
{
    if(s_craftable.weaponname != "equip_dieseldrone_zm") return;
    if(!shared_story_live())
    {
        // Under a quote skip lock the run's intro never got the flag: it is still waiting
        if(shared_quote_lock() == QUOTE_LOCK_NONE) flag_set("maxis_crafted_intro_done");
        return;
    }
    shared_vo_take("MAXIS");
    maps\mp\zm_tomb_vo::set_players_dontspeak(1);
    shared_vo_says("MAXIS");
    wait 1;
    foreach(vox_line in array("vox_maxi_maxis_drone_1_0", "vox_maxi_maxis_drone_4_0"))
    {
        e_vo_origin = maps\mp\zm_tomb_vo::get_speaking_location_maxis_drone(self, s_craftable);
        e_vo_origin playsoundwithnotify(vox_line, "sound_done" + vox_line);
        e_vo_origin waittill("sound_done" + vox_line);
        e_vo_origin delete();
        wait 1;
    }
    if(isdefined(self) && self.character_name == "Richtofen")
    {
        shared_vo_says("RICHTOFEN");
        vox_line = "vox_plr_2_maxis_drone_5_0";
        self playsoundwithnotify(vox_line, "sound_done" + vox_line);
        self waittill("sound_done" + vox_line);
    }
    maps\mp\zm_tomb_vo::set_players_dontspeak(0);
    shared_vo_release();
    flag_set("maxis_crafted_intro_done");
}

// richtofenrespondvoplay (soul box start, continue, first and last box done, beacon): heard if called in setup
shared_story_richtofen(vox_category, b_richtofen_first, str_flag)
{
    if(!isdefined(b_richtofen_first)) b_richtofen_first = 0;
    if(!shared_story_live())
    {
        if(isdefined(str_flag)) flag_set(str_flag);
        return;
    }
    if(flag("story_vo_playing")) return;
    flag_set("story_vo_playing");
    shared_vo_hold(self shared_vo_name());
    maps\mp\zm_tomb_vo::set_players_dontspeak(1);

    // Vanilla order: Richtofen first when asked, else the caller first, others within 800 units
    if(self.character_name == "Richtofen")
    {
        if(b_richtofen_first)
        {
            self shared_story_plr_line(vox_category);
            wait 0.5;
            self shared_story_richtofen_others(vox_category, false, false);
        }
        else
        {
            self shared_story_richtofen_others(vox_category, false, true);
            if(isdefined(self)) self shared_story_plr_line(vox_category);
        }
    }
    else if(b_richtofen_first)
    {
        self shared_story_richtofen_others(vox_category, true, true);
        if(isdefined(self)) self shared_story_plr_line(vox_category);
    }
    else
    {
        self shared_story_plr_line(vox_category);
        wait 0.5;
        self shared_story_richtofen_others(vox_category, true, false);
    }

    if(isdefined(str_flag)) flag_set(str_flag);
    maps\mp\zm_tomb_vo::set_players_dontspeak(0);
    shared_vo_release();
}

shared_story_plr_line(vox_category)
{
    shared_vo_says(self shared_vo_name());
    str_vox_line = "vox_plr_" + self.characterindex + "_" + vox_category + "_0";
    self playsoundwithnotify(str_vox_line, "rich_done");
    self waittill("rich_done");
}

// The other players near self who are (richtofen true) or are not (false) Richtofen say their line, pause after each
shared_story_richtofen_others(vox_category, richtofen, pause)
{
    foreach(player in getplayers())
    {
        if((player.character_name == "Richtofen") != richtofen || distance2d(player.origin, self.origin) >= 800) continue;
        player shared_story_plr_line(vox_category);
        if(pause) wait 0.5;
    }
}

// all_zones_captured_vo: generators the setup powers were heard
shared_story_all_zones()
{
    flag_wait("all_zones_captured");
    if(!shared_story_live()) return;
    // Vanilla order: the players are blocked before the flag is taken. The line itself is an ordinary quote (isspeaking).
    who = shared_vo_crew();
    q = shared_vo_queue(who);
    flag_waitopen("story_vo_playing");
    level.shared_vo_mute_who = who;
    maps\mp\zm_tomb_vo::set_players_dontspeak(1);
    flag_set("story_vo_playing");
    shared_vo_unqueue(q);
    level.shared_vo_quotes = true;
    e_speaker = maps\mp\zm_tomb_capture_zones::get_closest_player_to_richtofen();
    if(isdefined(e_speaker))
    {
        shared_vo_says(e_speaker shared_vo_name());
        level.shared_vo_quoter = e_speaker; // its hold can be the silent 15 s
        e_speaker maps\mp\zm_tomb_vo::set_player_dontspeak(0);
        e_speaker maps\mp\zombies\_zm_audio::create_and_play_dialog("zone_capture", "all_generators_captured");
        e_speaker waittill_any("done_speaking", "disconnect");
    }
    e_richtofen = maps\mp\zm_tomb_capture_zones::get_player_named("Richtofen");
    if(isdefined(e_richtofen))
    {
        e_richtofen maps\mp\zm_tomb_vo::set_player_dontspeak(0);
        e_richtofen maps\mp\zombies\_zm_audio::create_and_play_dialog("zone_capture", "all_generators_captured");
    }
    maps\mp\zm_tomb_vo::set_players_dontspeak(0);
    shared_vo_release();
}

// ee_samantha_say (EE step announcements, portal souls, freedom): a step the setup runs was heard
shared_story_ee_say(str_vox)
{
    if(!shared_story_live()) return;
    shared_vo_take("SAMANTHA");
    maps\mp\zm_tomb_vo::set_players_dontspeak(1);
    shared_vo_story_sam(str_vox, get_players()[0]);
    maps\mp\zm_tomb_vo::set_players_dontspeak(0);
    shared_vo_release();
}

/*##############################################################################
                              Maxis Quote Skip
##############################################################################*/
// Gens 1, 2, 3 and 5. Gen 4 (Juggernog) stays off: the plane / Panzer route powers it in round 8.
shared_quoteskip_generators()
{
    shared_power_generators(array("start_bunker", "tank_trench", "mid_trench", "nml_left"));
}

// What every quote skip start carries: the mound discs, the ice disc, one ice part, and robots already seen and shot
// (no first-time robot quotes).
shared_quoteskip_items()
{
    self maps\mp\zombies\_zm_craftables::player_get_craftable_piece("gramophone", "vinyl_player");
    self maps\mp\zombies\_zm_craftables::player_get_craftable_piece("gramophone", "vinyl_master");
    self maps\mp\zombies\_zm_craftables::player_get_craftable_piece("gramophone", "vinyl_ice");
    self maps\mp\zombies\_zm_craftables::player_get_craftable_piece("elemental_staff_water", "upper_staff");
    level.giant_robot_discovered = 1;
    level.shoot_robot_vo = 1;
}

// Drops zombie blood where the kill-th player kill from now dies, given up if the round ends first. Needs
// shared_kill_watch running.
shared_blood_on_kill(kill)
{
    level endon("end_game");
    level endon("end_of_round");
    origin = undefined;
    for(i = 0; i < kill; i++) level waittill("shared_player_kill", origin);
    level thread maps\mp\zombies\_zm_powerups::specific_powerup_drop("zombie_blood", origin);
}

// Kills every AI of the team, Panzers included.
shared_kill_zombies(team)
{
    zombies = getaiarray(team);
    if(!isdefined(zombies)) return;
    foreach(zombie in zombies)
        if(isdefined(zombie)) zombie dodamage(zombie.health + 666, zombie.origin);
}

// level notify shared_player_kill(origin) for every zombie a player kills. Start it once.
shared_kill_watch()
{
    level endon("end_game");
    if(is_true(level.shared_kill_watch_on)) return;
    level.shared_kill_watch_on = true;
    while(true)
    {
        foreach(zombie in getaiarray(level.zombie_team))
        {
            if(is_true(zombie.shared_kill_watched)) continue;
            zombie.shared_kill_watched = true;
            zombie thread shared_kill_watch_death();
        }
        wait 0.05;
    }
}

shared_kill_watch_death()
{
    self waittill("death", attacker);
    if(isdefined(attacker) && isplayer(attacker) && isdefined(self)) level notify("shared_player_kill", self.origin);
}

// Infinite Sprint row. A cheat dvar, set from the server script.
shared_quoteskip_sprint()
{
    setdvar("player_sprintUnlimited", get_cfg_int("qs_sprint"));
}

// The tablet picked up at the bunker and not cleaned yet (vanilla bunker_trigger_thread, stage 0 -> 1)
shared_tablet_carried_dirty()
{
    self shared_tablet_take();
    self.sq_one_inch_punch_stage++;
    self setclientfieldtoplayer( "player_tablet_state", 2 );
}

// Takes this player's tablet off the bunker table: binds the next tablet to the player and starts the vanilla watch threads
shared_tablet_take()
{
    while(!isDefined(level.n_tablets_remaining) || !isDefined(self.sq_one_inch_punch_stage)) wait 0.05;
    self.sq_one_inch_punch_tablet_num = level.n_tablets_remaining;
    self thread maps\mp\zm_tomb_ee_side::sq_one_inch_punch_disconnect_watch();
    self thread maps\mp\zm_tomb_ee_side::sq_one_inch_punch_death_watch();
    m_tablet = getent( "tablet_bunker_" + level.n_tablets_remaining, "targetname" );
    if(isdefined(m_tablet)) m_tablet delete();
    level.n_tablets_remaining--;
}

// Opens the soul box nearest origin (its first soul starts the box and its animation, as box_footprint_think does)
// and sets it to souls
shared_prefill_soul_box(origin, souls)
{
    box = shared_nearest_soul_box(origin);
    if(!isdefined(box)) return;
    box shared_prefill_box(self, souls);
}

shared_nearest_soul_box(origin)
{
    box = undefined;
    foreach(ent in getentarray("foot_box", "script_noteworthy"))
        if(!isdefined(box) || distancesquared(ent.origin, origin) < distancesquared(box.origin, origin)) box = ent;
    return box;
}

// Box self: the first soul opens it (vanilla), then the count jumps to souls.
shared_prefill_box(player, souls)
{
    self notify("soul_absorbed", player);
    wait 0.05;
    self.n_souls_absorbed = souls;
}

// Fills boxes one frame apart and waits up to 10 s for them to finish. Vanilla box_footprint_think counts one soul
// per notify and finishes at SOUL_BOX_SOULS, so one notify after one short of it runs the box's own completion
// (removal, challenge stat, VO). A full box finishes natively (rise, stat, Richtofen's line, deleted) about 5 s later.
shared_fill_soul_boxes(boxes)
{
    foreach(box in boxes)
    {
        box.n_souls_absorbed = SOUL_BOX_SOULS - 1;
        box notify("soul_absorbed", self);
        wait 0.05;
    }
    for(t = 0; t < 200 && shared_soul_box_remaining(boxes); t++) wait 0.05;
}

shared_soul_box_remaining(boxes)
{
    foreach(box in boxes)
        if(isdefined(box)) return true;
    return false;
}

// The nearest path node at least 64 units from the box, else a spot above it.
shared_soul_box_node(origin)
{
    nodes = getnodesinradiussorted(origin, 256, 64, 128, "pathnodes");
    if(!nodes.size) nodes = getnodesinradiussorted(origin, 512, 64, 128, "pathnodes");
    if(nodes.size) return nodes[0].origin;
    return origin + (0, 0, 40);
}

// Seconds as m:ss.t, the tenths rounded.
shared_clock_tenths_text(seconds)
{
    return practice_seconds_to_time_text(int(seconds)) + "." + int((seconds - int(seconds)) * 10 + 0.5) % 10;
}

shared_quoteskip_defaults()
{
    settings_ar = [];
    settings_ar["qs_sprint"] = 1;
    settings_ar["stg_start"] = STG_NO;
    settings_ar["headshot_reward"] = 0;
    settings_ar = shared_start_time_defaults(settings_ar);
    settings_ar = shared_part_defaults(settings_ar);
    settings_ar = shared_segment_item_defaults(settings_ar);
    settings_ar["quote_lock"] = undefined; // the lock is what these modes practise (shared_quote_lock_option)
    settings_ar = shared_schedule_defaults(settings_ar);
    settings_ar = shared_relay_defaults(settings_ar, false);
    settings_ar = shared_robot_defaults(settings_ar, FOOT_LEFT);
    settings_ar = shared_disc_defaults(settings_ar, 1);
    return settings_ar;
}

// A spot 90 units from generator name toward its nearest craft table, facing the generator
shared_gen_spot(name)
{
    gen = level.zone_capture.zones[name];
    table = shared_nearest_open_table(gen.origin);
    dir = vectornormalize((table.origin[0] - gen.origin[0], table.origin[1] - gen.origin[1], 0));
    spot = spawnstruct();
    spot.origin = groundpos(gen.origin + dir * 90 + (0, 0, 40));
    angles = vectortoangles(gen.origin - spot.origin);
    spot.angles = (0, angles[1], 0);
    return spot;
}

// The open craft table stub nearest origin
shared_nearest_open_table(origin)
{
    table = undefined;
    foreach(stub in level.a_uts_craftables)
    {
        if(stub.equipname != "open_table") continue;
        if(!isdefined(table) || distancesquared(stub.origin, origin) < distancesquared(table.origin, origin))
            table = stub;
    }
    return table;
}

/*##############################################################################
                              Segment start state and items
##############################################################################*/
// Powers every generator and holds off the round 10 generator attack.
shared_power_all_generators()
{
    generators = getstructarray("s_generator", "targetname");
    foreach(gen in generators)
        gen shared_power_generator();

    // A capture in progress over the round 10 change skips that round's attack
    while(level.round_number < 10) wait 0.05;
    flag_set("zone_capture_in_progress");
    while(level.round_number < 11) wait 0.05;
    flag_clear("zone_capture_in_progress");
}

// At the next round start, sets the point-based drop target and self's score total to random values near a run's.
shared_pointbased_drops()
{
	level waittill("start_of_round");
	wait 1;
#ifdef PRAC_DEV
	pointlog_note_set("before"); // the point log leaves this made-up total out of its legs
#endif
	level.score_to_drop = 33000 + randomint(1000);
	p_score = int(level.score_to_drop / 10) * 10;
	self.score_total = p_score - 1000 - (randomint(200) * 10);
	level.zombie_vars["zombie_powerup_drop_increment"] = 5004.53758257;
	level.zombie_vars["zombie_drop_item"] = 0;
#ifdef PRAC_DEV
	pointlog_note_set("after");
#endif
}

// Shows the wallbuy chalk a run has bought from: MP40 and claymore, plus 5% B23R, else AK74u when show_ak.
shared_wallbuy_outlines(show_ak)
{
    p1 = getPlayers()[0];
	goat = randomint(100) < 5;

    for( i = 0; i < level._spawned_wallbuys.size; i++)
    {
		wep = level._spawned_wallbuys[i].zombie_weapon_upgrade;
        if(wep == "mp40_zm" || wep == "claymore_zm")
            level._spawned_wallbuys[i].trigger_stub maps\mp\zombies\_zm_weapons::show_all_weapon_buys( p1, maps\mp\zombies\_zm_weapons::get_weapon_cost( wep ), maps\mp\zombies\_zm_weapons::get_ammo_cost( wep ), 0 );

		if(wep == "beretta93r_zm" && goat)
			level._spawned_wallbuys[i].trigger_stub maps\mp\zombies\_zm_weapons::show_all_weapon_buys( p1, maps\mp\zombies\_zm_weapons::get_weapon_cost( wep ), maps\mp\zombies\_zm_weapons::get_ammo_cost( wep ), 0 );
		if(wep == "ak74u_zm" && !goat && show_ak)
			level._spawned_wallbuys[i].trigger_stub maps\mp\zombies\_zm_weapons::show_all_weapon_buys( p1, maps\mp\zombies\_zm_weapons::get_weapon_cost( wep ), maps\mp\zombies\_zm_weapons::get_ammo_cost( wep ), 0 );
    }

}

// Gives self a shovel.
shared_shovel()
{
    n_player = self getentitynumber() + 1;
    self.dig_vars["has_shovel"] = 1;
    level setclientfield( "shovel_player" + n_player, 1 );

    // Remove the lower spawn-room shovel and its pickup prompt together.
    foreach(stub in arraycopy(level._unitriggers.trigger_stubs))
    {
        if(!isDefined(stub) || !isDefined(stub.e_shovel)) continue;
        if(distance(stub.e_shovel.origin, (2486, 5286, -368)) > 128) continue;
        stub.e_shovel delete();
        maps\mp\zombies\_zm_unitrigger::unregister_unitrigger(stub);
    }
}

// Waits for the Ice crystal on its plinth, then gives the Wind parts, the Ice gem (unless with_gem is false: it stays
// on its plinth for the Ice gem visit) and the ice_parts of the Ice staff.
shared_give_wind_ice_parts(ice_parts, with_gem = true)
{
    // Taking a crystal deletes its model, so the native plinth watcher stores it first.
    plinth = getent("crystal_plinth4", "targetname");
    while(!isDefined(plinth.v_staff)) wait 0.05;

    foreach(name in array("upper_staff", "middle_staff", "lower_staff"))
        self maps\mp\zombies\_zm_craftables::player_get_craftable_piece("elemental_staff_air", name);
    if(with_gem) self maps\mp\zombies\_zm_craftables::player_get_craftable_piece("elemental_staff_water", "gem");
    foreach(name in ice_parts)
    {
        self maps\mp\zombies\_zm_craftables::player_get_craftable_piece("elemental_staff_water", name);
        // Out of vanilla's dig list, so a snow dig cannot turn it up again.
        if(!isdefined(level.ice_staff_pieces)) continue;
        foreach(piece in arraycopy(level.ice_staff_pieces))
            if(isdefined(piece.piecename) && piece.piecename == name) arrayremovevalue(level.ice_staff_pieces, piece);
    }
}

// Gives the items every segment start has, plus the conditional ones its Items menu declares. Uncollected items are
// placed by shared_part_location. Each mode's setup handles the crystals.
shared_give_start_items()
{
    // segment.ice_parts: only these ice parts, the rest stay in the snow digs.
    ice_parts = array("upper_staff", "middle_staff", "lower_staff");
    if(isdefined(level.segment.ice_parts)) ice_parts = level.segment.ice_parts;
    self shared_give_wind_ice_parts(ice_parts);

    // The Ice route has settings for the plane and R2L parts.
    ice_route = level.segment.ice_route;

    // Panzer, plane and Gen 6 fire parts. Their clues are behind the route.
    level.shared_story_heard["sam_clue_mechz"] = true;
    level.shared_story_heard["sam_clue_zonecap"] = true;
    self maps\mp\zombies\_zm_craftables::player_get_craftable_piece("elemental_staff_fire", "upper_staff");
	if(!level.segment.plane_rows || get_cfg_int("plane_part"))
    self maps\mp\zombies\_zm_craftables::player_get_craftable_piece("elemental_staff_fire", "middle_staff");
	self maps\mp\zombies\_zm_craftables::player_get_craftable_piece("elemental_staff_fire", "lower_staff");

    // R2L part. The mound and church parts are never collected by a segment start.
    if(!ice_route || get_cfg_int("r2l"))
        self maps\mp\zombies\_zm_craftables::player_get_craftable_piece("elemental_staff_lightning", "upper_staff");

    self maps\mp\zombies\_zm_craftables::player_get_craftable_piece("equip_dieseldrone_zm", "brain");
    self shared_give_collected_items();
    if(shared_drone_crafted()) self shared_craft_maxis_drone();
}

// Gives every disc, Maxis part and shield part whose location setting is "collected".
// Full Game gives them at the black screen, segment starts in shared_give_start_items.
shared_give_collected_items()
{
    foreach(key in shared_item_keys())
    {
        if(!shared_item_collected(key)) continue;
        part = shared_item_info(key);
        self maps\mp\zombies\_zm_craftables::player_get_craftable_piece(part.craftable, part.piece);
    }
}

// Crafts the Maxis drone on the workbench in the tunnel behind Gen 4 (the open
// table nearest that generator) and gives it to the player, the way a native
// craft and pickup there would. Its three parts must be in the shared inventory.
shared_craft_maxis_drone()
{
    gen4 = level.zone_capture.zones["generator_nml_right"];
    table = shared_nearest_open_table(gen4.origin);
    print("O-Prac: crafting the Maxis drone at " + table.origin + "\n");

    // Offer the drone on that table, as the native prompt does, and craft it.
    // player_craft moves the drone's craftable data onto the table.
    table.a_uts_open_craftables_available = array(maps\mp\zombies\_zm_craftables::find_craftable_stub("equip_dieseldrone_zm"));
    table.n_open_craftable_choice = 0;
    self maps\mp\zombies\_zm_craftables::player_craft(table.craftablespawn);

    // Native order: validation records the pickup table, the crafted callback
    // places the stand, then the purchase gives the drone.
    level.quadrotor_status.pickup_trig = table;
    table [[table.craftablestub.onfullycrafted]]();
    // segment.drone_on_table: left crafted and ready on the table, off cooldown
    if(is_true(level.segment.drone_on_table)) return;
    pickup = spawn("trigger_radius_use", table.origin, 0, 32, 64);
    pickup.stub = table;
    pickup setinvisibletoall();
    pickup maps\mp\zm_tomb_craftables::setup_quadrotor_purchase(self);
    pickup delete();
}

/*##############################################################################
                              Panzer and Templar schedule
##############################################################################*/
// Panzers come on round 8, then every 4-5 rounds. Templars on round 10, then
// every 3-5 rounds. The gaps to the 2nd and 3rd come from the Panzer 2/3 and
// Templar II/III settings, else random, and count from when the previous one
// actually came. Segment starts assume the route's skip (a generator capture in
// progress over the round change) pushed the first Templars to round 11.
//
// Each mode calls shared_schedules_init in its initialize and installs the two
// trackers below with replacefunc. shared_set_round marks everything planned
// before a later start round as already happened.

// Defaults for Full Game and every segment start: Panzer 2/3 and Templar II/III
// rounds random (0), Templars I at gens 1-3, II and III at gens 2-5.
shared_schedule_defaults(settings_ar)
{
    settings_ar["panzer_2"] = 0;
    settings_ar["panzer_3"] = 0;
    settings_ar["mechz_delay"] = "0"; // Panzer AFD delay (shared_mechz_delay_text), random
    settings_ar["temps_2_round"] = 0;
    settings_ar["temps_3_round"] = 0;
    for(i = 1; i < 7; i++)
    {
        settings_ar["temps_1_gen_" + i] = (i <= 3);
        settings_ar["temps_2_gen_" + i] = (i >= 2 && i <= 5);
        settings_ar["temps_3_gen_" + i] = (i >= 2 && i <= 5);
    }
    return settings_ar;
}

shared_schedules_init(first_templar_round)
{
    level.panzer_schedule = shared_schedule(8, array("panzer_2", "panzer_3"), 4, 5);
    level.templar_schedule = shared_schedule(first_templar_round, array("temps_2_round", "temps_3_round"), 3, 5);
}

// A schedule from first_round. Each gap_settings key sets one gap in rounds, out of range means random.
shared_schedule(first_round, gap_settings, min_gap, max_gap)
{
    schedule = spawnstruct();
    schedule.next_round = first_round;
    schedule.count = 0; // events so far
    schedule.min_gap = min_gap;
    schedule.max_gap = max_gap;
    // Rolled now, so a late start's history and its future agree.
    schedule.gaps = [];
    foreach(setting in gap_settings)
    {
        gap = get_cfg_int(setting);
        if(gap < min_gap || gap > max_gap) gap = randomintrange(min_gap, max_gap + 1);
        schedule.gaps[schedule.gaps.size] = gap;
    }
    return schedule;
}

// Records an event on round, the next one follows after its gap.
shared_schedule_advance(schedule, round)
{
    gap = randomintrange(schedule.min_gap, schedule.max_gap + 1);
    if(schedule.count < schedule.gaps.size) gap = schedule.gaps[schedule.count];
    schedule.count++;
    schedule.last_round = round;
    schedule.next_round = round + gap;
}

// Late start: events planned before first_live_round already happened.
shared_schedule_catch_up(schedule, first_live_round)
{
    while(schedule.next_round < first_live_round) shared_schedule_advance(schedule, schedule.next_round);
}

// OVERRIDE: maps\mp\zombies\_zm_ai_mechz_ffotd::mechz_round_tracker_loop_start (empty in vanilla).
// The native tracker calls it at the top of every loop once round 8 is reached.
shared_mechz_round_tracker_loop_start()
{
    // Segment starts hold Panzers until the player is released.
    if(isdefined(level.shared_schedule_hold)) flag_wait(level.shared_schedule_hold);
    schedule = level.panzer_schedule;

    // Late start: hand the native tracker the waves that already happened, so
    // wave size and health keep counting from there.
    if(level.mechz_round_count < schedule.count)
        shared_panzer_sync_waves(schedule, schedule.last_round);
    // Waves the native tracker spawned since its last loop.
    while(level.mechz_round_count > schedule.count) shared_schedule_advance(schedule, level.mechz_last_spawn_round);
    level.next_mechz_round = schedule.next_round;
}

/*##############################################################################
                              Panzer waiting at a spot (segment starts)
##############################################################################*/
// In a run, a Panzer due on the start round spawns while the player is above
// ground and waits outside the Crazy Place: get_favorite_enemy skips a player in
// the chamber. A segment start cannot get that from the native tracker: with the
// player in the Crazy Place no above-ground zone is active, so
// level.zombie_mechz_locations is empty, mechz_spawning_logic waits and
// mechz_spawn deletes a Panzer with no location. The held setup spawns it at the
// mode's panzer_spot and books it as that round's wave instead.

// Whether the mode's panzer_spot applies: its wave (panzer_spot_wave, 2 = Panzer 2)
// is due exactly on the start round. The schedule is rolled once at load, so a
// 4 rounder puts Panzer 2 on round 12 and a 5 rounder leaves everything vanilla.
shared_panzer_due_at_spot()
{
    if(!isdefined(level.segment) || !isdefined(level.segment.panzer_spot)) return false;
    // panzer_spot_force: the mode wants one there whatever wave is due
    if(is_true(level.segment.panzer_spot_force)) return true;
    schedule = level.panzer_schedule;
    if(isdefined(level.segment.panzer_spot_wave) && schedule.count + 1 != level.segment.panzer_spot_wave) return false;
    return schedule.next_round == level.segment.round;
}

// Spawns the start round's Panzer at panzer_spot, as the native tracker and
// mechz_spawning_logic would (health, spawn, wave count, next Panzer round).
shared_prespawn_panzer()
{
    schedule = level.panzer_schedule;
    round = level.round_number;

    // The waves before this one, as the tracker's late-start sync would set them.
    shared_panzer_sync_waves(schedule, schedule.last_round);
    maps\mp\zombies\_zm_ai_mechz::mechz_health_increases();

    spot = spawnstruct();
    spot.origin = level.segment.panzer_spot;
    spot.angles = (0, 0, 0);
    level.mechz_force_spawn_pos = spot; // mechz_spawn uses it over its own pick
    // mechz_spawn deletes the Panzer when this is empty (player in the Crazy
    // Place). zonemgr rebuilds the list on its next update.
    if(level.zombie_mechz_locations.size < 1) level.zombie_mechz_locations = array(spot);
    ai = spawn_zombie(level.mechz_spawners[0]);
    if(!isdefined(ai))
    {
        level.mechz_force_spawn_pos = undefined;
        shared_setup_trace("Panzer pre-spawn failed");
        return;
    }
    ai thread maps\mp\zombies\_zm_ai_mechz::mechz_spawn();

    // This round's wave is done: the tracker's next loop sees it and moves on.
    shared_schedule_advance(schedule, round);
    shared_panzer_sync_waves(schedule, round);
    level.next_mechz_round = schedule.next_round;
    level.mechz_should_drop_powerup = 1;
}

// A Panzer is alive and has finished landing: vanilla mechz_spawn starts
// mechz_jump_think, which sets closest_jump_point, right after the landing
// animation.
shared_panzer_landed()
{
    foreach(ai in getaispeciesarray(level.zombie_team, "all"))
        if(is_true(ai.is_mechz) && isalive(ai) && isdefined(ai.closest_jump_point))
            return true;
    return false;
}

// Sets the native tracker's wave count, Panzers spawned and last spawn round to schedule's waves so far
shared_panzer_sync_waves(schedule, last_round)
{
    level.mechz_round_count = schedule.count;
    level.num_mechz_spawned = shared_panzers_in_waves(schedule.count);
    level.mechz_last_spawn_round = last_round;
}

// Panzers spawned in the first <waves> waves: 1 per wave solo, otherwise 1, 1,
// then 2 for waves 3-5 and 3 after.
shared_panzers_in_waves(waves)
{
    total = 0;
    for(wave = 0; wave < waves; wave++)
    {
        if(is_true(level.is_forever_solo_game) || wave < 2) total += 1;
        else if(wave < 5) total += 2;
        else total += 3;
    }
    return total;
}

/*##############################################################################
                              Templar recapture
##############################################################################*/
shared_recapture_round_tracker() // OVERRIDE: maps\mp\zm_tomb_capture_zones::recapture_round_tracker
{
    // A segment start's own round has no round change after release, so check it then.
    if(isdefined(level.shared_schedule_hold))
    {
        flag_wait(level.shared_schedule_hold);
        shared_try_recapture();
    }
    while(true)
    {
        level waittill_any("between_round_over", "force_recapture_start");
        shared_try_recapture();
    }
}

shared_try_recapture()
{
    schedule = level.templar_schedule;
    if(level.round_number < schedule.next_round || flag("zone_capture_in_progress")) return;
    if(maps\mp\zm_tomb_capture_zones::get_captured_zone_count() < maps\mp\zm_tomb_capture_zones::get_player_controlled_zone_count_for_recapture()) return;

    shared_schedule_advance(schedule, level.round_number);
    // Which attack this is selects its Templars I/II/III generator settings.
    level.n_templar_rounds = schedule.count;
    level thread maps\mp\zm_tomb_capture_zones::recapture_round_start();
}

// Zone the Templars attack: nearest to the last one, else for attacks 1-3 a random
// player zone among the generators the temps_<attack>_gen_<n> settings allow.
shared_get_recapture_zone(s_last_recapture_zone)
{
	a_s_player_zones = [];
	foreach ( str_key, s_zone in level.zone_capture.zones )
	{
		if(s_zone ent_flag("player_controlled"))
		{
			a_s_player_zones[str_key] = s_zone;
		}
	}
	s_recapture_zone = undefined;
	if(a_s_player_zones.size)
	{
		if(isDefined(s_last_recapture_zone))
		{
			n_distance_closest = undefined;
			foreach(s_zone in a_s_player_zones)
			{
				n_distance = distancesquared(s_zone.origin, s_last_recapture_zone.origin);
				if(!isDefined(n_distance_closest) || n_distance < n_distance_closest)
				{
					s_recapture_zone = s_zone;
					n_distance_closest = n_distance;
				}
			}
		}
		else if(level.n_templar_rounds < 4)
		{
			possible_gens = [];
			possible_gens[possible_gens.size] = "generator_start_bunker";
			possible_gens[possible_gens.size] = "generator_tank_trench";
			possible_gens[possible_gens.size] = "generator_mid_trench";
			possible_gens[possible_gens.size] = "generator_nml_right";
			possible_gens[possible_gens.size] = "generator_nml_left";
			possible_gens[possible_gens.size] = "generator_church";
			non_wanted_gens = [];
			for(i = 1; i < 7; i++)
			{
				gen_dvar = "temps_" + level.n_templar_rounds + "_gen_" + i;
				gen_enabled = get_cfg_int(gen_dvar);
				if(gen_enabled == 0)
				{
					non_wanted_gens[non_wanted_gens.size] = possible_gens[i - 1];
				}
			}
			invalid_gen = 1;
			timeout = 0;
			while(invalid_gen)
			{
				if(timeout == 30)
				{
					s_recapture_zone = random(a_s_player_zones);
					break;
				}
				invalid_gen = 0;
				s_recapture_zone = random(a_s_player_zones);
				foreach(loc in non_wanted_gens)
				{
					if(s_recapture_zone == level.zone_capture.zones[loc])
					{
						invalid_gen = 1;
					}
				}
				timeout++;
			}
		}
		else
		{
			s_recapture_zone = random(a_s_player_zones);
		}
	}
	return s_recapture_zone;
}

/*##############################################################################
                              Giant robot cycle
##############################################################################*/
// Full Game and the segment modes. Vanilla layout, without the devgui blocks.
shared_robot_cycling() // OVERRIDE: maps\mp\zm_tomb_giant_robot::robot_cycling
{
    three_robot_round = 0;
    last_robot = -1;

    //MODIFIED: segment modes (level.delay_robot) skip the intro walk, hold the
    // robots until start_robots, then resume at the reconstructed cycle.
    // three_robot_round carries a round 12 trio that happened before the start.
    if ( is_true( level.delay_robot ) )
    {
        flag_wait( "start_robots" );
        level.robot_cycle = level.segment_next_robot_cycle - 1;
        three_robot_round = level.segment_three_robot_round;

        // Robot of the last walked cycle: after NML opens a single cycle never repeats it
        if ( isdefined( level.segment.robot_last ) )
            last_robot = level.segment.robot_last;

        if ( level.segment_robot_wait > 0 )
            wait( level.segment_robot_wait );
    }
    else
    {
        level.robot_cycle = 0;
        level thread maps\mp\zm_tomb_giant_robot::giant_robot_intro_walk( 1 ); // vanilla
        level waittill( "giant_robot_intro_complete" );                      // vanilla
    }
    //MODIFIED END

    while ( true )
    {
        //MODIFIED: cycle index for cfg settings and the cycle tracker,
        // -1 means no setting chose the robot.
        level.robot_cycle++;
        random_number = -1;
        //MODIFIED END

        if ( !( level.round_number % 4 ) && three_robot_round != level.round_number )
            flag_set( "three_robot_round" );

        if ( flag( "ee_all_staffs_placed" ) && !flag( "ee_mech_zombie_hole_opened" ) )
            flag_set( "three_robot_round" );

        //MODIFIED: robot from the active mode's cfg. In a three robot round it
        // chooses which robot carries the hatch. ROBOT_RANDOM keeps the vanilla roll.
        if ( level.robot_cycle <= ROBOT_CYCLE_COUNT )
        {
            setting = get_cfg_int( "cycle_" + level.robot_cycle );

            if ( setting >= ROBOT_ODIN && setting <= ROBOT_FREYA )
                random_number = setting;
        }

        // Rain Fire: hatch robot for three robot rounds once all staffs are upgraded.
        if ( flag( "three_robot_round" ) && flag( "ee_all_staffs_upgraded" ) && !flag( "ee_mech_zombie_hole_opened" ) )
        {
            setting = get_cfg_int( "rain_robot" );

            if ( setting >= ROBOT_ODIN && setting <= ROBOT_FREYA )
                random_number = setting;
        }
        //MODIFIED END

        if ( flag( "three_robot_round" ) )
        {
            level.zombie_ai_limit = 22;

            if ( random_number < 0 ) //MODIFIED: vanilla always rolls
                random_number = randomint( 3 );

            shared_robot_cycle_report( 1, 3 ); //MODIFIED: cycle tracker

            if ( random_number == 2 )
                level thread shared_giant_robot_start_walk( 2 ); //MODIFIED: shared walk
            else
                level thread shared_giant_robot_start_walk( 2, 0 ); //MODIFIED: shared walk

            wait 5;

            if ( random_number == 0 )
                level thread shared_giant_robot_start_walk( 0 ); //MODIFIED: shared walk
            else
                level thread shared_giant_robot_start_walk( 0, 0 ); //MODIFIED: shared walk

            wait 5;

            if ( random_number == 1 )
                level thread shared_giant_robot_start_walk( 1 ); //MODIFIED: shared walk
            else
                level thread shared_giant_robot_start_walk( 1, 0 ); //MODIFIED: shared walk

            level waittill( "giant_robot_walk_cycle_complete" );
            level waittill( "giant_robot_walk_cycle_complete" );
            level waittill( "giant_robot_walk_cycle_complete" );
            shared_robot_cycle_report( 0, 3 ); //MODIFIED: cycle tracker
            wait 5;
            level.zombie_ai_limit = 24;
            three_robot_round = level.round_number;
            last_robot = -1;
            flag_clear( "three_robot_round" );
        }
        else
        {
            //MODIFIED: replaces the vanilla roll. Before NML only Odin or Thor
            // walks (a configured Freya is rerolled), as in vanilla. After it the
            // robot cannot repeat the last one and the reroll is Odin or Thor only,
            // where vanilla rolls randomint( 3 ).
            if ( flag( "activate_zone_nml" ) )
            {
                while ( random_number == last_robot || random_number < 0 )
                    random_number = randomint( 2 );
            }
            else if ( random_number < 0 || random_number > 1 )
                random_number = randomint( 2 );
            //MODIFIED END

            last_robot = random_number;
            shared_robot_cycle_report( 1, random_number ); //MODIFIED: cycle tracker
            level thread shared_giant_robot_start_walk( random_number ); //MODIFIED: shared walk
            level waittill( "giant_robot_walk_cycle_complete" );
            shared_robot_cycle_report( 0, random_number ); //MODIFIED: cycle tracker
            wait 5;
        }
    }
}

#using_animtree("zm_tomb_giant_robot_hatch");
shared_giant_robot_start_walk( n_robot_id, b_has_hatch ) // COPY: maps\mp\zm_tomb_giant_robot::giant_robot_start_walk
{
    if ( !isdefined( b_has_hatch ) )
        b_has_hatch = 1;

    ai = getent( "giant_robot_walker_" + n_robot_id, "targetname" );
    level.gr_foot_hatch_closed[n_robot_id] = 1;
    ai.b_has_hatch = b_has_hatch;
    ai ent_flag_clear( "kill_trigger_active" );
    ai ent_flag_clear( "robot_head_entered" );

    if ( isdefined( ai.b_has_hatch ) && ai.b_has_hatch )
        m_sole = getent( "target_sole_" + n_robot_id, "targetname" );

    if ( isdefined( m_sole ) && ( isdefined( ai.b_has_hatch ) && ai.b_has_hatch ) )
    {
        m_sole setcandamage( 1 );
        m_sole.health = 99999;
        m_sole useanimtree( #animtree );
        m_sole unlink();
    }

    wait 10;

    if ( isdefined( m_sole ) )
    {
        if ( cointoss() )
            ai.hatch_foot = "left";
        else
            ai.hatch_foot = "right";

        //MODIFIED: hatch foot from the active mode's cfg: foot_<cycle>, then
        // rain_foot once all staffs are crafted. FOOT_RANDOM keeps the coin toss
        // above, which still runs so the random call order matches vanilla.
        foot = FOOT_RANDOM;

        if ( level.robot_cycle <= ROBOT_CYCLE_COUNT )
            foot = get_cfg_int( "foot_" + level.robot_cycle );

        if ( flag( "ee_all_staffs_crafted" ) )
        {
            rain_foot = get_cfg_int( "rain_foot" );

            if ( rain_foot == FOOT_LEFT || rain_foot == FOOT_RIGHT )
                foot = rain_foot;
        }

        if ( foot == FOOT_LEFT )
            ai.hatch_foot = "left";
        else if ( foot == FOOT_RIGHT )
            ai.hatch_foot = "right";
        //MODIFIED END

        if ( ai.hatch_foot == "left" )
        {
            n_sole_origin = ai gettagorigin( "TAG_ATTACH_HATCH_LE" );
            v_sole_angles = ai gettagangles( "TAG_ATTACH_HATCH_LE" );
            ai.hatch_foot = "left";
            str_sole_tag = "TAG_ATTACH_HATCH_LE";
            ai attach( "veh_t6_dlc_zm_robot_foot_hatch", "TAG_ATTACH_HATCH_RI" );
        }
        else if ( ai.hatch_foot == "right" )
        {
            n_sole_origin = ai gettagorigin( "TAG_ATTACH_HATCH_RI" );
            v_sole_angles = ai gettagangles( "TAG_ATTACH_HATCH_RI" );
            ai.hatch_foot = "right";
            str_sole_tag = "TAG_ATTACH_HATCH_RI";
            ai attach( "veh_t6_dlc_zm_robot_foot_hatch", "TAG_ATTACH_HATCH_LE" );
        }

        m_sole.origin = n_sole_origin;
        m_sole.angles = v_sole_angles;
        wait 0.1;
        m_sole linkto( ai, str_sole_tag, ( 0, 0, 0 ) );
        m_sole show();
        ai attach( "veh_t6_dlc_zm_robot_foot_hatch_lights", str_sole_tag );
    }

    if ( !( isdefined( ai.b_has_hatch ) && ai.b_has_hatch ) )
    {
        ai attach( "veh_t6_dlc_zm_robot_foot_hatch", "TAG_ATTACH_HATCH_RI" );
        ai attach( "veh_t6_dlc_zm_robot_foot_hatch", "TAG_ATTACH_HATCH_LE" );
    }

    wait 0.05;
    ai thread maps\mp\zm_tomb_giant_robot::giant_robot_think( ai.trig_stomp_kill_right, ai.trig_stomp_kill_left, ai.clip_foot_right, ai.clip_foot_left, m_sole, n_robot_id );
}

// Cycle tracker line: time, cycle start or end and robot (3 = trio), on the cycle display and console.
shared_robot_cycle_report(starting, robot, decimals = 0)
{
    robots = array("Odin", "Thor", "Freya", "Trios");
    level.cycle_string = game_time_string(get_cfg_int("cycle_tracker_ms"));
    level.cycle_string = level.cycle_string + " | Cycle " + level.robot_cycle + pick_string(starting, " Start", " End");
    level.cycle_string = level.cycle_string + " | " + robots[robot];
    if(isDefined(level.cycle_display))  level.cycle_display setTextUnlimited(CYCLE_DISPLAY_PIPE + level.cycle_string);
    print(level.cycle_string);
}

/*##############################################################################
                              Dig spots
##############################################################################*/
// Vanilla dig spot respawn, except some spots respawn first, within the vanilla
// per-round limit: level.shared_dig_override_func's spots if set, else 16, 18, 19 and 20.
shared_dig_spots_respawn( a_dig_spots )
{
	while(!isDefined(level.a_dig_spots)) wait 0.05;
	o_dig_spots = level.a_dig_spots;

    while ( true )
    {
        level waittill( "end_of_round" );

        wait 2;
        a_dig_spots = array_randomize( level.a_dig_spots );
        n_respawned = 0;
        n_respawned_max = 3;

        if ( level.weather_snow > 0 )
            n_respawned_max = 0;
        else if ( level.weather_rain > 0 )
            n_respawned_max = 5;

        if ( level.weather_snow == 0 )
            n_respawned_max += randomint( get_players().size );

		//MODIFIED: a mode's level.shared_dig_override_func picks the spots (undefined = none)
		if(isDefined(level.shared_dig_override_func))
			override_dig_spots = self [[level.shared_dig_override_func]]();
		else
			override_dig_spots = array(16, 18, 19, 20);
		//MODIFIED END
		if(isDefined(override_dig_spots))
		{
			for ( i = 0; i < override_dig_spots.size; i++ )
			{
				dig_index = override_dig_spots[i];
				if ( isDefined( o_dig_spots[dig_index].dug ) && o_dig_spots[dig_index].dug && n_respawned < n_respawned_max && level.n_dig_spots_cur <= level.n_dig_spots_max )
				{
					o_dig_spots[dig_index].dug = undefined;
					o_dig_spots[dig_index] thread maps\mp\zm_tomb_dig::dig_spot_spawn();
					wait_network_frame();
					n_respawned++;
				}
			}
		}

        for ( i = 0; i < a_dig_spots.size; i++ )
        {
            if ( isDefined( a_dig_spots[i].dug ) && a_dig_spots[i].dug && n_respawned < n_respawned_max && level.n_dig_spots_cur <= level.n_dig_spots_max )
            {
                a_dig_spots[i].dug = undefined;
                a_dig_spots[i] thread maps\mp\zm_tomb_dig::dig_spot_spawn();
                wait_network_frame();
                n_respawned++;
            }
        }

        if ( level.weather_snow > 0 && level.ice_staff_pieces.size > 0 )
        {
            foreach ( s_staff in level.ice_staff_pieces )
            {
                a_staff_spots = [];
                n_active_mounds = 0;

                foreach ( s_dig_spot in level.a_dig_spots )
                {
                    if ( isDefined( s_dig_spot.str_zone ) && issubstr( s_dig_spot.str_zone, s_staff.zone_substr ) )
                    {
                        if ( !( isDefined( s_dig_spot.dug ) && s_dig_spot.dug ) )
                        {
                            n_active_mounds++;
                            continue;
                        }

                        a_staff_spots[a_staff_spots.size] = s_dig_spot;
                    }
                }

                if ( n_active_mounds < 2 && a_staff_spots.size > 0 && level.n_dig_spots_cur <= level.n_dig_spots_max )
                {
                    n_index = randomint( a_staff_spots.size );
                    a_staff_spots[n_index].dug = undefined;
                    a_staff_spots[n_index] thread maps\mp\zm_tomb_dig::dig_spot_spawn();
                    arrayremoveindex( a_staff_spots, n_index );
                    n_active_mounds++;
                    wait_network_frame();
                }
            }
        }
    }
}

// Vanilla dig reward, plus the mode's staff part and zombie blood options.
shared_waittill_dug(s_dig_spot)
{
	while(true)
	{
		self waittill("trigger", player);
		if(isDefined(player.dig_vars["has_shovel"]) && player.dig_vars["has_shovel"])
		{
			player playsound("evt_dig");
			s_dig_spot.dug = 1;
			level.n_dig_spots_cur--;
			playfx(level._effect["digging"], self.origin);
			player setclientfieldtoplayer("player_rumble_and_shake", 1);
			player maps\mp\zombies\_zm_stats::increment_client_stat("tomb_dig", 0);
			player maps\mp\zombies\_zm_stats::increment_player_stat("tomb_dig");
			if(!isdefined(level.shared_dig_count)) level.shared_dig_count = 0;
			level.shared_dig_count++;
			// level.shared_dig_staff_pieces: vanilla's ice part dig for a mode that keeps ice parts in the snow
			// digs. A found part replaces the reward, as in vanilla, but a zombie blood dig still drops its blood.
			if(is_true(level.shared_dig_staff_pieces))
			{
				s_staff_piece = s_dig_spot maps\mp\zm_tomb_main_quest::dig_spot_get_staff_piece(player);
				if(isdefined(s_staff_piece))
				{
					s_staff_piece maps\mp\zm_tomb_main_quest::show_ice_staff_piece(self.origin);
					player maps\mp\zm_tomb_dig::dig_reward_dialog("dig_staff_part");
					if(shared_dig_blood_due())
					{
						level.dig_n_zombie_bloods_spawned++;
						self thread shared_dig_up_zombie_blood(player);
					}
					return;
				}
			}
			n_good_chance = 50;

			if(player.dig_vars["n_losing_streak"] == 3)
			{
				player.dig_vars["n_losing_streak"] = 0;
				n_good_chance = 100;
			}

			if(player.dig_vars["has_upgraded_shovel"])
			{
				if(!player.dig_vars["has_helmet"])
				{
					if(randomint(100) >= 95)
					{
						player.dig_vars["has_helmet"] = 1;
						n_player = player getentitynumber() + 1;
						level setclientfield("helmet_player" + n_player, 1);
						player playsoundtoplayer("zmb_squest_golden_anything", player);
						player maps\mp\zombies\_zm_stats::increment_client_stat("tomb_golden_hard_hat", 0);
						player maps\mp\zombies\_zm_stats::increment_player_stat("tomb_golden_hard_hat");
						return;
					}
				}
				n_good_chance = 70;
			}
			if(shared_dig_blood_due())
			{
				// Threaded like vanilla rewards, so the pile goes at once
				level.dig_n_zombie_bloods_spawned++;
				level.dig_n_powerups_spawned++;
				level.dig_last_prize_rare = 0;
				self thread shared_dig_up_zombie_blood(player);
			}
			else if ( player.dig_vars["n_losing_streak"] == 3 )
			{
				player.dig_vars["n_losing_streak"] = 0;
				n_good_chance = 100;
			}
			else if(randomint(100) > n_good_chance)
			{
				if(cointoss())
				{
					player maps\mp\zm_tomb_dig::dig_reward_dialog("dig_grenade");
					self thread maps\mp\zm_tomb_dig::dig_up_grenade(player);
				}
				else
				{
					player maps\mp\zm_tomb_dig::dig_reward_dialog("dig_zombie");
					self thread maps\mp\zm_tomb_dig::dig_up_zombie(player, s_dig_spot);
				}
				player.dig_vars["n_losing_streak"]++;
			}
			else if(cointoss())
			{
				self thread maps\mp\zm_tomb_dig::dig_up_powerup(player);
			}
			else
			{
				player maps\mp\zm_tomb_dig::dig_reward_dialog("dig_gun");
				self thread maps\mp\zm_tomb_dig::dig_up_weapon(player);
			}
			if(!player.dig_vars["has_upgraded_shovel"])
			{
				player.dig_vars["n_spots_dug"]++;
				if(player.dig_vars["n_spots_dug"] >= 30)
				{
					player.dig_vars["has_upgraded_shovel"] = 1;
					player thread maps\mp\zm_tomb_dig::ee_zombie_blood_dig();
					n_player = player getentitynumber() + 1;
					level setclientfield("shovel_player" + n_player, 2);
					player playsoundtoplayer("zmb_squest_golden_anything", player);
					player maps\mp\zombies\_zm_stats::increment_client_stat("tomb_golden_shovel", 0);
					player maps\mp\zombies\_zm_stats::increment_player_stat("tomb_golden_shovel");
				}
			}
			return;
		}
	}
}

// Whether this dig gives the zombie blood: vanilla's first one after the EE hole, or with
// level.shared_dig_zombie_blood the first dig (or dig number level.shared_dig_blood_on)
shared_dig_blood_due()
{
    if(level.dig_n_zombie_bloods_spawned) return false;
    if(flag("ee_mech_zombie_hole_opened")) return true;
    if(!is_true(level.shared_dig_zombie_blood)) return false;
    if(!isdefined(level.shared_dig_blood_on)) return true;
    return level.shared_dig_count == level.shared_dig_blood_on;
}

// Zombie blood powerup rising from the dig spot (self)
shared_dig_up_zombie_blood(player)
{
    player maps\mp\zm_tomb_dig::dig_reward_dialog( "dig_powerup" );
    powerup = spawn( "script_model", self.origin );
    powerup endon( "powerup_grabbed" );
    powerup endon( "powerup_timedout" );
    powerup maps\mp\zombies\_zm_powerups::powerup_setup( "zombie_blood" );
    powerup movez( 40, 0.6 );
    powerup waittill( "movedone" );
    powerup thread maps\mp\zombies\_zm_powerups::powerup_timeout();
    powerup thread maps\mp\zombies\_zm_powerups::powerup_wobble();
    powerup thread maps\mp\zombies\_zm_powerups::powerup_grab();
}

/*##############################################################################
                              Zombie despawn tracking
##############################################################################*/
// OVERRIDE: maps\mp\zm_tomb_distance_tracking::zombie_tracking_init, segment
// starts only. Vanilla Origins despawning on a real run's timing.
shared_segment_zombie_tracking_init()
{
    level.zombie_respawned_health = [];

    //MODIFIED: Origins values, not the generic 1500 / 600
    if ( !isdefined( level.zombie_tracking_dist ) )
        level.zombie_tracking_dist = 1520;

    if ( !isdefined( level.zombie_tracking_high ) )
        level.zombie_tracking_high = 1000;
    //MODIFIED END

    if ( !isdefined( level.zombie_tracking_wait ) )
        level.zombie_tracking_wait = 10;

    //MODIFIED: real-run timing from the start's clock (core practice_check_phasing)
    practice_checks_hold();
    aligned = false;
    //MODIFIED END

    while ( true )
    {
        //MODIFIED: vanilla Origins marks players on the staff tunnel stairs, where
        // delete_zombie_noone_looking counts zombies as close from 1.5x as far
        a_players = get_players();

        foreach ( player in a_players )
        {
            if ( player maps\mp\zombies\_zm_zonemgr::player_in_zone( "zone_air_stairs" ) || player maps\mp\zombies\_zm_zonemgr::player_in_zone( "zone_bolt_stairs" ) || player maps\mp\zombies\_zm_zonemgr::player_in_zone( "zone_fire_stairs" ) || player maps\mp\zombies\_zm_zonemgr::player_in_zone( "zone_ice_stairs" ) )
            {
                player.b_in_tunnels = 1;
                continue;
            }

            player.b_in_tunnels = 0;
        }
        //MODIFIED END

        zombies = get_round_enemy_array();

        if ( !isdefined( zombies ) || isdefined( level.ignore_distance_tracking ) && level.ignore_distance_tracking )
        {
            aligned = practice_despawn_wait(aligned); //MODIFIED: real-run timing (core)
            continue;
        }
        else
        {
            for ( i = 0; i < zombies.size; i++ )
            {
                if ( isdefined( zombies[i] ) && !( isdefined( zombies[i].ignore_distance_tracking ) && zombies[i].ignore_distance_tracking ) )
                    zombies[i] thread  maps\mp\zm_tomb_distance_tracking::delete_zombie_noone_looking( level.zombie_tracking_dist, level.zombie_tracking_high );
            }

        }

        aligned = practice_despawn_wait(aligned); //MODIFIED: real-run timing (core)
    }
}

/*##############################################################################
                              Craftable rigging
##############################################################################*/
// Installed by Full Game and every segment start.
shared_randomize_craftable_spawns() //OVERRIDE: maps\mp\zm_tomb_craftables::randomize_craftable_spawns
{
	//MODIFIED: the vinyls come from the shared table
	foreach(key in shared_vinyl_keys())
	{
		str_craftable = "gramophone_" + key;
	//MODIFIED END
		s_original_pos = getstruct(str_craftable, "targetname");
		a_alt_locations = getstructarray(str_craftable + "_alt", "targetname");
		//MODIFIED: a location setting picks the index, alt.size keeps the original spot
		n_loc_index = shared_part_location(key);
		if(n_loc_index == PART_WHITELIST)
			n_loc_index = shared_whitelist_pick(key);
		if(n_loc_index > a_alt_locations.size)
		{
			print("O-Prac: " + key + " has no location " + n_loc_index + " (" + (a_alt_locations.size + 1) + " locations), using random");
			n_loc_index = PART_RANDOM;
		}
		if(n_loc_index < 0)
			n_loc_index = randomintrange(0, a_alt_locations.size + 1);
		//MODIFIED END

		if(n_loc_index == a_alt_locations.size) continue;
		s_original_pos.origin = a_alt_locations[n_loc_index].origin;
		s_original_pos.angles = a_alt_locations[n_loc_index].angles;
	}
}

// Installed by Full Game and every segment start.
shared_generate_zombie_craftable_piece(craftablename, piecename, modelname, radius, height, drop_offset, hud_icon, onpickup, ondrop, oncrafted, use_spawn_num, tag_name, can_reuse, client_field_value, is_shared, vox_id, b_one_time_vo) //OVERRIDE: maps\mp\zombies\_zm_craftables::generate_zombie_craftable_piece
{
	if(!isDefined(is_shared))
	{
		is_shared = 0;
	}
	if(!isDefined(b_one_time_vo))
	{
		b_one_time_vo = 0;
	}
	precachemodel(modelname);
	if(isDefined(hud_icon))
	{
		precacheshader(hud_icon);
	}
	piecestub = spawnstruct();
	craftable_pieces = [];
	piece_alias = "";
	if(!isDefined(piecename))
	{
		piecename = modelname;
	}
	craftable_pieces_structs = getstructarray(craftablename + "_" + piecename, "targetname");
	foreach(index, struct in craftable_pieces_structs)
	{
		craftable_pieces[index] = struct;
		craftable_pieces[index].hasspawned = 0;
	}
	//MODIFIED: a part location setting leaves only its chosen spawn
	piecestub.spawns = shared_part_spawns(craftablename, piecename, craftable_pieces);
	//MODIFIED END
	piecestub.craftablename = craftablename;
	piecestub.piecename = piecename;
	piecestub.modelname = modelname;
	piecestub.hud_icon = hud_icon;
	piecestub.radius = radius;
	piecestub.height = height;
	piecestub.tag_name = tag_name;
	piecestub.can_reuse = can_reuse;
	piecestub.drop_offset = drop_offset;
	piecestub.max_instances = 256;
	piecestub.onpickup = onpickup;
	piecestub.ondrop = ondrop;
	piecestub.oncrafted = oncrafted;
	piecestub.use_spawn_num = use_spawn_num;
	piecestub.is_shared = is_shared;
	piecestub.vox_id = vox_id;
	if(isDefined(b_one_time_vo) && b_one_time_vo)
	{
		piecestub.b_one_time_vo = b_one_time_vo;
	}
	// Vanilla nesting: the else belongs to the inner if, or unshared pieces
	// (crystals) lose their top-left HUD state.
	if(isDefined(client_field_value))
	{
		if(isDefined(is_shared) && is_shared)
		{
			piecestub.client_field_id = client_field_value;
		}
		else
		{
			piecestub.client_field_state = client_field_value;
		}
	}
	return piecestub;
}

/*##############################################################################
                              Part locations
##############################################################################*/
// The Maxis drone parts, shield parts and gramophone vinyls each have a location
// setting, shared by Full Game and the segment starts: PART_RANDOM, a spot, or
// collected. A spot is the vanilla index:
//   parts   shared_part_spawns keeps only spawn struct [setting]
//   vinyls  shared_randomize_craftable_spawns moves the record to _alt struct
//           [setting], the last location (setting == alt count) is the original
// Collected is the value after the last spot (part.locations.size): the item
// spawns at random and shared_give_collected_items hands it over.
//
// Holding frag on an item's row opens its whitelist page (one yes/no row per spot)
// and sets the item to PART_WHITELIST: it spawns at random among the spots set to
// yes, saved as a bit mask in <key>_wl (bit i = spot i, default all yes). Enter
// never steps onto the whitelist, from it the next value is random. The mask is
// kept while the item is on another value. A full whitelist is random, an empty
// one collected.
//
// Dev dvar oprac_force_spawn puts every part and vinyl at that index.

shared_part_keys()
{
	return array("maxis_body", "maxis_engine", "shield_gen2", "shield_gen3", "shield_nml");
}

// The keys are also the gramophone piece names.
shared_vinyl_keys()
{
	return array("vinyl_player", "vinyl_master", "vinyl_ice", "vinyl_air", "vinyl_fire", "vinyl_elec");
}

shared_item_keys()
{
	return combinearrays(shared_part_keys(), shared_vinyl_keys());
}

// Spawn index to use: a spot, PART_WHITELIST or PART_RANDOM (also for collected).
shared_part_location(key)
{
	forced = getDvar("oprac_force_spawn");
	if(forced != "") return int(forced);

	// A collected item is picked up at setup, wherever it spawned.
	value = get_cfg_int(key);
	if(value >= shared_item_info(key).locations.size) return PART_RANDOM;
	if(value == PART_WHITELIST)
	{
		mask = shared_whitelist_mask(key);
		if(mask == 0 || mask == shared_whitelist_all(key)) return PART_RANDOM;
	}
	return value;
}

shared_whitelist_key(key)
{
	return key + "_wl";
}

// Whitelist mask bit of spot <index> (2 to the power index).
shared_whitelist_bit(index)
{
	bit = 1;
	for(i = 0; i < index; i++) bit *= 2;
	return bit;
}

// The mask with every spot of the item on.
shared_whitelist_all(key)
{
	return shared_whitelist_bit(shared_item_info(key).locations.size) - 1;
}

shared_whitelist_mask(key)
{
	return get_cfg_int(shared_whitelist_key(key)) & shared_whitelist_all(key);
}

shared_whitelist_has(key, index)
{
	return (shared_whitelist_mask(key) & shared_whitelist_bit(index)) != 0;
}

// The spots set to yes, in index order.
shared_whitelist_indexes(key)
{
	indexes = [];
	for(i = 0; i < shared_item_info(key).locations.size; i++)
		if(shared_whitelist_has(key, i)) indexes[indexes.size] = i;
	return indexes;
}

// The item is on its whitelist with every spot set to no.
shared_whitelist_empty(key)
{
	return get_cfg_int(key) == PART_WHITELIST && shared_whitelist_mask(key) == 0;
}

// One whitelisted spot at random (vinyls).
shared_whitelist_pick(key)
{
	indexes = shared_whitelist_indexes(key);
	if(indexes.size == 0) return PART_RANDOM;
	return indexes[randomint(indexes.size)];
}

// The whitelisted spawn structs (parts). Vanilla piece_allocate_spawn still picks
// among them and skips a claimed one, as it does among all of them.
shared_whitelist_spawns(key, spawns)
{
	kept = [];
	foreach(index in shared_whitelist_indexes(key))
		if(isDefined(spawns[index])) kept[kept.size] = spawns[index];
	if(kept.size == 0)
	{
		print("O-Prac: " + key + " whitelist has no spawn of " + spawns.size + ", using random");
		return spawns;
	}
	return kept;
}

shared_part_collected_value(key)
{
	return shared_item_info(key).locations.size;
}

// What a setup cannot finish without: the gramophone and master disc open the
// mound, and each portal the setup opens needs its element's disc.
shared_required_items(portal_elements)
{
	items = array("vinyl_player", "vinyl_master");
	foreach(element in portal_elements)
		items[items.size] = shared_portal_vinyl(element);
	return items;
}

shared_portal_vinyl(element)
{
	switch(element)
	{
		case FIRE:      return "vinyl_fire";
		case WIND:      return "vinyl_air";
		case LIGHTNING: return "vinyl_elec";
		default:        return "vinyl_ice";
	}
}

// Setup needs this item, so it is collected whatever its setting says.
shared_item_required(key)
{
	if(!isdefined(level.segment)) return false;
	foreach(required in level.segment.required_items)
		if(required == key) return true;
	return false;
}

// A crafted drone has its body and engine whatever their settings say.
shared_item_collected(key)
{
	if(shared_item_required(key)) return true;
	if(shared_drone_crafted() && (key == "maxis_body" || key == "maxis_engine")) return true;
	if(shared_whitelist_empty(key)) return true;
	return get_cfg_int(key) == shared_part_collected_value(key);
}

/*##############################################################################
                              Segment item declarations
##############################################################################*/
// What each segment start can still be missing at its craft. Location defaults (shared_segment_item_defaults) collect every disc and
// Maxis part, the player sets one to a spot to leave it out.
//   Pre-Ice, Post-Ice              Purple Disc, plane, R2L part, Maxis Body, Maxis Engine
//   Pre-Wind, Post-Wind, Pre-Fire, Post-Fire  Maxis Body, Maxis Engine, Maxis Drone crafted
//   Pre-Lightning, Post-Lightning  Maxis Engine, Maxis Drone crafted
//   Ending prac                    Maxis Drone crafted
//   Raise Hell                     Maxis Drone crafted (no setting: always crafted)
// Shield parts are optional in every start. A crafted drone has all its parts.

// The mode has a Maxis Drone setting (segment.drone_option).
shared_drone_option()
{
    return isdefined(level.segment) && level.segment.drone_option;
}

shared_drone_crafted()
{
    return shared_drone_option() && get_cfg_int("maxis_drone_crafted");
}

// Item description: .locations names the spots in index order, .short is the row
// label, .label the whitelist page title and console name, .craftable and .piece
// the vanilla craftable and piece names.
shared_item_info(key)
{
	part = spawnstruct();
	switch(key)
	{
		case "maxis_body":
			part.label = "Maxis Body";
			part.short = "Body";
			part.craftable = "equip_dieseldrone_zm";
			part.piece = "body";
			part.locations = array("ice tunnel", "Gen 5 path", "Gen 4 path");
			break;
		case "maxis_engine":
			part.label = "Maxis Engine";
			part.short = "Engine";
			part.craftable = "equip_dieseldrone_zm";
			part.piece = "engine";
			part.locations = array("PaP", "gram", "scaffolding");
			break;
		case "shield_gen2":
			part.label = "Shield Gen 2";
			part.short = "Gen 2";
			part.craftable = "tomb_shield_zm";
			part.piece = "bracket";
			part.locations = array("claymore", "wheelbarrow", "footprint");
			break;
		case "shield_gen3":
			part.label = "Shield Gen 3";
			part.short = "Gen 3";
			part.craftable = "tomb_shield_zm";
			part.piece = "top";
			part.locations = array("fire tunnel", "wheelbarrow", "AK74u");
			break;
		case "shield_nml":
			part.label = "Shield NML";
			part.short = "NML";
			part.craftable = "tomb_shield_zm";
			part.piece = "door";
			part.locations = array("Gen 4 box", "Gen 4 side", "Gen 5 side");
			break;
		case "vinyl_player":
			part.label = "Gramophone";
			part.short = "Gram";
			part.locations = array("far", "close");
			break;
		case "vinyl_master":
			part.label = "Master";
			part.locations = array("wheelbarrow", "stairs", "backside");
			break;
		case "vinyl_ice":
			part.label = "Ice";
			part.locations = array("relay", "Mystery Box", "table");
			break;
		case "vinyl_air":
			part.label = "Wind";
			part.locations = array("lightning tunnel", "boxes", "Stamin-Up");
			break;
		case "vinyl_fire":
			part.label = "Fire";
			part.locations = array("church", "generator", "tank");
			break;
		case "vinyl_elec":
			part.label = "Lightning";
			part.locations = array("Fizz", "wind tunnel", "chariot");
			break;
	}
	if(!isDefined(part.craftable))
	{
		part.craftable = "gramophone";
		part.piece = key;
		if(!isDefined(part.short))
		{
			part.short = part.label;
			part.label += " Vinyl";
		}
	}
	return part;
}

// Every item random, every whitelist full.
shared_part_defaults(settings_ar)
{
	foreach(key in shared_item_keys())
	{
		settings_ar[key] = PART_RANDOM;
		settings_ar[shared_whitelist_key(key)] = shared_whitelist_all(key);
	}
	return settings_ar;
}

// Segment starts, after shared_part_defaults: every disc and Maxis part collected,
// shield parts on the map.
shared_segment_item_defaults(settings_ar)
{
	foreach(key in combinearrays(shared_vinyl_keys(), array("maxis_body", "maxis_engine")))
		settings_ar[key] = shared_part_collected_value(key);
	settings_ar["maxis_drone_crafted"] = 1;      // 1 crafts and gives the drone, 0 leaves it uncrafted
	settings_ar["quote_lock"] = QUOTE_LOCK_FULL; // starts after round 8 have the lock in
	return settings_ar;
}

// Row value text. A whitelist lists its spots in brackets.
// Not a switch: gsc-tool stores case -1 as 16777215 (24 bits), which may never match.
shared_part_location_text(key)
{
	part = shared_item_info(key);
	value = get_cfg_int(key);
	if(value == PART_WHITELIST)
	{
		if(shared_whitelist_empty(key)) return "^2collected";
		indexes = shared_whitelist_indexes(key);
		if(indexes.size == part.locations.size) return "random";
		if(indexes.size == 1) return part.locations[indexes[0]];
		// Brackets and commas white, the spots yellow as any value.
		text = "";
		foreach(index in indexes)
		{
			if(text != "") text += "^7, ";
			text += "^3" + part.locations[index];
		}
		return "^7" + PART_WHITELIST_OPEN + text + "^7" + PART_WHITELIST_CLOSE;
	}
	if(value == PART_RANDOM) return "random";
	if(value >= part.locations.size) return "^2collected";
	return part.locations[value];
}

// The spawn structs a piece may use: all (random), the whitelisted ones, or the
// one its setting indexes. An index past the last struct falls back to random.
shared_part_spawns(craftablename, piecename, spawns)
{
	foreach(key in shared_part_keys())
	{
		part = shared_item_info(key);
		if(part.craftable != craftablename || part.piece != piecename) continue;

		value = shared_part_location(key);
		if(value == PART_WHITELIST) return shared_whitelist_spawns(key, spawns);
		if(value < 0) return spawns;
		if(!isDefined(spawns[value]))
		{
			print("O-Prac: " + key + " has no spawn " + value + " (" + spawns.size + " spawns), using random");
			return spawns;
		}
		return array(spawns[value]);
	}
	return spawns;
}

// Zone capture reward hook: no powerup.
shared_zone_capture_powerup()
{
	return 0;
}

/*##############################################################################
                              Segment menus
##############################################################################*/
// Pieces of the segment starts' menus. Each start builds its own Settings menu
// and then calls the ones that apply.

// "Last Disc Turns": the one dial the disc shortcut leaves turned.
shared_add_disc_turn_choice(menu)
{
    add_cfg_choice(menu, "Last Disc Turns", "last_disc", array("random", "0", "1", "2", "3"));
}

// "Start Location" row that steps through values in their listed order, not by
// number. info is the mode's mode_location_info (<mode>_locations), which also tags
// the mode in Practice Modes.
shared_add_location_choice(menu, info)
{
    index = 0;
    for(i = 0; i < info.values.size; i++)
        if(info.values[i] == get_cfg_int(info.key)) index = i;
    set_menu_tag(menu, info.labels[index]);
    set_menu_location_frag(menu);
    create_option(menu, "Start Location: ^3" + info.labels[index], ::cfg_step_list, info.key, info.values);
}

// STG start of a held staff start: the craft start at STG_START_ORIGIN, facing as
// the Craft spot (craft_angles), with the dials as their scrambles left them.
shared_segment_stg(segment, craft_angles)
{
    segment.spots = shared_start_spots(STG_START_ORIGIN, craft_angles, STG_START_ORIGIN, craft_angles);
    segment.use_exit = false;
    segment.disc_shortcut_gem = undefined;
    segment.discs_untouched = true;
}

// STG row. always_acquired: the mode has no start without the STG, so "none" is skipped.
shared_add_stg_choice(menu, always_acquired = false)
{
    names = array("none", "plain", "PaP");
    first = STG_NO;
    if(always_acquired) first = STG_YES;
    create_option(menu, "STG: ^3" + names[get_cfg_int("stg_start")], ::cfg_increment_int, "stg_start", array(first, STG_PAPPED));
}

// Items with no location setting (shared_give_start_items). Discs, Maxis and shield
// parts are collected through Part Locations and Vinyl Locations.
shared_add_item_rows(items)
{
    if(level.segment.plane_rows)
    {
        add_cfg_toggle(items, "Plane Shot", "kill_plane");
        create_option(items, "Plane Part: " + cfg_on_off_label("plane_part", "^2collected", "^3not collected"), ::shared_plane_part_toggle);
        if(!get_cfg_int("kill_plane")) shared_add_plane_spawn_row(items);
    }
    if(shared_drone_option()) add_cfg_toggle(items, "Maxis Drone", "maxis_drone_crafted", "^2crafted", "^3not crafted");
    if(level.segment.ice_route) add_cfg_toggle(items, "Fizz DT", "dt_start");
    add_cfg_toggle(items, "Headshot Reward", "headshot_reward");
}

shared_add_ice_souls_row(menu)
{
    create_option(menu, "Ice Staff Souls: ^3" + get_cfg_int("ice_souls"), ::cfg_increment_int, "ice_souls", array(0, ICE_SOULS_MAX));
}

// The Ice staff's souls at setup: the ice_souls setting, at most ICE_SOULS_MAX.
shared_ice_souls()
{
    souls = get_cfg_int("ice_souls");
    if(souls > ICE_SOULS_MAX) souls = ICE_SOULS_MAX;
    return souls;
}

// Souls row of a staff placed at the start (Pre-Fire on), 0 to STAFF_SOULS_FULL.
shared_add_staff_souls_row(menu, staff_id)
{
    key = shared_staff_souls_key(staff_id);
    text = "" + get_cfg_int(key);
    if(get_cfg_int(key) >= STAFF_SOULS_FULL) text = "full";
    create_option(menu, shared_staff_souls_label(staff_id) + " Staff Souls: ^3" + text, ::cfg_increment_int, key, array(0, STAFF_SOULS_FULL));
}

// The placed staff's souls at setup: its souls setting, 0 to STAFF_SOULS_FULL.
shared_staff_souls(staff_id)
{
    souls = get_cfg_int(shared_staff_souls_key(staff_id));
    if(souls < 0) souls = 0;
    if(souls > STAFF_SOULS_FULL) souls = STAFF_SOULS_FULL;
    return souls;
}

shared_staff_souls_key(staff_id)
{
    switch(staff_id)
    {
        case ICE:  return "ice_souls";
        case WIND: return "wind_souls";
        case FIRE: return "fire_souls";
    }
    return "lightning_souls";
}

shared_staff_souls_label(staff_id)
{
    switch(staff_id)
    {
        case ICE:  return "Ice";
        case WIND: return "Wind";
        case FIRE: return "Fire";
    }
    return "Lightning";
}

// The mode's Settings menu with its Start Location and Start Time rows. Returns the menu for the mode's own rows.
shared_add_mode_settings(root, locations)
{
    settings = add_submenu(root, "mapsettings", "Settings", level.mode.label);
    shared_add_location_choice(settings, locations);
    self shared_start_time_menu(settings);
    return settings;
}

// The categories, then the STG, Boomhilda and item rows of Loadout & Items.
shared_add_loadout_rows(root)
{
    self shared_build_categories(root);
    shared_add_stg_choice("loadout");
    self shared_boomhilda_menu("loadout");
    self shared_add_item_rows("loadout");
}

shared_add_r2l_rows(menu)
{
    add_cfg_toggle(menu, "R2L Route", "r2l");
    // Cycle 1 Foot picks the second bunker door: only R2L has a choice.
    if(get_cfg_int("r2l")) add_cfg_choice(menu, "Cycle 1 Foot", "trench_path", array("random", "Gen 2", "Gen 3"));
}

shared_add_auto_round_end_rows(menu)
{
    add_cfg_toggle(menu, "Auto Round End", "auto_round_end");
    if(get_cfg_int("auto_round_end")) create_option(menu, "Auto End Delay: ^3" + get_cfg_int("auto_round_end_delay") + "s", ::cfg_increment_int, "auto_round_end_delay", array(1, 10));
}

// The shared menus of a staff start, after the rows it adds to the categories
// itself (STG, Trio skip): locations, discs, puzzle RNG, relays and Special AI.
shared_build_segment_menus(show_disc_turn = false, show_skip_first = false)
{
    self shared_build_parts_menu("loadout");
    self shared_build_vinyls_menu("loadout");
    shared_add_quote_lock_row("puzzles");
    self shared_build_disc_menu("puzzles", show_disc_turn, show_skip_first);
    self puzzle_rng_build_menus("puzzles");
    self shared_build_relays_menu("puzzles");
    self shared_build_ai_menus();
}

// Special AI menus of a segment start.
shared_build_ai_menus(show_rain_robot = true)
{
    self shared_build_robot_menus("special_ai", ::shared_segment_all_random_cycles, shared_robot_earliest_cycle(), show_rain_robot);
    self shared_build_panzer_menu("special_ai");
    self shared_build_templar_menu("special_ai");
}

// Menu action for Plane Part: collecting the part also turns Plane Shot on.
shared_plane_part_toggle()
{
	setting = "plane_part";
	value = 1 - get_cfg_int(setting);
	level.mode_cfg[setting] = value;
	if(value) level.mode_cfg["kill_plane"] = 1;
	self mode_cfg_write_refresh();
}

// Sets every robot cycle random and leaves the Rain fire robot unchanged.
shared_segment_all_random_cycles()
{
    for(cycle = 1; cycle <= ROBOT_CYCLE_COUNT; cycle++)
        level.mode_cfg["cycle_" + cycle] = ROBOT_RANDOM;
    self mode_cfg_write_refresh();
}

/*##############################################################################
                              Start time
##############################################################################*/
// A start sets the run clock to a picked time when a start condition is met:
// the staff craft, the release, leaving the Crazy Place, ... The player picks
// the time from a list of presets or as a custom minutes:seconds time.
//
// A mode adds one entry per way its clock can start, in its initialize
// function, BEFORE its cfg is loaded:
//
//     shared_start_time_add("craft", "craft", "craft", "12:30", "14:30", 5, "13:30")
//
// Read it as: "entry craft, starts on the staff craft, shown as Craft, presets
// from 12:30 to 14:30 every 5 seconds, 13:30 by default". Custom runs from the
// first preset to START_TIME_CUSTOM_SPAN after it, 12:30 to 22:30 here.
// Conditions (shared_start_condition_wait):
//
//     "craft"    the next staff craft (the first split)
//     "release"  the held start's release
//     "exit"     the player leaves the Crazy Place through a portal
//     "portal"   the player is in any portal's teleport animation
//     "button"   a robot head's fire link button is pressed (fire_link_enabled)
//     "foot"     the player enters Odin's hatch foot
//     "round_end" the start round ends (its last zombie dies)
//
// With two or more entries the menu has "Clock starts" (cfg start_condition) to
// pick one, and each entry keeps its own time. level.start_time_forced, a mode
// function, can return an entry key that applies instead (the menu then hides
// the choice). level.start_time_choices, a mode function, can return the entry
// keys the current Start Location offers (a mode with several locations, each
// with its own time): only those are picked from and listed.
//
// Saved settings: <cfg>_time is a preset number, not a time (0 is the first
// preset, 1 the next, ...), plus custom_<cfg>, custom_<cfg>_minutes and
// custom_<cfg>_seconds. The first entry's cfg is "craft" whatever its key, the
// craft_time keys saved cfgs and save slots use. The earliest time any entry
// allows decides the first robot cycle the menus offer.

#define START_TIME_CUSTOM_SPAN  600 // Custom start time range after an entry's first preset, seconds

shared_start_time_add(key, condition, label, first_time, last_time, step_seconds, default_time)
{
    if(!isdefined(level.start_times)) level.start_times = [];
    cfg = key;
    if(!level.start_times.size) cfg = "craft"; // The craft_time keys of saved cfgs.

    entry = practice_start_time_entry_create(cfg, first_time, last_time, step_seconds, default_time);
    entry.key = key;
    entry.condition = condition;
    entry.label = label;
    entry.custom_last_seconds = entry.first_seconds + START_TIME_CUSTOM_SPAN;
    level.start_times[level.start_times.size] = entry;
}

// Start Time back to the entry's default preset, custom off (a row's hold action).
shared_start_time_reset()
{
    entry = shared_start_time_entry();
    self cfg_set_int(entry.cfg + "_time", practice_start_time_default_preset(entry));
    self cfg_set_int("custom_" + entry.cfg, 0);
}

// The custom start time of entry key ends at last_time instead of START_TIME_CUSTOM_SPAN after its first preset.
shared_start_time_custom_end(key, last_time)
{
    foreach(entry in level.start_times)
        if(entry.key == key) entry.custom_last_seconds = practice_time_text_to_seconds(last_time);
}

// The forced entry key, or undefined when the player's choice applies.
shared_start_time_forced_key()
{
    if(!isdefined(level.start_time_forced)) return undefined;
    return [[ level.start_time_forced ]]();
}

// The entries "Clock starts" picks from: level.start_time_choices, else all.
shared_start_time_entries()
{
    if(!isdefined(level.start_time_choices)) return level.start_times;
    entries = [];
    foreach(key in [[ level.start_time_choices ]]())
        foreach(entry in level.start_times)
            if(entry.key == key) entries[entries.size] = entry;
    return entries;
}

// The entry that applies: forced, else the "Clock starts" choice.
shared_start_time_entry()
{
    key = shared_start_time_forced_key();
    if(isdefined(key))
    {
        foreach(entry in level.start_times)
            if(entry.key == key) return entry;
    }
    entries = shared_start_time_entries();
    index = get_cfg_int("start_condition");
    if(index < 0 || index >= entries.size) index = 0; // Hand-edited cfg, or another location's choice.
    return entries[index];
}

// The earliest time any entry allows, in seconds: Custom starts at the first preset.
shared_start_time_earliest_seconds()
{
    earliest = undefined;
    foreach(entry in level.start_times)
        if(!isdefined(earliest) || entry.first_seconds < earliest) earliest = entry.first_seconds;
    return earliest;
}

// Adds every entry's start time settings to a mode's default cfg.
shared_start_time_defaults(settings_ar)
{
    settings_ar["start_condition"] = 0;
    foreach(entry in level.start_times)
        settings_ar = practice_start_time_entry_defaults(settings_ar, entry);
    return settings_ar;
}

// seconds, moved into the entry's Custom range.
shared_start_time_custom_clamp(entry, seconds)
{
    if(seconds < entry.first_seconds) return entry.first_seconds;
    if(seconds > entry.custom_last_seconds) return entry.custom_last_seconds;
    return seconds;
}

// The entry's Custom time in seconds. The menu rows and the clock both read it, so
// the rows show what the run gets, also for a saved time outside the range.
shared_start_time_custom_time(entry)
{
    minutes = get_cfg_int("custom_" + entry.cfg + "_minutes");
    seconds = get_cfg_int("custom_" + entry.cfg + "_seconds");
    return shared_start_time_custom_clamp(entry, minutes * 60 + seconds);
}

// The start time the player picked for the entry that applies, in seconds
// (13:20 is 800).
shared_start_time_seconds()
{
    entry = shared_start_time_entry();
    if(get_cfg_int("custom_" + entry.cfg)) return shared_start_time_custom_time(entry);
    return practice_start_time_preset_seconds(entry);
}

// Adds "Start Time" and the Custom submenu of the entry that applies, then
// "Clock starts" (two or more entries, none forced), to a mode's settings menu.
// Every mode calls it right after its Start Location row.
shared_start_time_menu(menu, hold_default)
{
    entry = shared_start_time_entry();
    time_text = practice_seconds_to_time_text(shared_start_time_seconds());
    if(get_cfg_int("custom_" + entry.cfg)) time_text += " ^7(custom)";
    label = "Start Time";
    if(entry.label != "") label = label + " (" + entry.label + ")";
    create_option(menu, label + ": ^3" + time_text, ::shared_start_time_next_preset);
    // hold_default: holding frag on the row puts the start time back to its default preset, custom off
    if(is_true(hold_default)) self set_option_hold(menu, ::shared_start_time_reset, "DEFAULT");

    custom = add_submenu(menu, "custom_start", "Custom Start Time", "Custom Start Time");
        add_cfg_toggle(custom, "Enabled", "custom_" + entry.cfg);
        custom_time = shared_start_time_custom_time(entry);
        create_option(custom, "Minutes: ^3" + int(custom_time / 60), ::shared_custom_minute_step);
        create_option(custom, "Seconds: ^3" + custom_time % 60, ::shared_custom_second_step);

    entries = shared_start_time_entries();
    if(entries.size > 1 && !isdefined(shared_start_time_forced_key()))
    {
        labels = [];
        foreach(entry in entries) labels[labels.size] = entry.label;
        add_cfg_choice(menu, "Clock Starts", "start_condition", labels);
    }
}

// Menu action for Custom's Minutes: the next minute, back to the first after the
// last. The seconds stay unless the range stops short of them in that minute.
shared_custom_minute_step()
{
    self.menu.step_repeats = true;
    entry = shared_start_time_entry();
    custom_time = shared_start_time_custom_time(entry);
    minutes = int(custom_time / 60) + 1;
    if(minutes > int(entry.custom_last_seconds / 60)) minutes = int(entry.first_seconds / 60);
    self shared_custom_time_set(entry, minutes * 60 + custom_time % 60);
}

// Menu action for Custom's Seconds: the next second, wrapping within the part of
// this minute the range covers (at 12:30 to 22:30, 12:30 to 12:59 and 22:00 to 22:30).
shared_custom_second_step()
{
    self.menu.step_repeats = true;
    entry = shared_start_time_entry();
    custom_time = shared_start_time_custom_time(entry);
    minute_start = custom_time - custom_time % 60;
    stepped = custom_time + 1;
    if(stepped >= minute_start + 60 || stepped > entry.custom_last_seconds) stepped = minute_start;
    self shared_custom_time_set(entry, stepped);
}

// Editing a custom time turns it on. Saves both rows: a minute step can move the
// seconds too.
shared_custom_time_set(entry, custom_time)
{
    custom_time = shared_start_time_custom_clamp(entry, custom_time);
    level.mode_cfg["custom_" + entry.cfg] = 1;
    level.mode_cfg["custom_" + entry.cfg + "_seconds"] = custom_time % 60;
    self cfg_set_int("custom_" + entry.cfg + "_minutes", int(custom_time / 60));
}

// Chat "time 18:07" (level.practice_map.set_start_time). Returns false for a mode
// with no start time.
shared_set_start_time(minutes, seconds)
{
    if(!isdefined(level.start_times)) return false;
    self practice_start_time_set_custom(shared_start_time_entry(), minutes, seconds);
    return true;
}

// Menu action for "Start Time": turns Custom off and moves to the next preset.
// After the last preset it goes back to the first.
shared_start_time_next_preset()
{
    self practice_start_time_step_preset(shared_start_time_entry());
}

// Starts the segment timer and, for a condition other than the craft (which the
// first split handles), waits for it on the player. Call on the player.
shared_start_time_begin()
{
    level thread shared_segment_timer(level.segment.split, ::shared_start_clock);
    entry = shared_start_time_entry();
    if(entry.condition != "craft") self thread shared_start_condition_wait(entry.condition);
}

// Waits for the start condition, then starts the run clock. "release" starts
// it at once (called at the release).
shared_start_condition_wait(condition)
{
    level endon("end_game");
    self endon("disconnect");
    switch(condition)
    {
        case "exit":
            // stargate_teleport_player sets teleporting while the player still
            // stands at the exit (the Crazy Place exit sends no notify).
            while(!(is_true(self.teleporting) && self maps\mp\zm_tomb_chamber::is_player_in_chamber())) wait 0.05;
            break;
        case "portal":
            // stargate_teleport_player sets it for the whole teleport, in or out.
            while(!is_true(self.teleporting)) wait 0.05;
            break;
        case "button":
            // activate_fire_link sets it on a press during the three robot round.
            flag_wait("fire_link_enabled");
            break;
        case "foot":
            // The foot stomp sets it to the robot id (Odin is 0) as it takes them up.
            while(!(isdefined(self.in_giant_robot_head) && self.in_giant_robot_head == ROBOT_ODIN)) wait 0.05;
            break;
        case "round_end":
            // The start round's last zombie dies: vanilla round_think notifies it before the round number moves on.
            level waittill("end_of_round");
            break;
    }
    shared_setup_trace("start condition " + condition + " met");
    shared_segment_clock_go();
    label = level.segment.start_split_label;
    if(!isdefined(label)) label = shared_start_split_text(condition);
    shared_segment_start_row(label);
}

// First split row of a start whose clock does not start at a craft (a craft start's
// first row is its staff's split): named by what starts it, in grey (^8, ^9 draws
// brown), the time white. segment.start_split_label overrides it.
shared_start_split_text(condition)
{
    switch(condition)
    {
        case "exit": return "^8EXIT ^7";
        case "portal":
            if(is_true(level.segment.use_exit)) return "^8EXIT ^7";
            return "^8ENTER ^7";
        case "round_end": return "^8ROUND END ^7";
        case "button": return "^8BUTTON ^7";
        case "foot": return "^8FOOT ^7";
    }
    return "^8RELEASE ^7";
}

// Sets the run clock to the picked start time and lines the robots (unless the
// mode already sent them) and the OOPA and despawn checks up with it.
// Robots follow the standard schedule (round 12 trio). The "Trio skip" setting
// switches to the schedule without trios, modes without it use the standard.
shared_start_clock()
{
    // Read the settings once, so every timing thread uses the same values.
    start_seconds = shared_start_time_seconds();
    // segment.start_seconds_func: the mode computes the clock instead (Panzer Start F4B, from Odin's walk)
    if(isdefined(level.segment.start_seconds_func)) start_seconds = [[ level.segment.start_seconds_func ]]();
    level.segment_start_seconds = start_seconds;
    robots_waiting = !flag("start_robots");
    if(robots_waiting) shared_robot_schedule(start_seconds, !get_cfg_int("trioskip"));
    // Whole ms: start_seconds_func can give fractions, and % (practice_check_delay) takes ints only.
    level.game_start_time = int(getTime() - start_seconds * 1000);
    print("O-Prac run clock started at " + start_seconds + " s (game_start_time " + level.game_start_time + ", getTime " + getTime() + ")");
    if(robots_waiting) flag_set("start_robots");
}

/*##############################################################################
                              Robot schedule
##############################################################################*/
// Run time at which robot cycle n starts, in ms (exact for 0.05 s steps):
// 0:37.00 + (n - 1) * 2:01.85 (a robot walks 1:56.85, then the loop waits 5 s).
// round12_trio (standard): cycle ROUND12_TRIO_CYCLE is round 12's three robot
// cycle, it ends 9.90 s later and delays every later cycle. Without it (trioskip
// on) no cycle is delayed.
shared_robot_cycle_start_ms(cycle, round12_trio)
{
    start_ms = 37000 + (cycle - 1) * 121850;
    if(round12_trio && cycle > ROUND12_TRIO_CYCLE) start_ms += 9900;
    // segment.robot_trio_cycle: an earlier trio (Panzer Start F4B, round 8's at cycle 5) delays the cycles after it too
    if(isdefined(level.segment) && isdefined(level.segment.robot_trio_cycle) && cycle > level.segment.robot_trio_cycle) start_ms += 9900;
    return start_ms;
}

// The first cycle that starts at or after the craft.
shared_robot_first_cycle(craft_seconds, round12_trio)
{
    craft_ms = int(craft_seconds * 1000);
    cycle = 1;
    while(shared_robot_cycle_start_ms(cycle, round12_trio) < craft_ms) cycle++;
    return cycle;
}

// The first cycle any start time setting can reach. The round 12 trio only
// delays later cycles, so the standard schedule gives the earliest.
// segment.robot_menu_first_cycle overrides it, segment.robot_snap_ms reaches a
// cycle that started that much before the earliest time.
shared_robot_earliest_cycle()
{
    if(isdefined(level.segment) && isdefined(level.segment.robot_menu_first_cycle)) return level.segment.robot_menu_first_cycle;
    earliest = shared_start_time_earliest_seconds();
    if(isdefined(level.segment) && isdefined(level.segment.robot_snap_ms)) earliest -= level.segment.robot_snap_ms / 1000.0;
    return shared_robot_first_cycle(earliest, true);
}

// Holds the robots until the first cycle that starts at or after the craft.
shared_robot_schedule(craft_seconds, round12_trio)
{
    craft_ms = int(craft_seconds * 1000);
    // A start before round 12 past the trio cycle's start: that cycle walked as a
    // single, round 12's trio is still ahead and delays no cycle before the craft.
    if(round12_trio && isdefined(level.segment) && isdefined(level.segment.round) && level.segment.round < 12 && shared_robot_cycle_start_ms(ROUND12_TRIO_CYCLE, true) < craft_ms)
        round12_trio = false;
    cycle = shared_robot_first_cycle(craft_seconds, round12_trio);
    level.segment_next_robot_cycle = cycle;
    level.segment_robot_wait = (shared_robot_cycle_start_ms(cycle, round12_trio) - craft_ms) / 1000.0;
    // segment.robot_snap_ms: a cycle that starts within that much of the clock start, before or after, walks from it
    // (Panzer Start: 8:45 takes cycle 5 at 8:44.40, 10:45 cycle 6 at 10:46.25)
    if(isdefined(level.segment.robot_snap_ms))
    {
        if(cycle > 1 && craft_ms - shared_robot_cycle_start_ms(cycle - 1, round12_trio) <= level.segment.robot_snap_ms)
            cycle--;
        if(abs(shared_robot_cycle_start_ms(cycle, round12_trio) - craft_ms) <= level.segment.robot_snap_ms)
        {
            level.segment_next_robot_cycle = cycle;
            level.segment_robot_wait = 0;
        }
    }

    // A trio that started before the craft used up round 12's three robot cycle.
    level.segment_three_robot_round = 0;
    if(round12_trio && shared_robot_cycle_start_ms(ROUND12_TRIO_CYCLE, round12_trio) < craft_ms)
        level.segment_three_robot_round = 12;
    // segment.no_trio_round: a round whose three robot cycle never comes (Panzer Start's round 8)
    if(isdefined(level.segment.no_trio_round)) level.segment_three_robot_round = level.segment.no_trio_round;

    if(cycle > 1) level thread shared_robot_projected_cycle(cycle - 1, round12_trio, craft_ms);
}

// Cycle tracker for the cycle the schedule puts before the craft, so the display
// shows its timing instead of waiting for the first real cycle: "start" while
// its walk would still be going, then "end" when the walk would finish. Display
// only: no robot walks for it, and only "single" or "trios" is known.
shared_robot_projected_cycle(cycle, round12_trio, craft_ms)
{
    level endon("end_game");

    start_ms = shared_robot_cycle_start_ms(cycle, round12_trio);
    end_ms = shared_robot_cycle_start_ms(cycle + 1, round12_trio) - 5000; // The loop waits 5 s after each cycle.
    robot = "Single";
    if(round12_trio && cycle == ROUND12_TRIO_CYCLE) robot = "Trios";
    if(isdefined(level.segment.robot_trio_cycle) && cycle == level.segment.robot_trio_cycle) robot = "Trios";

    if(craft_ms < end_ms)
    {
        shared_robot_projected_cycle_report(cycle, "Start", start_ms, robot);
        wait (end_ms - craft_ms) / 1000.0;
    }
    shared_robot_projected_cycle_report(cycle, "End", end_ms, robot);
}

// Writes a projected cycle line to the cycle display.
shared_robot_projected_cycle_report(cycle, state, time_ms, robot)
{
    level.cycle_string = game_time_string(get_cfg_int("cycle_tracker_ms"), time_ms) + " | Cycle " + cycle + " " + state + " | " + robot;
    if(isDefined(level.cycle_display)) level.cycle_display setTextUnlimited(CYCLE_DISPLAY_PIPE + level.cycle_string);
}

/*##############################################################################
                              Starting weapons
##############################################################################*/
// The start's primary gun and claymores, and on a held start the upgraded Mauser.
shared_starting_weapons()
{
    // Called before the player spawns, and vanilla's spawn loadout would replace
    // the MP40: wait until the player is in the game with the starting pistol.
    self endon("disconnect");
    while(self.sessionstate != "playing" || !self hasweapon("c96_zm")) wait 0.05;

    // A held start has the Mauser upgraded from the start, not at the release.
    if(is_true(level.segment.upgrade_mauser))
    {
        self takeweapon("c96_zm");
        self maps\mp\zombies\_zm_weapons::weapon_give("c96_upgraded_zm", 1);
        self shared_boomhilda_ammo();
    }

    // "STG acquired": the STG-44, plain or upgraded, instead.
    switch(get_cfg_int("stg_start"))
    {
        case STG_YES:    weapon = "mp44_zm"; break;
        case STG_PAPPED: weapon = "mp44_upgraded_zm"; break;
        default:         weapon = "mp40_zm"; break;
    }
    // segment.primary_weapon: the mode's choice instead
    if(isdefined(level.segment.primary_weapon)) weapon = level.segment.primary_weapon;
    if(weapon == "mp44_upgraded_zm")
        self giveWeapon(weapon, 0, self maps\mp\zombies\_zm_weapons::get_pack_a_punch_weapon_options(weapon));
    else
        self giveWeapon(weapon);
    if(level.segment.claymore) self maps\mp\zombies\_zm_weap_claymore::claymore_setup();
    wait 0.05;
    self switchToWeapon(weapon);
}

// "Boomhilda ammo" and "Boomhilda clip": the upgraded Mauser's ammo at the start.
// The total is clamped to what the weapon holds (clip size plus max stock, read
// from the weapon). Full puts as much in the clip as fits, random rolls any
// split the clip and stock can hold: a total above the max stock forces some
// into the clip, a total below the clip size can all sit in the clip.
shared_boomhilda_ammo()
{
    weapon = "c96_upgraded_zm";
    clip_max = weaponclipsize(weapon);
    stock_max = weaponmaxammo(weapon);

    setting = get_cfg_int("boomhilda_ammo");
    if(setting == BOOMHILDA_AMMO_RANDOM) total = randomint(clip_max + stock_max + 1);
    else total = setting * BOOMHILDA_AMMO_STEP;
    if(total > clip_max + stock_max) total = clip_max + stock_max;

    clip_high = total;
    if(clip_high > clip_max) clip_high = clip_max;
    clip_low = total - stock_max;
    if(clip_low < 0) clip_low = 0;
    clip = clip_high;
    if(get_cfg_int("boomhilda_clip") == BOOMHILDA_CLIP_RANDOM) clip = clip_low + randomint(clip_high - clip_low + 1);

    self setweaponammoclip(weapon, clip);
    self setweaponammostock(weapon, total - clip);
    print("O-Prac: Boomhilda " + clip + " clip, " + (total - clip) + " stock (weapon holds " + clip_max + " + " + stock_max + ")");
}

shared_boomhilda_ammo_text()
{
    setting = get_cfg_int("boomhilda_ammo");
    if(setting == BOOMHILDA_AMMO_RANDOM) return "random";
    return "" + setting * BOOMHILDA_AMMO_STEP;
}

// Held starts from Post-Ice on (the Mauser is upgraded at setup).
shared_boomhilda_menu(settings)
{
    create_option(settings, "Boomhilda Ammo: ^3" + shared_boomhilda_ammo_text(), ::cfg_increment_int, "boomhilda_ammo", array(0, BOOMHILDA_AMMO_RANDOM));
    if(get_cfg_int("boomhilda_ammo") != 0) add_cfg_choice(settings, "Boomhilda Clip", "boomhilda_clip", array("full", "random"));
}

shared_boomhilda_defaults(settings_ar)
{
    settings_ar["boomhilda_ammo"] = BOOMHILDA_AMMO_RANDOM - 1; // 150, full ammo.
    settings_ar["boomhilda_clip"] = BOOMHILDA_CLIP_FULL;
    return settings_ar;
}

/*##############################################################################
                              Portals and Crazy Place spots
##############################################################################*/
// Creates an element's Crazy Place exit, as entering through its portal does.
shared_enable_chamber_exit(staff_index)
{
    entrance = shared_teleport_pad(staff_index);
    while(!isdefined(level.a_portal_exit_frames) || !isdefined(level.a_portal_exit_frames[staff_index])) wait 0.05;
    if(!isdefined(entrance.exit_enabled) || !entrance.exit_enabled)
    {
        entrance.exit_enabled = 1;
        level thread maps\mp\zm_tomb_teleporter::run_chamber_exit(staff_index);
    }
}

// An element's portal entrance struct. run_chamber_entrance_teleporter moves it
// to the portal's middle once the portal is built.
shared_teleport_pad(element)
{
    foreach(pad in getstructarray("trigger_teleport_pad", "targetname"))
        if(pad.script_int == element) return pad;
    return undefined;
}

// In the element's tunnel in front of its portal, facing it: where leaving the
// Crazy Place by that element's exit puts the player. Vanilla run_chamber_exit
// sends them to the exit trigger's target. Call once the portal is open (the pad
// is moved to the portal's middle then). Undefined when a struct is missing.
shared_tunnel_portal_spots(element)
{
    pad = shared_teleport_pad(element);
    landing = undefined;
    exit_trigger = level.a_teleport_exit_triggers[element];
    if(isdefined(exit_trigger) && isdefined(exit_trigger.target))
        landing = getstructarray(exit_trigger.target, "targetname")[0];
    if(!isdefined(pad) || !isdefined(landing))
    {
        shared_setup_trace("portal spot " + element + " not found");
        return undefined;
    }
    yaw = vectortoangles(pad.origin - landing.origin)[1];
    shared_setup_trace("portal spot " + element + " " + landing.origin + " yaw " + yaw);
    return shared_start_spots(landing.origin, (0, yaw, 0), landing.origin, (0, yaw, 0));
}

// Units from an exit portal, outside the 120 within which the open portal takes
// the player (vanilla teleporter_radius_think).
#define CHAMBER_EXIT_DISTANCE  180

// In the Crazy Place, CHAMBER_EXIT_DISTANCE in front of the element's exit portal,
// on the ground, facing it.
// Call once the exit is enabled (its struct has its position then).
shared_chamber_exit_spots(element)
{
    portal = level.a_teleport_exits[element].origin;
    // The use trigger stands in front of the portal: go further out that way.
    trigger = level.a_teleport_exit_triggers[element].origin;
    direction = vectornormalize((trigger[0] - portal[0], trigger[1] - portal[1], 0));
    spot = portal + direction * CHAMBER_EXIT_DISTANCE;
    origin = groundpos((spot[0], spot[1], trigger[2] + 30));
    angles = (0, vectortoangles(portal - spot)[1], 0);
    shared_setup_trace("exit spot " + element + " " + origin + " angles " + angles);
    return shared_start_spots(origin, angles, origin, angles);
}

/*##############################################################################
                              Mode pieces shared by segment starts
##############################################################################*/
// Presses of the native pickup trigger, 0.25 s apart, before the staff is given directly.
#define UPGRADED_STAFF_PICKUP_TRIES  4

// Picks up an upgraded staff (element) through its native pickup trigger. The
// trigger exists once the staff is charged, but it only listens after the staff
// has moved into place, so the notify is repeated a few times, then the staff is given directly.
shared_take_upgraded_staff(element)
{
    flag_wait("ee_all_staffs_upgraded");
    wait 1;
    staff = maps\mp\zm_tomb_craftables::get_staff_info_from_element_index(element);
    while(!isDefined(staff.upgrade.trigger)) wait 0.05;
    upgraded = staff.upgrade;
    // The native pickup refuses a player who carries another staff.
    foreach(weapon in self getWeaponsListPrimaries())
    {
        shared_setup_trace("carrying " + weapon);
        if(issubstr(weapon, "staff") && weapon != upgraded.weapname) self takeWeapon(weapon);
    }
    // A short try only: in every unattended pass (2026-12-10, 2026-12-12) the trigger stayed silent during setup and
    // the 40 tries cost 10 s of setup, while the press after release (shared_sync_upgraded_staff) is answered.
    for(attempt = 0; attempt < UPGRADED_STAFF_PICKUP_TRIES && !self hasWeapon(upgraded.weapname); attempt++)
    {
        upgraded.trigger notify("trigger", self);
        wait 0.25;
    }
    // The trigger did not answer: give the staff as the native pickup does.
    if(!self hasWeapon(upgraded.weapname))
    {
        shared_setup_trace("staff " + element + " pickup trigger silent, giving it directly");
        upgraded ghost();
        self giveWeapon(upgraded.weapname);
        self switchToWeapon(upgraded.weapname);
        self setWeaponAmmoClip(upgraded.weapname, weaponClipSize(upgraded.weapname));
        upgraded.owner = self;
        upgraded notify("staff_equip");
        upgraded.charger.is_inserted = 0;
        upgraded setClientField("staff_charger", 0);
        upgraded.charger.full = 1;
        maps\mp\zm_tomb_craftables::set_player_staff(upgraded.weapname, self);
        // Vanilla's pickup thread still waits for its press, so the player's first press would hand
        // the staff back instead of placing it: press it once after release.
        self thread shared_sync_upgraded_staff(upgraded);
    }
    shared_setup_trace("staff " + element + " in hand: " + self hasWeapon(upgraded.weapname));
}

// After release vanilla listens: one press with the staff in hand runs its pickup
// (the held staff swapped for itself), and vanilla moves on to the charger's place trigger.
shared_sync_upgraded_staff(upgraded)
{
    self endon("disconnect");
    flag_wait("segment_ready");
    for(attempt = 0; attempt < 80; attempt++)
    {
        if(self getcurrentweapon() != upgraded.weapname)
        {
            wait 0.25;
            continue;
        }
        upgraded.trigger notify("trigger", self);
        if(upgraded waittill_any_timeout(0.25, "staff_equip") == "staff_equip")
        {
            shared_setup_trace("upgraded staff synced with vanilla after release");
            return;
        }
    }
    shared_setup_trace("upgraded staff sync: vanilla never answered");
}

// Robot cycles and feet random, the Rain fire hatch on Odin, cycle tracker on.
shared_robot_defaults(settings_ar, rain_foot)
{
    for(cycle = 1; cycle <= ROBOT_CYCLE_COUNT; cycle++)
    {
        settings_ar["cycle_" + cycle] = ROBOT_RANDOM;
        settings_ar["foot_" + cycle] = FOOT_RANDOM;
    }
    settings_ar["rain_foot"] = rain_foot;
    settings_ar["rain_robot"] = ROBOT_ODIN; // Rain Fire hatch robot (segment default).
    settings_ar["cycle_tracker_ms"] = 0;
    settings_ar["cycle_tracker"] = 1;
    settings_ar["plane_display"] = 1; // Plane Cycle Display (shared_plane_display)
    return settings_ar;
}

// Random discs for every scramble from first_scramble on (segment.first_scramble).
shared_disc_defaults(settings_ar, first_scramble)
{
    for(scramble = first_scramble; scramble <= 4; scramble++)
        settings_ar["disc_" + scramble] = 0;
    return settings_ar;
}

// A segment start's shared defaults after its own keys: start times, items, no headshot
// reward, then shared_segment_tail_defaults.
shared_segment_defaults(settings_ar, gen2_solved, rain_foot, first_scramble)
{
    settings_ar = shared_start_time_defaults(settings_ar);
    settings_ar = shared_part_defaults(settings_ar);
    settings_ar = shared_segment_item_defaults(settings_ar);
    settings_ar["headshot_reward"] = 0;
    return shared_segment_tail_defaults(settings_ar, gen2_solved, rain_foot, first_scramble);
}

// Schedules, relays, robots, discs from first_scramble on (undefined: no disc keys) and puzzle RNG.
shared_segment_tail_defaults(settings_ar, gen2_solved, rain_foot, first_scramble)
{
    settings_ar = shared_schedule_defaults(settings_ar);
    settings_ar = shared_relay_defaults(settings_ar, gen2_solved);
    settings_ar = shared_robot_defaults(settings_ar, rain_foot);
    if(isdefined(first_scramble)) settings_ar = shared_disc_defaults(settings_ar, first_scramble);
    return puzzle_rng_defaults(settings_ar);
}

// The Ice route's round 10 (Pre-Ice) and round 11 (Post-Ice). R2L: the Gen 3
// spawn door is open, the Gen 2 spawn door closed, and Cycle 1 Foot
// (trench_path: 1 Gen 2, 2 Gen 3, 0 random) picks which second door is open.
// Otherwise both Gen 3 doors are closed. The R2L route shows the AK chalk
// (unless the B23R rolls) and needs one tank setup trip less.
shared_ice_route(segment)
{
    segment.ice_route = true;
    shared_ice_route_doors(segment);
    segment.tank_trips = 2 - get_cfg_int("r2l");

    segment.points_spent_claimed = false;
    segment.perks = array("specialty_longersprint");
    if(get_cfg_int("dt_start")) segment.perks[segment.perks.size] = "specialty_rof";
    segment.perks[segment.perks.size] = "specialty_armorvest";
    shared_plane_option(segment);
    segment.tablet = ::shared_tablet_carried_clean;
    segment.disc_shortcut_gem = "crypt_gem_ice";
}

// The Ice route's doors, by the R2L Route (r2l) and Cycle 1 Foot (trench_path) settings.
shared_ice_route_doors(segment)
{
    if(get_cfg_int("r2l"))
    {
        trench_path = get_cfg_int("trench_path");
        if(trench_path == 0) trench_path = 1 + cointoss();
        segment.excluded_doors = array(SPAWN_GEN2);
        if(trench_path == 1) segment.excluded_doors[segment.excluded_doors.size] = GEN3;
        else                 segment.excluded_doors[segment.excluded_doors.size] = GEN2;
    }
    else
        segment.excluded_doors = array(GEN3, SPAWN_GEN3);
    segment.wallbuy_ak = get_cfg_int("r2l");
}

// tablet: picked up at the bunker and carried, still dirty (the Ice route).
shared_tablet_carried_clean()
{
    self shared_tablet_carried_dirty();
    self setclientfieldtoplayer( "player_tablet_state", 1 );
    self.sq_one_inch_punch_stage = 4;
    self thread maps\mp\zm_tomb_ee_side::tablet_cleanliness_thread();
}

// tablet: charged and lying clean in the church birdbath, waiting to be picked up
// (vanilla stage 3, after the 20 church kills of church_volume_death_check). The
// birdbath trigger takes it (stage 3 -> 4), as in a run.
shared_tablet_in_birdbath()
{
    self shared_tablet_take();
    self.sq_one_inch_punch_tablet = maps\mp\zm_tomb_ee_side::spawn_tablet_model( self.sq_one_inch_punch_tablet_num, "church", "clean" );
    self setclientfieldtoplayer( "player_tablet_state", 0 );
    self.sq_one_inch_punch_stage = 3;
}

// MP40 Tile Clue setting: the MP40 clip's last digit is the place, counted from
// the low x side, of the tile the Ice gem shows first.
shared_mp40_tile_clue()
{
    self endon("disconnect");
    self endon("death");
    level endon("ice_puzzle_1_complete");

    if(!get_cfg_int("mp40_tile_clue")) return;

    // The gem starts at -1: wait for the quest to select a tile.
    answer = undefined;
    while(!isdefined(answer) || !self hasweapon("mp40_zm"))
    {
        tiles = getentarray("ice_ceiling_tile", "script_noteworthy");
        gem = getent("ice_chamber_gem", "targetname");
        answer = undefined;
        if(isdefined(gem) && isdefined(gem.value) && gem.value >= 0)
        {
            foreach(tile in tiles)
                if(isdefined(tile.value) && tile.value == gem.value) answer = tile;
        }
        if(!isdefined(answer) || !self hasweapon("mp40_zm")) wait 0.05;
    }

    index = 1;
    foreach(tile in tiles) if(tile.origin[0] < answer.origin[0]) index++;

    ammo = self getweaponammoclip("mp40_zm");
    ammo = ammo - ammo % 10 + index;
    if(ammo > weaponclipsize("mp40_zm")) ammo -= 10;
    self setweaponammoclip("mp40_zm", ammo);
}

// Easter egg step 3 done: the floor is gone, as vanilla watch_for_triple_attack
// leaves it, and the mech fight can start.
shared_open_ee_hole()
{
    flag_set("ee_mech_zombie_hole_opened");
    floor = getent("easter_mechzombie_spawn", "targetname");
    if(isDefined(floor)) floor delete();
    hole = getent("fire_link_damage", "targetname");
    if(isDefined(hole)) hole delete();
}

// Easter egg steps 1 to 3, each finished while its vanilla stage (zm_tomb_ee_main_step_N)
// is running, then waits for step 4 to start.
shared_ee_steps_to_hole()
{
    // Step 1: set by the fourth upgraded staff (staff_charger_check).
    shared_setup_trace("EE: waiting all staffs upgraded");
    flag_wait("ee_all_staffs_upgraded");
    // Step 2: the staffs placed in the robot heads. They stay in their chargers.
    shared_ee_wait_stage("step_2");
    flag_set("ee_all_staffs_placed");
    // Step 3: the fire link opened the hole (watch_for_triple_attack).
    shared_ee_wait_stage("step_3");
    shared_open_ee_hole();
    shared_ee_wait_stage("step_4");
}

// Easter egg steps 1 to 5, then waits for step 6 to start. Step 4 needs
// ee_quadrotor_disabled when it starts and the drone pickup of step 5 clears it again.
shared_ee_steps_to_drone()
{
    shared_ee_steps_to_hole();
    // Step 4: the fight is won before the drone reaches the hole, so the stage
    // spawns no Panzers.
    flag_set("ee_mech_zombie_fight_completed");
    flag_set("ee_quadrotor_disabled");
    // Step 5: the drone taken back from the pilot (quadrotor_pickup_think).
    shared_ee_wait_stage("step_5");
    flag_clear("ee_quadrotor_disabled");
    flag_set("ee_maxis_drone_retrieved");
    level thread shared_ee_remove_biplane();
    shared_ee_wait_stage("step_6");
}

// Each stage's init_stage names it in level._cur_stage_name.
shared_ee_wait_stage(stage)
{
    shared_setup_trace("EE: waiting " + stage);
    while(!isdefined(level._cur_stage_name) || level._cur_stage_name != stage) wait 0.05;
}

// Deletes step 5's zombie blood biplane (spawn_zombie_blood_plane), which it
// sends even with the drone retrieved. A run has no biplane at this point.
shared_ee_remove_biplane()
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

// "Zombies Left" setting of a start with a Round setting.
// The most zombies the chosen round can have.
shared_round_zombies_max(round_key)
{
    return practice_round_zombie_count(get_cfg_int(round_key));
}

// The saved zombies left, kept within 1 and the round's maximum.
shared_round_zombies_left(round_key, zombies_key)
{
    zombies = get_cfg_int(zombies_key);
    max = shared_round_zombies_max(round_key);
    if(zombies > max) zombies = max;
    if(zombies < 1) zombies = 1;
    return zombies;
}

// Menu action: one more zombie left, wrapping to 1 after the maximum.
shared_next_round_zombies(round_key, zombies_key)
{
    zombies = shared_round_zombies_left(round_key, zombies_key) + 1;
    if(zombies > shared_round_zombies_max(round_key)) zombies = 1;
    self.menu.step_repeats = true;
    self cfg_set_int(zombies_key, zombies);
}

shared_add_round_zombies_option(menu, round_key, zombies_key)
{
    create_option(menu, "Zombies Left: ^3" + shared_round_zombies_left(round_key, zombies_key) + " ^7(of " + shared_round_zombies_max(round_key) + ")", ::shared_next_round_zombies, round_key, zombies_key);
}

// "Zombies Killed" setting of a start with a Round setting: the saved kills, kept within 0 and one short of the
// round's maximum.
shared_round_kills(round_key, kills_key)
{
    kills = get_cfg_int(kills_key);
    max = shared_round_zombies_max(round_key) - 1;
    if(kills > max) kills = max;
    if(kills < 0) kills = 0;
    return kills;
}

// Menu action: one more zombie killed, wrapping to 0 after the most.
shared_next_round_kills(round_key, kills_key)
{
    kills = shared_round_kills(round_key, kills_key) + 1;
    if(kills >= shared_round_zombies_max(round_key)) kills = 0;
    self.menu.step_repeats = true;
    self cfg_set_int(kills_key, kills);
}

shared_add_round_kills_option(menu, round_key, kills_key)
{
    create_option(menu, "Zombies Killed: ^3" + shared_round_kills(round_key, kills_key) + " ^7(of " + shared_round_zombies_max(round_key) + ")", ::shared_next_round_kills, round_key, kills_key);
}

/*##############################################################################
                              Start spots
##############################################################################*/
// A segment start's two spots (origin and view angles): Craft on the excavation
// floor and Exit at a Crazy Place exit. Each mode defines its own and passes them
// at load.
shared_start_spots(craft_origin, craft_angles, exit_origin, exit_angles)
{
    spots = spawnstruct();
    spots.craft_origin = craft_origin;
    spots.craft_angles = craft_angles;
    spots.exit_origin = exit_origin;
    spots.exit_angles = exit_angles;
    return spots;
}

// Puts the player on the start's Exit spot, or its Craft spot.
shared_teleport_to_start(spots, use_exit)
{
    if(use_exit)
    {
        self setorigin(spots.exit_origin);
        self setplayerangles(spots.exit_angles);
    }
    else
    {
        self setorigin(spots.craft_origin);
        self setplayerangles(spots.craft_angles);
    }
}

/*##############################################################################
                              Segment runner
##############################################################################*/
// Every segment start has the same shape. Its file builds a segment description
// (<mode>_segment) and its initialize calls shared_segment_install(<mode>_segment()).
// Its registered run function is shared_run_segment. The description holds what
// differs as data (gems, perks, doors...) plus the mode's own steps: setup (the
// map setup), start (setup, start spot, release and run clock) and on_spawn
// (what happens as the player spawns). Starts that hold the player while setup
// runs use shared_held_start. Pre-Ice has its own start because of Peek Code.

// Game seconds (timescale 10: a tenth of that in real time) before a held start
// whose setup has not finished releases the player anyway.
#define SEGMENT_SETUP_TIMEOUT  300

// A segment description with the values most starts share. The mode overrides
// what differs and sets split, gems and setup.
shared_segment()
{
    segment = spawnstruct();
    segment.staffs = [];                    // staffs the setup completes (shared_staff_install)
    segment.tank_trips = 2;                 // shared_tank_setup_trips
    segment.story_release = "segment_ready"; // flag of the release: story lines play natively from it (shared_story_segment_install)
    segment.excluded_doors = undefined;     // doors left closed (shared_open_doors)
    segment.open_mound = true;              // false: the mound stays closed for the player, with native timing
    segment.leave_gramophone = false;       // shared_open_mound
    segment.required_items = shared_required_items(array()); // always collected: the setup needs them (shared_item_required)
    segment.generators = ::shared_power_all_generators; // the generator step after the black screen (undefined: none captured)
    segment.wallbuy_ak = false;             // shared_wallbuy_outlines
    segment.box_rewards = true;             // false: no challenge is filled or claimed (shared_give_box_reward), no One Inch Punch
    segment.points_spent_claimed = true;    // "points spent" box reward already claimed
    segment.claymore = true;                // shared_starting_weapons gives claymores
    segment.perks = array("specialty_longersprint", "specialty_armorvest", "specialty_additionalprimaryweapon", "specialty_rof");
    segment.kill_plane = true;
    segment.plane_rows = false;             // shared_plane_option: Plane Shot, Plane Part and Plane Spawn rows apply
    segment.plane_sync = false;             // the plane flies at the start, spawned at the Plane Spawn time (shared_plane_sync_install)
    segment.plane_spawn_base = PLANE_SPAWN_BASE; // run clock of the plane's spawn in a run (Plane Spawn row's middle)
    segment.panzer_spot = undefined;        // shared_prespawn_panzer
    segment.panzer_spot_wave = undefined;   // which Panzer (1 = first) panzer_spot is for
    segment.solved_relays = undefined;      // relay_* keys always solved (shared_relay_solved)
    segment.tablet = ::shared_tablet_cleaned;   // undefined: left where the map puts it
    segment.score = 6500;                   // points on release
    segment.round_kills = undefined;        // instead of round_zombies: zombies of the round already killed
    segment.round_zombies_keys = undefined; // instead of round_zombies: (round key, zombies key) of a "Zombies" setting (shared_round_zombies_left)
    segment.place_player = undefined;       // optional: the player's one move, just before release (held start)
    segment.start_split_label = undefined;  // optional: a split row when the start condition starts the clock (shared_segment_start_row)
    segment.start_time_before_place = false; // true: the start condition is watched from before place_player (a portal teleport there)
    segment.segment_timer_portal = false;   // true: a Freedom start's segment timer starts on a portal entry, not the fire link
    segment.early_teleport = false;         // true: move to the start spot at spawn (a Panzer waits for them in the Crazy Place)
    segment.on_spawn = ::shared_hold_at_start;
    segment.start = ::shared_held_start;
    segment.first_scramble = 1;             // first disc scramble still ahead (Mound discs menu)
    segment.disc_shortcut_gem = undefined;  // crypt gem the first scramble lines up with (shared_disc_shortcut_gem)
    segment.last_disc_aligned = false;      // true: the shortcut lines up the last dial too (no Last Disc Turn row)
    segment.discs_untouched = false;        // true: the dials keep their scrambles, no shortcut, no Skip First Disc (shared_segment_stg)
    segment.drone_option = false;           // the mode has a Maxis Drone setting (shared_drone_option)
    segment.robot_last = undefined;         // ROBOT_*: robot of the last cycle walked before the start (shared_robot_cycling)
    segment.robot_snap_ms = undefined;      // set: a cycle starting within this of the clock start walks from it (shared_robot_schedule)
    segment.robot_menu_first_cycle = undefined; // set: the robot menus' first cycle (the mode sets the ones before itself)
    segment.no_trio_round = undefined;      // set: that round never has a three robot cycle
    segment.start_seconds_func = undefined; // set: returns the clock's start seconds instead of the Start Time setting
    segment.robot_trio_cycle = undefined;   // set: that cycle was a trio, later cycles start 9.90 s later
    segment.primary_weapon = undefined;     // set: shared_starting_weapons gives it instead of the MP40 or STG
    segment.drone_on_table = false;         // true: the crafted Maxis drone waits on its table instead of in hand
    segment.ice_route = false;              // shared_ice_route: Plane Part and R2L settings apply
    segment.punch_element = undefined;      // set: the upgraded Iron Fist of that element, given without its flourish
    return segment;
}

// Waits like shared_starting_weapons, so vanilla's spawn loadout cannot give the
// knife back.
shared_give_upgraded_punch(element)
{
    self endon("disconnect");
    while(self.sessionstate != "playing" || (!self hasweapon("c96_zm") && !self hasweapon("c96_upgraded_zm"))) wait 0.05;
    self shared_set_punch("one_inch_punch_" + element + "_zm");
}

// Vanilla one_inch_punch_melee_attack without the flourish (no weapon switch, no
// animation): the punch replaces the melee weapon at once.
shared_set_punch(weapon)
{
    if(!is_true(self.one_inch_punch_flag_has_been_init)) self ent_flag_init("melee_punch_cooldown");
    self.one_inch_punch_flag_has_been_init = 1;
    // one_inch_punch_<element>_zm. Vanilla's element of the plain upgraded one is "upgraded".
    self.b_punch_upgraded = weapon != "one_inch_punch_zm";
    self.str_punch_element = undefined;
    if(self.b_punch_upgraded) self.str_punch_element = strtok(weapon, "_")[3];
    self takeweapon(self get_player_melee_weapon());
    self giveweapon(weapon);
    self set_player_melee_weapon(weapon);
    self thread maps\mp\zombies\_zm_weap_one_inch_punch::monitor_melee_swipe();
}

// Load-time hooks, flags and state every segment start needs.
shared_segment_install(segment)
{
    level.segment = segment;
    level.shared_tank_setup_trips = segment.tank_trips; // Tank trips are read at runtime.
    flag_init("shared_tank_setup_done"); // Set when the setup trips are done.
    shared_schedules_init(11); // The route's skip pushes the first Templars to round 11.
    shared_segment_replacefuncs();
    shared_story_segment_install();
    shared_mechz_delay_install();
    // The fast unlock shortens the opening: only for a mound the setup opens.
    if(segment.open_mound) replacefunc( maps\mp\zm_tomb_main_quest::run_gramophone_door, ::shared_fast_mound_unlock );
    replacefunc( maps\mp\zm_tomb_quest_crypt::chamber_discs_randomize, ::shared_chamber_discs_randomize);
    if(segment.staffs.size) shared_staff_install(segment.staffs);
    if(segment.plane_sync) shared_plane_sync_install();

    flag_init("start_robots");
    flag_clear("start_robots");
    level.delay_robot = true;
    level.zombie_round_start_delay = 0;
    level.n_disc_scrambles = 0; // Mound opening -> 1, each setup orb -> the next.
    level.cycle_string = "Awaiting Run Start"; // Until the run clock starts.
    level.start_timing["time_sting"] = "";
    level.start_timing["ms"] = 0;
    level.start_timing["cycle"] = 0;
}

// The shared startup: map state, rewards, loadout and the always-on threads,
// then the mode's start. Every segment start registers it as its run function.
shared_run_segment()
{
    segment = level.segment;
    setDvar("timescale", 10);
    flag_wait("initial_players_connected");
    attaining27 = get_players()[0];
    level.segment_player = attaining27;
    if(isdefined(segment.on_spawn)) attaining27 thread [[ segment.on_spawn ]]();

    //Map state
    level thread shared_open_doors(segment.excluded_doors);
    if(segment.open_mound) level thread shared_open_mound(segment.leave_gramophone);
    level thread shared_apply_relays();
    level thread shared_wallbuy_outlines(segment.wallbuy_ak);
    level thread shared_unlock_gems(segment.gems);

    //Box rewards
    if(segment.box_rewards)
    {
        if(get_cfg_int("headshot_reward"))
            attaining27 thread shared_give_box_reward("zc_headshots");
        attaining27 thread shared_give_box_reward("zc_boxes_filled", true);
        attaining27 thread shared_give_box_reward("zc_points_spent", segment.points_spent_claimed);
        attaining27 thread shared_give_box_reward("zc_zone_captures");
        if(isdefined(segment.punch_element))
            attaining27 thread shared_give_upgraded_punch(segment.punch_element);
        else
            attaining27 thread maps\mp\zombies\_zm_weap_one_inch_punch::one_inch_punch_melee_attack();
    }

    //Perks and guns
    attaining27 thread shared_perks(segment.perks);
    attaining27 thread shared_starting_weapons();

    flag_wait("initial_blackscreen_passed");
    shared_setup_trace("blackscreen passed");
    flag_set("menu_active");
    if(isdefined(segment.generators)) level thread [[ segment.generators ]]();
    if(segment.kill_plane) attaining27 thread shared_kill_plane();
    attaining27 thread shared_shovel();
    if(isdefined(segment.tablet)) attaining27 thread [[ segment.tablet ]]();
#ifdef PRAC_DEV
    level thread pointlog_run(); // dev builds: the point log (origins_menu\dev\pointlog.gsc)
#endif
    attaining27 thread shared_pointbased_drops();

    attaining27 [[ segment.start ]]();
}

/*##############################################################################
                              Held start
##############################################################################*/
// Every segment start but Pre-Ice: the player waits frozen on the start spot
// while setup runs at timescale 10 and is released on the segment round.
// The mode's description sets spots (shared_start_spots), use_exit, round and
// round_zombies (shared_set_round).

// Load-time part of the held start. Call after shared_segment_install.
shared_held_start_install()
{
    level.shared_schedule_hold = "segment_ready"; // Panzers and Templars wait for release.
    flag_init("segment_ready"); // Set when the player is released.
    flag_clear("segment_ready");
    practice_check_phasing("segment_ready", "start_robots"); // Checks wait for release too.
    flag_init("segment_round_ready");
    flag_clear("segment_round_ready");
    flag_init("segment_setup_done");
    flag_clear("segment_setup_done");
    flag_init("segment_panzer_ready");
    flag_clear("segment_panzer_ready");
    flag_init("segment_portals_open"); // The setup's portals have finished opening.
    flag_clear("segment_portals_open");
    flag_init("segment_exit_open"); // A Crazy Place exit has finished opening (shared_run_chamber_exit).
    flag_clear("segment_exit_open");
    level.segment_setup_running = true; // Cleared at the release.
    level.segment.upgrade_mauser = true; // shared_starting_weapons upgrades the starting Mauser.
    level thread shared_held_start_round();
    level thread shared_plane_spawn_early();
}

// Sets the start round and its zombies left, and stops spawning until release.
shared_held_start_round()
{
    zombies = level.segment.round_zombies;
    // The round's size depends on the player count, so it is counted once the
    // player is in (still before the first round starts).
    if(isdefined(level.segment.round_kills))
    {
        flag_wait("initial_players_connected");
        zombies = practice_round_zombie_count(level.segment.round) - level.segment.round_kills;
        if(zombies < 1) zombies = 1; // a saved count past this round's size
    }
    else if(isdefined(level.segment.round_zombies_keys))
    {
        flag_wait("initial_players_connected");
        keys = level.segment.round_zombies_keys;
        zombies = shared_round_zombies_left(keys[0], keys[1]);
    }
    shared_set_round(level.segment.round, zombies);
    // Spawning resumes when the player is released. Release waits for this so
    // the clear cannot land after spawning was turned back on.
    flag_clear("spawn_zombies");
    shared_setup_trace("round ready");
    flag_set("segment_round_ready");
}

// on_spawn: keeps the player frozen where they spawned until release, then the
// held start moves them once. A start with a Panzer waiting in the Crazy Place
// (segment.early_teleport) moves them at spawn instead: the Panzer ignores a
// player in the Crazy Place, so it stays where it landed. Freezing every frame
// also covers the vanilla intro fade, which unfreezes players.
shared_hold_at_start()
{
    self endon("disconnect");
    self.ignoreme = 1;
    self enableinvulnerability();

    while(self.sessionstate != "playing") wait 0.05;
    if(level.segment.early_teleport) self shared_teleport_to_start(level.segment.spots, level.segment.use_exit);

    while(!flag("segment_ready"))
    {
        self freezecontrols(1);
        wait 0.05;
    }
}

// start: runs the mode's setup, then releases the player.
shared_held_start()
{
    // Failsafe: a setup step that never finishes must not keep the player frozen
    // at timescale 10. Release anyway after SEGMENT_SETUP_TIMEOUT game seconds.
    shared_setup_trace("setup start");
    self thread shared_run_setup(level.segment.setup);
    setup_start = gettime();
    self thread shared_panzer_flow(setup_start);
    // The tank's setup trips (vanilla speed) must also be done, so it is parked.
    while(!(flag("segment_setup_done") && flag("shared_tank_setup_done")) && gettime() - setup_start < SEGMENT_SETUP_TIMEOUT * 1000) wait 0.05;
    if(!flag("segment_setup_done") || !flag("shared_tank_setup_done"))
    {
        shared_setup_trace("setup timed out, releasing anyway");
        iprintln("^1Setup timed out, releasing anyway");
    }
    shared_setup_trace("setup done, waiting segment_round_ready");
    flag_wait("segment_round_ready");
    flag_wait("segment_panzer_ready");
    shared_plane_presync(true); // The plane's spawn, timed so it is where a run has it at release.
    shared_setup_trace("released");

    // The player's one move, still frozen at timescale 10 so the zones settle
    // during the half second below.
    if(!isdefined(level.segment.place_player) && !level.segment.early_teleport)
        self shared_teleport_to_start(level.segment.spots, level.segment.use_exit);
    setDvar("timescale", 1);
    wait 0.5; // Normal speed for 500 ms before anything is released.
    level thread shared_refresh_disc_lights();
    // place_player blocks through a portal teleport (about 2.5 s): a "portal"
    // condition has to be watched before it starts.
    if(level.segment.start_time_before_place) self shared_start_time_begin();
    if(isdefined(level.segment.place_player)) self [[ level.segment.place_player ]]();

    self.score = level.segment.score;

    flag_set("spawn_zombies");
    if(!level.segment.start_time_before_place) self shared_start_time_begin(); // A "release" start condition starts the run clock now.
    level.segment_setup_running = undefined; // An open Crazy Place exit starts its 20 seconds.
    flag_set("segment_ready");
    if(get_cfg_int("cycle_tracker")) level thread shared_cycle_display_create();

    self disableinvulnerability();
    self.ignoreme = 0;
    self freezecontrols(0);
}

// A Panzer due on the start round is spawned at the mode's spot as soon as the
// round is ready and lands while the rest of the setup runs, so it is already
// waiting there at release (shared_prespawn_panzer).
shared_panzer_flow(setup_start)
{
    flag_wait("segment_round_ready");
    if(shared_panzer_due_at_spot())
    {
        shared_setup_trace("Panzer pre-spawn");
        shared_prespawn_panzer();
        while(!shared_panzer_landed() && gettime() - setup_start < SEGMENT_SETUP_TIMEOUT * 1000) wait 0.05;
        shared_setup_trace("Panzer landed");
    }
    flag_set("segment_panzer_ready");
}

// Redraws the disc lights after release, twice.
shared_refresh_disc_lights()
{
    discs = getentarray("crypt_puzzle_disc", "script_noteworthy");
    for(pass = 0; pass < 2; pass++)
    {
        foreach(disc in discs)
            disc maps\mp\zm_tomb_quest_crypt::bryce_cake_light_update(0);
        wait 0.25;
    }
}

shared_run_setup(setup)
{
    self [[ setup ]]();
    shared_refresh_staff_icons();
    flag_set("segment_setup_done");
}

// tablet: cleaned at the church and returned, G-Strikes reward claimed.
shared_tablet_cleaned()
{
    self shared_tablet_take();
    table = getent("trigger_oneinchpunch_bunker_table", "targetname");
    // Native stage 4 returns it clean.
    self.sq_one_inch_punch_stage = 4;
    while(self.sq_one_inch_punch_stage == 4)
    {
        table notify("trigger", self);
        wait 0.1;
    }
    // Second punch stage completed: native reward spawn and claim.
    self.sq_one_inch_punch_kills = 20;
    self.sq_one_inch_punch_stage = 6;
    self maps\mp\zm_tomb_ee_side::bunker_spawn_reward();
    while(self.sq_one_inch_punch_stage == 6)
    {
        table notify("trigger", self);
        wait 0.1;
    }
}
