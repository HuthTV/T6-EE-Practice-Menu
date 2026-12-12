// Victis maps (TranZit, Die Rise, Buried): permaperks, fridge, madeup scripts, EE
// progress, forced box guns and a held Max Ammo. Settings sit in the root menu
// Victis Settings.

#include maps\mp\_utility;
#include common_scripts\utility;
#include maps\mp\zombies\_zm_utility;

#include scripts\zm\utility_core\menu_base;
#include scripts\zm\utility_core\menu_utility;

/*##############################################################################
                              Setup and menu
##############################################################################*/
// Settings are map-wide, saved in the map's basegame.cfg. Madeup scripts let fewer
// than four players finish the Easter egg. Their replacefuncs name map scripts, so
// each map supplies its own. The B2EE timer skips itself beside a practice tool
// (level.practice_version), so these setups are the only ones in the game.

// Called from a Victis map's descriptor. fridge_default: the map's default weapon
// from victis_fridge_options. madeup_install: installs the map's madeup replacefuncs.
victis_practice_map(map, fridge_default, madeup_install)
{
    map.initialize = ::victis_initialize;
    map.base_cfg_defaults = ::victis_base_cfg_defaults;
    map.build_map_menu = ::victis_build_menu;
    map.victis_fridge_default = fridge_default;
    map.victis_madeup_install = madeup_install;
    map.character_names = array("Russman", "Stuhlinger", "Misty", "Marlton");
}

victis_base_cfg_defaults(settings_ar)
{
    settings_ar["victis_madeup"] = 1;
    settings_ar["victis_fridge_gun"] = victis_fridge_index(level.practice_map.victis_fridge_default);
    // Every upgrade but Insta-Kill.
    foreach(key in victis_permaperk_keys())
        settings_ar["perma_" + key] = 1;
    settings_ar["perma_insta_kill"] = 0;
    return settings_ar;
}

// Map initialize hook: runs while the map loads, before any init.
victis_initialize()
{
    if(get_cfg_int("victis_madeup"))
    {
        [[ level.practice_map.victis_madeup_install ]]();
        level thread victis_madeup_setup();
    }
    level thread victis_on_player_connect();
}

// EE Progress states: values of sq_<map>_last_completed.
#define VICTIS_EE_INCOMPLETE  0
#define VICTIS_EE_RICHTOFEN   1
#define VICTIS_EE_MAXIS       2

victis_build_menu(root)
{
    victis = add_submenu(root, "victis", "Victis Settings", "Victis");
        create_option(victis, "Madeup Scripts: " + cfg_on_off_label("victis_madeup"), ::victis_toggle_madeup);

        ee = add_submenu(victis, "victis_ee", "EE Progress");
            labels = array("TranZit", "Die Rise", "Buried");
            for(i = 0; i < labels.size; i++)
                create_option(ee, labels[i] + ": " + victis_ee_state_label(self victis_ee_state(i)), ::victis_ee_next, i);
            create_confirm_option(ee, "All Incomplete", "Confirm All Incomplete", ::victis_ee_set_all, VICTIS_EE_INCOMPLETE);
            create_confirm_option(ee, "All Richtofen", "Confirm All Richtofen", ::victis_ee_set_all, VICTIS_EE_RICHTOFEN);
            create_confirm_option(ee, "All Maxis", "Confirm All Maxis", ::victis_ee_set_all, VICTIS_EE_MAXIS);

        perks = add_submenu(victis, "victis_permaperks", "Permaperks");
            foreach(key in victis_permaperk_keys())
            {
                // Skips upgrades the map lacks (Flopper is Buried only).
                if(!isdefined(level.pers_upgrades) || !isdefined(level.pers_upgrades[key])) continue;
                create_option(perks, victis_permaperk_label(key) + ": " + cfg_on_off_label("perma_" + key), ::victis_toggle_permaperk, key);
            }

        add_cfg_pick_menu(victis, "victis_fridge", "Fridge", "victis_fridge_gun", victis_fridge_options().labels, victis_fridge_rows(), ::victis_set_fridge);
}

