// Split timer HUD and the practice start time setting (presets, custom time, chat "time").

#include maps\mp\_utility;
#include common_scripts\utility;
#include maps\mp\zombies\_zm_utility;
#include maps\mp\gametypes_zm\_hud_util;

#include scripts\zm\utility_core\menu_base;
#include scripts\zm\utility_core\menu_utility;

/*##############################################################################
                              Split timer
##############################################################################*/
// The map waits for each split and calls practice_split. This file only draws:
//   - one row per split reached, with the run time (game_time_string) it was
//     reached at
//   - a live row below them for the next split
// With clock_start, the run clock starts at the first split: clock_start sets
// level.game_start_time, then the live row appears. Without it, the run clock
// is already running and the live row starts at once.
practice_splits_start(labels, first, clock_start)
{
    level.split_labels = labels;
    level.split_next = first;
    level.split_row = 0;
    level.split_clock_start = clock_start;
    level thread practice_splits_end();

    if(!isdefined(clock_start)) level thread practice_split_live_row();
}

// The map's split_labels as HUD row labels, each wrapped in "^3" ... " ^7".
practice_split_labels()
{
    labels = [];
    foreach(label in level.practice_map.split_labels)
        labels[labels.size] = "^3" + label + " ^7";
    return labels;
}

// Records split index (into labels) at the current run time.
practice_split(index)
{
    first = !isdefined(level.split_running);
    if(first && isdefined(level.split_clock_start)) [[ level.split_clock_start ]]();

    // A split hidden in the Timer menu gets no row (split_shown).
    if(split_shown(index))
    {
        practice_split_row_hud(level.split_labels[index], level.split_row);
        level.split_row++;
    }
    level.split_next = index + 1;

    if(first) level thread practice_split_live_row();
}

// A recorded split row: label and the current run time, at row (0 is the top row).
practice_split_row_hud(label, row)
{
    hud = createServerFontString("default", 1.4);
    hud.sort = 2000;
    hud.hidewheninmenu = 0;
    hud hud_set_point("TOPLEFT", "TOPLEFT", -63, 75 + row * 16);
    hud setTextUnlimited(label + game_time_string());
    timer_main_hud(hud);
}

// The live row's HUD, before its first place and text.
practice_split_live_hud()
{
    hud = createServerFontString("default", 1.4);
    hud.sort = 2000;
    hud.hidewheninmenu = 0;
    timer_main_hud(hud);
    return hud;
}

// Live time for the next split, one row below the last recorded split. Gone
// after the last split.
practice_split_live_row()
{
    level endon("end_game");
    level.split_running = practice_split_live_hud();
    while(level.split_next < level.split_labels.size)
    {
        level.split_running hud_set_point("TOPLEFT", "TOPLEFT", -63, 75 + level.split_row * 16);
        level.split_running setTextUnlimited(level.split_labels[split_next_shown(level.split_next)] + game_time_string());
        wait 0.05;
    }
    level.split_running destroy();
}

// Removes the live row at game end.
practice_splits_end()
{
    level waittill("end_game");
    if(isdefined(level.split_running)) level.split_running destroy();
}

/*##############################################################################
                              Start time setting
##############################################################################*/
// The run time a segment start begins at: presets every few seconds, or a
// custom minutes:seconds time. A mode describes its presets once, in its
// initialize function, BEFORE its cfg is loaded:
//
//     practice_start_time_setup("Plane Time", "6:00", "12:00", 5, "8:00");
//
// Read it as: "presets from 6:00 to 12:00, every 5 seconds, 8:00 by default".
// The saved "start_time" setting is a preset number, not a time.
//
// A start time entry (level.start_time here, each of Origins' level.start_times)
// saves <cfg>_time (the preset number), custom_<cfg>, custom_<cfg>_minutes and
// custom_<cfg>_seconds. The core entry's cfg is "start".

practice_start_time_setup(label, first_time, last_time, step_seconds, default_time)
{
    level.start_time = practice_start_time_entry_create("start", first_time, last_time, step_seconds, default_time);
    level.start_time.label = label;
}

