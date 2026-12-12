// Shared menu helpers: cfg files and reads, the mode registry, Start Location
// tags, HUD edge placement, timer settings and a few player actions.

#include maps\mp\_utility;
#include common_scripts\utility;
#include maps\mp\zombies\_zm_utility;
#include maps\mp\gametypes_zm\_hud_util;
#include maps\mp\gametypes_zm\_hud_message;
#include maps\mp\zombies\_zm_weapons;

#include scripts\zm\utility_core\basegame;
#include scripts\zm\utility_core\menu_base;

/*##############################################################################
                              Config files
##############################################################################*/
// Parses key=value lines into an array keyed by setting.
read_config( file_name )
{
    cfg_settings = [];

    config_handle = fs_fopen(file_name, "read");
    settings = fs_read(config_handle);

    foreach(setting in strtok(settings, "\n"))
    {
        split = strtok(setting, "=");
        cfg_settings[split[0]] = split[1];
    }

    fs_fclose(config_handle);

    return cfg_settings;
}

write_config( cfg_array, file_name )
{
    data = "";

    if(isDefined(cfg_array))
    {
        foreach(setting in getarraykeys(cfg_array))
        {
            data += setting + "=" + cfg_array[setting] + "\n";
        }
    }

    fs_remove(file_name);

    config_handle = fs_fopen(file_name, "write");
    fs_write(config_handle, data);
    fs_fclose(config_handle);
}

// Writes the live mode's cfg and redraws the menu.
mode_cfg_write_refresh()
{
    write_config(level.mode_cfg, level.mode_cfg_str);
    self refresh_menu();
}

// Returns defaults overlaid with the saved file and creates the file on first run.
cfg_load(file_name, defaults)
{
    if(!fs_testfile(file_name))
    {
        write_config(defaults, file_name);
        return defaults;
    }

    read_cfg = read_config(file_name);
    foreach(setting in getarraykeys(read_cfg))
        defaults[setting] = read_cfg[setting];
    return defaults;
}

// Loads the live mode's cfg, with timer and split keys added to its defaults.
mode_cfg_load(name, defaults)
{
    level.mode_cfg_str = level.practice_map.cfg_dir + name + ".cfg";
    if(isDefined(level.mode.timer))
    {
        defaults["timer_main"] = 1;
        if(level.mode.timer.segment) defaults["timer_segment"] = 1;
        // Every split defaults on unless the mode's defaults say otherwise.
        for(i = level.mode.timer.first_split; i < level.practice_map.split_names.size - 1; i++)
            if(!isDefined(defaults[split_cfg_key(i)])) defaults[split_cfg_key(i)] = 1;
    }
    // Kept for "Restore default settings" (GSC arrays are copied on assignment).
    level.mode_cfg_defaults = defaults;
    level.mode_cfg = cfg_load(level.mode_cfg_str, defaults);
    splits_snapshot();
}

/*##############################################################################
                              Mode registry
##############################################################################*/
// Omit initialize and run to register a placeholder mode. build_menu(root) adds
// the mode's own menus after Practice Modes. Returns the mode, so the caller can
// add data fields to it.
register_mode(name, label, initialize, run, build_menu)
{
    mode = spawnstruct();
    mode.name = name;
    mode.label = label;
    mode.initialize = initialize;
    mode.run = run;
    mode.build_menu = build_menu;
    level.modes[level.modes.size] = mode;
    return mode;
}

/*##############################################################################
                              Start Location tags
##############################################################################*/
// A mode with Start Locations shows the one it loads with after its Practice Modes row. A map registers each such
// mode's info function after its modes: mode_locations(name, ::<mode>_locations). The mode's own Start Location row
// uses the same info.

// The cfg key, its values and labels in row order, and the default value. presets (optional) is a function of a
// location value returning the other settings that location sets, as an array of key to value.
mode_location_info(key, values, labels, default_value, presets)
{
    info = spawnstruct();
    info.key = key;
    info.values = values;
    info.labels = labels;
    info.default_value = default_value;
    info.presets = presets;
    return info;
}

mode_locations(name, info_func)
{
    foreach(mode in level.modes)
        if(mode.name == name) mode.location_info = info_func;
}

