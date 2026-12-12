// Core of every map's practice tool: start-up from the map descriptor, basegame.cfg,
// cheats, HUDs, chat commands and the out-of-playable-area and despawn check timing.

#include maps\mp\_utility;
#include common_scripts\utility;
#include maps\mp\zombies\_zm_utility;
#include maps\mp\gametypes_zm\_hud_util;
#include maps\mp\gametypes_zm\_hud_message;

#include scripts\zm\utility_core\menu_base;
#include scripts\zm\utility_core\menu_utility;
#include scripts\zm\utility_core\saveslots;
#include scripts\zm\utility_core\splits;

/*##############################################################################
                              Map descriptor and start-up
##############################################################################*/
// The core never names map code. Each map's entry script describes its map with this
// struct, fills in the hooks it needs, registers its modes and calls practice_main and
// practice_init. Every hook is optional:
//   initialize()               while the map loads, after the base cfg and before
//                              the mode's initialize: map-wide replacefuncs
//   build_hud_top(menu)        HUD rows right after the Speedometer
//   build_hud(menu)            HUD rows after the core rows
//   build_cheats(menu)         Cheats rows after the core rows
//   extra_weapons              Give Weapon rows the core cannot see
//   give_weapon(weapon)        Give Weapon: true when the map gave it itself (self = player)
//   build_map_menu(root)       the map's own root menus, in every mode
//   base_cfg_defaults(cfg)     returns cfg plus the map's basegame.cfg settings
//   say_command(message)       chat words the core does not know (self = player)
//   open_doors()               replaces the core Open Doors
//   open_doors_extra()         extra step inside the core Open Doors (self = player)
//   oopa_tick()                each out-of-playable-area check (self = player)
//   oopa_hud_spot()            where the OOPA Countdown shows, e.g. a trick (self = player)
//   oopa_hud_spot_label        name of its "only" choice in the HUD menu, like "R2L only"
//   hud_left_shift()           x offset for the left HUD (zone, HP) (self = player)
//   run()                      map-wide threads, started with the core HUDs
//   fixed_splits               the Timer menu is on or off only, no row per split
//   character_names            the map's players by characterindex, for the Character row
//   character_chosen(index)    the level state vanilla sets for that character
//   say_help                   text appended to the chat help line
//   menu_icon                  shader precached for the menu
practice_map(menu_title, tool_name, cfg_dir, mode_dvar)
{
    map = spawnstruct();
    map.menu_title = menu_title;     // Menu header
    map.tool_name = tool_name;       // Start-up message
    map.cfg_dir = cfg_dir;           // Folder of every cfg file, like "O_PRAC/"
    map.mode_dvar = mode_dvar;       // Dvar holding the selected mode
    map.accent_color = (0.54, 0.17, 0.89);
    map.cursor_color = (0.74, 0.56, 1);      // Lighter than the accent, so the bar stands out from the panel
    map.header_text_color = (1, 1, 1);       // Header text on the accent
    return map;
}

// Call from the entry's main(), after registering the modes. The first
// registered mode is the default.
practice_main(map, version)
{
    level.practice_map = map;
    // The B2EE timer skips itself when this is set.
    level.practice_version = version;

    flag_init("menu_active");
    set_dvar_if_unset(map.mode_dvar, level.modes[0].name);
    // A co-op game never loads a solo setup left in the dvar.
    if(getnumexpectedplayers() > 1) setDvar(map.mode_dvar, level.modes[0].name);
    level.mode = get_mode(getDvar(map.mode_dvar));
    level.gamemode = level.mode.name;

    basegame_initialize();
    level thread basegame_character_install();
    [[ level.mode.initialize ]]();

    flag_wait("initial_blackscreen_passed");
    // A map may start the run clock earlier.
    if(!isDefined(level.game_start_time)) level.game_start_time = getTime();
}

// Call from the entry's init(). Starts the mode, the core and the menus.
practice_init()
{
    level thread [[ level.mode.run ]]();
    level thread basegame_run();
    level thread basegame_player_connect_monitor();
    if(isDefined(level.practice_map.menu_icon)) precacheshader(level.practice_map.menu_icon);
    // A release shows its version at start-up only, a dev build keeps it in the title.
    level.menu_title = level.practice_map.menu_title;
    if(level.practice_version == "DEV BUILD") level.menu_title += " " + level.practice_version;
}

/*##############################################################################
                              Player spawn
##############################################################################*/
basegame_player_connect_monitor()
{
	while(true)
	{
		level waittill("connecting", player);
		player thread basegame_player_spawned_monitor();
	}
}

// Per spawn: damage and throw watchers, the menu once, and the speedometer
// (host: basegame.cfg, client: its own <name>_speedometer dvar).
basegame_player_spawned_monitor()
{
	self endon("disconnect");
	level endon("game_ended");

	while(true)
	{
		self waittill("spawned_player");
        self thread basegame_health_damage_monitor();
        self thread basegame_follow_throws_watch();

		if(!isDefined(self.has_menu))
		{
			self.has_menu = true;
			self thread menu_input_loop();
		}

		flag_wait("initial_blackscreen_passed");

		if(self isHost())
		{
			if(get_cfg_int("hud_speed"))
				self thread basegame_speedometer();
		}
		else
		{
			speeddvar = self.name + "_speedometer";
			set_dvar_float_if_unset( speeddvar, "1" );
			if(int(getdvar(speeddvar)))
				self thread basegame_speedometer();
		}
	}
}

/*##############################################################################
                              Follow Throws (Cheats)
##############################################################################*/
// Follow Throws (follow_throws, applies at once): the player rides every grenade they throw
// and is put back where they threw it from. Claymores and the Sliquifier also notify
// grenade_fire, so only basegame_follow_throw_weapons are followed.
basegame_follow_throws_watch()
{
    self endon("disconnect");
    self notify("follow_throws_watch");
    self endon("follow_throws_watch");

    while(true)
    {
        self waittill("grenade_fire", grenade, weapname);
        if(!get_cfg_int("follow_throws") || !isdefined(grenade) || !isdefined(weapname)) continue;
        if(!isinarray(basegame_follow_throw_weapons(), weapname)) continue;
        self thread basegame_follow_throw(grenade, true);
    }
}

// Lethal and tactical grenades of the five maps (vanilla names).
basegame_follow_throw_weapons()
{
    return array("frag_grenade_zm", "sticky_grenade_zm", "beacon_zm", "cymbal_monkey_zm", "emp_grenade_zm", "willy_pete_zm");
}

