#include maps\mp\_utility;
#include common_scripts\utility;
#include maps\mp\zombies\_zm_utility;

#include scripts\zm\utility_core\menu_utility;
#inline scripts\zm\origins_menu\oprac;

/*##############################################################################
                              Story VO and clue HUD (every Origins mode)
##############################################################################*/
// The six Samantha zombie blood clues run through shared_story_clue in every Origins mode (shared_story_map_install,
// from the map's initialize hook, so Fullgame and Gens get it too). It is vanilla zm_tomb_vo
// watch_one_shot_samantha_clue line for line, plus a state struct per clue (level.shared_story_clues, by trigger
// notify) that the HUD reads, so the panel shows what the clue thread really does, not a guess from the notifies.
//
// HUD (Story VO row, hud_story_vo in basegame.cfg, user 2026-11-26): the Story VO panel (INTERRUPTIBLE yes or no, user
// 2026-11-28, then whether story VO is playing and whether the player's own quote is) and, above it, a clue panel for
// the clue that holds story VO or last triggered, with that clue's own information. A Quote Skip mode pins its clue
// (shared_story_pin), so that panel stays up from the release. The clue panel needs samantha_intro_done (no clue can
// play before it, a setup trigger only fails).

shared_story_map_install()
{
    level.shared_story_clues = [];
    replacefunc( maps\mp\zm_tomb_vo::watch_one_shot_samantha_clue, ::shared_story_clue );
    replacefunc( maps\mp\zm_tomb_vo::sam_promises_watch, ::shared_story_promises_watch );
}

// OVERRIDE: maps\mp\zm_tomb_vo::sam_promises_watch. Vanilla rolls 20% on every zombie blood pickup for a promise
// conversation (Samantha and the player), which takes story_vo_playing and makes a clue check in that blood skip.
// Cheats row Samantha Promises (sam_promises in basegame.cfg, user 2026-11-26, applies at once): off, they never play.
shared_story_promises_watch()
{
    flag_wait( "samantha_intro_done" );

    while ( true )
    {
        level waittill( "player_zombie_blood", e_player );
        roll = randomint( 100 );

        if ( roll < 20 && get_cfg_int( "sam_promises" ) )
            e_player thread maps\mp\zm_tomb_vo::sam_promises_conversation();
    }
}

// The clue's state struct, made at its first use.
shared_story_clue_get(str_notify)
{
    if(!isdefined(level.shared_story_clues)) level.shared_story_clues = [];
    if(!isdefined(level.shared_story_clues[str_notify]))
    {
        c = spawnstruct();
        c.notify_name = str_notify;
        c.state = CLUE_IDLE;
        c.state_time = 0;
        level.shared_story_clues[str_notify] = c;
    }
    return level.shared_story_clues[str_notify];
}

shared_story_clue_set(c, state)
{
    c.state = state;
    c.state_time = gettime();
    if(state != CLUE_HEARD) level.shared_story_last = c;
    if(state == CLUE_LOCK_PARTIAL || state == CLUE_LOCK_FULL || state == CLUE_STUCK_DOWN) level.shared_story_stuck = true;
}

// A Quote Skip mode's clue: its panel shows from the release on, unless another clue is busy while it is not.
shared_story_pin(str_notify)
{
    level.shared_story_pin = str_notify;
}

// A mode that keeps a clue's sender (Quote Skip: Plane) hands over the delay it rolled, in seconds.
shared_story_clue_roll(str_notify, delay)
{
    c = shared_story_clue_get(str_notify);
    c.roll_delay = delay;
    c.roll_at = gettime() + int(delay * 1000);
}

// A mode that keeps a polling sender (Quote Skip: Church) hands over its next poll. long: the wait after a send.
shared_story_clue_poll(str_notify, ms, long)
{
    c = shared_story_clue_get(str_notify);
    c.poll_at = gettime() + ms;
    c.poll_long = long;
}