// Row index of a saved value, or of the default for an unlisted value. value is a cfg string or an int, made a
// string first: comparing the two types is a script error.
mode_location_index(info, value)
{
    text = "";
    if(isdefined(value)) text = "" + value;
    if(text != "")
    {
        for(i = 0; i < info.values.size; i++)
            if(int(text) == info.values[i]) return i;
    }
    for(i = 0; i < info.values.size; i++)
        if(info.values[i] == info.default_value) return i;
    return 0;
}

mode_location_label(info, value)
{
    return info.labels[mode_location_index(info, value)];
}

// The location a mode loads with: the live mode's current setting, another mode's saved one (read once a game and kept
// up to date by mode_location_step, nothing else writes it before that mode loads), undefined for the default.
mode_location_value(mode, info)
{
    if(level.gamemode == mode.name) return level.mode_cfg[info.key];
    if(!isdefined(level.mode_location_saved)) level.mode_location_saved = [];
    if(!isdefined(level.mode_location_saved[mode.name]))
    {
        saved = "";
        file_name = level.practice_map.cfg_dir + mode.name + ".cfg";
        if(fs_testfile(file_name))
        {
            settings = read_config(file_name);
            if(isdefined(settings[info.key])) saved = settings[info.key];
        }
        level.mode_location_saved[mode.name] = saved;
    }
    return level.mode_location_saved[mode.name];
}

// Frag on a Practice Modes row: steps the mode to its next Start Location before it is picked. The live mode sets it
// as its own Settings row does, another mode gets it written into its cfg (a mode never opened gets a cfg holding only
// these keys, its defaults fill the rest when it loads). Applies when that mode loads.
mode_location_step(name)
{
    mode = undefined;
    foreach(m in level.modes)
        if(m.name == name) mode = m;
    if(!isdefined(mode) || !isdefined(mode.location_info)) return;
    info = [[ mode.location_info ]]();
    next = info.values[(mode_location_index(info, mode_location_value(mode, info)) + 1) % info.values.size];
    presets = [];
    if(isdefined(info.presets)) presets = [[ info.presets ]](next);

    if(level.gamemode == name)
    {
        self cfg_set_int(info.key, next);
        foreach(key in getarraykeys(presets)) self cfg_set_int(key, presets[key]);
        return;
    }
    file_name = level.practice_map.cfg_dir + name + ".cfg";
    settings = [];
    if(fs_testfile(file_name)) settings = read_config(file_name);
    settings[info.key] = next;
    foreach(key in getarraykeys(presets)) settings[key] = presets[key];
    write_config(settings, file_name);
    level.mode_location_saved[name] = "" + next;
    self refresh_menu();
}

// "[location]" for a mode's Practice Modes row (mode_location_value), "" for a mode without locations.
mode_location_tag(mode)
{
    if(!isdefined(mode.location_info)) return "";
    info = [[ mode.location_info ]]();
    return "^9[^3" + mode_location_label(info, mode_location_value(mode, info)) + "^9]";
}

/*##############################################################################
                              HUD placement
##############################################################################*/
// An element anchored past a screen edge (a negative x on the left, a positive x
// on the right) is cut off on the narrower aspect ratios and sits too far in on
// the wider ones. hud_edge_x moves it by a fixed correction per ratio (4:3, 3:2
// and 5:4 count as 4:3). Anything placed near an edge goes through hud_edge_x or
// hud_set_point. Splitscreen is left alone.

// 169 (16:9 and the ratios between), 1610, 43 or 2109, from the r_mode dvar.
hud_aspect()
{
    if(isDefined(level.hud_aspect)) return level.hud_aspect;
    level.hud_aspect = 169;
    size = strtok(getDvar("r_mode"), "x");
    if(size.size == 2 && int(size[1]) > 0)
    {
        ratio = int(int(size[0]) * 100 / int(size[1]) + 0.5);
        if(ratio < 156) level.hud_aspect = 43;
        else if(ratio < 166) level.hud_aspect = 1610;
        else if(ratio > 200) level.hud_aspect = 2109;
    }
    return level.hud_aspect;
}

// alignment: "left", "TOPLEFT", "right" and so on (any text holding left or right).
hud_edge_x(alignment, x)
{
    if(get_players().size > 1) return x;
    aspect = hud_aspect();
    if(aspect == 169) return x;

    alignment = tolower(alignment);
    if(issubstr(alignment, "left") && x < 0)
    {
        if(aspect == 1610) return x + 6;
        if(aspect == 43) return x + 14;
        if(aspect == 2109) return x - 21;
    }
    else if(issubstr(alignment, "right") && x > 0)
    {
        if(aspect == 1610) return x - 6;
        if(aspect == 43) return x - 14;
        if(aspect == 2109) return x + 21;
    }
    return x;
}

