// Maze Prac mode: Richtofen's maze switches, round 2 with a few zombies left,
// in the maze.

#include maps\mp\_utility;
#include common_scripts\utility;
#include maps\mp\zombies\_zm_utility;

#include scripts\zm\utility_core\menu_base;
#include scripts\zm\utility_core\menu_utility;
#include scripts\zm\utility_core\splits;
#include scripts\zm\buried_menu\buriedquest;
#include scripts\zm\buried_menu\buriedstart;
#inline scripts\zm\buried_menu\buried;

#define MAZEPRAC_TIME_FIRST   "6:00"   // Start Time range, m:ss.
#define MAZEPRAC_TIME_LAST    "8:00"
#define MAZEPRAC_TIME_DEFAULT "7:00"

mazeprac_initialize()
{
    buried_start_install();
    practice_custom_time_setup(MAZEPRAC_TIME_FIRST, MAZEPRAC_TIME_LAST, MAZEPRAC_TIME_DEFAULT);
    buried_maze_install();
    mode_cfg_load("mazeprac", mazeprac_default_cfg());
}

mazeprac_run()
{
    start = buried_start();
    start.zombies = get_cfg_int("start_zombies");
    start.spot = BURIED_MAZE_SPOT;
    start.angles = BURIED_MAZE_ANGLES;
    start.past_lamp = true;
    start.fountain_bomb = get_cfg_int("guillotine_max");
    start.first_split = BURIED_SPLIT_BELLS_LEVERS;
    level thread mazeprac_show_layout();
    buried_start_run(start);
}

mazeprac_build_menu(root)
{
    settings = add_submenu(root, "mapsettings", "Settings", level.mode.label);
        practice_custom_time_menu(settings);
        create_option(settings, "Zombies Left: ^3" + get_cfg_int("start_zombies"), ::cfg_increment_int, "start_zombies", array(1, 3));
        add_cfg_toggle(settings, "Fountain Max", "guillotine_max", "^2yes", "^3no"); // Cfg key guillotine_max is kept for saved settings.
        maze = add_submenu(settings, "maze", "Switches");
            buried_maze_menu(maze);
}

mazeprac_default_cfg()
{
    settings_ar = [];
    settings_ar = practice_custom_time_defaults(settings_ar);
    settings_ar = buried_quest_defaults(settings_ar);
    settings_ar["start_zombies"] = 2;
    settings_ar["guillotine_max"] = 1; // A time bomb at the fountain.
    settings_ar = buried_maze_defaults(settings_ar);
    return settings_ar;
}

// Puts the chosen layout up before the switches spawn, while setup is frozen.
mazeprac_show_layout()
{
    flag_wait("initial_blackscreen_passed");
    buried_maze_lock();
    buried_maze_apply_now();
}
