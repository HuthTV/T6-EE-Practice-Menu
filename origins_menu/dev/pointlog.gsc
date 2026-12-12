// DEV BUILDS ONLY. build.py joins the files of origins_menu\dev\ only into a
// build whose version names "dev" (the testers' builds), never into a public
// release. Its calls sit in #ifdef PRAC_DEV.
//
// Point log: in every Origins mode, appends to O_PRAC/pointlog.csv the points
// a run has earned (score_total) and its point-based drop state at each
// milestone, so z_tools\pointlog\analyze.py can measure the points earned from
// one milestone to the next (a leg) in any mode and stack the legs into the
// drop state each segment start should load with.
//
// Milestones (event column): split (detail NML, Boxes, Ice ... Freedom),
// enter and exit (the Crazy Place portal, detail = staffs crafted), button
// (fire link), foot (detail = robot id taking the player up), round_end
// (detail = the round that ended). The analyser picks which it uses.
// start (Fullgame only: the run's first milestone, 500 points, no drops).
// Context lines: load (a segment start's log begins), release (it lets the player go), set
// (the segment setup wrote a made-up drop state, detail = score_total
// before it), round, threshold, powerup, tick, end.
//
// Lines wait in memory until the run has two milestones (one whole leg), so
// restarts early in a run or a segment leave nothing behind.

#include maps\mp\_utility;
#include common_scripts\utility;
#include maps\mp\zombies\_zm_utility;

#include scripts\zm\utility_core\menu_utility;

#define POINTLOG_FILE      "pointlog.csv"
#define POINTLOG_FORMAT    2
#define POINTLOG_TICK_MS   15000

// Starts the log for the live mode, once the black screen has passed:
// Fullgame once its run clock starts, a segment start in its setup.
pointlog_run()
{
    level endon("end_game");
    level endon("pointlog_stop");

    level.pointlog_run_id = getutc();
    level.pointlog_lines = [];
    level.pointlog_writing = false;
    level.pointlog_milestones = 0;
    level.pointlog_split_labels = array("NML", "Boxes", "Ice", "Wind", "Fire", "Lightning", "Freedom");

    players = get_players();
    pointlog_add("#pointlog," + POINTLOG_FORMAT + "," + level.practice_version + "," + players.size + "," + level.pointlog_run_id + "," + level.gamemode + "," + pointlog_location());
    pointlog_add("#cfg," + pointlog_cfg_text());
    pointlog_add("#columns,run,event,detail,game_ms,run_ms,round,zombies_left,staffs,score,score_total,score_to_drop,increment,drop_pending,powerups_round,kills");

    // A Fullgame run starts at its first milestone: 500 points, no drops.
    if(level.gamemode == "fullgame") pointlog_milestone("start", "");
    else pointlog_event("load", "");

    level thread pointlog_rounds();
    level thread pointlog_release();
    level thread pointlog_end();
    get_players()[0] thread pointlog_player();
    pointlog_watch();
}

// The segment setup writes a made-up drop state: shared_pointbased_drops calls
// this with "before" and "after" in the same frame, and the analyser leaves the
// jump in score_total between the two out of the leg.
pointlog_note_set(phase)
{
    if(!isdefined(level.pointlog_run_id)) return;
    pointlog_event("set", phase);
}

/*##############################################################################
                              Watchers
##############################################################################*/
// Splits, drop thresholds, powerups, the fire link and ticks, every server frame.
pointlog_watch()
{
    last_target = pointlog_score_to_drop();
    last_powerups = pointlog_int(level.powerup_drop_count);
    last_split = level.segment_next;
    button = false;
    next_tick = gettime() + POINTLOG_TICK_MS;

    while(true)
    {
        wait 0.05;

        target = pointlog_score_to_drop();
        if(target != last_target)
        {
            last_target = target;
            pointlog_event("threshold", "");
        }

        // The count goes back to 0 every round, so only a rise is a drop.
        powerups = pointlog_int(level.powerup_drop_count);
        if(powerups > last_powerups) pointlog_event("powerup", "");
        last_powerups = powerups;

        // A segment start fires the splits of staffs it set up at once:
        // only a split after the release is a milestone.
        if(!isdefined(last_split) && isdefined(level.segment_next)) last_split = level.segment_next;
        while(isdefined(last_split) && last_split < level.segment_next)
        {
            if(pointlog_released()) pointlog_milestone("split", level.pointlog_split_labels[last_split]);
            last_split++;
            if(last_split >= level.pointlog_split_labels.size)
            {
                pointlog_event("end", "freedom");
                level notify("pointlog_stop");
            }
        }

        if(!button && flag("fire_link_enabled"))
        {
            button = true;
            if(pointlog_released()) pointlog_milestone("button", "");
        }

        if(gettime() >= next_tick)
        {
            pointlog_event("tick", "");
            next_tick += POINTLOG_TICK_MS;
        }
    }
}

