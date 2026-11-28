#include maps\mp\_utility;
#include common_scripts\utility;
#include maps\mp\zombies\_zm_utility;

#include scripts\zm\utility_core\menu_base;
#include scripts\zm\utility_core\menu_utility;
#include scripts\zm\utility_core\rounds;
#include scripts\zm\origins_menu\origins;
#include scripts\zm\origins_menu\segmentutil;
#include scripts\zm\origins_menu\staffutil;
#include scripts\zm\origins_menu\puzzlerng;
#inline scripts\zm\origins_menu\oprac;

/*##############################################################################
                              Quote Skip: Plane
##############################################################################*/
// Maxis quote skip on the plane clue (user, 2026-11-26, footage for ..\T6-Origins-Video first): a copy of Post-Ice's
// Ice code exit start (round 11, Ice staff in hand, the Ice code solved, about to leave through the open Fire exit),
// with the plane still flying and its parts not collected. The plane clue triggers 5 to 15 s after a round ends
// (vanilla biplane_clue), so the next round end after release starts it. Zombie blood drops from a random one of
// each round's last 10 kills and nukes never drop (user, 2026-11-26), then shoot the plane down in Samantha's line. The HUD shows the delay vanilla rolled for that round end and counts down to the
// trigger, above the Story VO panel. Post-Ice's own setup is copied, not called (a mode never calls another's setup).

#define QUOTESKIPPLANE_KILLS_MAX  15

quoteskipplane_initialize()
{
    shared_start_time_add("code_exit", "portal", "portal", ICE_CRAFT_MIN, ICE_CRAFT_MAX, 5, ICE_CRAFT_DEFAULT);
    puzzle_rng_install(PUZZLE_RNG_ICE);
    level.puzzle_rng_visit_labels = puzzle_rng_route_visit_labels();
    mode_cfg_load("quoteskipplane", quoteskipplane_default_cfg());
    // Released inside visit 2 (Ice code), so walls start at 3 (Wind gem), as Post-Ice's exit start
    puzzle_rng_set_first_visit(3, true);

    shared_segment_install(quoteskipplane_segment());
    no_staffs = [];
    shared_staff_install(no_staffs);
    shared_held_start_install();
    shared_schedule_advance(level.templar_schedule, 11);
    shared_quoteskip_sprint();
    level thread quoteskipplane_no_nuke();
    level thread quoteskipplane_blood_drop();
    // The plane clue's own loop, with its rolled delay kept for the HUD
    replacefunc(maps\mp\zm_tomb_main_quest::biplane_clue, ::quoteskipplane_biplane_clue);
}

quoteskipplane_segment()
{
    segment = shared_segment();
    segment.required_items = shared_required_items(array(FIRE));
    segment.split = SPLIT_WIND;
    segment.round = 11;
    segment.round_kills = quoteskipplane_kills();
    segment.use_exit = true;
    segment.last_disc_aligned = true;
    segment.start_split_label = "^4CODE EXIT ^7";
    segment.gems = array(ICE, FIRE);

    shared_ice_route(segment);
    segment.perks[segment.perks.size] = "specialty_additionalprimaryweapon";
    segment.kill_plane = false; // The plane is what this mode shoots down
    segment.setup = ::quoteskipplane_setup;
    return segment;
}

quoteskipplane_kills()
{
    kills = get_cfg_int("icecode_kills");
    if(kills < 0) kills = 0;
    if(kills > QUOTESKIPPLANE_KILLS_MAX) kills = QUOTESKIPPLANE_KILLS_MAX;
    return kills;
}

quoteskipplane_setup()
{
    self shared_get_parts();
    shared_setup_trace("parts given, waiting chamber_entrance_opened");
    flag_wait("chamber_entrance_opened");
    self shared_portals_begin(FIRE, true, false, FIRE);

    staff = shared_staff_names(ICE);
    self shared_get_staff_pieces(ICE);
    shared_setup_trace("ice: craft");
    self shared_craft_staff(staff.craftable);
    shared_setup_trace("ice: take");
    self shared_take_staff(staff.craftable, staff.weapname);

    quoteskipplane_solve_tiles();

    self shared_portals_wait();
    exit_spots = shared_chamber_exit_spots(FIRE);
    level.segment.spots = shared_start_spots(exit_spots.exit_origin, exit_spots.exit_angles, exit_spots.exit_origin, exit_spots.exit_angles);
    self.kills = 205 + randomint(26) + 1 + quoteskipplane_kills(); // As Post-Ice: round 10 bar 1, its last zombie, round 11's kills
    if(get_cfg_int("qs_hud"))
    {
        self thread shared_story_vo_hud();
        level thread quoteskipplane_down_watch();
        self thread quoteskipplane_hud();
    }
}