// watch_one_shot_samantha_clue, plus level.shared_story_heard (a clue whose step the route has done stays silent, segment
// starts only) and the state for the HUD. The order of every wait and flag is vanilla's.
shared_story_clue(str_line, str_notify, str_endon)
{
    c = shared_story_clue_get(str_notify);
    c.line = str_line;
    if(isdefined(str_endon)) level thread shared_story_clue_end(c, str_endon);
    if(isdefined(str_endon)) level endon(str_endon);
    if(!isdefined(level.next_samantha_clue_time)) level.next_samantha_clue_time = gettime();

    while(true)
    {
        level waittill(str_notify, e_player);
        if(isdefined(level.shared_story_heard) && isdefined(level.shared_story_heard[str_notify]))
        {
            shared_story_clue_set(c, CLUE_HEARD);
            return;
        }
        c.source = e_player; // a player, or the Panzer or the tank for their clues
        c.source_seen = true;
        c.check_at = gettime() + 10000;
        shared_story_clue_set(c, CLUE_CHECK);
        wait 10;
        if(isdefined(e_player) && is_true(e_player.vo_promises_playing))
        {
            shared_story_clue_set(c, CLUE_FAIL_PROMISE);
            continue;
        }
        if(is_true(level.sam_talking)) shared_story_clue_set(c, CLUE_SAM_WAIT);
        while(is_true(level.sam_talking)) wait_network_frame();
        if(level.next_samantha_clue_time > gettime())
        {
            shared_story_clue_set(c, CLUE_FAIL_COOLDOWN);
            continue;
        }

        if(!isplayer(e_player))
        {
            foreach(player in getplayers())
            {
                if(player.zombie_vars["zombie_powerup_zombie_blood_on"])
                {
                    e_player = player;
                    break;
                }
            }
        }

        c.player = e_player;
        c.check_blood = isdefined(e_player) && isplayer(e_player) && e_player.zombie_vars["zombie_powerup_zombie_blood_on"];
        if(c.check_blood && flag("samantha_intro_done"))
        {
            if(flag("story_vo_playing")) shared_story_clue_set(c, CLUE_VO_WAIT);
            flag_waitopen("story_vo_playing");
            flag_set("story_vo_playing");
            shared_story_clue_set(c, CLUE_QUOTE); // its end event now leaves story_vo_playing set: the partial lock
            while(is_true(e_player.isspeaking)) wait_network_frame();
            if(!is_player_valid(e_player))
            {
                shared_story_clue_set(c, CLUE_STUCK_DOWN); // vanilla goes on without flag_clear: story_vo_playing stays set
                continue;
            }
            maps\mp\zm_tomb_vo::set_players_dontspeak(1);
            level.sam_talking = 1;
            e_player playsoundtoplayer(str_line, e_player);
            n_duration = soundgetplaybacktime(str_line);
            c.line_end = gettime() + n_duration;
            shared_story_clue_set(c, CLUE_LINE); // its end event now also leaves sam_talking and dontspeak set: the full lock
            wait(n_duration / 1000);
            level.sam_talking = 0;
            level.next_samantha_clue_time = gettime() + 300000;
            flag_clear("story_vo_playing");
            maps\mp\zm_tomb_vo::set_players_dontspeak(0);
            shared_story_clue_set(c, CLUE_PLAYED);
            return;
        }
        if(c.check_blood) shared_story_clue_set(c, CLUE_FAIL_INTRO);
        else shared_story_clue_set(c, CLUE_FAIL_BLOOD);
    }
}

// The clue's end event kills its thread (level endon). Where it was then decides what is left behind.
shared_story_clue_end(c, str_endon)
{
    level waittill(str_endon);
    waittillframeend;
    if(c.state == CLUE_QUOTE) shared_story_clue_set(c, CLUE_LOCK_PARTIAL);
    else if(c.state == CLUE_LINE) shared_story_clue_set(c, CLUE_LOCK_FULL);
    else if(c.state != CLUE_PLAYED && c.state != CLUE_HEARD && c.state != CLUE_STUCK_DOWN) shared_story_clue_set(c, CLUE_ENDED);
    c.ended = true;
}

