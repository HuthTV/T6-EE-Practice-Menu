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
                              Post-Ice
##############################################################################*/
// The Ice staff is crafted and in hand, round 11 is under way with "Zombies killed"
// zombies already down, and the round's generator zombies are gone (every generator
// is captured, none under attack). The gramophone stands at the Fire tunnel with its
// portal open. By Start Location (start_loc): the player starts in the tunnel
// looking into the portal (Ice code enter), or in the Crazy Place with the Ice code
// solved, about to leave through the open Fire exit (Ice code exit, always Fire: the
// route leaves that way, user 2026-11-02). A held start with a Start Time for each,
// the clock starting in the Fire portal's teleport (enter: into the Crazy Place,
// exit: out through the Fire exit). Pre-Ice has the locations before the craft
// (split from Icestart, user 2026-11-04).

// Start Location (start_loc).
#define POSTICE_LOC_ENTER  0
#define POSTICE_LOC_EXIT   1
// Gen 4 (user, 2026-12-05, the damage video's wagon shots): Ice code exit's state, but out at Gen 4 with the Ice staff
// in hand, the tablet cleaned with its G-Strikes claimed and 1 zombie left. The clock starts on release.
#define POSTICE_LOC_GEN4   2

// Ice code enter: in the Fire tunnel, in front of its portal (the old Ice code
// mode's spot). The view is turned to the portal at release.
#define POSTICE_TUNNEL_ORIGIN  (3048, 4408, -605)
// Ice code exit: in front of the Fire exit portal (shared_chamber_exit_spots).
#define POSTICE_KILLS_MAX    15

postice_initialize()
{
    // Start Times, in the portal, every 5 seconds: the Ice craft's until the real
    // ones are known (user, 2026-11-05).
    shared_start_time_add("code_enter", "portal", "portal", ICE_CRAFT_MIN, ICE_CRAFT_MAX, 5, ICE_CRAFT_DEFAULT);
    shared_start_time_add("code_exit", "portal", "portal", ICE_CRAFT_MIN, ICE_CRAFT_MAX, 5, ICE_CRAFT_DEFAULT);
    shared_start_time_add("gen4", "release", "release", ICE_CRAFT_MIN, ICE_CRAFT_MAX, 5, ICE_CRAFT_DEFAULT);
    level.start_time_choices = ::postice_start_time_choices;
    puzzle_rng_install(PUZZLE_RNG_ICE);
    level.puzzle_rng_visit_labels = puzzle_rng_route_visit_labels();
    mode_cfg_load("postice", postice_default_cfg());
    // Crazy Place Walls (user, 2026-11-02): the Ice gem visit is behind, so
    // visits start at 2 (Ice code). Ice code exit is released inside visit 2 and
    // starts at 3 (Wind gem).
    if(get_cfg_int("start_loc") == POSTICE_LOC_EXIT) puzzle_rng_set_first_visit(3, true);
    else if(get_cfg_int("start_loc") == POSTICE_LOC_GEN4) puzzle_rng_set_first_visit(3, false); // out of the Crazy Place
    else puzzle_rng_set_first_visit(2, false);

    shared_segment_install(postice_segment());
    // No staff is completed here, but the gramophone portal and the held-open
    // exit use the staff setup's hooks.
    no_staffs = [];
    shared_staff_install(no_staffs);
    shared_held_start_install();
    // Round 11's Templars are dealt with (user, 2026-11-02, round 11 since 2026-11-23):
    // Templar II comes Templar II's gap after round 11 (14, 15 or 16).
    shared_schedule_advance(level.templar_schedule, 11);
}

// level.start_time_choices: each location has its own time.
postice_start_time_choices()
{
    if(get_cfg_int("start_loc") == POSTICE_LOC_EXIT) return array("code_exit");
    if(get_cfg_int("start_loc") == POSTICE_LOC_GEN4) return array("gen4");
    return array("code_enter");
}