// The player rides a script model that follows the grenade, so the camera stays on its flight,
// upright, with free look. The out-of-playable-area monitor is off and the player invulnerable
// for the ride (they sit on their own frag). Once the grenade lands, explodes or is gone, the
// player waits 2 s there and, with return_after, goes back to the throw spot.
basegame_follow_throw(grenade, return_after)
{
    self endon("disconnect");

    if(is_true(self.following_throw)) return;
    self.following_throw = true;

    throw_origin = self.origin;
    throw_angles = self getplayerangles();

    self notify("stop_player_out_of_playable_area_monitor");
    self enableinvulnerability();

    // The mount is not linked to the grenade, so a frag's spin cannot turn the view upside down.
    // It copies the grenade's position every server frame (a moveto per frame rubber bands).
    mover = spawn("script_model", grenade.origin);
    mover setmodel("tag_origin");
    mover.angles = (0, throw_angles[1], 0);
    self playerlinktodelta(mover, "tag_origin", 1, 180, 180, 85, 85);
    self setplayerangles(throw_angles);

    grenade thread basegame_follow_throw_land();
    while(isdefined(grenade) && !is_true(grenade.follow_landed))
    {
        mover.origin = grenade.origin;
        wait 0.05;
    }
    wait 2;

    self unlink();
    mover delete();
    if(return_after)
    {
        self setorigin(throw_origin);
        self setplayerangles(throw_angles);
    }
    wait 0.5; // The frag's blast is over before the player can be hurt again
    self disableinvulnerability();
    self thread maps\mp\zombies\_zm::player_out_of_playable_area_monitor();
    self.following_throw = undefined;
}

// self = grenade. Marks it landed once it stops moving.
basegame_follow_throw_land()
{
    self endon("death");
    self waittill("stationary");
    self.follow_landed = true;
}

/*##############################################################################
                              Infinite Ammo (Cheats)
##############################################################################*/
// Infinite Ammo (infinite_ammo, every player, applies at once): every 0.1 s each player gets
// what a Max Ammo drop gives (vanilla full_ammo_powerup: givemaxammo on every weapon, which
// fills the reserve and the offhand counts but never a magazine), so reloads stay. Weapons
// Max Ammo skips are skipped. The shield is repaired and takes no damage, held or planted.
basegame_infinite_ammo_monitor()
{
    level endon("end_game");

    while(true)
    {
        wait 0.1;
        if(!get_cfg_int("infinite_ammo")) continue;
        basegame_shield_install();
        foreach(player in level.players)
            player basegame_infinite_ammo_fill();
    }
}

// Tops up every weapon short of its reserve (offhands also their clip) and repairs the shield.
basegame_infinite_ammo_fill()
{
    if(self.sessionstate != "playing") return;

    foreach(weapon in self getweaponslist(1))
    {
        if(weapon == "none" || is_equipment(weapon)) continue;
        if(isdefined(level.zombie_weapons_no_max_ammo) && isdefined(level.zombie_weapons_no_max_ammo[weapon])) continue;
        if(self getweaponammostock(weapon) < weaponmaxammo(weapon) || self getweaponammoclip(weapon) < weaponclipsize(weapon) && basegame_is_offhand(weapon))
            self givemaxammo(weapon);
    }

    if(!isdefined(self.basegame_shield_damage) && isdefined(self.player_shield_apply_damage))
    {
        self.basegame_shield_damage = self.player_shield_apply_damage;
        self.player_shield_apply_damage = ::basegame_shield_player_damage;
    }
    if(isdefined(self.shielddamagetaken) && self.shielddamagetaken > 0 && isdefined(self.player_shield_reset_health))
        self [[ self.player_shield_reset_health ]]();
}

basegame_is_offhand(weapon)
{
    return is_lethal_grenade(weapon) || is_tactical_grenade(weapon) || is_placeable_mine(weapon);
}

// The shield maps (TranZit, Mob, Origins) apply a held hit through the player's player_shield_apply_damage and a
// planted one through these two level callbacks. Each is wrapped once and goes to the map's own while the cheat is off.
basegame_shield_install()
{
    if(is_true(level.basegame_shield_installed)) return;
    level.basegame_shield_installed = true;
    if(isdefined(level.riotshield_damage_callback))
    {
        level.basegame_shield_owner_damage = level.riotshield_damage_callback;
        level.riotshield_damage_callback = ::basegame_shield_owner_damage;
    }
    if(isdefined(level.deployed_riotshield_damage_callback))
    {
        level.basegame_shield_deployed_damage = level.deployed_riotshield_damage_callback;
        level.deployed_riotshield_damage_callback = ::basegame_shield_deployed_damage;
    }
}

basegame_shield_player_damage(idamage, bheld)
{
    if(get_cfg_int("infinite_ammo")) return;
    self [[ self.basegame_shield_damage ]](idamage, bheld);
}

basegame_shield_owner_damage(idamage, bheld)
{
    if(get_cfg_int("infinite_ammo")) return;
    self [[ level.basegame_shield_owner_damage ]](idamage, bheld);
}

basegame_shield_deployed_damage(idamage)
{
    if(get_cfg_int("infinite_ammo"))
    {
        self.shielddamagetaken = 0;
        return;
    }
    self [[ level.basegame_shield_deployed_damage ]](idamage);
}

/*##############################################################################
                              Core set-up and basegame.cfg
##############################################################################*/
basegame_initialize()
{
    basegame_cfg_init();
    basegame_overrides();
    basegame_apply_show_identifier();
    if(isDefined(level.practice_map.initialize)) [[ level.practice_map.initialize ]]();
}

// After the black screen: start-up message, then the core HUD and cheat monitors.
basegame_run()
{
    level thread basegame_say_command_monitor();
    flag_wait("initial_blackscreen_passed");
    iPrintLn( "^7" + level.practice_map.tool_name + " ^3" + level.practice_version );
    if(menu_equipment_chord()) iPrintLn( "^7Press [^6[{+melee}]^7] + [^6[{+actionslot " + menu_chord_slot() + "}]^7] ^7to open" );
    else iPrintLn( "^7Press [^6[{+melee}]^7] + [^6[{+smoke}]^7] ^7to open" );
    wait 1.8;

    level thread basegame_unitrigger_hud_monitor();
    level thread basegame_counter_health_hud_monitor();
    level thread basegame_zone_hud_monitor();
    level thread basegame_oopa_hud_monitor();
    if(isDefined(level.practice_map.run)) level thread [[ level.practice_map.run ]]();
    level thread basegame_points_hud_monitor();
    level thread basegame_active_zones_hud_monitor();
    level thread basegame_infinite_ammo_monitor();
}

basegame_cfg_init()
{
    level.base_cfg_str = level.practice_map.cfg_dir + "basegame.cfg";
    level.base_cfg = cfg_load(level.base_cfg_str, basegame_default_cfg());
}

