//     #inline scripts\zm\origins_menu\oprac;

/*#############################################################################
                              Door names
##############################################################################*/
#define SPAWN_GEN3     "door_bunker_1"
#define GEN3           "door_bunker_3a"
#define WORKSHOP_GEN3  "door_bunker_3b"
#define WORKSHOP_GEN2  "door_bunker_4b"
#define GEN2           "door_bunker_4a"
#define SPAWN_GEN2     "door_bunker_2"
#define WORKSHOP_TOP   "door_bunker_5"
#define GEN5           "junk_nml_farm"
#define MOUND          "junk_nml_ruins"
#define CHURCH_BOX     "junk_village_0"
#define CHURCH_STAIRS  "junk_village_7"
// Solo prices (map cost less zm_tomb_utility door_price_reduction_for_solo's 250) of the doors a run has bought before
// Panzer 1: a spawn door 500, its second door 750, both workshop doors 2 x 1000, the workshop top 1250, the Mound
// 2250, Gen 5 1000, the first church door (CHURCH_BOX) 1250. CHURCH_STAIRS (top church) is still closed.
#define SPENT_DOORS    9000
#define SPENT_MP40_REFILLS 2   // MP40 ammo buys by then (user, 2026-12-08: at least 2)
#define SPENT_WIGGLE   1000   // extra on top, room for a run that spent a little less (user, 2026-12-10)

/*##############################################################################
                              Plane sync (shared_plane_sync_install)
##############################################################################*/
// The fire staff plane flies its lead-in, then the same loop for good (path biplane_start, loop from biplane_loop,
// measured live 2026-12-10 with notes/live-test/plane_probe.gsc, same at timescale 10 and 1).
#define PLANE_LEAD_MS            9550    // spawn to the first biplane_loop node (9650 in the probe's own spawn)
#define PLANE_LOOP_MS            22541   // one loop (11 loops in 247950 ms)
#define PLANE_MPH                100     // the loop's speed
#define PLANE_FAST_MPH           200     // catching up: 1 s of loop per second
#define PLANE_SLOW_MPH           50      // falling back: 0.5 s of loop per second (live: exact at 50)
#define PLANE_TOLERANCE_MS       150     // a lap's check nudges it past this
#define PLANE_SPAWN_BASE         "8:45"  // round 7 ends and the plane spawns, as Panzer Start's round end (user, 2026-12-10)
#define PLANE_SPAWN_RANDOM       0       // plane_spawn value: random within PLANE_SPAWN_SPAN of the base
#define PLANE_SPAWN_ZERO         61      // plane_spawn value of the base itself, 1 to 121 = -60 to +60 s
#define PLANE_SPAWN_MAX          121
#define PLANE_SPAWN_SPAN         15      // random: base -15 s to +15 s
#define PLANE_RELEASE_MS         500     // the held start's normal-speed wait before the clock starts at release
// Plane Cycle Display (shared_plane_display): its left edge, this far right of the cycle display's pipe, past that
// display's longest line ("| 33:33.333 | Cycle 17 Start | Single").
#define PLANE_DISPLAY_GAP        235     // Latin font
#define PLANE_DISPLAY_GAP_WIDE   330     // the wider font of Polish, Japanese and Russian (a guess, not measured)

/*##############################################################################
                              Staff indexes
##############################################################################*/
#define FIRE       1
#define WIND       2
#define LIGHTNING  3
#define ICE        4

/*##############################################################################
                              Start spots used by several modes
##############################################################################*/
// Origin and view angles. Craft: the excavation floor, facing that staff.
// Exit: just outside that element's Crazy Place exit.
#define CRAFT_WIND_ORIGIN       (-118.34, 157.932, -751.875)
#define CRAFT_WIND_ANGLES       (13.902, 129.183, 0)
#define CRAFT_FIRE_ORIGIN       (118.633, 163.427, -751.875)
#define CRAFT_FIRE_ANGLES       (15.5005, 49.2187, 0)
#define CRAFT_LIGHTNING_ORIGIN  (50.0612, 199.082, -751.875)
#define CRAFT_LIGHTNING_ANGLES  (11.5839, 79.2444, 0)
#define EXIT_WIND_ORIGIN        (11234, -8687.25, -407.875)
#define EXIT_WIND_ANGLES        (0.0976524, 302.888, 0)
#define EXIT_LIGHTNING_ORIGIN   (9633.01, -6973.31, -345.875)
#define EXIT_LIGHTNING_ANGLES   (359.462, 139.132, 0)
// STG: the STG start of every staff start (user, 2026-11-02), facing as that
// mode's Craft spot until real angles are given.
#define STG_START_ORIGIN        (-24, 195, -207)