// The Crazy Place portal and Odin's foot, on the player.
pointlog_player()
{
    level endon("end_game");
    level endon("pointlog_stop");
    self endon("disconnect");

    teleporting = false;
    robot = -1;
    while(true)
    {
        wait 0.05;

        // stargate_teleport_player sets teleporting for the whole teleport,
        // while the player still stands where it began (shared_start_condition_wait).
        now = is_true(self.teleporting);
        if(now && !teleporting && pointlog_released())
        {
            event = "enter";
            if(self maps\mp\zm_tomb_chamber::is_player_in_chamber()) event = "exit";
            pointlog_milestone(event, pointlog_int(level.n_staffs_crafted));
        }
        teleporting = now;

        head = -1;
        if(isdefined(self.in_giant_robot_head)) head = self.in_giant_robot_head;
        if(head != robot && head >= 0 && pointlog_released()) pointlog_milestone("foot", head);
        robot = head;
    }
}

pointlog_rounds()
{
    level endon("end_game");
    level endon("pointlog_stop");

    while(true)
    {
        // The round in play, read before the end: by the time this thread
        // wakes on end_of_round the round number has moved on (live 2026-12-12).
        ended = level.round_number;
        level waittill("end_of_round");
        if(pointlog_released()) pointlog_milestone("round_end", ended);
        level waittill("start_of_round");
        pointlog_event("round", "");
    }
}

pointlog_release()
{
    level endon("end_game");
    level endon("pointlog_stop");
    if(level.gamemode == "fullgame") return;
    flag_wait("segment_ready");
    pointlog_event("release", "");
}

// A game over before Freedom.
pointlog_end()
{
    level endon("pointlog_stop");
    level waittill("end_game");
    pointlog_event("end", "game_over");
}

/*##############################################################################
                              Lines
##############################################################################*/
// A milestone line. The second one completes the first leg, and from then on
// every line goes straight to the file.
pointlog_milestone(event, detail)
{
    pointlog_event(event, detail);
    level.pointlog_milestones++;
    if(!level.pointlog_writing && level.pointlog_milestones >= 2) pointlog_flush();
}

// One data line: the columns of the #columns line. score_total and the drop
// target are the team's (the drop rule adds every player's score_total).
pointlog_event(event, detail)
{
    // Early in a game some of these are not set yet (powerup_drop_count is
    // undefined in round 1): an undefined in the line would lose it.
    player = get_players()[0];
    line = level.pointlog_run_id + "," + event + "," + detail;
    line += "," + gettime();
    line += "," + pointlog_run_ms();
    line += "," + pointlog_int(level.round_number);
    line += "," + (pointlog_int(level.zombie_total) + get_current_zombie_count());
    line += "," + pointlog_int(level.n_staffs_crafted);
    line += "," + pointlog_int(player.score);
    line += "," + pointlog_score_total();
    line += "," + pointlog_score_to_drop();
    line += "," + pointlog_int(level.zombie_vars["zombie_powerup_drop_increment"]);
    line += "," + pointlog_int(level.zombie_vars["zombie_drop_item"]);
    line += "," + pointlog_int(level.powerup_drop_count);
    line += "," + pointlog_int(player.kills);
    pointlog_add(line);
}

pointlog_add(line)
{
    if(!level.pointlog_writing)
    {
        level.pointlog_lines[level.pointlog_lines.size] = line;
        return;
    }
    pointlog_write(line + "\n");
}

pointlog_flush()
{
    text = "";
    foreach(line in level.pointlog_lines)
        text += line + "\n";
    level.pointlog_lines = undefined;
    level.pointlog_writing = true;
    pointlog_write(text);
}

pointlog_write(text)
{
    handle = fs_fopen(level.practice_map.cfg_dir + POINTLOG_FILE, "append");
    fs_write(handle, text);
    fs_fclose(handle);
}

/*##############################################################################
                              Reads
##############################################################################*/
// A game value, 0 while it is not set.
pointlog_int(value)
{
    if(!isdefined(value)) return 0;
    return value;
}

// Fullgame is live from the start, a segment start from its release.
pointlog_released()
{
    return level.gamemode == "fullgame" || flag("segment_ready");
}

pointlog_score_total()
{
    total = 0;
    foreach(player in get_players())
        if(isdefined(player.score_total)) total += player.score_total;
    return total;
}

// basegame_watch_for_drop sets it once zombies begin to spawn.
pointlog_score_to_drop()
{
    if(!isdefined(level.score_to_drop)) return 0;
    return int(level.score_to_drop + 0.99);
}

// The run clock, -1 before a segment start's clock starts.
pointlog_run_ms()
{
    if(!isdefined(level.game_start_time)) return -1;
    if(level.gamemode != "fullgame" && !is_true(level.segment_clock_started)) return -1;
    return gettime() - level.game_start_time;
}

// The live mode's Start Location label, "" for a mode without one.
pointlog_location()
{
    if(!isdefined(level.mode.location_info)) return "";
    info = [[ level.mode.location_info ]]();
    return mode_location_label(info, level.mode_cfg[info.key]);
}

// The live mode's settings as key=value pairs split by spaces, for routes.
pointlog_cfg_text()
{
    text = "";
    foreach(key in getarraykeys(level.mode_cfg))
        text += key + "=" + level.mode_cfg[key] + " ";
    return text;
}
