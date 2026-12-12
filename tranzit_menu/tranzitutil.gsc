// Code shared by the TranZit modes: Denizen lights and teleport rows, and the
// drop settings (3% drops, EMPs Max Ammo).

#include maps\mp\_utility;
#include common_scripts\utility;
#include maps\mp\zombies\_zm_utility;

#include scripts\zm\utility_core\basegame;
#include scripts\zm\utility_core\menu_base;
#include scripts\zm\utility_core\menu_utility;
#include scripts\zm\utility_core\victis;
#inline scripts\zm\tranzit_menu\tranzit;

/*##############################################################################
                              Denizen lights
##############################################################################*/
// The lamp posts (structs "screecher_escape") named by their script_noteworthy,
// the names vanilla set_screecher_zone_origin knows. A Denizen
// hole opens under a powered one and teleports the player to another.
tranzit_light_names()
{
    return array("busdepot", "diner", "cornfield", "forest", "bridgedepot", "townbridge", "huntershack", "powerstation");
}

// Menu text, in tranzit_light_names order.
tranzit_light_labels()
{
    return array("bus depot", "diner", "cornfield", "shortcut", "depot bridge", "town bridge", "hunter's shack", "power station");
}

// The light with that script_noteworthy, or undefined.
tranzit_light(name)
{
    foreach(light in getstructarray("screecher_escape", "targetname"))
        if(isdefined(light.script_noteworthy) && light.script_noteworthy == name)
            return light;
    return undefined;
}

// A setting holding 1 + an index into tranzit_light_names (0 is random): its
// light, or undefined for random or a name the map does not have.
tranzit_light_from_setting(value)
{
    names = tranzit_light_names();
    if(value < 1 || value > names.size) return undefined;
    light = tranzit_light(names[value - 1]);
    if(!isdefined(light)) print("T-Prac: no Denizen light named " + names[value - 1]);
    return light;
}

/*##############################################################################
                              Denizen teleports
##############################################################################*/
// Rows that pick the light each of the next teleports goes to, "teleport_<n>" in
// the mode cfg, 0 random. Later teleports are random as vanilla.
tranzit_teleports_install(rows)
{
    level.tranzit_teleport_rows = rows;
    level.tranzit_teleports = 0;
    replacefunc(maps\mp\zm_transit_ai_screecher::teleport_player, ::tranzit_teleport_player);
}

tranzit_teleport_defaults(settings_ar)
{
    for(i = 1; i <= level.tranzit_teleport_rows; i++)
        settings_ar["teleport_" + i] = 0;
    return settings_ar;
}

tranzit_teleport_menu(menu)
{
    lights = combinearrays(array("random"), tranzit_light_labels());
    for(i = 1; i <= level.tranzit_teleport_rows; i++)
        add_cfg_choice(menu, "Teleport " + i, "teleport_" + i, lights);
}

// OVERRIDE: maps\mp\zm_transit_ai_screecher::teleport_player
// self is the light whose hole the player jumped in.
tranzit_teleport_player( player )
{
    lights = getstructarray( "screecher_escape", "targetname" );
    lights = array_randomize( lights );
    dest_light = undefined;

    //MODIFIED: the teleport rows pick this teleport's light. One that is the light
    // the player left, or has another player close, is not valid, and the teleport
    // goes to a random light as vanilla.
    level.tranzit_teleports++;
    n = level.tranzit_teleports;
    if ( n <= level.tranzit_teleport_rows )
    {
        forced = tranzit_light_from_setting( get_cfg_int( "teleport_" + n ) );

        if ( isdefined( forced ) )
        {
            if ( forced != self && !forced maps\mp\zm_transit_ai_screecher::other_players_close_to_light( player ) )
                dest_light = forced;
            else
                iprintln( "T-Prac: teleport " + n + " to " + forced.script_noteworthy + " not valid, using random" );
        }
    }

    if ( !isdefined( dest_light ) )
    {
    //MODIFIED END
        foreach ( light in lights )
        {
            if ( light == self )
                continue;

            if ( light maps\mp\zm_transit_ai_screecher::other_players_close_to_light( player ) )
                continue;

            dest_light = light;
            break;
        }
    }

    if ( isdefined( dest_light ) )
    {
        playsoundatposition( "zmb_screecher_portal_arrive", dest_light.origin );
        player maps\mp\zombies\_zm_gump::player_teleport_blackscreen_on();
        player setorigin( dest_light.origin );
        //MODIFIED: endingemp_player_wait_land reads these.
        player.tranzit_arrival_light = dest_light;
        player.tranzit_arrival_time = gettime();
        //MODIFIED END
        player notify( "used_screecher_hole" );
        player maps\mp\zombies\_zm_stats::increment_client_stat( "screecher_teleporters_used", 0 );
        player maps\mp\zombies\_zm_stats::increment_player_stat( "screecher_teleporters_used" );
    }
}

/*##############################################################################
                              Drops
##############################################################################*/
// "percent_drops" off: only point drops (vanilla also drops on 3% of kills).
// "emps_max": the Max Ammo waits at the end of the drop cycle until
// tranzit_release_emps_max makes it the next drop.
tranzit_drops_install()
{
    basegame_percent_drops_install(false);
    victis_max_install("emps_max");
}

tranzit_drop_defaults(settings_ar)
{
    settings_ar["percent_drops"] = 1;
    settings_ar["emps_max"] = 1;
    return settings_ar;
}

tranzit_drop_menu(menu)
{
    add_cfg_toggle(menu, "3% Drops", "percent_drops");
    add_cfg_toggle(menu, "EMPs Max Ammo", "emps_max");
}

tranzit_release_emps_max()
{
    victis_max_release(true);
}