/*##############################################################################
                              HUD monitor
##############################################################################*/
// Threaded once from the map's run hook. Builds, updates or removes both panels for every player each frame, so the
// HUD row applies at once and co-op players get their own.
shared_story_hud_monitor()
{
    level endon("end_game");
    while(true)
    {
        show = shared_story_hud_wanted();
        focus = undefined;
        if(show) focus = shared_story_focus();
        foreach(player in get_players())
        {
            if(!isdefined(player)) continue;
            if(show) player shared_story_hud_update(focus);
            else player shared_story_hud_destroy();
        }
        wait 0.05;
    }
}

shared_story_hud_wanted()
{
    mode = get_cfg_int("hud_story_vo");
    if(mode == STORY_HUD_ON) return true;
    return mode == STORY_HUD_QUOTE_SKIP && isdefined(level.shared_story_pin);
}

// The clue to show: the one that holds story VO (the one to interrupt), else the pinned one, else the last that
// changed while it is busy, else a busy one (a robot stomp must not hide a dig's running check, live 2026-11-26),
// else the last for a few seconds after it went quiet.
shared_story_focus()
{
    if(!flag("samantha_intro_done")) return undefined;
    holder = shared_story_holder();
    if(isdefined(holder)) return holder;
    busy = undefined;
    foreach(other in level.shared_story_clues)
    {
        if(shared_story_busy(other.state) && (!isdefined(busy) || other.state_time > busy.state_time)) busy = other;
    }
    // A pin gives way to another clue that is checking or holds story VO (Quote Skip: Plane/Panzer arms both)
    if(isdefined(level.shared_story_pin))
    {
        pin = shared_story_clue_get(level.shared_story_pin);
        if(!shared_story_busy(pin.state) && isdefined(busy)) return busy;
        return pin;
    }
    c = level.shared_story_last;
    if(!isdefined(c)) return undefined;
    if(shared_story_busy(c.state)) return c;
    if(isdefined(busy)) return busy;
    hold = STORY_HUD_HOLD_MS;
    if(c.state == CLUE_LOCK_PARTIAL || c.state == CLUE_LOCK_FULL || c.state == CLUE_STUCK_DOWN) hold = STORY_HUD_LOCK_HOLD_MS;
    if(gettime() - c.state_time < hold) return c;
    return undefined;
}

shared_story_busy(state)
{
    return state == CLUE_CHECK || state == CLUE_SAM_WAIT || state == CLUE_VO_WAIT || state == CLUE_QUOTE || state == CLUE_LINE;
}

// The clue whose end event would lock story VO right now: it holds story_vo_playing, waiting for the player's quote
// (partial lock) or in Samantha's line (full lock). At most one, story_vo_playing lets one clue in at a time. The
// flag alone does not say this: about twenty vanilla story lines take it (EE steps, capture zones, the teleporter,
// promise lines), and none of them leaves it stuck.
shared_story_holder()
{
    if(!isdefined(level.shared_story_clues)) return undefined;
    foreach(c in level.shared_story_clues)
    {
        if(c.state == CLUE_QUOTE || c.state == CLUE_LINE) return c;
    }
    return undefined;
}

shared_story_hud_destroy()
{
    if(!isdefined(self.story_hud)) return;
    foreach(elem in self.story_hud) elem destroy();
    self.story_hud = undefined;
}

