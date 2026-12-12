// Plane III mode: two trips to the bridge counted as done, the plane built,
// refuelled and ready to board, every soul catcher full. Start round and items
// are settings.

#include maps\mp\_utility;
#include common_scripts\utility;
#include maps\mp\zombies\_zm_utility;

#include scripts\zm\utility_core\menu_base;
#include scripts\zm\utility_core\menu_utility;
#include scripts\zm\utility_core\splits;
#include scripts\zm\mob_menu\planeutil;
#inline scripts\zm\mob_menu\mob;

#define PLANE3_CYCLES      2     // Trips to the bridge already done.
#define PLANE3_ROUND       9     // Default start round.
#define PLANE3_TIME_FIRST   "13:00"   // Plane Time presets: the route's boarding window,
#define PLANE3_TIME_LAST    "15:00"   // every 5 s, default in the middle.
#define PLANE3_TIME_DEFAULT "14:00"
#define PLANE3_MAX_ROUND   20    // Highest start round in the menu.

plane3_initialize()
{
    mob_plane_install();
    practice_start_time_setup("Plane Time", PLANE3_TIME_FIRST, PLANE3_TIME_LAST, 5, PLANE3_TIME_DEFAULT);
    mode_cfg_load("plane3", plane3_default_cfg());
}

plane3_run()
{
    segment = mob_plane_segment();
    segment.cycles = PLANE3_CYCLES;
    segment.split = MOB_SPLIT_PLANE_3;
    segment.start_round = get_cfg_int("start_round");
    segment.start_zombies = get_cfg_int("start_zombies");
    segment.all_wolves = true;
    segment.tomahawk = get_cfg_int("tomahawk");
    segment.perks = mob_plane_cfg_perks();
    level mob_run_plane_segment(segment);
}

plane3_build_menu(root)
{
    settings = add_submenu(root, "mapsettings", "Settings", level.mode.label);
        mob_plane_settings_menu(settings, 3, PLANE3_MAX_ROUND);
        add_cfg_toggle(settings, "Tomahawk", "tomahawk");
}

plane3_default_cfg()
{
    settings_ar = [];
    settings_ar = mob_plane_default_cfg(settings_ar, PLANE3_ROUND, START_ZOMBIES_RANDOM);
    settings_ar["tomahawk"] = 1;
    settings_ar["perk_jugg"] = 1;
    return settings_ar;
}