// Indexes of the fridge options this map hands out. Cached: the menu rebuilds on
// every change.
victis_fridge_rows()
{
    if(isdefined(level.victis_fridge_shown)) return level.victis_fridge_shown;

    options = victis_fridge_options();
    rows = [];
    top = [];
    for(i = 0; i < options.weapons.size; i++)
    {
        if(!victis_fridge_available(options.weapons[i])) continue;
        if(victis_fridge_on_top(options.weapons[i])) top[top.size] = i;
        else rows[rows.size] = i;
    }
    // The map's own gun first, PaP versions before plain.
    first = [];
    for(pass = 0; pass < 2; pass++)
        foreach(i in top)
            if(issubstr(options.weapons[i], "_upgraded") == (pass == 0)) first[first.size] = i;
    rows = combinearrays(first, rows);
    level.victis_fridge_shown = rows;
    return rows;
}

/*##############################################################################
                              EE progress
##############################################################################*/
// The player's saved Victis progress, the stats Buried's endgame machine reads and
// clears. Every map can write all three maps' stats (they are global stats). A map
// reads them at start, so a change applies on restart. Nothing here is in a cfg.
//   sq_<map>_last_completed    the state below
//   navcard_applied_zm_<map>   the card went in that map's computer
//   navcard_held_zm_<map>      the card is held, not yet applied
//   sq_<map>_started           the map's computer is built
victis_ee_stat_map(index)
{
    maps = array("transit", "highrise", "buried");
    return maps[index];
}

victis_ee_state(index)
{
    return self maps\mp\zombies\_zm_stats::get_global_stat("sq_" + victis_ee_stat_map(index) + "_last_completed");
}

victis_ee_state_label(state)
{
    if(state == VICTIS_EE_RICHTOFEN) return "^4Richtofen";
    if(state == VICTIS_EE_MAXIS) return "^3Maxis";
    return "^9incomplete";
}

victis_ee_set(index, state)
{
    map = victis_ee_stat_map(index);
    done = 0;
    if(state != VICTIS_EE_INCOMPLETE) done = 1;
    self maps\mp\zombies\_zm_stats::set_global_stat("sq_" + map + "_last_completed", state);
    self maps\mp\zombies\_zm_stats::set_global_stat("navcard_applied_zm_" + map, done);
    self maps\mp\zombies\_zm_stats::set_global_stat("navcard_held_zm_" + map, 0);
    self maps\mp\zombies\_zm_stats::set_global_stat("sq_" + map + "_started", done);
}

// Menu action: steps one map to its next state.
victis_ee_next(index)
{
    self victis_ee_set(index, (self victis_ee_state(index) + 1) % 3);
    self iprintln("EE progress applies on restart");
    self refresh_menu();
}

// Menu action: sets all three maps to state.
victis_ee_set_all(state)
{
    for(i = 0; i < 3; i++)
        self victis_ee_set(i, state);
    self iprintln("EE progress applies on restart");
    self refresh_menu();
}

victis_toggle_madeup()
{
    self cfg_toggle_binary("victis_madeup");
    self iprintln("Madeup scripts apply on restart");
}

victis_toggle_permaperk(key)
{
    self cfg_toggle_binary("perma_" + key);
    self iprintln("Permaperks apply on restart");
}

// The fridge is read when it is used, so a new choice applies at once.
victis_set_fridge(key, choice)
{
    self cfg_set_int(key, choice);
    foreach(player in get_players())
        player victis_fill_fridge();
    self iprintln("Fridge: " + victis_fridge_options().labels[choice]);
}

victis_on_player_connect()
{
    level endon("end_game");
    while(true)
    {
        level waittill("connected", player);
        player thread victis_player_spawned();
    }
}

victis_player_spawned()
{
    self endon("disconnect");
    self waittill("spawned_player");
    self victis_apply_permaperks();
    self victis_fill_fridge();
}

/*##############################################################################
                              Permaperks
##############################################################################*/
// Upgrade names as registered by pers_register_upgrade, in menu order.
victis_permaperk_keys()
{
    return array("jugg", "flopper", "revive", "insta_kill", "double_points", "cash_back", "box_weapon", "sniper", "pistol_points", "multikill_headshots", "perk_lose", "carpenter", "board", "nube");
}

victis_permaperk_label(key)
{
    switch(key)
    {
        case "jugg":                return "Juggernog";
        case "flopper":             return "Flopper";
        case "revive":              return "Quick Revive";
        case "insta_kill":          return "Insta-Kill";
        case "double_points":       return "Half-Off";
        case "cash_back":           return "Cash Back";
        case "box_weapon":          return "Better Box";
        case "sniper":              return "Sniper Points";
        case "pistol_points":       return "Pistol Points";
        case "multikill_headshots": return "Headshots";
        case "perk_lose":           return "Tombstone";
        case "carpenter":           return "Carpenter";
        case "board":               return "Boards";
        case "nube":                return "Nube";
    }
    return key;
}

