// Template practice mode to copy when adding a mode. The entry script does not
// include or register it, so it does not appear in the menu.

#include maps\mp\_utility;
#include common_scripts\utility;
#include maps\mp\zombies\_zm_utility;

#include scripts\zm\utility_core\menu_base;
#include scripts\zm\utility_core\menu_utility;
#inline scripts\zm\origins_menu\oprac;

// To add a mode "mymode":
//
//   1. Copy this file to origins_menu\mymode.gsc and rename the examplemode
//      prefix. Keep an #include line for every file whose functions it calls,
//      and the #inline line for the shared #defines.
//   2. In zm_tomb\o-prac-menu.gsc, next to the commented-out examplemode line,
//      add an #include of scripts\zm\origins_menu\mymode and register it in
//      register_modes():
//          register_mode("mymode", "My Mode", ::mymode_initialize, ::mymode_run, ::mymode_build_menu)
//      The last argument gives it menu options. Omit it for none.
//   3. build.py -check checks it (including any missing #include),
//      build.py -deploy -source installs it to try.
// Mob of the Dead modes work the same way, in mob_menu\ and zm_prison\m-prac-menu.gsc.

// Runs while the map loads, before players spawn: load the mode's settings and
// install its replacefuncs here.
examplemode_initialize()
{
    // Saved to O_PRAC/examplemode.cfg. The defaults fill in any missing setting.
    mode_cfg_load("examplemode", examplemode_default_cfg());
}

// Runs once the map has started: set up the game state, then open the menu.
examplemode_run()
{
    flag_wait("initial_blackscreen_passed");
    // The menu can only be opened once this is set.
    flag_set("menu_active");
}

// The mode's own menus, placed right after Practice Modes by build_menu_tree. Start
// with its "<mode> Settings" menu, which holds every option only this mode has.
examplemode_build_menu(root)
{
    settings = add_submenu(root, "mapsettings", "Settings", level.mode.label);
        add_cfg_toggle(settings, "Example Toggle", "example_toggle");
        add_cfg_choice(settings, "Example Choice", "example_choice", array("first", "second", "third"));
}

// Every setting the mode reads, with its default.
examplemode_default_cfg()
{
    settings_ar = [];
    settings_ar["example_toggle"] = 0;
    settings_ar["example_choice"] = 0;
    return settings_ar;
}