/*##############################################################################
                              Robot cycle and foot values
##############################################################################*/
#define ROBOT_RANDOM -1
#define ROBOT_ODIN    0
#define ROBOT_THOR    1
#define ROBOT_FREYA   2
#define PUZZLE_RNG_RANDOM_MARK "?"   // random in a submenu row's summary (user, 2026-11-29)
#define CYCLE_DISPLAY_PIPE "| "   // between the Musical Parts title and the cycle display (shared_cycle_display_x)
#define ROBOT_SUMMARY_MAX 9   // Robot Cycles / Feet row summaries show at most this many cycles
#define ROBOT_CYCLE_COUNT 17    // Robot cycles to offer rng setting for.
#define ROUND12_TRIO_CYCLE 10   // Route default round 12 on cycle 10
#define FOOT_RANDOM  -1
#define FOOT_LEFT     0
#define FOOT_RIGHT    1
// Robot head eject starts (Panzer Start's F4B Gen 5, F4B Church): the foot's stomp to the exit press, the
// footage's 9.2 s (stomp 7:35.25, white screen 7:47.5, 3 s after the press) less 3 s to line up (user, 2026-11-28)
#define F4B_EXIT_DELAY 6.2

/*##############################################################################
                              Staff puzzle order (puzzle_rng_install)
##############################################################################*/
#define PUZZLE_RNG_ICE      1
#define PUZZLE_RNG_WIND     2
#define PUZZLE_RNG_FIRE     3
#define PUZZLE_RNG_CHAMBER  4

/*##############################################################################
                              Craftable part locations
##############################################################################*/
#define PART_RANDOM  -1
#define PART_WHITELIST  -2  // random among the spots in the item's whitelist (<key>_wl)
#define PART_WHITELIST_OPEN   "["   // around a whitelist of two or more spots in its row
#define PART_WHITELIST_CLOSE  "]"

//spawn struct index (getstructarray order)
#define MAXIS_BODY_ICE_TUNNEL       0
#define MAXIS_BODY_GEN5_PATH        1
#define MAXIS_BODY_GEN4_PATH        2
#define MAXIS_ENGINE_PAP            0
#define MAXIS_ENGINE_GRAM           1
#define MAXIS_ENGINE_SCAFFOLDING    2
#define SHIELD_GEN2_CLAYMORE        0
#define SHIELD_GEN2_WHEELBARROW     1
#define SHIELD_GEN2_FOOTPRINT       2
#define SHIELD_GEN3_FIRE_TUNNEL     0
#define SHIELD_GEN3_WHEELBARROW     1
#define SHIELD_GEN3_AK74U           2
#define SHIELD_NML_GEN4_BOX         0
#define SHIELD_NML_GEN4_SIDE        1
#define SHIELD_NML_GEN5_SIDE        2

//vinyl struct index
#define VINYL_PLAYER_FAR            0
#define VINYL_PLAYER_CLOSE          1
#define VINYL_MASTER_WHEELBARROW    0
#define VINYL_MASTER_STAIRS         1
#define VINYL_MASTER_BACKSIDE       2
#define VINYL_ICE_RELAY             0
#define VINYL_ICE_MYSTERY_BOX       1
#define VINYL_ICE_TABLE             2
#define VINYL_AIR_LIGHTNING_TUNNEL  0
#define VINYL_AIR_BOXES             1
#define VINYL_AIR_STAMINA_UP        2
#define VINYL_ELEC_FIZZ             0
#define VINYL_ELEC_WIND_TUNNEL      1
#define VINYL_ELEC_CHARIOT          2
#define VINYL_FIRE_CHURCH           0
#define VINYL_FIRE_GENERATOR        1
#define VINYL_FIRE_TANK             2

/*##############################################################################
                              Run splits (shared_segment_timer)
##############################################################################*/
#define SPLIT_NML        0
#define SPLIT_BOXES      1
#define SPLIT_ICE        2
#define SPLIT_WIND       3
#define SPLIT_FIRE       4
#define SPLIT_LIGHTNING  5
#define SPLIT_FREEDOM    6

/*##############################################################################
                              STG acquired (segment starts, "stg_start")
##############################################################################*/
#define STG_NO      0   // MP40
#define STG_YES     1   // STG-44 instead of the MP40
#define STG_PAPPED  2   // Upgraded STG-44 instead of the MP40

/*##############################################################################
                              Quote skip lock (starts after round 8, "quote_lock")
##############################################################################*/
#define QUOTE_LOCK_NONE     0   // no lock: story lines and the Maxis drone intro play as a normal run
#define QUOTE_LOCK_PARTIAL  1   // story_vo_playing stuck (clue ended while it waited for the player's quote)
#define QUOTE_LOCK_FULL     2   // story_vo_playing, sam_talking and every player's dontspeak stuck (clue ended in her line)