// Sets every stat of each upgrade to the value that earns it (on) or to 0 (off).
// pers_upgrades_monitor gives or takes the upgrade on its next pass, silently,
// before the black screen ends.
victis_apply_permaperks()
{
    if(!isdefined(level.pers_upgrades)) return;
    foreach(key in victis_permaperk_keys())
    {
        upgrade = level.pers_upgrades[key];
        if(!isdefined(upgrade)) continue;
        on = get_cfg_int("perma_" + key) != 0;
        for(i = 0; i < upgrade.stat_names.size; i++)
            self maps\mp\zombies\_zm_stats::set_client_stat(upgrade.stat_names[i], on * upgrade.stat_desired_values[i]);
    }
}

/*##############################################################################
                              Fridge
##############################################################################*/
// Whether the weapon is the map's victis_fridge_top gun (any attachment, PaP or not).
victis_fridge_on_top(weapon)
{
    gun = level.practice_map.victis_fridge_top;
    if(!isdefined(gun)) return false;
    return weapon == gun + "_zm" || issubstr(weapon, gun + "_upgraded_zm");
}

// Every weapon the fridge can hold. The saved value is the index: keep the order
// and append new weapons. The menu lists only the ones this map hands out
// (victis_fridge_available). Cached.
victis_fridge_options()
{
    if(isdefined(level.victis_fridge_list)) return level.victis_fridge_list;

    options = spawnstruct();
    options.weapons = [];
    options.labels = [];
    practice_add_option(options, "", "untouched");
    practice_add_option(options, "none", "empty");
    // Snipers first.
    victis_add_gun(options, "svu", "SVU", array("vzoom"));
    victis_add_gun(options, "dsr50", "DSR 50", array("is", "silencer", "vzoom"));
    victis_add_gun(options, "barretm82", "Barrett M82A1", array("vzoom"));
    victis_add_gun(options, "870mcs", "Remington 870", array("extbarrel", "reflex"));
    victis_add_gun(options, "ak74u", "AK74u", array("reflex"));
    victis_add_gun(options, "an94", "AN-94", array("grip", "mms", "rangefinder", "reflex"));
    victis_add_gun(options, "beretta93r", "B23R", array("dualclip", "extbarrel"));
    victis_add_gun(options, "fiveseven", "Five-seven", array("dualclip", "extbarrel"));
    victis_add_gun(options, "fivesevendw", "Five-seven DW");
    victis_add_gun(options, "fnfal", "FAL", array("reflex"));
    victis_add_gun(options, "galil", "Galil", array("reflex"));
    victis_add_gun(options, "hamr", "HAMR", array("acog", "grip", "reflex"));
    victis_add_gun(options, "judge", "Executioner", array("dualclip_judge", "extbarrel"));
    victis_add_gun(options, "kard", "KAP-40", array("dualclip", "extbarrel"));
    victis_add_gun(options, "lsat", "LSAT", array("acog", "grip", "rangefinder", "reflex"));
    victis_add_gun(options, "m14", "M14");
    practice_add_option(options, "m16_zm", "M16");
    practice_add_option(options, "m16_gl_upgraded_zm", "M16 PaP");
    victis_add_gun(options, "m32", "War Machine");
    victis_add_gun(options, "mp5k", "MP5");
    victis_add_gun(options, "pdw57", "PDW-57", array("mms", "rangefinder", "reflex"));
    victis_add_gun(options, "python", "Python");
    victis_add_gun(options, "qcw05", "Chicom", array("dualclip", "grip", "reflex", "sf"));
    victis_add_gun(options, "rpd", "RPD");
    victis_add_gun(options, "rnma", "Remington");
    victis_add_gun(options, "rottweil72", "Olympia");
    victis_add_gun(options, "saiga12", "S12", array("extbarrel", "reflex"));
    victis_add_gun(options, "saritch", "SMR", array("dualoptic", "mms", "rangefinder", "reflex"));
    victis_add_gun(options, "srm1216", "M1216", array("extbarrel", "reflex"));
    victis_add_gun(options, "tar21", "MTAR", array("gl", "longbreath", "mms", "rangefinder", "reflex"));
    victis_add_gun(options, "type95", "Type 25", array("gl", "longbreath", "mms", "rangefinder", "reflex"));
    victis_add_gun(options, "usrpg", "RPG");
    victis_add_gun(options, "xm8", "M8A1", array("gl", "longbreath", "mms", "rangefinder", "reflex"));
    level.victis_fridge_list = options;
    return options;
}