// Eight HUD elements: the Story VO panel (background, INTERRUPTIBLE, YES or NO, one text for both detail lines) and
// the clue panel above it (background, title with the clue's state, two lines of that clue's information).
shared_story_hud_build()
{
    hud = [];
    hud["vo_bg"] = self shared_story_hud_bg(STORY_HUD_VO_TOP + STORY_HUD_VO_HEIGHT / 2, STORY_HUD_VO_HEIGHT);
    hud["vo_head"] = self shared_story_hud_text(STORY_HUD_VO_TOP + 18, 1.4);
    hud["vo_head"] setText("INTERRUPTIBLE");
    hud["vo_head"].color = (0.85, 0.85, 0.85);
    hud["vo_state"] = self shared_story_hud_text(STORY_HUD_VO_TOP + 44, 2.6);
    // Top aligned, two lines of about 15 px each (objective is 17 px a line at 1.4, the menu rows)
    hud["vo_detail"] = self shared_story_hud_text(STORY_HUD_VO_TOP + 62, 1.2);
    hud["vo_detail"].aligny = "top";
    hud["clue_bg"] = self shared_story_hud_bg(STORY_HUD_CLUE_Y, 80);
    hud["clue_head"] = self shared_story_hud_text(STORY_HUD_CLUE_Y - 25, 1.2);
    hud["clue_a"] = self shared_story_hud_text(STORY_HUD_CLUE_Y - 1, 1.2);
    hud["clue_b"] = self shared_story_hud_text(STORY_HUD_CLUE_Y + 23, 1.2);
    self.story_hud = hud;
}

shared_story_hud_bg(y, height)
{
    bg = newclienthudelem(self);
    bg.horzalign = "left";
    bg.vertalign = "middle";
    bg.alignx = "left";
    bg.aligny = "middle";
    bg.x = STORY_HUD_X; // clear of the split timer rows on the left (LIGHTNING plus a time is the widest, user 2026-11-26)
    bg.y = y;
    bg.foreground = 1;
    bg.sort = 90;
    bg.hidewheninmenu = 0;
    bg setshader("black", STORY_HUD_WIDTH, height);
    bg.alpha = 0.65;
    return bg;
}

shared_story_hud_text(y, scale)
{
    hud = newclienthudelem(self);
    hud.horzalign = "left";
    hud.vertalign = "middle";
    hud.alignx = "left";
    hud.aligny = "middle";
    hud.x = STORY_HUD_X + 8;
    hud.y = y;
    hud.font = "objective";
    hud.fontscale = scale;
    hud.foreground = 1;
    hud.sort = 100;
    hud.hidewheninmenu = 0;
    hud.shown_text = "";
    return hud;
}

// setTextUnlimited only when the text changed (countdowns change every tenth)
shared_story_hud_set(elem, text, color)
{
    if(elem.shown_text != text)
    {
        elem.shown_text = text;
        elem setTextUnlimited(text);
    }
    elem.color = color;
}

shared_story_hud_update(c)
{
    if(!isdefined(self.story_hud)) self shared_story_hud_build();
    hud = self.story_hud;

    // Story VO panel: YES while a clue holds story VO, so its end event now locks it (the clue panel shows which)
    if(isdefined(shared_story_holder())) shared_story_hud_set(hud["vo_state"], "YES", (0.3, 1, 0.35));
    else shared_story_hud_set(hud["vo_state"], "NO", (1, 0.3, 0.3));
    shared_story_hud_set(hud["vo_detail"], self shared_story_detail_text(), (1, 1, 1));

    // Clue panel
    if(!isdefined(c))
    {
        foreach(key in array("clue_bg", "clue_head", "clue_a", "clue_b")) hud[key].alpha = 0;
        return;
    }
    hud["clue_bg"].alpha = 0.65;
    foreach(key in array("clue_head", "clue_a", "clue_b")) hud[key].alpha = 1;
    shared_story_hud_set(hud["clue_head"], shared_story_clue_name(c.notify_name) + ": " + shared_story_state_text(c), shared_story_state_color(c.state));
    lines = self shared_story_clue_info(c);
    shared_story_hud_set(hud["clue_a"], lines[0], lines[1]);
    shared_story_hud_set(hud["clue_b"], lines[2], lines[3]);
}