basegame_default_cfg()
{
    settings_ar = [];

    settings_ar["hud_points"] = 0;
    settings_ar["oopa"] = 1;
    settings_ar["hud_remaning"] = 0;
    settings_ar["hud_spawned"] = 0;
    settings_ar["hud_health"] = 0;
    settings_ar["hud_zone"] = 0;
    settings_ar["hud_speed"] = 1;
    settings_ar["hud_unitrigger"] = 0;
    settings_ar["hud_active_zones"] = 0;
    settings_ar["hud_oopa"] = 1; // OOPA Countdown: 0 off, 1 on, 2 the map's spot only
    settings_ar["show_identifier"] = 1; // Plutonium's session identifier and script hashes
    settings_ar["menu_key"] = 0; // Opens the menu with melee: 0 special grenade, 1 dpad slot 1 (the shield)
    settings_ar["infinite_ammo"] = 0; // Cheats: reserve ammo, grenades, claymores and the shield never run out
    settings_ar["follow_throws"] = 0; // Cheats: ride every thrown grenade, then back to the throw spot
    settings_ar["player_character"] = 0; // Host: 0 as vanilla picks (row reads random), else 1 + the characterindex
    for(i = 2; i <= 4; i++)
        settings_ar["player_character_" + i] = 0; // Co-op clients by player slot, same values

    if(isDefined(level.practice_map.base_cfg_defaults))
        settings_ar = [[ level.practice_map.base_cfg_defaults ]](settings_ar);
    return settings_ar;
}

// Plutonium's on-screen session identifier (cg_drawIdentifier) and the script
// hashes it flashes at the start of a game (cg_flashScriptHashes). Solo, the
// host's dvars are the player's own.
basegame_apply_show_identifier()
{
    show = get_cfg_int("show_identifier");
    setdvar("cg_flashScriptHashes", show);
    setdvar("cg_drawIdentifier", show);
}

// Menu action for "Show Identifier/Hashes".
basegame_toggle_show_identifier()
{
    self cfg_toggle_binary("show_identifier");
    basegame_apply_show_identifier();
}

// Core replacefuncs, every map and mode.
basegame_overrides()
{
    replacefunc( maps\mp\zombies\_zm::player_out_of_playable_area_monitor, ::basegame_player_out_of_playable_area_monitor);
    replacefunc( maps\mp\zombies\_zm_powerups::watch_for_drop, ::basegame_watch_for_drop );
}

// Spawns the powerup at the player, with the normal timeout.
basegame_give_drop( drop )
{
    powerup = level maps\mp\zombies\_zm_powerups::specific_powerup_drop( drop, self.origin );
    powerup thread maps\mp\zombies\_zm_powerups::powerup_timeout();
}

/*##############################################################################
                              Points HUD
##############################################################################*/
// Points to the next drop (hud_points: 0 off, 1 relative to the first player's score,
// 2 absolute, every player's total). Built and destroyed by the setting, so it switches without a
// restart. Purple once a drop is due. level.score_to_drop exists once the drop watcher runs.
basegame_points_hud_monitor()
{
    level endon("end_game");
    text = "";
    while(true)
    {
        mode = get_cfg_int("hud_points");
        if(mode == 0 || !isDefined(level.score_to_drop))
        {
            if(isDefined(level.point_based_hud)) level.point_based_hud destroy();
            level.point_based_hud = undefined;
            text = "";
            wait 0.25;
            continue;
        }

        if(!isDefined(level.point_based_hud))
        {
            level.point_based_hud = createServerFontString("default", 1.4);
            level.point_based_hud.alignx = "left";
            level.point_based_hud.aligny = "middle";
            level.point_based_hud.horzalign = "right";
            level.point_based_hud.vertalign = "bottom";
            level.point_based_hud.x = -170;
            level.point_based_hud.y = 8;
            level.point_based_hud.alpha = 0.8;
            level.point_based_hud.hidewheninmenu = 0;
            text = "";
        }

        players = get_players();
        point_req = int(level.score_to_drop + 0.99);
        if(mode == 1)
        {
            // This player's points since the last drop.
            point_req -= players[0].score_total - players[0].score;
            point_cur = players[0].score;
        }
        else
        {
            point_cur = 0;
            foreach(player in players)
                if(isDefined(player.score_total)) point_cur += player.score_total;
        }

        new_text = point_cur + "/" + point_req;
        if(new_text != text)
        {
            level.point_based_hud setTextUnlimited(new_text);
            text = new_text;
        }

        if(level.zombie_vars["zombie_drop_item"])
            level.point_based_hud.color = (0.54, 0.17, 0.89);
        else
            level.point_based_hud.color = (1, 1, 1);

        wait 0.05;
    }
}

/*##############################################################################
                              Character
##############################################################################*/
// Wraps level.givecustomcharacters: the chosen characterindex is set, then vanilla's
// function runs.
basegame_character_install()
{
    while(!isDefined(level.givecustomcharacters)) wait 0.05;
    level.practice_give_character = level.givecustomcharacters;
    level.givecustomcharacters = ::basegame_give_character;
}

basegame_give_character()
{
    index = get_cfg_int(self basegame_character_key()) - 1;
    if(index >= 0 && !basegame_character_taken_by_other(self, index))
    {
        self.characterindex = index;
        if(isDefined(level.practice_map.character_chosen)) [[ level.practice_map.character_chosen ]](index);
    }
    self [[ level.practice_give_character ]]();
}

// The player's cfg key: player_character for the host, player_character_<slot 2-4>
// for a co-op client. All saved in the host's basegame.cfg.
basegame_character_key()
{
    slot = self getentitynumber() + 1;
    if(slot <= 1) return "player_character";
    return "player_character_" + slot;
}

// Whether another player already has this characterindex, so two never share one
// (a choice made before the other player picked falls back to vanilla's).
basegame_character_taken_by_other(player, index)
{
    foreach(other in get_players())
        if(other != player && isDefined(other.characterindex) && other.characterindex == index) return true;
    return false;
}

// Whether another connected player has chosen this value (1 + characterindex).
basegame_character_chosen_by_other(value)
{
    foreach(other in get_players())
        if(other != self && get_cfg_int(other basegame_character_key()) == value) return true;
    return false;
}

// Menu action: the player's own character, skipping one another player chose.
// The model and voice are given at spawn.
basegame_next_character(last)
{
    key = self basegame_character_key();
    value = get_cfg_int(key);
    for(i = 0; i <= last; i++)
    {
        value++;
        if(value > last) value = 0;
        if(!value || !self basegame_character_chosen_by_other(value)) break;
    }
    self cfg_set_int(key, value);
    self iprintln("Character applies on restart");
}

