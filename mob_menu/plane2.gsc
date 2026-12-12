// Plane II mode: one trip to the bridge counted as done, the plane built,
// refuelled and ready to board, every soul catcher full. Start round and items
// are settings.

#include maps\mp\_utility;
#include common_scripts\utility;
#include maps\mp\zombies\_zm_utility;

#include scripts\zm\mob_menu\planeutil;
#inline scripts\zm\mob_menu\mob;

#define PLANE2_CYCLES      1     // Trips to the bridge already done.
#define PLANE2_ROUND       6     // Default start round.
#define PLANE2_TIME_FIRST   "9:00"   // Plane Time presets: the route's boarding window,
#define PLANE2_TIME_LAST    "11:00"   // every 5 s, default in the middle.
#define PLANE2_TIME_DEFAULT "10:00"
#define PLANE2_MAX_ROUND   20    // Highest start round in the menu.

plane2_initialize()
{
    mob_plane_flown_initialize("plane2", PLANE2_TIME_FIRST, PLANE2_TIME_LAST, PLANE2_TIME_DEFAULT, PLANE2_ROUND);
}

plane2_run()
{
    mob_plane_flown_run(PLANE2_CYCLES, MOB_SPLIT_PLANE_2);
}

plane2_build_menu(root)
{
    mob_plane_flown_build_menu(root, PLANE2_MAX_ROUND);
}