// self setpoint with the edge correction on x (self = the HUD element).
hud_set_point(point, relative, x, y)
{
    self setpoint(point, relative, hud_edge_x(point, x), y);
}

/*##############################################################################
                              Timer settings
##############################################################################*/
// A mode with a run timer declares it after register_mode, and gets a Timer menu
// (build_timer_menu): main timer on/off, segment timer on/off if it has one, and
// a toggle for each split from the mode's first split on, except the last, which
// always shows. Everything defaults on unless the mode's defaults say otherwise.
//
//     mode_timer(register_mode(...), true, SPLIT_ICE)
//
// The map names its splits in run order on its practice_map (split_names for the
// settings, split_labels for the menu). The map's timer code hands its HUDs to
// timer_main_hud (split rows and the live row) and timer_segment_hud (the top
// timer), so those toggles apply at once. Split toggles apply on restart.
mode_timer(mode, has_segment_timer, first_split)
{
    mode.timer = spawnstruct();
    mode.timer.segment = has_segment_timer;
    mode.timer.first_split = first_split;
    return mode.timer;
}

split_cfg_key(index)
{
    return "split_" + level.practice_map.split_names[index];
}

// Read once with the mode cfg, so a changed split shows from the next restart.
splits_snapshot()
{
    level.split_shown = [];
    if(!isDefined(level.mode.timer)) return;
    for(i = level.mode.timer.first_split; i < level.practice_map.split_names.size - 1; i++)
        level.split_shown[i] = get_cfg_int(split_cfg_key(i));
}

// Whether the timer draws split index. A hidden split is still waited for (the
// map's waits rely on their order) and still starts the run clock and restarts
// the segment timer. It only gets no row. The last split, and splits of modes
// that declared no timer, always show.
split_shown(index)
{
    if(!isDefined(level.split_shown) || !isDefined(level.split_shown[index])) return true;
    return level.split_shown[index];
}

// The first shown split from index on (the live row's label).
split_next_shown(index)
{
    while(index < level.practice_map.split_names.size - 1 && !split_shown(index)) index++;
    return index;
}

timer_main_hud(hud)
{
    if(!isDefined(level.timer_main_huds)) level.timer_main_huds = [];
    level.timer_main_huds[level.timer_main_huds.size] = hud;
    timer_hud_on_top(hud);
    hud.alpha = timer_main_alpha();
}

// Draws in the top pass, over end_game's foreground black background
// (player_intermission, sort 100). The last split row is made after end_game, so
// without this it sits under that background.
timer_hud_on_top(hud)
{
    hud.foreground = 1;
    hud.sort = 2000;
}

// A timer drawn by a mode that declared none is always shown.
timer_main_alpha()
{
    if(!isDefined(level.mode.timer)) return 1;
    return get_cfg_int("timer_main");
}

timer_segment_hud(hud)
{
    level.timer_segment_hud = hud;
    timer_hud_on_top(hud);
    timer_segment_refresh();
}

// level.timer_segment_paused: the map hides the top timer between segments.
timer_segment_refresh()
{
    if(!isDefined(level.timer_segment_hud)) return;
    if((!isDefined(level.mode.timer) || get_cfg_int("timer_segment")) && !is_true(level.timer_segment_paused))
        level.timer_segment_hud.alpha = 0.9;
    else
        level.timer_segment_hud.alpha = 0;
}

toggle_timer_main()
{
    self cfg_toggle_binary("timer_main");
    if(!isDefined(level.timer_main_huds)) return;
    foreach(hud in level.timer_main_huds)
        if(isDefined(hud)) hud.alpha = timer_main_alpha();
}

toggle_timer_segment()
{
    self cfg_toggle_binary("timer_segment");
    timer_segment_refresh();
}

/*##############################################################################
                              Mode selection
##############################################################################*/
mode_is_implemented(mode)
{
    return isDefined(mode.initialize) && isDefined(mode.run);
}

// Unknown names and placeholders fall back to the first registered mode.
get_mode(name)
{
    for(i = 0; i < level.modes.size; i++)
        if(level.modes[i].name == name && mode_is_implemented(level.modes[i]))
            return level.modes[i];
    return level.modes[0];
}