postice_segment()
{
    segment = shared_segment();
    segment.required_items = shared_required_items(array(FIRE));
    // The Ice split is behind: the run clock starts in the portal on the Start
    // Time, and the next split is the Wind craft.
    segment.split = SPLIT_WIND;
    segment.round = 11; // user, 2026-11-23 (was 10)
    gen4 = get_cfg_int("start_loc") == POSTICE_LOC_GEN4;
    segment.round_kills = postice_kills();
    if(gen4)
    {
        segment.round_kills = undefined;
        segment.round_zombies = 1;
    }
    // Gen 4 has been through the code and out like Ice code exit (the code solved, the Fire crystal up)
    segment.use_exit = get_cfg_int("start_loc") == POSTICE_LOC_EXIT || gen4;
    // Every dial turned to Ice (user, 2026-11-02), the first left as scrambled with Skip First Disc.
    segment.last_disc_aligned = true;
    // The first split, ENTER or EXIT at the portal, comes from the start condition (shared_start_split_text).
    // Ice code exit has been through the Fire portal: its crystal is up.
    segment.gems = array(ICE);
    if(segment.use_exit) segment.gems[segment.gems.size] = FIRE;

    // Doors, perks, tablet and parts as the Pre-Ice floor, plus Mule Kick.
    shared_ice_route(segment);
    segment.perks[segment.perks.size] = "specialty_additionalprimaryweapon";
    if(gen4) segment.tablet = ::shared_tablet_cleaned;
    segment.setup = ::postice_setup;
    return segment;
}

// Zombies killed in round 11 so far, kept within 0 and POSTICE_KILLS_MAX.
postice_kills()
{
    kills = get_cfg_int("icecode_kills");
    if(kills < 0) kills = 0;
    if(kills > POSTICE_KILLS_MAX) kills = POSTICE_KILLS_MAX;
    return kills;
}

postice_setup()
{
    self shared_get_parts();
    shared_setup_trace("parts given, waiting chamber_entrance_opened");
    flag_wait("chamber_entrance_opened");
    // The gramophone goes to the Fire tunnel, which opens its portal, while the
    // staff is crafted (about 12 s of animation). Ice code exit: the chosen Crazy
    // Place exit opens too and stays open until release (shared_run_chamber_exit).
    // Both are enabled already: the Fire one by its portal, the Ice one by the
    // Ice gem (shared_unlock_gem).
    self shared_portals_begin(FIRE, level.segment.use_exit, false, FIRE);

    staff = shared_staff_names(ICE);
    self shared_get_staff_pieces(ICE);
    shared_setup_trace("ice: craft");
    self shared_craft_staff(staff.craftable);
    shared_setup_trace("ice: take");
    self shared_take_staff(staff.craftable, staff.weapname);

    if(level.segment.use_exit)
    {
        // Ice code exit: the staff's mag (6 shots) is emptied on the code, the reserve full (user, 2026-11-29)
        self setweaponammoclip(staff.weapname, 0);
        self setweaponammostock(staff.weapname, weaponmaxammo(staff.weapname));
        postice_solve_tiles();
        if(get_cfg_int("start_loc") == POSTICE_LOC_GEN4) postice_shatter_tank_stone();
    }
    else
        self thread shared_mp40_tile_clue();

    self shared_portals_wait();
    // Ice code exit: Boomhilda in hand, not the staff (user, 2026-11-29: a run walks out with it). Gen 4: the staff in
    // hand with a full mag, for its tricks
    if(get_cfg_int("start_loc") == POSTICE_LOC_GEN4)
    {
        self setweaponammoclip(staff.weapname, weaponclipsize(staff.weapname));
        self switchtoweaponimmediate(staff.weapname);
    }
    else if(level.segment.use_exit && self hasweapon("c96_upgraded_zm")) self switchtoweaponimmediate("c96_upgraded_zm");
    level.segment.spots = postice_spots();
    self.kills = 205 + randomint(26) + 1 + postice_kills(); // Pre-Ice's base (round 10 bar 1), its last zombie, round 11's kills
}