// The two detail lines under YES or NO: the story_vo_playing flag (STUCK once a clue's end event left it set) and this
// player's own quote (vanilla isspeaking, what a clue waits on before Samantha's line). BLOCKED: dontspeak, so a new
// quote is dropped (create_and_play_dialog returns) and the client skips the effort sounds, while the quote already
// playing ends normally and story lines still play in the character's voice. Set in Samantha's clue line and left set
// by a full lock (user 2026-11-28, not "muted": nothing is cut off). ^7 each line: a colour carries over the newline.
shared_story_detail_text()
{
    if(!flag("story_vo_playing")) level.shared_story_stuck = false;
    vo = "^7NO";
    if(is_true(level.shared_story_stuck)) vo = "^1STUCK";
    else if(flag("story_vo_playing")) vo = "^3YES";
    quote = "^7NO";
    if(is_true(self.isspeaking)) quote = "^3YES";
    else if(is_true(self.dontspeak)) quote = "^1BLOCKED";
    return "^7STORY VO: " + vo + "\n^7PLAYER QUOTE: " + quote;
}

/*##############################################################################
                              Clue panel text
##############################################################################*/
shared_story_clue_name(str_notify)
{
    switch(str_notify)
    {
        case "sam_clue_dig": return "DIG";
        case "sam_clue_mechz": return "PANZER";
        case "sam_clue_biplane": return "PLANE";
        case "sam_clue_zonecap": return "CHURCH";
        case "sam_clue_tank": return "TANK";
        case "sam_clue_giant": return "ROBOT";
    }
    return "CLUE";
}

shared_story_state_text(c)
{
    t = gettime();
    switch(c.state)
    {
        case CLUE_IDLE:
            if(isdefined(level.next_samantha_clue_time) && level.next_samantha_clue_time > t)
                return "COOLDOWN " + shared_story_minutes(level.next_samantha_clue_time - t);
            return "READY";
        case CLUE_CHECK: return "CHECK " + shared_story_tenths(c.check_at - t);
        case CLUE_SAM_WAIT: return "SAM TALKING";
        case CLUE_FAIL_PROMISE: return "PROMISE LINE";
        case CLUE_FAIL_COOLDOWN:
            if(level.next_samantha_clue_time > t) return "COOLDOWN " + shared_story_minutes(level.next_samantha_clue_time - t);
            return "COOLDOWN OVER";
        case CLUE_FAIL_BLOOD: return "NO BLOOD";
        case CLUE_FAIL_INTRO: return "NO INTRO";
        case CLUE_VO_WAIT: return "VO BUSY";
        case CLUE_QUOTE: return "QUOTE WAIT";
        case CLUE_LINE: return "LINE " + shared_story_tenths(c.line_end - t);
        case CLUE_PLAYED: return "PLAYED";
        case CLUE_HEARD: return "DONE";
        case CLUE_ENDED: return "ENDED";
        case CLUE_LOCK_PARTIAL: return "PARTIAL LOCK";
        case CLUE_LOCK_FULL: return "FULL LOCK";
        case CLUE_STUCK_DOWN: return "STUCK (DOWN)";
    }
    return "";
}

shared_story_state_color(state)
{
    switch(state)
    {
        case CLUE_CHECK:
        case CLUE_SAM_WAIT:
        case CLUE_VO_WAIT:
            return (0.45, 0.75, 1);
        case CLUE_QUOTE:
        case CLUE_LINE:
            return (1, 0.6, 0.12);
        case CLUE_FAIL_PROMISE:
        case CLUE_FAIL_COOLDOWN:
        case CLUE_FAIL_BLOOD:
        case CLUE_FAIL_INTRO:
        case CLUE_STUCK_DOWN:
            return (1, 0.3, 0.3);
        case CLUE_PLAYED:
        case CLUE_LOCK_PARTIAL:
        case CLUE_LOCK_FULL:
            return (0.3, 1, 0.35);
    }
    return (0.85, 0.85, 0.85);
}

// Two lines about the clue (text, color, text, color), for the player looking at them.
shared_story_clue_info(c)
{
    switch(c.notify_name)
    {
        case "sam_clue_dig": return self shared_story_info_dig(c);
        case "sam_clue_mechz": return self shared_story_info_mechz(c);
        case "sam_clue_biplane": return self shared_story_info_plane(c);
        case "sam_clue_zonecap": return self shared_story_info_church(c);
        case "sam_clue_tank": return self shared_story_info_tank(c);
        case "sam_clue_giant": return self shared_story_info_robot(c);
    }
    return array("", (1, 1, 1), "", (1, 1, 1));
}

