#include maps\mp\_utility;
#include common_scripts\utility;
#include maps\mp\zombies\_zm_utility;
#include maps\mp\gametypes_zm\_hud_util;
#include maps\mp\gametypes_zm\_hud_message;
#include maps\mp\zm_tomb_utility;
#include maps\mp\zm_tomb_quest_crypt;
#include maps\mp\zm_tomb_main_quest;
#include maps\mp\zm_tomb_craftables;
#include maps\mp\zombies\_zm_craftables;

#include scripts\zm\utility_core\basegame;
#include scripts\zm\utility_core\menu_utility;
#include scripts\zm\origins_menu\endingprac;
#include scripts\zm\origins_menu\fullgame;
#include scripts\zm\origins_menu\genprac;
#include scripts\zm\origins_menu\hundredkills;
#include scripts\zm\origins_menu\origins;
#include scripts\zm\origins_menu\panzerstart;
#include scripts\zm\origins_menu\f4bchurch;
#include scripts\zm\origins_menu\postfire;
#include scripts\zm\origins_menu\postice;
#include scripts\zm\origins_menu\postlightning;
#include scripts\zm\origins_menu\postwind;
#include scripts\zm\origins_menu\prefire;
#include scripts\zm\origins_menu\preice;
#include scripts\zm\origins_menu\prelightning;
#include scripts\zm\origins_menu\prewind;
// Quote Skip modes are left out of 1.0 (prototypes, user 2026-12-10): uncomment
// these and their register_mode lines to bring them back.
//#include scripts\zm\origins_menu\quoteskip;
//#include scripts\zm\origins_menu\quoteskipwind;
//#include scripts\zm\origins_menu\quoteskipplane;
//#include scripts\zm\origins_menu\quoteskiplightning;
//#include scripts\zm\origins_menu\quoteskipice;
//#include scripts\zm\origins_menu\quoteskipchurch;
#include scripts\zm\origins_menu\ironfist;
#include scripts\zm\origins_menu\segmentutil;
#inline scripts\zm\origins_menu\oprac;