// A gun and its PaP versions: one with no attachment list, else one per attachment
// (the attachment shows in the label only when there is a choice).
victis_add_gun(options, gun, label, attachments)
{
    practice_add_option(options, gun + "_zm", label);
    if(!isdefined(attachments))
    {
        practice_add_option(options, gun + "_upgraded_zm", label + " PaP");
        return;
    }
    foreach(attachment in attachments)
    {
        text = label + " PaP";
        if(attachments.size > 1) text += " (" + victis_attachment_label(attachment) + ")";
        practice_add_option(options, gun + "_upgraded_zm+" + attachment, text);
    }
}

victis_attachment_label(attachment)
{
    switch(attachment)
    {
        case "acog":            return "ACOG";
        case "dualclip":
        case "dualclip_judge":  return "Fast Mags";
        case "dualoptic":       return "Hybrid";
        case "extbarrel":       return "Long Barrel";
        case "gl":              return "GL";
        case "grip":            return "Grip";
        case "is":              return "Iron Sights";
        case "longbreath":      return "Long Breath";
        case "mms":             return "MMS";
        case "rangefinder":     return "Target Finder";
        case "reflex":          return "Reflex";
        case "sf":              return "Select Fire";
        case "silencer":        return "Suppressor";
        case "vzoom":           return "Variable Zoom";
    }
    return attachment;
}

// Index of weapon in victis_fridge_options, 0 (untouched) if it is not there.
victis_fridge_index(weapon)
{
    options = victis_fridge_options();
    for(i = 0; i < options.weapons.size; i++)
        if(options.weapons[i] == weapon) return i;
    return 0;
}

// The fridge returns a stored weapon only if the map includes it and it is not
// limited (triggerweaponslockerisvalidweapon). A weapon this map remaps to its own
// (add_weapon_locker_mapping) is left out too.
victis_fridge_available(weapon)
{
    if(weapon == "" || weapon == "none") return true;
    parts = strtok(weapon, "+");
    if(isdefined(level.remap_weapon_locker_weapons) && isdefined(level.remap_weapon_locker_weapons[parts[0]])) return false;
    base = maps\mp\zombies\_zm_weapons::get_base_weapon_name(parts[0], 1);
    return maps\mp\zombies\_zm_weapons::is_weapon_included(base) && !is_limited_weapon(base);
}

// The chosen weapon, "none" for empty, undefined for untouched.
victis_fridge_weapon()
{
    options = victis_fridge_options();
    choice = get_cfg_int("victis_fridge_gun");
    if(choice <= 0 || choice >= options.weapons.size) return undefined;
    return options.weapons[choice];
}

// Stores the chosen weapon with full ammo. The fridge reads the weaponLocker stats
// of level.weapon_locker_map (zm_transit on every Victis map) in an online game,
// else self.stored_weapon_data (the wl_* functions), so both are set.
victis_fill_fridge()
{
    weapon = victis_fridge_weapon();
    if(!isdefined(weapon)) return;

    locker_map = "zm_transit";
    if(isdefined(level.weapon_locker_map)) locker_map = level.weapon_locker_map;
    if(weapon == "none")
    {
        self maps\mp\zombies\_zm_stats::clear_stored_weapondata(locker_map);
        self.stored_weapon_data = undefined;
        return;
    }

    wpn = [];
    wpn["name"] = weapon;
    wpn["clip"] = weaponclipsize(weapon);
    wpn["stock"] = weaponmaxammo(weapon);
    dw_name = weapondualwieldweaponname(weapon);
    alt_name = weaponaltweaponname(weapon);
    wpn["lh_clip"] = 0;
    if(dw_name != "none") wpn["lh_clip"] = weaponclipsize(dw_name);
    wpn["alt_clip"] = 0;
    wpn["alt_stock"] = 0;
    if(alt_name != "none")
    {
        wpn["alt_clip"] = weaponclipsize(alt_name);
        wpn["alt_stock"] = weaponmaxammo(alt_name);
    }

    self maps\mp\zombies\_zm_stats::set_stored_weapondata(wpn, locker_map);
    self.stored_weapon_data = wpn;
    println("Prac: fridge " + weapon + " clip " + wpn["clip"] + " stock " + wpn["stock"]);
}