/*##############################################################################
                              Active Zones HUD
##############################################################################*/
// Active zones HUD (hud_active_zones): every zone the zone manager keeps active,
// one per line. Built and destroyed by the setting, like the other optional HUDs.
// setTextUnlimited, as the text keeps changing (settext fills the configstrings).
// A dark box behind it, sized from the text, keeps it readable on bright ground.
// HUD text has no measured size, so the box uses estimates.
#define ACTIVE_ZONES_CHAR_WIDTH   6     // Estimated width of one character, HUD units
#define ACTIVE_ZONES_LINE_HEIGHT  14    // Estimated line height, HUD units
#define ACTIVE_ZONES_BOX_MARGIN   4     // Box padding around the text, HUD units
#define ACTIVE_ZONES_BOX_ALPHA    0.35  // Box opacity

basegame_active_zones_hud_monitor()
{
    level endon("end_game");
    hud = undefined;
    box = undefined;
    text = "";
    while(true)
    {
        if(!get_cfg_int("hud_active_zones") || !isDefined(level.zones))
        {
            if(isDefined(hud)) hud destroy();
            if(isDefined(box)) box destroy();
            hud = undefined;
            box = undefined;
            text = "";
        }
        else
        {
            if(!isDefined(hud))
            {
                hud = createServerFontString("default", 1.2);
                hud.alignx = "left";
                hud.aligny = "top";
                hud.horzalign = "left";
                hud.vertalign = "middle";
                // Clear of the timers.
                hud.x = 100;
                hud.y = 30;
                hud.hidewheninmenu = 1;
                hud.sort = 1;

                box = createServerIcon("white", 1, 1);
                box.alignx = "left";
                box.aligny = "top";
                box.horzalign = "left";
                box.vertalign = "middle";
                box.x = hud.x - ACTIVE_ZONES_BOX_MARGIN;
                box.y = hud.y - ACTIVE_ZONES_BOX_MARGIN;
                box.color = (0, 0, 0);
                box.alpha = ACTIVE_ZONES_BOX_ALPHA;
                box.hidewheninmenu = 1;
                box.sort = 0;
            }
            new_text = "active zones:";
            longest = new_text.size;
            lines = 1;
            zones = maps\mp\zombies\_zm_zonemgr::get_active_zone_names();
            if(isDefined(zones))
                foreach(zone in zones)
                {
                    name = basegame_plain_zone_name(zone);
                    new_text = new_text + "\n" + name;
                    if(name.size > longest) longest = name.size;
                    lines++;
                }
            if(new_text != text)
            {
                hud setTextUnlimited(new_text);
                text = new_text;
                box setShader("white", longest * ACTIVE_ZONES_CHAR_WIDTH + ACTIVE_ZONES_BOX_MARGIN * 2, lines * ACTIVE_ZONES_LINE_HEIGHT + ACTIVE_ZONES_BOX_MARGIN * 2);
            }
        }
        wait 0.25;
    }
}

// "zone_bunker_tank_b" -> "bunker tank b".
basegame_plain_zone_name(zone)
{
    if(zone.size >= 5 && getsubstr(zone, 0, 5) == "zone_")
        zone = getsubstr(zone, 5, zone.size);
    name = "";
    foreach(token in strtok(zone, "_"))
    {
        if(name != "") name += " ";
        name += token;
    }
    return name;
}

/*##############################################################################
                              Vanilla overrides
##############################################################################*/
// Vanilla watch_for_drop with score_to_drop kept in level.score_to_drop, so the
// Points HUD can read it.
basegame_watch_for_drop()
{
    flag_wait( "start_zombie_round_logic" );
    flag_wait( "begin_spawning" );
    players = get_players();
    level.score_to_drop = players.size * level.zombie_vars["zombie_score_start_" + players.size + "p"] + level.zombie_vars["zombie_powerup_drop_increment"];

    while ( true )
    {
        flag_wait( "zombie_drop_powerups" );
        players = get_players();
        curr_total_score = 0;

        for ( i = 0; i < players.size; i++ )
        {
            if ( isdefined( players[i].score_total ) )
                curr_total_score += players[i].score_total;
        }

        if ( curr_total_score > level.score_to_drop )
        {
            level.zombie_vars["zombie_powerup_drop_increment"] *= 1.14;
            level.score_to_drop = curr_total_score + level.zombie_vars["zombie_powerup_drop_increment"];
            level.zombie_vars["zombie_drop_item"] = 1;
        }

        wait 0.5;
    }
}

// "percent_drops" off: only point drops (vanilla also drops on 3% of kills).
// With round1_setting, "round1_percent_drops" off does the same on round 1 only.
basegame_percent_drops_install(round1_setting)
{
    level.basegame_round1_percent_drops = round1_setting;
    replacefunc(maps\mp\zombies\_zm_powerups::powerup_drop, ::basegame_powerup_drop);
}

// OVERRIDE: maps\mp\zombies\_zm_powerups::powerup_drop
basegame_powerup_drop( drop_point )
{
    if ( level.powerup_drop_count >= level.zombie_vars["zombie_powerup_drop_max_per_round"] )
    {
        return;
    }

    if ( !isdefined( level.zombie_include_powerups ) || level.zombie_include_powerups.size == 0 )
        return;

    rand_drop = randomint( 100 );

    //MODIFIED: 3% drops can be turned off, always or on round 1 only.
    if ( !get_cfg_int( "percent_drops" ) || level.basegame_round1_percent_drops && level.round_number == 1 && !get_cfg_int( "round1_percent_drops" ) )
        rand_drop = 69;
    //MODIFIED END

    if ( rand_drop > 2 )
    {
        if ( !level.zombie_vars["zombie_drop_item"] )
            return;

        debug = "score";
    }
    else
        debug = "random";

    playable_area = getentarray( "player_volume", "script_noteworthy" );
    level.powerup_drop_count++;
    powerup = maps\mp\zombies\_zm_net::network_safe_spawn( "powerup", 1, "script_model", drop_point + vectorscale( ( 0, 0, 1 ), 40.0 ) );
    valid_drop = 0;

    for ( i = 0; i < playable_area.size; i++ )
    {
        if ( powerup istouching( playable_area[i] ) )
            valid_drop = 1;
    }

    if ( valid_drop && level.rare_powerups_active )
    {
        pos = ( drop_point[0], drop_point[1], drop_point[2] + 42 );

        if ( maps\mp\zombies\_zm_powerups::check_for_rare_drop_override( pos ) )
        {
            level.zombie_vars["zombie_drop_item"] = 0;
            valid_drop = 0;
        }
    }

    if ( !valid_drop )
    {
        level.powerup_drop_count--;
        powerup delete();
        return;
    }

    powerup maps\mp\zombies\_zm_powerups::powerup_setup();
    maps\mp\zombies\_zm_powerups::print_powerup_drop( powerup.powerup_name, debug );
    powerup thread maps\mp\zombies\_zm_powerups::powerup_timeout();
    powerup thread maps\mp\zombies\_zm_powerups::powerup_wobble();
    powerup thread maps\mp\zombies\_zm_powerups::powerup_grab();
    powerup thread maps\mp\zombies\_zm_powerups::powerup_move();
    powerup thread maps\mp\zombies\_zm_powerups::powerup_emp();
    level.zombie_vars["zombie_drop_item"] = 0;
    level notify( "powerup_dropped", powerup );
}

