// Plane III mode: two trips to the bridge counted as done, the plane built,
// refuelled and ready to board, every soul catcher full. Start round and items
// are settings.

#include maps\mp\_utility;
#include common_scripts\utility;
#include maps\mp\zombies\_zm_utility;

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
    mob_plane_flown_initialize("plane3", PLANE3_TIME_FIRST, PLANE3_TIME_LAST, PLANE3_TIME_DEFAULT, PLANE3_ROUND);
}

plane3_run()
{
    mob_plane_flown_run(PLANE3_CYCLES, MOB_SPLIT_PLANE_3);
}

plane3_build_menu(root)
{
    mob_plane_flown_build_menu(root, PLANE3_MAX_ROUND);
}