set_gamemode(mode)
{
    setDvar(level.practice_map.mode_dvar, mode);
    // The new mode opens on its main page, not in Practice Modes: the saved current menu is the mode's root
    // (menu_load_state reads "mode|current menu|cursors").
    setDvar(level.practice_map.mode_dvar + "_state", mode + "|" + mode + "|");
    setDvar("timescale", 1);
    map_restart();
}

/*##############################################################################
                              Weapons and HUD cleanup
##############################################################################*/
// Pack-a-Punches the held weapon with full ammo.
upgrade_weapon()
{
    baseweapon = get_base_name(self getcurrentweapon());
    weapon = upgrade_weapon_name(baseweapon);
    if(isDefined(weapon))
    {
        self takeweapon(baseweapon);
        self giveweapon(weapon, 0, self get_pack_a_punch_weapon_options(weapon));
        self switchtoweapon(weapon);
        self givemaxammo(weapon);
    }
}

upgrade_weapon_name(weapon)
{
    if(isDefined(level.zombie_weapons[weapon].upgrade_name) && isDefined(level.zombie_weapons[weapon]))
        return get_upgrade_weapon(weapon, 0 );
    else
        return get_upgrade_weapon(weapon, 1 );
}

// Destroys every HUD element in array, one level of nested arrays included.
destroy_hud_array(array)
{
	keys=getArrayKeys(array);
	for(a=0;a < keys.size;a++)
		if(isArray(array[keys[ a ] ]))
			for(e=0;e < array[keys[ a ] ].size;e++)
				array[keys[ a ] ][e] destroy();
		else
			array[keys[ a ] ] destroy();
}

// Empty action for display-only menu rows.
menu_no_action()
{
}

/*##############################################################################
                              Cfg values and labels
##############################################################################*/
// The live mode's cfg holds the setting (else it belongs to the base cfg).
cfg_mode_owns(setting)
{
    return isDefined(level.mode_cfg) && isDefined(level.mode_cfg[setting]);
}

// Saved value of a setting: mode cfg first, then base cfg, else undefined.
get_cfg_raw(setting)
{
    // While the menu builds, logs the keys a row's label reads (create_option, Reset All rows).
    if(isDefined(level.menu_key_log)) level.menu_key_log[level.menu_key_log.size] = setting;
    if(cfg_mode_owns(setting))
        return level.mode_cfg[setting];
    else if(isDefined(level.base_cfg[setting]))
        return level.base_cfg[setting];
    else
        return undefined;
}

// Mode cfg first, then base cfg, else 0.
get_cfg_int(setting)
{
    value = get_cfg_raw(setting);
    if(!isDefined(value)) return 0;
    return int(value);
}

// One item of items per row of picks. picks[i] is the index in items that row i
// pins, kept unless out of range or taken by an earlier row. The other rows get
// the unused items in random order.
practice_pinned_order(items, picks)
{
    order = [];
    used = [];
    for(i = 0; i < picks.size; i++)
    {
        c = picks[i];
        if(c >= 0 && c < items.size && !isdefined(used[c]))
        {
            order[i] = items[c];
            used[c] = 1;
        }
    }

    free = [];
    for(c = 0; c < items.size; c++)
        if(!isdefined(used[c])) free[free.size] = items[c];
    free = array_randomize(free);

    next = 0;
    for(i = 0; i < picks.size; i++)
    {
        if(isdefined(order[i])) continue;
        order[i] = free[next];
        next++;
    }
    return order;
}

get_cfg_float(setting)
{
    value = get_cfg_raw(setting);
    if(!isDefined(value)) return 0;
    return float(value);
}

// Label for a cfg int: d_true or d_false when given, else on or off.
cfg_on_off_label(setting, d_true, d_false)
{
    return int_compare(get_cfg_int(setting), d_true, d_false);
}

// As cfg_on_off_label for a plain value.
int_compare(value, d_true, d_false)
{
    if(isDefined(d_true))
    {
        if(value)   return d_true;
        else        return d_false;
    }
    else
    {
        if(value)   return "^2on";
        else        return "^3off";
    }
}

// Appends one entry to a pick list (parallel options.weapons and options.labels)
// whose cfg setting saves the index.
practice_add_option(options, weapon, label)
{
    options.weapons[options.weapons.size] = weapon;
    options.labels[options.labels.size] = label;
}