/*##############################################################################
                              Real-run check timing
##############################################################################*/
// Vanilla's periodic checks tick on a fixed rhythm in run time (ms since the black
// screen ends, level.game_start_time):
//   out of playable area   every 3 s at 2.2 s + 0.15 s x character index
//   zombie despawn         every 10 s at 3.2 s
#define PRACTICE_OOPA_PHASE_MS     2200 // First OOPA check, run time ms
#define PRACTICE_OOPA_INDEX_MS      150 // OOPA offset per character index, ms
#define PRACTICE_DESPAWN_PHASE_MS  3200 // First despawn check, run time ms

// A mode that starts mid-run calls this in its initialize, so those checks behave
// as in a real run from where it starts:
//   hold_flag    no checks until it is set (the start's release), undefined = the
//                black screen
//   clock_flag   set when the run clock starts at the start's time
// Between the two the checks keep their normal period. When the clock starts, each
// one's next tick waits for the real run's rhythm. Without this call, vanilla timing.
// The mode initializes both flags (flag_init).
practice_check_phasing(hold_flag, clock_flag)
{
    level.practice_phasing = spawnstruct();
    level.practice_phasing.hold = hold_flag;
    level.practice_phasing.clock = clock_flag;
}

// The first check of a phased mode waits here.
practice_checks_hold()
{
    flag_wait("initial_blackscreen_passed");
    if(isdefined(level.practice_phasing.hold)) flag_wait(level.practice_phasing.hold);
}

// The wait between two ticks of a check with this period (seconds) that ticks
// at run time reference_ms in a real run. Before the clock starts: the period,
// cut short when it starts. Then the first tick waits for the real rhythm and
// the rest the period. Returns whether the ticks are on that rhythm yet.
practice_phased_wait(aligned, period, reference_ms)
{
    if(aligned)
    {
        wait period;
        return true;
    }
    clock = level.practice_phasing.clock;
    if(!flag(clock)) level waittill_any_timeout(period, clock);
    if(!flag(clock)) return false;
    wait practice_check_delay(reference_ms, int(period * 1000));
    return true;
}

// Seconds from now until a check that ticks at run time reference_ms every
// period_ms ticks next.
practice_check_delay(reference_ms, period_ms)
{
    // % takes ints only: a float operand kills the calling thread.
    delay_ms = int(reference_ms - (gettime() - level.game_start_time)) % period_ms;
    if(delay_ms < 0) delay_ms += period_ms;
    return delay_ms / 1000.0;
}

// The wait between out-of-playable-area checks (core monitor, self = player).
basegame_oopa_wait(aligned)
{
    period = maps\mp\zombies\_zm::get_player_out_of_playable_area_monitor_wait_time();
    if(!isdefined(level.practice_phasing))
    {
        wait period;
        return true;
    }
    return practice_phased_wait(aligned, period, PRACTICE_OOPA_PHASE_MS + PRACTICE_OOPA_INDEX_MS * self.characterindex);
}

// The wait between despawn checks, for a map's zombie_tracking_init override.
// Its first check waits in practice_checks_hold when phased.
practice_despawn_wait(aligned)
{
    if(!isdefined(level.practice_phasing))
    {
        wait level.zombie_tracking_wait;
        return true;
    }
    return practice_phased_wait(aligned, level.zombie_tracking_wait, PRACTICE_DESPAWN_PHASE_MS);
}

/*##############################################################################
                              Out of playable area
##############################################################################*/
// Vanilla player_out_of_playable_area_monitor's condition: outside every life
// brush, and in a kill brush or outside the enabled playable area.
basegame_out_of_playable_area()
{
	return !self maps\mp\zombies\_zm::in_life_brush() && (self maps\mp\zombies\_zm::in_kill_brush() || !self maps\mp\zombies\_zm::in_enabled_playable_area());
}

// OOPA Countdown (hud_oopa): a bar filling from each out-of-playable-area check
// to the next, framed red once a check caught the player out. 1: while the player is
// out of the playable area, or at the map's spot. 2: only at the map's spot
// (practice_map oopa_hud_spot). No bar before the first check (phased modes
// hold it until their release).
basegame_oopa_hud_monitor()
{
	level endon("end_game");
	while(true)
	{
		setting = get_cfg_int("hud_oopa");
		foreach(player in get_players())
		{
			show = false;
			if(setting && isdefined(player.practice_oopa_tick))
			{
				spot = isdefined(level.practice_map.oopa_hud_spot) && player [[ level.practice_map.oopa_hud_spot ]]();
				if(setting == 2) show = spot;
				else show = spot || player basegame_out_of_playable_area();
			}
			if(show)
			{
				if(!isdefined(player.practice_oopa_bar))
				{
					player.practice_oopa_bar = player createbar((1, 1, 1), 24, 2);
					player.practice_oopa_bar setpoint("CENTER", "CENTER", 0, 12);
				}
				elapsed = (gettime() - player.practice_oopa_tick) / (maps\mp\zombies\_zm::get_player_out_of_playable_area_monitor_wait_time() * 1000);
				if(elapsed > 1) elapsed = 1;
				player.practice_oopa_bar updatebar(elapsed);
				if(is_true(player.practice_oopa_failing)) player.practice_oopa_bar.color = (1, 0, 0);
				else player.practice_oopa_bar.color = (0, 0, 0);
			}
			else if(isdefined(player.practice_oopa_bar))
			{
				player.practice_oopa_bar destroyelem();
				player.practice_oopa_bar = undefined;
			}
		}
		wait 0.05;
	}
}