/*##############################################################################
                              Practice modes
##############################################################################*/
// The first mode is the default.
register_modes()
{
	level.modes = [];
	mode_timer(register_mode("fullgame",       "Fullgame",        ::fullgame_initialize,       ::fullgame_run,       ::fullgame_build_menu), true, SPLIT_NML);
	mode_timer(register_mode("panzerstart",    "Panzer Start",    ::panzerstart_initialize,    ::shared_run_segment, ::panzerstart_build_menu), true, SPLIT_BOXES);
	mode_timer(register_mode("f4bchurch",   "F4B Church", ::f4bchurch_initialize, ::shared_run_segment, ::f4bchurch_build_menu), true, SPLIT_ICE);
	mode_timer(register_mode("preice",         "Pre-Ice",         ::preice_initialize,         ::shared_run_segment, ::preice_build_menu), true, SPLIT_ICE);
	mode_timer(register_mode("postice",        "Post-Ice",        ::postice_initialize,        ::shared_run_segment, ::postice_build_menu), true, SPLIT_WIND);
	mode_timer(register_mode("prewind",        "Pre-Wind",        ::prewind_initialize,        ::shared_run_segment, ::prewind_build_menu), true, SPLIT_WIND);
	mode_timer(register_mode("postwind",       "Post-Wind",       ::postwind_initialize,       ::shared_run_segment, ::postwind_build_menu), true, SPLIT_FIRE);
	mode_timer(register_mode("prefire",        "Pre-Fire",        ::prefire_initialize,        ::shared_run_segment, ::prefire_build_menu), true, SPLIT_FIRE);
	mode_timer(register_mode("postfire",       "Post-Fire",       ::postfire_initialize,       ::shared_run_segment, ::postfire_build_menu), true, SPLIT_LIGHTNING);
	mode_timer(register_mode("prelightning",   "Pre-Lightning",   ::prelightning_initialize,   ::shared_run_segment, ::prelightning_build_menu), true, SPLIT_LIGHTNING);
	mode_timer(register_mode("postlightning",  "Post-Lightning",  ::postlightning_initialize,  ::shared_run_segment, ::postlightning_build_menu), true, SPLIT_FREEDOM);
	mode_timer(register_mode("endingprac",     "Ending",          ::endingprac_initialize,     ::shared_run_segment, ::endingprac_build_menu), true, SPLIT_FREEDOM);
	mode_timer(register_mode("ironfist",       "Iron Fist",       ::ironfist_initialize,       ::shared_run_segment, ::ironfist_build_menu), true, SPLIT_FREEDOM);
	mode_timer(register_mode("hundredkills",   "Raise Hell",      ::hundredkills_initialize,   ::shared_run_segment, ::hundredkills_build_menu), true, SPLIT_FREEDOM);
	register_mode("genprac",        "Gen G-Strike Practice", ::genprac_initialize, ::genprac_run,        ::genprac_build_menu);
	// Quote skips in the user's order (2026-11-29): Plane, Wind, Ice, Panzer/Plane, Church, Lightning.
	// Left out of 1.0 with their #includes above (user 2026-12-10).
	//mode_timer(register_mode("quoteskipplane", "Quote Skip: Plane", ::quoteskipplane_initialize, ::shared_run_segment, ::quoteskipplane_build_menu), true, SPLIT_WIND);
	//mode_timer(register_mode("quoteskipwind",  "Quote Skip: Wind", ::quoteskipwind_initialize, ::shared_run_segment, ::quoteskipwind_build_menu), true, SPLIT_ICE);
	//mode_timer(register_mode("quoteskipice",   "Quote Skip: Ice", ::quoteskipice_initialize, ::shared_run_segment, ::quoteskipice_build_menu), true, SPLIT_ICE);
	//mode_timer(register_mode("quoteskip",      "Quote Skip: Panzer/Plane", ::quoteskip_initialize, ::shared_run_segment, ::quoteskip_build_menu), true, SPLIT_ICE);
	//mode_timer(register_mode("quoteskipchurch", "Quote Skip: Church", ::quoteskipchurch_initialize, ::shared_run_segment, ::quoteskipchurch_build_menu), true, SPLIT_ICE);
	//mode_timer(register_mode("quoteskiplightning", "Quote Skip: Lightning", ::quoteskiplightning_initialize, ::shared_run_segment, ::quoteskiplightning_build_menu), true, SPLIT_LIGHTNING);

	// Modes with Start Locations: Practice Modes shows the one each loads with (user, 2026-11-29).
	mode_locations("panzerstart",   ::panzerstart_locations);
	mode_locations("preice",        ::preice_locations);
	mode_locations("postice",       ::postice_locations);
	mode_locations("prewind",       ::prewind_locations);
	mode_locations("postwind",      ::postwind_locations);
	mode_locations("prefire",       ::prefire_locations);
	mode_locations("postfire",      ::postfire_locations);
	mode_locations("prelightning",  ::prelightning_locations);
	mode_locations("postlightning", ::postlightning_locations);
	mode_locations("endingprac",    ::endingprac_locations);
	mode_locations("ironfist",      ::ironfist_locations);

	// Template for new modes (origins_menu\examplemode.gsc); uncomment it and its
	// #include to try it.
	//register_mode("examplemode",  "Example Mode",    ::examplemode_initialize,    ::examplemode_run,    ::examplemode_build_menu);
}

main()
{
	if(!shared_map_active()) return;
	// Robot and foot names for the menus.
	level.robot[ROBOT_RANDOM] = "random";
	level.robot[ROBOT_ODIN] = "Odin";
	level.robot[ROBOT_THOR] = "Thor";
	level.robot[ROBOT_FREYA] = "Freya";
	level.foot[FOOT_RANDOM] = "random";
	level.foot[FOOT_LEFT] = "left";
	level.foot[FOOT_RIGHT] = "right";

	register_modes();
	practice_main(shared_practice_map(), "DEV BUILD");
}

init()
{
	if(!shared_map_active()) return;
	practice_init();
}