// As Post-Ice: the Crazy Place ceiling tiles flipped back to stone, which completes the Ice code
quoteskipplane_solve_tiles()
{
    while(!isDefined(level.unsolved_tiles)) wait 0.05;
    tiles = arraycopy(level.unsolved_tiles);
    foreach(tile in tiles) tile thread maps\mp\zm_tomb_quest_ice::ceiling_tile_flip(0);
    flag_wait("ice_puzzle_1_complete");
    shared_setup_trace("ice code solved");
}

/*##############################################################################
                              Drops
##############################################################################*/
// Nukes leave the regular drop cycle (vanilla get_valid_powerup skips a powerup whose should-drop check fails)
quoteskipplane_no_nuke()
{
    while(!isdefined(level.zombie_powerups) || !isdefined(level.zombie_powerups["nuke"])) wait 0.05;
    level.zombie_powerups["nuke"].func_should_drop_with_regular_powerups = ::quoteskipplane_never;
}

quoteskipplane_never()
{
    return false;
}

// Zombie blood from a random one of the round's last 10 player kills, where that zombie died. Starts at the release
// (round 11 under way), then once per round.
quoteskipplane_blood_drop()
{
    level endon("end_game");
    while(!isdefined(level.segment) || !isdefined(level.flag) || !isdefined(level.flag[level.segment.story_release])) wait 0.05;
    flag_wait(level.segment.story_release);
    level thread shared_kill_watch();
    while(true)
    {
        while(level.zombie_total + get_current_zombie_count() > 10) wait 0.05;
        left = level.zombie_total + get_current_zombie_count();
        if(left > 0) level thread shared_blood_on_kill(randomint(left) + 1);
        level waittill("start_of_round");
        wait 2; // zombie_total is set for the new round by then
    }
}

/*##############################################################################
                              Plane clue delay
##############################################################################*/
// Vanilla zm_tomb_main_quest biplane_clue, unchanged but for keeping its rolled delay: it notices the round change
// within 1 s (polls every second), waits 5 to 15 s, then triggers the plane clue for every player. It starts at the
// release: the setup's jump from round 1 to 11 is not a round end (live 2026-11-26, it rolled a delay and triggered
// after release, and the wait hid the real round 11 end).
quoteskipplane_biplane_clue()
{
    self endon("death");
    level endon("biplane_down");

    release = level.segment.story_release;
    while(!isdefined(level.flag) || !isdefined(level.flag[release])) wait 0.05;
    flag_wait(release);
    while(true)
    {
        cur_round = level.round_number;
        while(level.round_number == cur_round) wait 1.0;

        delay = randomfloatrange(5.0, 15.0);
        level.qsplane_delay = delay;
        level.qsplane_trigger_at = gettime() + int(delay * 1000);
        wait(delay);
        a_players = getplayers();
        foreach(e_player in a_players) level notify("sam_clue_biplane", e_player);
    }
}