// Vanilla player_out_of_playable_area_monitor. The oopa setting: 0 no kill, 1 kill
// with the laugh, else kill without it.
basegame_player_out_of_playable_area_monitor()
{
	self notify("stop_player_out_of_playable_area_monitor");
	self endon("stop_player_out_of_playable_area_monitor");
	self endon("disconnect");
	level endon("end_game");
	while(!isdefined(self.characterindex))
	{
		wait 0.05;
	}
	//MODIFIED: a mode that starts mid-run holds the checks until its release, then
	// puts them on a real run's timing (practice_check_phasing)
	aligned = !isdefined(level.practice_phasing);
	if(aligned) wait 0.15 * self.characterindex;
	else practice_checks_hold();
	//MODIFIED END
	while(true)
	{
		//MODIFIED: the OOPA Countdown times from each check and shows its result
		self.practice_oopa_tick = gettime();
		self.practice_oopa_failing = self basegame_out_of_playable_area();
		if(isdefined(level.practice_map.oopa_tick)) self [[ level.practice_map.oopa_tick ]]();
		//MODIFIED END
		if(self.sessionstate == "spectator")
		{
			aligned = self basegame_oopa_wait(aligned); //MODIFIED: real-run timing when phased
			continue;
		}
		if(is_true(level.hostmigration_occured))
		{
			aligned = self basegame_oopa_wait(aligned); //MODIFIED: real-run timing when phased
			continue;
		}
		//MODIFIED: vanilla's condition, shared with the OOPA Countdown
		if(self basegame_out_of_playable_area())
		//MODIFIED END
		{
			if(!isdefined(level.player_out_of_playable_area_monitor_callback) || self [[level.player_out_of_playable_area_monitor_callback]]())
			{
				self maps\mp\zombies\_zm_stats::increment_map_cheat_stat("cheat_out_of_playable");
				self maps\mp\zombies\_zm_stats::increment_client_stat("cheat_out_of_playable", 0);
				self maps\mp\zombies\_zm_stats::increment_client_stat("cheat_total", 0);
				if(get_cfg_int("oopa") == 1) self playlocalsound(level.zmb_laugh_alias);
				wait 0.5;
                if(get_cfg_int("oopa"))
                {
                    if(get_players().size == 1 && flag("solo_game") && (isdefined(self.waiting_to_revive) && self.waiting_to_revive))
                    {
                        level notify("end_game");
                    }
                    else
                    {
                        self disableinvulnerability();
                        self.lives = 0;
                        self dodamage(self.health + 1000, self.origin);
                        self.bleedout_time = 0;
                    }
                }
			}
		}
        else
        {
        }
		aligned = self basegame_oopa_wait(aligned); //MODIFIED: real-run timing when phased
	}
}

/*##############################################################################
                              Speedometer
##############################################################################*/
basegame_speedometer()
{
    self endon("kill_speedometer");

    self.speedometer = createfontstring("default", 1.4);
    self.speedometer.alpha = 0.8;
    self.speedometer.hidewheninmenu = 1;
    self.speedometer setpoint("CENTER", "CENTER", 0, 190);

    while (true)
    {
        self basegame_speedometer_update();
        wait 0.05;
    }
}

// Shows the horizontal speed, coloured green -> yellow -> red across the sprint
// speed range (cyan in afterlife).
basegame_speedometer_update()
{
    velocity = int(length(self getvelocity() * (1, 1, 0))); // Horizontal speed only
    self.speedometer setValue(velocity);

    if(isdefined( self.afterlife ) && self.afterlife )
    {
        self.speedometer.color = (0.6, 1.0, 1.0);      // Pale cyan
        self.speedometer.glowcolor = (0.3, 0.8, 1.0);  // Cyan glow
        return;
    }

    // Speed range of the colour gradient, units per second
    if(self hasperk("specialty_longersprint"))
    {
        min_speed = 310.0;
        max_speed = 390.0;
    }
    else
    {
        min_speed = 260.0;
        max_speed = 350.0;
    }

    // Position in the range, clamped to 0-1
    ratio = (velocity - min_speed) / (max_speed - min_speed);
    ratio = max(0, min(1, ratio));

    if (ratio < 0.5)
    {
        rt = ratio / 0.5;
        self.speedometer.color = (0.6 + 0.4 * rt, 1.0, 0.6); // green -> yellow
        self.speedometer.glowcolor = (0.4 + 0.3 * rt, 0.7, 0.4);
    }
    else
    {
        rt = (ratio - 0.5) / 0.5;
        self.speedometer.color = (1.0, 1.0 - 0.8 * rt, 0.6 - 0.6 * rt); // yellow -> red
        self.speedometer.glowcolor = (0.7, 0.7 - 0.6 * rt, 0.4 - 0.4 * rt);
	}
}

/*##############################################################################
                              Chat commands
##############################################################################*/
// Chat words: save slots, time and map first, then the core words, then the map's.
basegame_say_command_monitor()
{
	while(true)
	{
		level waittill("say", message, player);
		// Before the lowercasing below: slot names keep their case.
		if(player saveslot_say_command(message)) continue;
		if(player practice_time_say_command(tolower(message))) continue;
		if(player change_map_say_command(tolower(message))) continue;
		switch(tolower(message))
		{
			case "help":
				player basegame_say_help();
				break;

			case "restart":
				player set_gamemode(level.gamemode);
				break;

			case "max":
				player basegame_give_drop("full_ammo");
				break;

			case "insta":
				player basegame_give_drop("insta_kill");
				break;

			case "nuke":
				player basegame_give_drop("nuke");
				break;

			case "double":
				player basegame_give_drop("double_points");
				break;

			case "points":
				player set_points(1000000);
				break;

			case "demi":
				player toggle_demigod();
				break;
			case "pap":
				player upgrade_weapon();
				break;
            case "doors":
                player thread open_all_doors();
                break;
            default:
                if(isdefined(level.practice_map.say_command))
                    player thread [[ level.practice_map.say_command ]](tolower(message));
                break;
		}
	}
}

basegame_say_help()
{
	self iprintln("^3restart^7, ^3map^7, ^3time^7, ^3save^7, ^3load^7, ^3slot");
	line = "^3max^7, ^3insta^7, ^3nuke^7, ^3double^7, ^3points^7, ^3demi^7, ^3pap^7, ^3doors";
	if(isDefined(level.practice_map.say_help)) line += level.practice_map.say_help;
	self iprintln(line);
}

/*##############################################################################
                              Unitrigger HUD
##############################################################################*/
// Shows the unitrigger the engine selected for each player: state, entity number,
// name and type.

// Menu action for the Unitrigger HUD row.
basegame_toggle_unitrigger_hud()
{
    level.base_cfg["hud_unitrigger"] = 1 - get_cfg_int("hud_unitrigger");
    write_config(level.base_cfg, level.base_cfg_str);
    if(!get_cfg_int("hud_unitrigger")) basegame_unitrigger_hud_destroy_all();
    self refresh_menu();
}

basegame_unitrigger_hud_destroy_all()
{
    if(!isDefined(level.unitrigger_debug_huds)) return;
    foreach(record in level.unitrigger_debug_huds)
        if(isDefined(record) && isDefined(record.hud)) record.hud destroy();
    level.unitrigger_debug_huds = [];
}