// Every dig sends it (any zone, any weather). Its end is the third ice part picked up.
shared_story_info_dig(c)
{
    a = "ICE PARTS " + shared_story_parts("elemental_staff_water") + "/3";
    b = "SNOW OFF: NO PART";
    b_color = (0.85, 0.85, 0.85);
    if(isdefined(level.weather_snow) && level.weather_snow > 0)
    {
        b = "SNOW ON";
        b_color = (0.45, 0.75, 1);
    }
    return array(a, (0.85, 0.85, 0.85), b, b_color);
}

// Sent at each Panzer spawn with the Panzer (any player in blood passes the check). Its end is any Panzer death,
// 2 s after it falls.
shared_story_info_mechz(c)
{
    a = "NO PANZER YET";
    a_color = (0.85, 0.85, 0.85);
    // The dead Panzer's entity goes once its corpse is gone, so a Panzer seen once and not alive is dead
    if(is_true(c.source_seen))
    {
        a = "PANZER DEAD";
        if(isdefined(c.source) && !isplayer(c.source) && isalive(c.source))
        {
            a = "PANZER HP " + int(c.source.health);
            a_color = (1, 0.6, 0.12);
        }
    }
    b = self shared_story_blood_text();
    return array(a, a_color, b[0], b[1]);
}

// Sent 5 to 15 s after each round change the plane sees (Quote Skip: Plane keeps the rolled delay). Its end is the
// plane shot down.
shared_story_info_plane(c)
{
    t = gettime();
    a = "AFTER ROUND END";
    b = "5 TO 16 S";
    b_color = (0.85, 0.85, 0.85);
    if(is_true(c.ended))
    {
        a = "PLANE DOWN";
        b = "";
    }
    else if(isdefined(c.roll_delay))
    {
        d = int(c.roll_delay * 10);
        a = "DELAY " + int(d / 10) + "." + (d % 10) + " S";
        b = "TRIGGERED";
        b_color = (0.3, 1, 0.35);
        if(t < c.roll_at)
        {
            b = "TRIGGER IN " + shared_story_tenths(c.roll_at - t);
            b_color = (0.45, 0.75, 1);
        }
    }
    return array(a, (0.85, 0.85, 0.85), b, b_color);
}

// Sent every 5 s while anyone is in the church generator's zone (polled every 1 s while nobody is). Its end is Gen 6
// captured.
shared_story_info_church(c)
{
    a = "ZONE ?";
    a_color = (0.85, 0.85, 0.85);
    b = "GEN 6 OFF";
    g = undefined;
    if(isdefined(level.zone_capture) && isdefined(level.zone_capture.zones)) g = level.zone_capture.zones["generator_church"];
    if(isdefined(g) && isdefined(g.str_zone) && isdefined(level.zones[g.str_zone]))
    {
        a = "ZONE OUT";
        a_color = (1, 0.3, 0.3);
        if(is_true(level.zones[g.str_zone].is_occupied))
        {
            a = "ZONE IN";
            a_color = (0.3, 1, 0.35);
        }
        // Quote Skip: Church keeps vanilla's 1 s poll (the 5 s wait after a trigger is not shown, user)
        else if(isdefined(c.poll_at) && !is_true(c.poll_long))
            a += " POLL " + shared_story_tenths(c.poll_at - gettime());
    }
    if(isdefined(g) && g ent_flag("player_controlled")) b = "GEN 6 CAPTURED";
    else if(isdefined(g) && isdefined(g.n_current_progress) && g.n_current_progress > 0) b = "GEN 6 " + int(g.n_current_progress) + " / 100";
    return array(a, a_color, b, (0.85, 0.85, 0.85));
}