// Above the Story VO panel: the delay rolled at the last round end, and the countdown to the trigger. Three HUD
// elements (background, delay, countdown).
quoteskipplane_hud()
{
    level endon("end_game");
    bg = newclienthudelem(self);
    bg.horzalign = "left";
    bg.vertalign = "middle";
    bg.alignx = "left";
    bg.aligny = "middle";
    bg.x = 34;
    bg.y = -72; // Above the Story VO panel (-34 to 58), clear of the perk icons below it
    bg.foreground = 1;
    bg.sort = 90;
    bg.hidewheninmenu = 0;
    bg setshader("black", 150, 58);
    bg.alpha = 0.65;
    delay = self shared_story_vo_text(-86, 1.2);
    delay.color = (0.85, 0.85, 0.85);
    count = self shared_story_vo_text(-60, 1.4);
    shown_delay = "";
    shown_count = "";
    while(true)
    {
        t = gettime();
        text_delay = "PLANE: NEXT ROUND END";
        text_count = "";
        color = (0.85, 0.85, 0.85);
        if(is_true(level.qsplane_down))
        {
            text_delay = "PLANE: DOWN";
        }
        else if(isdefined(level.qsplane_delay))
        {
            // Always one decimal, as the clue check countdown
            d = int(level.qsplane_delay * 10);
            text_delay = "PLANE DELAY " + int(d / 10) + "." + (d % 10) + " S";
            if(t < level.qsplane_trigger_at)
            {
                tenths = int((level.qsplane_trigger_at - t) / 100);
                text_count = "TRIGGER IN " + int(tenths / 10) + "." + (tenths % 10);
                color = (0.45, 0.75, 1);
            }
            else
            {
                text_count = "TRIGGERED";
                color = (0.3, 1, 0.35);
            }
        }
        if(text_delay != shown_delay)
        {
            shown_delay = text_delay;
            delay setText(text_delay);
        }
        if(text_count != shown_count)
        {
            shown_count = text_count;
            count setTextUnlimited(text_count);
        }
        count.color = color;
        wait 0.05;
    }
}

// The plane's end event, for the HUD
quoteskipplane_down_watch()
{
    level endon("end_game");
    level waittill("biplane_down");
    level.qsplane_down = true;
}

/*##############################################################################
                              Menu
##############################################################################*/
quoteskipplane_build_menu(root)
{
    settings = add_submenu(root, "mapsettings", level.mode.label + " Settings", level.mode.label);
        add_cfg_toggle(settings, "Story VO HUD", "qs_hud");
        add_cfg_toggle(settings, "Infinite Sprint", "qs_sprint");
        self shared_start_time_menu(settings);
        create_option(settings, "Zombies Killed: ^3" + quoteskipplane_kills() + " ^7(of " + practice_round_zombie_count(11) + ")", ::cfg_increment_int, "icecode_kills", array(0, QUOTESKIPPLANE_KILLS_MAX));
        add_cfg_toggle(settings, "R2L Route", "r2l");
        if(get_cfg_int("r2l")) add_cfg_choice(settings, "Cycle 1 Foot", "trench_path", array("random", "Gen 2", "Gen 3"));

    self shared_build_categories(root);
    self shared_boomhilda_menu("loadout");
    // Post-Ice's item rows without Plane Shot and Plane Part: the plane stays up
    add_cfg_toggle("loadout", "Fizz DT", "dt_start");
    add_cfg_toggle("loadout", "Headshot Reward", "headshot_reward");
    level.puzzle_rng_solved["ice"] = true;
    self shared_build_segment_menus(false, true);
}

quoteskipplane_default_cfg()
{
    settings_ar = [];
    settings_ar["qs_hud"] = 1;
    settings_ar["qs_sprint"] = 1;
    settings_ar["icecode_kills"] = 0;
    settings_ar = shared_boomhilda_defaults(settings_ar);
    settings_ar["dt_start"] = 0;
    settings_ar["trench_path"] = 0;
    settings_ar["kill_plane"] = 0;
    settings_ar["plane_part"] = 0;
    settings_ar["r2l"] = 1;
    settings_ar = shared_start_time_defaults(settings_ar);
    settings_ar["skip_first_disc"] = 0;
    settings_ar = shared_part_defaults(settings_ar);
    settings_ar = shared_segment_item_defaults(settings_ar);
    settings_ar["quote_lock"] = undefined; // the lock is what this mode practises (shared_quote_lock_option)
    settings_ar["headshot_reward"] = 0;

    settings_ar = shared_schedule_defaults(settings_ar);
    settings_ar = shared_relay_defaults(settings_ar, false);
    settings_ar = shared_robot_defaults(settings_ar, FOOT_LEFT);
    settings_ar = shared_disc_defaults(settings_ar, 1);
    settings_ar = puzzle_rng_defaults(settings_ar);
    return settings_ar;
}