// A start time entry: presets from first_time to last_time every step_seconds, default_time by default.
practice_start_time_entry_create(cfg, first_time, last_time, step_seconds, default_time)
{
    first_seconds = practice_time_text_to_seconds(first_time);
    last_seconds = practice_time_text_to_seconds(last_time);

    entry = spawnstruct();
    entry.cfg = cfg;
    entry.first_seconds = first_seconds;
    entry.step_seconds = step_seconds;
    entry.preset_count = int((last_seconds - first_seconds) / step_seconds) + 1;
    entry.default_seconds = practice_time_text_to_seconds(default_time);
    return entry;
}

// The preset number of the entry's default time.
practice_start_time_default_preset(entry)
{
    return int((entry.default_seconds - entry.first_seconds) / entry.step_seconds);
}

// Adds the entry's start time settings to a mode's default cfg.
practice_start_time_entry_defaults(settings_ar, entry)
{
    settings_ar[entry.cfg + "_time"] = practice_start_time_default_preset(entry);
    settings_ar["custom_" + entry.cfg] = 0;
    settings_ar["custom_" + entry.cfg + "_minutes"] = int(entry.default_seconds / 60);
    settings_ar["custom_" + entry.cfg + "_seconds"] = entry.default_seconds % 60;
    return settings_ar;
}

// The entry's saved preset in seconds, its default for a preset out of range.
practice_start_time_preset_seconds(entry)
{
    preset = get_cfg_int(entry.cfg + "_time");
    if(preset < 0 || preset >= entry.preset_count) return entry.default_seconds; // Hand-edited cfg.
    return entry.first_seconds + preset * entry.step_seconds;
}

// Menu action body: turns the entry's custom time off and moves to the next
// preset, back to the first after the last.
practice_start_time_step_preset(entry)
{
    level.mode_cfg["custom_" + entry.cfg] = 0;
    self cfg_increment_int(entry.cfg + "_time", array(0, entry.preset_count - 1));
}

// Turns on the entry's custom time at minutes:seconds, saves and refreshes the menu.
practice_start_time_set_custom(entry, minutes, seconds)
{
    level.mode_cfg["custom_" + entry.cfg] = 1;
    level.mode_cfg["custom_" + entry.cfg + "_minutes"] = minutes;
    level.mode_cfg["custom_" + entry.cfg + "_seconds"] = seconds;
    self mode_cfg_write_refresh();
}

// Adds the start time settings to a mode's default cfg.
practice_start_time_defaults(settings_ar)
{
    return practice_start_time_entry_defaults(settings_ar, level.start_time);
}

// The start time the player picked, in seconds.
practice_start_time_seconds()
{
    default_seconds = level.start_time.default_seconds;

    if(get_cfg_int("custom_start"))
    {
        minutes = get_cfg_int("custom_start_minutes");
        seconds = get_cfg_int("custom_start_seconds");
        if(minutes < 0 || minutes > 59) minutes = int(default_seconds / 60);
        if(seconds < 0 || seconds > 59) seconds = default_seconds % 60;
        return minutes * 60 + seconds;
    }

    return practice_start_time_preset_seconds(level.start_time);
}

// Adds "<label>" and its Custom submenu to a mode's settings menu.
practice_start_time_menu(menu)
{
    time_text = practice_seconds_to_time_text(practice_start_time_seconds());
    if(get_cfg_int("custom_start")) time_text += " ^7(custom)";
    create_option(menu, level.start_time.label + ": ^3" + time_text, ::practice_start_time_next_preset);

    custom = add_submenu(menu, "custom_start", "Custom " + level.start_time.label);
        add_cfg_toggle(custom, "Enabled", "custom_start");
        create_option(custom, "Minutes: ^3" + get_cfg_int("custom_start_minutes"), ::practice_custom_time_step, "custom_start_minutes", array(0, 59));
        create_option(custom, "Seconds: ^3" + get_cfg_int("custom_start_seconds"), ::practice_custom_time_step, "custom_start_seconds", array(0, 59));
}