basegame_unitrigger_hud_monitor()
{
    level notify("stop_unitrigger_debug");
    level endon("stop_unitrigger_debug");
    basegame_unitrigger_hud_destroy_all();
    level.unitrigger_debug_huds = [];
    level thread basegame_unitrigger_hud_game_end();
    while(true)
    {
        if(!get_cfg_int("hud_unitrigger"))
            basegame_unitrigger_hud_destroy_all();
        else
        {
            present = [];
            foreach(player in get_players())
            {
                if(!isDefined(player)) continue;
                index = player getentitynumber();
                present[index] = true;
                record = level.unitrigger_debug_huds[index];
                if(isDefined(record) && record.player != player)
                {
                    if(isDefined(record.hud)) record.hud destroy();
                    record = undefined;
                }
                if(!isDefined(record))
                {
                    record = spawnstruct();
                    record.player = player;
                    record.hud = player createFontString("default", 1.1);
                    // Left aligned, right of the split timer's column, clear of the menu panel.
                    record.hud setpoint("LEFT", "TOP", -200, 110);
                    record.text = "";
                    level.unitrigger_debug_huds[index] = record;
                }
                text = player basegame_unitrigger_hud_text();
                if(text != record.text)
                {
                    record.hud setTextUnlimited(text);
                    record.text = text;
                }
            }
            // Keep HUD ownership outside the player entity so disconnect cleanup works.
            foreach(index, record in level.unitrigger_debug_huds)
            {
                if(isDefined(record) && !isDefined(present[index]))
                {
                    if(isDefined(record.hud)) record.hud destroy();
                    level.unitrigger_debug_huds[index] = undefined;
                }
            }
        }
        wait 0.1;
    }
}

basegame_unitrigger_hud_game_end()
{
    level notify("replace_unitrigger_debug_cleanup");
    level endon("replace_unitrigger_debug_cleanup");
    level waittill("game_ended");
    level notify("stop_unitrigger_debug");
    basegame_unitrigger_hud_destroy_all();
}

basegame_unitrigger_hud_text()
{
    trigger = level._unitriggers.trigger_pool[self getentitynumber()];
    if(!isDefined(trigger)) return "^3Unit trigger: ^7none";
    status = "^7selected (inactive)";
    if(isDefined(trigger.thread_running) && trigger.thread_running) status = "^2active";
    name = "unnamed";
    type = "unitrigger";
    if(isDefined(trigger.stub))
    {
        if(isDefined(trigger.stub.targetname) && trigger.stub.targetname != "") name = trigger.stub.targetname;
        else if(isDefined(trigger.stub.equipname)) name = trigger.stub.equipname;
        else if(isDefined(trigger.stub.script_noteworthy)) name = trigger.stub.script_noteworthy;
        if(isDefined(trigger.stub.script_unitrigger_type)) type = trigger.stub.script_unitrigger_type;
    }
    return "^3Unit trigger: " + status + " ^7#" + trigger getentitynumber() + " " + name + " (" + type + ")";
}

/*##############################################################################
                              Zombie counter, health and zone HUDs
##############################################################################*/
// One owner creates, updates and destroys the zombie counters and health bars.
basegame_counter_health_hud_monitor()
{
    level thread basegame_watch_game_over();
    while(true)
    {
        spawned = get_round_enemy_array().size;
        if(get_cfg_int("hud_remaning"))
        {
            if(!isdefined(level.zombie_counter_hud))
            {
                level.zombie_counter_hud = createServerFontString("default", 1.3);
                level.zombie_counter_hud setpoint("LEFT", "CENTER", 60, 185);
                level.zombie_counter_hud.label = &"remaining: ^1";
            }
            level.zombie_counter_hud setvalue(spawned + level.zombie_total);
        }
        else if(isdefined(level.zombie_counter_hud))
        {
            level.zombie_counter_hud destroy();
            level.zombie_counter_hud = undefined;
        }
        if(get_cfg_int("hud_spawned"))
        {
            if(!isdefined(level.zombie_spawned_hud))
            {
                level.zombie_spawned_hud = createServerFontString("default", 1.3);
                level.zombie_spawned_hud setpoint("LEFT", "CENTER", 60, 200);
                level.zombie_spawned_hud.label = &"spawned: ^1";
            }
            level.zombie_spawned_hud setvalue(spawned);
        }
        else if(isdefined(level.zombie_spawned_hud))
        {
            level.zombie_spawned_hud destroy();
            level.zombie_spawned_hud = undefined;
        }
        foreach(player in get_players())
            player basegame_update_health_bar();
        wait 0.05;
    }
}

// Health HUD (hud_health): value and bar, with the regen bar below.
basegame_update_health_bar()
{
    if(!get_cfg_int("hud_health"))
    {
        if(isdefined(self.practice_health_bg)) self.practice_health_bg destroy();
        if(isdefined(self.practice_health_fill)) self.practice_health_fill destroy();
        if(isdefined(self.practice_health_value)) self.practice_health_value destroy();
        if(isdefined(self.practice_regen_bg)) self.practice_regen_bg destroy();
        if(isdefined(self.practice_regen_fill)) self.practice_regen_fill destroy();
        self.practice_regen_bg = undefined;
        self.practice_regen_fill = undefined;
        self.practice_health_value = undefined;
        self.practice_health_bg = undefined;
        self.practice_health_fill = undefined;
        return;
    }
    if(!isdefined(self.practice_health_bg))
    {
        self.practice_health_bg = newclienthudelem(self);
        self.practice_health_bg.horzalign = "left";
        self.practice_health_bg.vertalign = "bottom";
        self.practice_health_bg.alignx = "left";
        self.practice_health_bg.aligny = "top";
        self.practice_health_bg.x = -10;
        self.practice_health_bg.y = -42;
        self.practice_health_bg.color = (0.1, 0.1, 0.1);
        self.practice_health_bg.alpha = 0.8;
        self.practice_health_bg.sort = 1999;
        self.practice_health_bg setshader("white", 70, 8);
        self.practice_health_fill = newclienthudelem(self);
        self.practice_health_fill.horzalign = "left";
        self.practice_health_fill.vertalign = "bottom";
        self.practice_health_fill.alignx = "left";
        self.practice_health_fill.aligny = "top";
        self.practice_health_fill.x = -9;
        self.practice_health_fill.y = -41;
        self.practice_health_fill.sort = 2000;
    }
    if(!isdefined(self.practice_health_value))
    {
        self.practice_health_value = createfontstring("default", 1.4);
        self.practice_health_value.horzalign = "left";
        self.practice_health_value.vertalign = "bottom";
        self.practice_health_value.alignx = "left";
        self.practice_health_value.aligny = "middle";
        self.practice_health_value.x = -30;
        self.practice_health_value.y = -36;
        self.practice_health_value.sort = 2000;
        self.practice_health_value.color = (1, 1, 1);
    }
    shift = self basegame_hud_left_shift();
    self.practice_health_bg.x = hud_edge_x("left", -10) + shift;
    self.practice_health_fill.x = hud_edge_x("left", -9) + shift;
    self.practice_health_value.x = hud_edge_x("left", -30) + shift;
    self.practice_hud_shift = shift;

    // Downed and game-over players keep 100 health, so they show as dead.
    alive = self basegame_hud_alive();
    health = 0;
    if(alive) health = self.health;
    self.practice_health_value setvalue(health);
    fraction = 0;
    if(alive && isdefined(self.maxhealth) && self.maxhealth > 0)
        fraction = self.health / self.maxhealth;
    if(fraction < 0) fraction = 0;
    if(fraction > 1) fraction = 1;
    width = int(68 * fraction);
    if(width < 1) width = 1;
    self.practice_health_fill setshader("white", width, 6);
    self.practice_health_fill.alpha = 0.9;
    if(fraction <= 0) self.practice_health_fill.alpha = 0;
    self.practice_health_fill.color = (1, 1, 1);
    self basegame_update_regen_bar();
}