/*##############################################################################
                              Madeup scripts
##############################################################################*/
// Counts the map's nav card as built and applied, and sets
// level.starting_player_count (vanilla never sets it), the player count the map's
// madeup scripts scale to.
victis_madeup_setup()
{
    flag_wait("initial_players_connected");
    map = getsubstr(level.script, 3);
    stats = array("sq_" + map + "_started", "navcard_applied_zm_" + map);
    foreach(player in get_players())
    {
        foreach(stat in stats)
        {
            if(player maps\mp\zombies\_zm_stats::get_global_stat(stat)) continue;
            player maps\mp\gametypes_zm\_globallogic_score::initpersstat(stat, 0);
            player maps\mp\zombies\_zm_stats::increment_client_stat(stat, 0);
        }
    }
    level.starting_player_count = get_players().size;
}

/*##############################################################################
                              Forced box guns
##############################################################################*/
// With the Better Box permaperk vanilla picks from the upgrade's own list and never
// reaches level.customrandomweaponweights, where a mode forces its guns. A mode hands
// over due_func, which returns the gun due on this hit or undefined. A forced hit
// then takes the normal path, the other hits run the upgrade as vanilla.
victis_box_install(due_func)
{
    level.victis_box_due = due_func;
    replacefunc(maps\mp\zombies\_zm_pers_upgrades_functions::pers_treasure_chest_choosespecialweapon, ::victis_pers_treasure_chest_choosespecialweapon);
}

// The hit about to be rolled on the first box, 0 once the box has moved. A hit counts
// when it ends, so level.chest_accessed is the hits before this one.
victis_box_hit()
{
    if(level.chest_moves > 0) return 0;
    return level.chest_accessed + 1;
}

// level.customrandomweaponweights of a mode with victis_box_install. Vanilla
// treasure_chest_chooseweightedrandomweapon gives the first weapon in this list the
// player can receive, so the gun due goes to the front. If the player cannot receive
// it (owned, limit reached), the box picks randomly as usual.
victis_box_hit_weights(keys)
{
    gun = [[ level.victis_box_due ]]();
    if(!isdefined(gun)) return keys;
    return practice_box_front(keys, gun);
}

// OVERRIDE: maps\mp\zombies\_zm_pers_upgrades_functions::pers_treasure_chest_choosespecialweapon
victis_pers_treasure_chest_choosespecialweapon( player )
{
    //MODIFIED: a forced hit skips the upgrade's list.
    if ( isdefined( [[ level.victis_box_due ]]() ) )
        return maps\mp\zombies\_zm_magicbox::treasure_chest_chooseweightedrandomweapon( player );
    //MODIFIED END

    rval = randomfloat( 1 );

    if ( !isdefined( player.pers_magic_box_weapon_count ) )
        player.pers_magic_box_weapon_count = 0;

    if ( player.pers_magic_box_weapon_count < 2 && ( player.pers_magic_box_weapon_count == 0 || rval < 0.6 ) )
    {
        player.pers_magic_box_weapon_count++;

        if ( isdefined( level.pers_treasure_chest_get_weapons_array_func ) )
            [[ level.pers_treasure_chest_get_weapons_array_func ]]();
        else
            maps\mp\zombies\_zm_pers_upgrades_functions::pers_treasure_chest_get_weapons_array();

        keys = array_randomize( level.pers_box_weapons );
        pap_triggers = getentarray( "specialty_weapupgrade", "script_noteworthy" );

        for ( i = 0; i < keys.size; i++ )
        {
            if ( maps\mp\zombies\_zm_magicbox::treasure_chest_canplayerreceiveweapon( player, keys[i], pap_triggers ) )
                return keys[i];
        }

        return keys[0];
    }

    player.pers_magic_box_weapon_count = 0;
    return maps\mp\zombies\_zm_magicbox::treasure_chest_chooseweightedrandomweapon( player );
}