// Menu action: editing a custom time turns it on.
practice_custom_time_step(setting, range)
{
    level.mode_cfg["custom_start"] = 1;
    self cfg_increment_held(setting, range);
}

// Chat "time 18:07": turns on that custom start time. A map with its own start
// times sets them through level.practice_map.set_start_time.
practice_time_say_command(message)
{
    words = strtok(message, " ");
    if(!words.size || words[0] != "time") return false;
    parts = [];
    if(words.size == 2) parts = strtok(words[1], ":");
    if(parts.size != 2 || parts[1].size != 2 || "" + int(parts[0]) != parts[0])
    {
        self iprintln("^3time <minutes:seconds>^7: sets a custom start time, like ^318:07");
        return true;
    }
    minutes = int(parts[0]);
    seconds = int(parts[1]);
    done = false;
    if(minutes >= 0 && minutes < 60 && seconds >= 0 && seconds < 60)
    {
        if(isDefined(level.practice_map.set_start_time)) done = self [[ level.practice_map.set_start_time ]](minutes, seconds);
        else if(isDefined(level.start_time))
        {
            self practice_start_time_set_custom(level.start_time, minutes, seconds);
            done = true;
        }
    }
    if(done) self iprintln("Start time ^3" + words[1]);
    else self iprintln("This mode has no start time");
    return true;
}

// Menu action: turns the custom time off and moves to the next preset, back to
// the first after the last.
practice_start_time_next_preset()
{
    self practice_start_time_step_preset(level.start_time);
}

// A start time with no presets: Start Minutes and Seconds rows between two limits.
// Same cfg keys as the presets, so chat "time" works. Call before the mode's cfg loads.
practice_custom_time_setup(first_time, last_time, default_time)
{
    practice_start_time_setup("Start Time", first_time, last_time, 1, default_time);
    level.start_time.last_seconds = practice_time_text_to_seconds(last_time);
}

practice_custom_time_defaults(settings_ar)
{
    settings_ar = practice_start_time_defaults(settings_ar);
    settings_ar["custom_start"] = 1;
    return settings_ar;
}

practice_custom_time_menu(menu)
{
    first = int(level.start_time.first_seconds / 60);
    last = int(level.start_time.last_seconds / 60);
    create_option(menu, "Start Minutes: ^3" + get_cfg_int("custom_start_minutes"), ::practice_custom_time_step, "custom_start_minutes", array(first, last));
    create_option(menu, "Start Seconds: ^3" + get_cfg_int("custom_start_seconds"), ::practice_custom_time_step, "custom_start_seconds", array(0, 59));
}

// The set time inside the limits: past them, it reads as the nearest end.
practice_custom_time_seconds()
{
    seconds = get_cfg_int("custom_start_minutes") * 60 + get_cfg_int("custom_start_seconds");
    if(seconds < level.start_time.first_seconds) return level.start_time.first_seconds;
    if(seconds > level.start_time.last_seconds) return level.start_time.last_seconds;
    return seconds;
}

// Starts the run clock at the custom start time.
practice_custom_time_start_clock()
{
    level.game_start_time = getTime() - practice_custom_time_seconds() * 1000;
}

// Starts the run clock at the picked start time.
practice_start_time_start_clock()
{
    level.game_start_time = getTime() - practice_start_time_seconds() * 1000;
    // Phased checks (practice_check_phasing) move onto the real run's timing.
    if(isdefined(level.practice_phasing)) flag_set(level.practice_phasing.clock);
}

/*##############################################################################
                              Time text
##############################################################################*/
// "13:20" -> 800
practice_time_text_to_seconds(time_text)
{
    parts = strtok(time_text, ":");
    return int(parts[0]) * 60 + int(parts[1]);
}

// 800 -> "13:20", 785 -> "13:05"
practice_seconds_to_time_text(total_seconds)
{
    minutes = int(total_seconds / 60);
    seconds = total_seconds % 60;
    if(seconds < 10) return minutes + ":0" + seconds;
    return minutes + ":" + seconds;
}
