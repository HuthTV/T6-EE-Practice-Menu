// TranZit map hooks: the map descriptor for the core menus and HUD, the Fog
// cheat and the Victis madeup scripts.

#include maps\mp\_utility;
#include common_scripts\utility;
#include maps\mp\zombies\_zm_utility;

#include scripts\zm\utility_core\basegame;
#include scripts\zm\utility_core\menu_base;
#include scripts\zm\utility_core\menu_utility;
#include scripts\zm\utility_core\victis;
#inline scripts\zm\tranzit_menu\tranzit;

/*##############################################################################
                              TranZit map hooks
##############################################################################*/
// The map descriptor: Victis Settings with TranZit's madeup scripts, Fog cheat
// and chat command. Settings are saved in T_PRAC/.
tranzit_practice_map()
{
    map = practice_map("Huth's T-Prac", "Huth's TranZit Practice Tool", "T_PRAC/", "t_menu_gamemode");
    map.cursor_color = (0.62, 0.82, 0.52);
    map.accent_color = (0.2, 0.32, 0.16); // Dark battle green, white header text.
    map.menu_icon = "hud_empgrenade";     // The EMP grenade.
    // The modes draw their own splits, which branch by side: the Timer menu is on or
    // off only.
    map.split_names = array("lights");
    map.split_labels = array("Lights");
    map.fixed_splits = true;
    // Fridge default: the PaP RPG.
    victis_practice_map(map, "usrpg_upgraded_zm", ::tranzit_madeup_install);
    map.base_cfg_defaults = ::tranzit_base_cfg_defaults;
    map.build_cheats = ::tranzit_build_cheats;
    map.say_command = ::tranzit_say_command;
    map.say_help = "^7, ^3fog";
    map.run = ::tranzit_run;
    map.open_doors_extra = ::tranzit_open_doors_extra;
    return map;
}

// Open Doors also blows the two bank doors open (user, 2026-12-12): each takes
// the explosive hit vanilla waits for (zm_transit_classic::vault_breach_think),
// which swings it, sets its zone flag and connects paths. self = the first player.
tranzit_open_doors_extra()
{
    doors = getentarray("town_bunker_door", "targetname");
    foreach(door in doors)
    {
        if(isdefined(door.damage_state) && door.damage_state == 0)
            door notify("damage", 2, self, (0, 0, 0), door.origin, "MOD_EXPLOSIVE");
    }
}

tranzit_base_cfg_defaults(settings_ar)
{
    settings_ar = victis_base_cfg_defaults(settings_ar);
    settings_ar["fog"] = 1;
    return settings_ar;
}

tranzit_build_cheats(menu)
{
    create_option(menu, "Fog: " + cfg_on_off_label("fog"), ::tranzit_toggle_fog);
}

tranzit_say_command(message)
{
    if(message == "fog") self tranzit_toggle_fog();
}

tranzit_run()
{
    tranzit_apply_fog();
}

/*##############################################################################
                              Fog
##############################################################################*/
// The look only: r_fog draws the map's fog, Denizens and the player's "in fog"
// state stay as vanilla. On LAN the script sets the client's own dvars, as
// timescale does.
tranzit_toggle_fog()
{
    self cfg_toggle_binary("fog");
    tranzit_apply_fog();
}

tranzit_apply_fog()
{
    setdvar("r_fog", get_cfg_int("fog"));
}

/*##############################################################################
                              Map check
##############################################################################*/
// The menu runs on classic TranZit only: zm_transit also hosts Bus Depot, Town,
// Farm and Grief (vanilla tells them apart the same way).
tranzit_map_active()
{
    return is_classic() && getdvar("ui_zm_mapstartlocation") == "transit";
}

/*##############################################################################
                              Madeup scripts
##############################################################################*/
// Solo, Maxis B needs one powered turbine and a side counts as fully progressed
// when its first step is done. victis_initialize installs these while the Madeup
// setting is on.
tranzit_madeup_install()
{
    replacefunc(maps\mp\zm_transit_sq::maxis_sidequest_b, ::tranzit_maxis_sidequest_b);
    replacefunc(maps\mp\zm_transit_sq::get_how_many_progressed_from, ::tranzit_get_how_many_progressed_from);
}

// OVERRIDE: maps\mp\zm_transit_sq::maxis_sidequest_b
tranzit_maxis_sidequest_b()
{
    level endon( "power_on" );

    while ( true )
    {
        level waittill( "stun_avogadro", avogadro );

        //MODIFIED: solo needs only the first turbine (second_turbine in the check below).
        second_turbine = get_players().size == 1 || isdefined( level.sq_progress["maxis"]["A_turbine_2"] ) && is_true( level.sq_progress["maxis"]["A_turbine_2"].powered );
        //MODIFIED END

        if ( isdefined( level.sq_progress["maxis"]["A_turbine_1"] ) && is_true( level.sq_progress["maxis"]["A_turbine_1"].powered ) && second_turbine )
        {
            if ( isdefined( avogadro ) && avogadro istouching( level.sq_volume ) )
            {
                level notify( "end_avogadro_turbines" );
                break;
            }
        }
    }

    level notify( "maxis_stage_b" );
    level thread maps\mp\zm_transit_sq::maxissay( "vox_maxi_avogadro_emp_0", ( 7737, -416, -142 ) );
    maps\mp\zm_transit_sq::update_sidequest_stats( "sq_transit_maxis_stage_3" );
    player = get_players();
    player[0] setclientfield( "sq_tower_sparks", 1 );
    player[0] setclientfield( "screecher_maxis_lights", 1 );
    level thread maps\mp\zm_transit_sq::maxis_sidequest_complete_check( "B_complete" );
}

// OVERRIDE: maps\mp\zm_transit_sq::get_how_many_progressed_from
tranzit_get_how_many_progressed_from( story, a, b )
{
    //MODIFIED: solo, a alone counts as both.
    solo = get_players().size == 1;

    if ( !solo && ( isdefined( level.sq_progress[story][a] ) && !isdefined( level.sq_progress[story][b] ) || !isdefined( level.sq_progress[story][a] ) && isdefined( level.sq_progress[story][b] ) ) )
        return 1;
    else if ( isdefined( level.sq_progress[story][a] ) && ( solo || isdefined( level.sq_progress[story][b] ) ) )
        return 2;
    //MODIFIED END

    return 0;
}