/*##############################################################################
                              Story VO and clue HUD (storyvo.gsc, "hud_story_vo")
##############################################################################*/
#define STORY_HUD_OFF         0
#define STORY_HUD_ON          1
#define STORY_HUD_QUOTE_SKIP  2   // only in the Quote Skip modes (they pin their clue)
#define STORY_HUD_HOLD_MS       6000    // a clue panel stays this long after its clue went quiet
#define STORY_HUD_LOCK_HOLD_MS  15000   // and this long after a lock
#define STORY_HUD_X       34
#define STORY_HUD_WIDTH   170
#define STORY_HUD_VO_TOP     -34   // Story VO panel top edge
#define STORY_HUD_VO_HEIGHT  112   // INTERRUPTIBLE, YES or NO, three detail lines (-34 to 78)
#define STORY_HUD_CLUE_Y  -83   // lowest clue box, its middle (80 high: -123 to -43)
#define STORY_HUD_BOXES     2   // clue boxes at most, stacked upwards (user, 2026-12-08)
#define STORY_HUD_BOX_STEP  84  // from one box to the next (the second: -207 to -127)
#define TANK_CLUE_RANGE   500   // tank_drop_powerups: distance2dsquared < 250000
#define GIANT_CLUE_RANGE  1500  // giant robot rumble_and_shake: distance < 1500

// Clue thread states (shared_story_clue)
#define CLUE_IDLE           0   // waiting for its trigger
#define CLUE_CHECK          1   // the 10 s after a trigger
#define CLUE_SAM_WAIT       2   // waiting while Samantha talks
#define CLUE_FAIL_PROMISE   3   // the player's promise line was playing
#define CLUE_FAIL_COOLDOWN  4   // a clue played less than 5 minutes ago (shared by all six)
#define CLUE_FAIL_BLOOD     5   // nobody it counts was in zombie blood
#define CLUE_FAIL_INTRO     6   // samantha_intro_done not set yet
#define CLUE_VO_WAIT        7   // passed, waiting for story_vo_playing to clear
#define CLUE_QUOTE          8   // holds story_vo_playing, waiting for the player's quote to end
#define CLUE_LINE           9   // Samantha's line
#define CLUE_PLAYED         10
#define CLUE_HEARD          11  // done in the route before this start (shared_story_heard)
#define CLUE_ENDED          12  // its end event came while it held nothing
#define CLUE_LOCK_PARTIAL   13  // its end event came in CLUE_QUOTE
#define CLUE_LOCK_FULL      14  // its end event came in CLUE_LINE
#define CLUE_STUCK_DOWN     15  // the player went down holding the flag (vanilla never clears it)

/*##############################################################################
                              Boomhilda ammo (held starts, "boomhilda_ammo", "boomhilda_clip")
##############################################################################*/
#define BOOMHILDA_AMMO_STEP    10  // The setting steps the total ammo by this much.
#define BOOMHILDA_AMMO_RANDOM  16  // Setting index past 150: a random total.
#define BOOMHILDA_CLIP_FULL    0   // As much of the total in the clip as fits.
#define BOOMHILDA_CLIP_RANDOM  1   // Any split of the total the clip and stock can hold.

/*##############################################################################
                              Staff craft times (shared_start_time_add)
##############################################################################*/
// Min, default and max run clock of each staff's craft. Every start of that
// staff's Pre and Post modes uses them until it has real times (user, 2026-11-05).
#define ICE_CRAFT_MIN            "12:30"
#define ICE_CRAFT_DEFAULT        "13:30"
#define ICE_CRAFT_MAX            "14:30"
#define WIND_CRAFT_MIN           "17:00"
#define WIND_CRAFT_DEFAULT       "18:20"
#define WIND_CRAFT_MAX           "19:00"
#define FIRE_CRAFT_MIN           "19:50"
#define FIRE_CRAFT_DEFAULT       "21:25"
#define FIRE_CRAFT_MAX           "21:50"
#define LIGHTNING_CRAFT_MIN      "24:10"
#define LIGHTNING_CRAFT_DEFAULT  "25:10"
#define LIGHTNING_CRAFT_MAX      "26:10"

/*##############################################################################
                              Ice prefills (Wind and Fire starts, "ice_souls")
##############################################################################*/
#define ICE_SOULS_MAX  10   // "Ice prefills": souls already in the placed Ice staff.

/*##############################################################################
    Gen practice: G-strike throws (teleport_throw)
##############################################################################*/
#define THROW_OFF       0
#define THROW_TELEPORT  1   // Teleport to where the G-strike lands.
#define THROW_FOLLOW    2   // Ride the G-strike in flight, then go back to the throw spot.