basegame_zone_hud_monitor()
{
    level endon("end_game");
    while(true)
    {
        foreach(player in get_players())
            player basegame_update_zone_hud();
        wait 0.25;
    }
}

// Zone HUD (hud_zone): the player's zone as a plain name.
basegame_update_zone_hud()
{
    if(!get_cfg_int("hud_zone"))
    {
        if(isdefined(self.practice_zone_hud)) self.practice_zone_hud destroy();
        self.practice_zone_hud = undefined;
        self.practice_zone_text = undefined;
        return;
    }
    if(!isdefined(self.practice_zone_hud))
    {
        self.practice_zone_hud = createfontstring("default", 1.3);
        self.practice_zone_hud.horzalign = "left";
        self.practice_zone_hud.vertalign = "bottom";
        self.practice_zone_hud.alignx = "left";
        self.practice_zone_hud.aligny = "middle";
        self.practice_zone_hud.x = -30;
        self.practice_zone_hud.y = -55;
        self.practice_zone_hud.sort = 2000;
        self.practice_zone_hud.hidewheninmenu = 1;
    }
    self.practice_zone_hud.x = hud_edge_x("left", -30) + self basegame_hud_left_shift();
    zone = undefined;
    if(isdefined(level.zones)) zone = self maps\mp\zombies\_zm_zonemgr::get_player_zone();
    if(!isdefined(zone)) zone = "unknown";
    if(zone.size >= 5 && getsubstr(zone, zone.size - 5, zone.size) == "_zone")
        zone = getsubstr(zone, 0, zone.size - 5);
    zone = basegame_plain_zone_name(zone); // Same names as the Active Zones HUD.
    if(!isdefined(self.practice_zone_text) || self.practice_zone_text != zone)
    {
        self.practice_zone_hud setTextUnlimited("Zone: " + zone);
        self.practice_zone_text = zone;
    }
}

// Notes the time of the last hit for the regen bar, including grenade self-damage
// and excluding friendly fire.
basegame_health_damage_monitor()
{
    self notify("practice_health_damage_monitor");
    self endon("practice_health_damage_monitor");
    self endon("disconnect");
    self endon("death");
    level endon("end_game");
    self.practice_hurt_time = undefined;
    self.practice_severe_hurt = false;
    while(true)
    {
        self waittill("damage", amount, attacker);
        if(isdefined(attacker) && attacker != self && isplayer(attacker) && attacker.team == self.team) continue;
        self.practice_hurt_time = gettime();
    }
}

// Fills from the last hit to the regen start: white for the normal delay, red for
// the long delay after health fell below the overlay cutoff. Hidden at full health.
basegame_update_regen_bar()
{
    if(!isdefined(self.practice_regen_bg))
    {
        self.practice_regen_bg = newclienthudelem(self);
        self.practice_regen_bg.horzalign = "left";
        self.practice_regen_bg.vertalign = "bottom";
        self.practice_regen_bg.alignx = "left";
        self.practice_regen_bg.aligny = "top";
        self.practice_regen_bg.x = -10;
        self.practice_regen_bg.y = -32;
        self.practice_regen_bg.color = (0.1, 0.1, 0.1);
        self.practice_regen_bg.sort = 1999;
        self.practice_regen_bg setshader("white", 70, 5);
        self.practice_regen_fill = newclienthudelem(self);
        self.practice_regen_fill.horzalign = "left";
        self.practice_regen_fill.vertalign = "bottom";
        self.practice_regen_fill.alignx = "left";
        self.practice_regen_fill.aligny = "top";
        self.practice_regen_fill.x = -9;
        self.practice_regen_fill.y = -31;
        self.practice_regen_fill.color = (0.65, 0.65, 0.65);
        self.practice_regen_fill.sort = 2000;
    }
    self.practice_regen_bg.x = hud_edge_x("left", -10) + self.practice_hud_shift;
    self.practice_regen_fill.x = hud_edge_x("left", -9) + self.practice_hud_shift;
    self.practice_regen_bg.alpha = 0;
    self.practice_regen_fill.alpha = 0;
    if(!self basegame_hud_alive() || !isdefined(self.maxhealth) || self.health >= self.maxhealth)
    {
        self.practice_hurt_time = undefined;
        self.practice_severe_hurt = false;
        return;
    }
    if(!isdefined(self.practice_hurt_time)) return;
    if(self.health / self.maxhealth <= level.healthoverlaycutoff)
        self.practice_severe_hurt = true;
    delay = level.playerhealth_regularregendelay;
    self.practice_regen_fill.color = (1, 1, 1);
    if(self.practice_severe_hurt)
    {
        delay = level.longregentime;
        self.practice_regen_fill.color = (1, 0, 0);
    }
    if(delay <= 0) return;
    fraction = (gettime() - self.practice_hurt_time) / delay;
    if(fraction < 0) fraction = 0;
    if(fraction > 1) fraction = 1;
    width = int(68 * fraction);
    if(width < 1) width = 1;
    self.practice_regen_bg.alpha = 0.8;
    self.practice_regen_fill setshader("white", width, 3);
    if(fraction > 0) self.practice_regen_fill.alpha = 0.9;
}

basegame_hud_alive()
{
    // A solo bleed-out ends the game with the player still playing at full health.
    if(is_true(level.practice_game_over)) return false;
    if(!isalive(self) || self.sessionstate != "playing") return false;
    return !self maps\mp\zombies\_zm_laststand::player_is_in_laststand();
}

basegame_watch_game_over()
{
    level waittill("end_game");
    level.practice_game_over = true;
}

// x offset for the left-side HUD (zone, HP and regen). The map can move it
// around its own HUD icons.
basegame_hud_left_shift()
{
    if(isdefined(level.practice_map.hud_left_shift)) return self [[ level.practice_map.hud_left_shift ]]();
    return 0;
}