/*##############################################################################
                              Held Max Ammo
##############################################################################*/
// Holds a Max Ammo for a moment of the run: while the cfg setting key is on, the Max
// is the last drop of the cycle, so it is always still ahead. victis_max_release
// makes it the next drop. Call install while the map loads and victis_max_hold from
// the mode's run.
victis_max_install(key)
{
    level.victis_max_key = key;
    replacefunc(maps\mp\zombies\_zm_powerups::randomize_powerups, ::victis_randomize_powerups);
}

victis_max_is_held()
{
    return isdefined(level.victis_max_key) && !is_true(level.victis_max_done) && get_cfg_int(level.victis_max_key);
}

// Some maps add powerups after the first shuffle, so a mode's run places it again.
victis_max_hold()
{
    if(victis_max_is_held()) victis_place_max(false);
}

// final: no more moments to hold it for.
victis_max_release(final)
{
    if(is_true(final)) level.victis_max_done = true;
    if(!get_cfg_int(level.victis_max_key)) return;
    victis_place_max(true);
    println("Prac: Max Ammo is the next drop");
}

// OVERRIDE: maps\mp\zombies\_zm_powerups::randomize_powerups
victis_randomize_powerups()
{
    level.zombie_powerup_array = array_randomize( level.zombie_powerup_array );

    //MODIFIED: the first shuffles run before the index exists.
    if ( isdefined( level.zombie_powerup_index ) && victis_max_is_held() )
        victis_place_max( false );
    //MODIFIED END
}

// Takes the Max out of the cycle and puts it next (is_next) or last. The other drops
// keep their order, and the index keeps pointing at the same next drop.
victis_place_max(is_next)
{
    next = level.zombie_powerup_index;
    rest = [];
    found = false;
    for(i = 0; i < level.zombie_powerup_array.size; i++)
    {
        if(level.zombie_powerup_array[i] != "full_ammo")
        {
            rest[rest.size] = level.zombie_powerup_array[i];
            continue;
        }
        found = true;
        if(i < next) next--;
    }
    if(!found) return;

    place = rest.size;
    if(is_next) place = next;

    cycle = [];
    for(i = 0; i < rest.size; i++)
    {
        if(i == place) cycle[cycle.size] = "full_ammo";
        cycle[cycle.size] = rest[i];
    }
    if(place == rest.size) cycle[cycle.size] = "full_ammo";

    level.zombie_powerup_array = cycle;
    level.zombie_powerup_index = next;
}

/*##############################################################################
                              Buildable part spots
##############################################################################*/
// A mode that pins buildable part spots sets level.victis_buildable_spawns, a
// function (buildablename, modelname, spawns) returning the spawn structs a piece
// may use, and replacefuncs generate_zombie_buildable_piece with the override below.

// A part row: cfg key, menu label and piece model.
victis_buildable_part(key, label, model)
{
    part = spawnstruct();
    part.key = key;
    part.label = label;
    part.model = model;
    return part;
}

// OVERRIDE: maps\mp\zombies\_zm_buildables::generate_zombie_buildable_piece
victis_generate_zombie_buildable_piece( buildablename, modelname, radius, height, drop_offset, hud_icon, onpickup, ondrop, use_spawn_num, part_name, can_reuse, client_field_state, buildable_slot )
{
    precachemodel( modelname );

    if ( isdefined( hud_icon ) )
        precacheshader( hud_icon );

    piece = spawnstruct();
    buildable_pieces = [];
    buildable_pieces_structs = getstructarray( buildablename + "_" + modelname, "targetname" );

    foreach ( index, struct in buildable_pieces_structs )
    {
        buildable_pieces[index] = struct;
        buildable_pieces[index].hasspawned = 0;
    }

    //MODIFIED: the mode's part setting leaves only its chosen spawns.
    piece.spawns = [[ level.victis_buildable_spawns ]]( buildablename, modelname, buildable_pieces );
    //MODIFIED END
    piece.buildablename = buildablename;
    piece.modelname = modelname;
    piece.hud_icon = hud_icon;
    piece.radius = radius;
    piece.height = height;
    piece.part_name = part_name;
    piece.can_reuse = can_reuse;
    piece.drop_offset = drop_offset;
    piece.max_instances = 256;

    if ( isdefined( buildable_slot ) )
        piece.buildable_slot = buildable_slot;
    else
        piece.buildable_slot = 0;

    piece.onpickup = onpickup;
    piece.ondrop = ondrop;
    piece.use_spawn_num = use_spawn_num;
    piece.client_field_state = client_field_state;
    return piece;
}