// Sent every 2 s while the moving tank is within 500 units (2D) of a drop node and a rider counts (on board, valid,
// not ignored: zombie blood sets ignoreme, so a rider in blood never triggers it). Its end is the third lightning part
// picked up.
shared_story_info_tank(c)
{
    tank = level.vh_tank;
    if(!isdefined(tank)) return array("NO TANK", (0.85, 0.85, 0.85), "", (1, 1, 1));
    if(!isdefined(level.shared_story_tank_nodes))
    {
        level.shared_story_tank_nodes = [];
        for(i = 1; i <= 3; i++) level.shared_story_tank_nodes[i - 1] = getvehiclenode("tank_powerup_drop_" + i, "script_noteworthy");
    }
    nearest = -1;
    foreach(node in level.shared_story_tank_nodes)
    {
        if(!isdefined(node)) continue;
        d = distance2d(node.origin, tank.origin);
        if(nearest < 0 || d < nearest) nearest = d;
    }
    a = "TANK NODE " + int(nearest);
    aboard = is_true(self.b_already_on_tank) && is_player_valid(self);
    b = "TRIGGERING";
    color = (0.3, 1, 0.35);
    if(!aboard) { b = "NOT ON BOARD"; color = (0.85, 0.85, 0.85); }
    else if(is_true(self.ignoreme) && is_true(self.zombie_vars["zombie_powerup_zombie_blood_on"])) { b = "IN BLOOD: IGNORED"; color = (1, 0.3, 0.3); }
    else if(is_true(self.ignoreme)) { b = "IGNORED (MENU?)"; color = (1, 0.3, 0.3); }
    else if(!tank ent_flag("tank_moving")) { b = "NOT MOVING"; color = (1, 0.6, 0.12); }
    else if(nearest < 0 || nearest >= TANK_CLUE_RANGE) { b = "OUT OF RANGE"; color = (1, 0.6, 0.12); }
    return array(a, (0.85, 0.85, 0.85), b, color);
}

// Sent at each big footstep for every player within 1500 units (3D) of that foot, not in a head. Its end is the third
// wind part picked up.
shared_story_info_robot(c)
{
    a = "WIND PARTS " + shared_story_parts("elemental_staff_air") + "/3";
    names = array("ODIN", "THOR", "FREYA");
    b = "NO ROBOT WALKING";
    b_color = (0.85, 0.85, 0.85);
    best = -1;
    for(i = 0; i < 3; i++)
    {
        w = getent("giant_robot_walker_" + i, "targetname");
        if(!isdefined(w) || !is_true(w.is_walking)) continue;
        foreach(foot in array(w.trig_stomp_kill_left, w.trig_stomp_kill_right))
        {
            if(!isdefined(foot)) continue;
            d = distance(self.origin, foot.origin);
            if(best < 0 || d < best)
            {
                best = d;
                b = names[i] + " FOOT " + int(d);
            }
        }
    }
    if(best >= 0 && best < GIANT_CLUE_RANGE) b_color = (0.3, 1, 0.35);
    else if(best >= 0) b_color = (1, 0.6, 0.12);
    return array(a, (0.85, 0.85, 0.85), b, b_color);
}

shared_story_parts(craftable)
{
    if(!isdefined(level.num_staffpieces_picked_up) || !isdefined(level.num_staffpieces_picked_up[craftable])) return 0;
    return int(min(level.num_staffpieces_picked_up[craftable], 3));
}

// The player's zombie blood: seconds left, or none
shared_story_blood_text()
{
    if(!is_true(self.zombie_vars["zombie_powerup_zombie_blood_on"])) return array("NO BLOOD", (1, 0.3, 0.3));
    tenths = int(max(0, self.zombie_vars["zombie_powerup_zombie_blood_time"]) * 10);
    return array("BLOOD " + int(tenths / 10) + "." + (tenths % 10), (0.3, 1, 0.35));
}

// Always one decimal ("9.0", not "9"), as the rig HUD (user, 2026-11-22)
shared_story_tenths(ms)
{
    tenths = int(max(0, ms) / 100);
    return int(tenths / 10) + "." + (tenths % 10);
}

shared_story_minutes(ms)
{
    s = int(max(0, ms) / 1000);
    sec = s % 60;
    if(sec < 10) return int(s / 60) + ":0" + sec;
    return int(s / 60) + ":" + sec;
}