// Crazy Place ceiling tiles all flipped back to the stone side, which completes
// the Ice code (native ceiling_tile_flip, as shared_ice_puzzles).
postice_solve_tiles()
{
    while(!isDefined(level.unsolved_tiles)) wait 0.05;
    tiles = arraycopy(level.unsolved_tiles);
    foreach(tile in tiles) tile thread maps\mp\zm_tomb_quest_ice::ceiling_tile_flip(0);
    flag_wait("ice_puzzle_1_complete");
    shared_setup_trace("ice code solved");
}

// Gen 4: the Ice upgrade's gravestone by the bunker tank station already done, as in a run (user, 2026-12-06 00:11:
// it is shattered, the other two still watery). Origins has three (puzzle_stone_water in the map's entities, Game-Decomp
// zm_tomb.d3dbsp.ents): (2924, -480) by Gen 4, (688, -303) mid No Man's Land, (-1179, 4872) by the bunker station.
// The stones rise after the code (vanilla ice_puzzle_2_run). The bunker one, picked by its exact position, gets what a
// player gives it, an Ice staff hit (frozen) and then a bullet (shattered), so vanilla ice_stone_run counts it down.
#define POSTICE_BUNKER_STONE  (-1179.25, 4872.23, -125.29)

postice_shatter_tank_stone()
{
    deadline = gettime() + 30000;
    while(!isdefined(level.ice_stones_remaining) && gettime() < deadline) wait 0.05;
    stone = undefined;
    foreach(s in getstructarray("puzzle_stone_water", "targetname"))
        if(distance(s.origin, POSTICE_BUNKER_STONE) < 16) stone = s;
    // vanilla spawns the stones one network frame apart, each rising for 1 s: wait for this one's model
    while(isdefined(stone) && !isdefined(stone.e_model) && gettime() < deadline) wait 0.05;
    if(!isdefined(stone) || !isdefined(stone.e_model))
    {
        shared_setup_trace("^1bunker ice stone not found");
        return;
    }
    wait 1.1;
    left = level.ice_stones_remaining;
    stone.e_model notify("damage", 1, self, (0, 0, 0), stone.origin, "MOD_PROJECTILE", "", "", "", "staff_water_zm", 0);
    wait 0.1;
    stone.e_model notify("damage", 1, self, (0, 0, 0), stone.origin, "MOD_PISTOL_BULLET", "", "", "", "c96_zm", 0);
    while(level.ice_stones_remaining == left && gettime() < deadline) wait 0.05;
    shared_setup_trace("bunker ice stone " + stone.origin + " shattered, " + level.ice_stones_remaining + " of 3 left");
}

// The held start's two spots, found once the portals are open (the portal
// structs only have their positions by then). Craft: the Fire tunnel, facing the
// portal. Exit: in front of the open exit, on the ground, facing it. Neither has been checked in game: the console shows where they are.
postice_spots()
{
    pad = shared_teleport_pad(FIRE);
    view = vectortoangles(pad.origin - POSTICE_TUNNEL_ORIGIN);
    tunnel_angles = (0, view[1], 0);
    shared_setup_trace("tunnel spot " + POSTICE_TUNNEL_ORIGIN + ", " + distance(POSTICE_TUNNEL_ORIGIN, pad.origin) + " from the Fire portal");

    exit_origin = POSTICE_TUNNEL_ORIGIN;
    exit_angles = tunnel_angles;
    if(get_cfg_int("start_loc") == POSTICE_LOC_GEN4)
    {
        // the path node nearest Gen 4 (generator_nml_right) at least 64 units out, facing the generator
        gen4 = level.zone_capture.zones["generator_nml_right"].origin;
        exit_origin = gen4;
        nodes = getnodesinradiussorted(gen4, 320, 64, 128, "pathnodes");
        if(nodes.size) exit_origin = nodes[0].origin;
        exit_angles = (0, vectortoangles(gen4 - exit_origin)[1], 0);
        shared_setup_trace("Gen 4 spot " + exit_origin + " angles " + exit_angles);
        return shared_start_spots(exit_origin, exit_angles, exit_origin, exit_angles);
    }
    if(level.segment.use_exit)
    {
        exit_spots = shared_chamber_exit_spots(FIRE);
        exit_origin = exit_spots.exit_origin;
        exit_angles = exit_spots.exit_angles;
    }
    return shared_start_spots(POSTICE_TUNNEL_ORIGIN, tunnel_angles, exit_origin, exit_angles);
}