// keys with gun put in front, for level.customrandomweaponweights: vanilla
// treasure_chest_chooseweightedrandomweapon gives the first weapon the player can receive.
practice_box_front(keys, gun)
{
    forced = [];
    forced[0] = gun;
    foreach(key in keys) forced[forced.size] = key;
    return forced;
}

/*##############################################################################
                              Player actions
##############################################################################*/
// The host's setting is the cfg's hud_speed, other players keep theirs in a dvar.
// Starts or stops the HUD at once.
toggle_speedometer()
{
    if(self isHost())
    {
        self cfg_toggle_binary("hud_speed");
        speed_on = get_cfg_int("hud_speed");
    }
    else
    {
        speed_dvar = self.name + "_speedometer";
        speed_on = 1 - int(getdvar(speed_dvar));
        setdvar(speed_dvar, speed_on);
    }

    if(speed_on)
    {
        if(!isDefined(self.speedometer))
            self thread basegame_speedometer();
    }
    else if(isDefined(self.speedometer))
    {
        self notify("kill_speedometer");
        self.speedometer destroy();
        self.speedometer = undefined;
    }
    self refresh_menu();
}

// Cheat: opens every door. A map whose doors need more than triggers sets
// level.practice_map.open_doors to replace this, or open_doors_extra to add steps.
open_all_doors()
{
    if(isDefined(level.practice_map.open_doors))
    {
        self [[ level.practice_map.open_doors ]]();
        return;
    }

    setdvar( "zombie_unlock_all", 1 );
    flag_set( "power_on" );
    players = get_players();
    zombie_doors = getentarray( "zombie_door", "targetname" );

    for ( i = 0; i < zombie_doors.size; i++ )
    {
        zombie_doors[i] notify( "trigger", players[0] );

        if ( is_true( zombie_doors[i].power_door_ignore_flag_wait ) )
            zombie_doors[i] notify( "power_on" );

        wait 0.05;
    }

    zombie_airlock_doors = getentarray( "zombie_airlock_buy", "targetname" );

    for ( i = 0; i < zombie_airlock_doors.size; i++ )
    {
        zombie_airlock_doors[i] notify( "trigger", players[0] );
        wait 0.05;
    }

    zombie_debris = getentarray( "zombie_debris", "targetname" );

    for ( i = 0; i < zombie_debris.size; i++ )
    {
        zombie_debris[i] notify( "trigger", players[0] );
        wait 0.05;
    }

    if ( isdefined( level.practice_map.open_doors_extra ) )
        players[0] [[ level.practice_map.open_doors_extra ]]();

    level notify( "open_sesame" );
    wait 1;
    setdvar( "zombie_unlock_all", 0 );
}

/*##############################################################################
                              Time and player helpers
##############################################################################*/
// "mm:ss.cc" of custom_duration (ms) or of the game so far. ms 0 drops the
// centiseconds.
game_time_string(ms = 1, custom_duration)
{
    duration = 0;
    if(isDefined(custom_duration))
    {
        duration = custom_duration;
    }
    else if(isDefined(level.game_start_time))
    {
        duration = getTime() - level.game_start_time;
    }
    else
    {
        return "00:00.00";
    }

    total_sec = int(duration / 1000);
    mn = int(total_sec / 60);           //minutes
    se = total_sec % 60;                //seconds
    ce = ( int(duration) % 1000) / 10;  //centiseconds
    time_string = "";

    //minutes
    if(mn == 0)     { time_string = time_string + "00:"; }
    else if(mn > 9) { time_string = time_string + mn + ":"; }
	else            { time_string = time_string + "0" + mn + ":"; }

    //seconds
	if(se > 9)      { time_string = time_string + se; }
	else            { time_string = time_string + "0" + se; }

    if(ms)
    {
        //centiseconds
        if(ce < 10) { time_string = time_string + ".0" + ce; }
        else        { time_string = time_string + "." + ce; }
    }

	return time_string;
}

set_points( amount )
{
    self.score = amount;
}

// Keeps health topped up until disable_godmode.
demigod_loop()
{
    self endon( "disable_godmode" );

    while ( true )
    {
        if ( self.health < 999999 )
        {
            self.maxhealth = 999999;
            self.health = self.maxhealth;
        }

        wait 0.05;
    }
}

pick_string(bol, a, b)
{
    if(bol) return a;
    else    return b;
}