/*##############################################################################
                              Menu
##############################################################################*/
postice_build_menu(root)
{
    settings = add_submenu(root, "mapsettings", "Settings", level.mode.label);
        shared_add_location_choice(settings, postice_locations());
        self shared_start_time_menu(settings);
        if(get_cfg_int("start_loc") != POSTICE_LOC_GEN4) // Gen 4 always has 1 zombie left
            create_option(settings, "Zombies Killed: ^3" + postice_kills() + " ^7(of " + practice_round_zombie_count(11) + ")", ::cfg_increment_int, "icecode_kills", array(0, POSTICE_KILLS_MAX));
        add_cfg_toggle(settings, "R2L Route", "r2l");
        // Cycle 1 Foot picks the second bunker door: only R2L has a choice.
        if(get_cfg_int("r2l")) add_cfg_choice(settings, "Cycle 1 Foot", "trench_path", array("random", "Gen 2", "Gen 3"));

    self shared_build_categories(root);
    self shared_boomhilda_menu("loadout");
    self shared_add_item_rows("loadout");
    // The exit start has the code done: only the code still to do has rows.
    code_ahead = get_cfg_int("start_loc") == POSTICE_LOC_ENTER;
    level.puzzle_rng_solved["ice"] = !code_ahead;
    self shared_build_segment_menus(false, true);
    if(code_ahead) add_cfg_toggle("ice_code", "MP40 Tile Clue", "mp40_tile_clue");
}

postice_default_cfg()
{
    settings_ar = [];

    settings_ar["start_loc"] = postice_locations().default_value; // POSTICE_LOC_*
    settings_ar["icecode_kills"] = 0;                // Round 11 zombies killed so far (0 to POSTICE_KILLS_MAX).
    settings_ar = shared_boomhilda_defaults(settings_ar);
    settings_ar["dt_start"] = 0;
    settings_ar["trench_path"] = 0; // 0 random, 1 gen2, 2 gen3
    settings_ar["kill_plane"] = 1;
    settings_ar["plane_part"] = 1;
    settings_ar["r2l"] = 1;
    settings_ar["mp40_tile_clue"] = 1; // On by default (user, 2026-10-20).
    settings_ar = shared_start_time_defaults(settings_ar);
    settings_ar["skip_first_disc"] = 0;
    settings_ar = shared_part_defaults(settings_ar);
    settings_ar = shared_segment_item_defaults(settings_ar);
    settings_ar["headshot_reward"] = 0;

    settings_ar = shared_schedule_defaults(settings_ar);
    settings_ar = shared_relay_defaults(settings_ar, false);
    settings_ar = shared_robot_defaults(settings_ar, FOOT_LEFT);
    settings_ar = shared_disc_defaults(settings_ar, 1);
    settings_ar = puzzle_rng_defaults(settings_ar);
    return settings_ar;
}

// Start Location (its Settings row and its tag in Practice Modes): cfg key, values and labels in row order, default.
postice_locations()
{
    return mode_location_info("start_loc", array(POSTICE_LOC_ENTER, POSTICE_LOC_EXIT, POSTICE_LOC_GEN4), array("code enter", "code exit", "Gen 4"), POSTICE_LOC_ENTER);
}
