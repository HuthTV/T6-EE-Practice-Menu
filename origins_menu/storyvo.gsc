// Origins story VO in every mode: vanilla's Samantha clue and story line threads as exact copies that record
// their state, and the Story VO HUD (panel plus up to two clue boxes) that reads it.

#include maps\mp\_utility;
#include common_scripts\utility;
#include maps\mp\zombies\_zm_utility;

#include scripts\zm\utility_core\menu_utility;
#inline scripts\zm\origins_menu\oprac;

/*##############################################################################
                              Install and clue state
##############################################################################*/
// The six zombie blood clues run through shared_story_clue, a line-for-line copy of watch_one_shot_samantha_clue
// plus a state struct per clue (level.shared_story_clues, keyed by trigger notify) that the HUD reads.
// HUD (hud_story_vo cfg key): the Story VO panel (INTERRUPTIBLE yes or no, who speaks the story line, who waits,
// whose quote runs) and above it up to two clue boxes. A Quote Skip mode pins its clue (shared_story_pin), so its box
// shows from the release. Clue boxes need samantha_intro_done, or round 7 in a full game: no clue plays before it.

// Called from the map's initialize hook.
shared_story_map_install()
{
    level.shared_story_clues = [];
    level.shared_vo_queue = [];
    replacefunc( maps\mp\zm_tomb_vo::watch_one_shot_samantha_clue, ::shared_story_clue );
    replacefunc( maps\mp\zm_tomb_vo::sam_promises_watch, ::shared_story_promises_watch );
    replacefunc( maps\mp\zm_tomb_main_quest::biplane_clue, ::shared_story_biplane_clue );
    replacefunc( maps\mp\zm_tomb_main_quest::zone_capture_clue, ::shared_story_zone_capture_clue );
    // Story lines that also note who speaks or waits. Waits and flags are vanilla's.
    replacefunc( maps\mp\zm_tomb_vo::samanthasay, ::shared_vo_samanthasay );
    replacefunc( maps\mp\zm_tomb_vo::set_players_dontspeak, ::shared_vo_set_players_dontspeak );
    replacefunc( maps\mp\zm_tomb_vo::start_samantha_intro_vo, ::shared_vo_samantha_intro );
    replacefunc( maps\mp\zm_tomb_vo::all_staffs_crafted_vo, ::shared_vo_all_staffs_crafted );
    replacefunc( maps\mp\zm_tomb_vo::samantha_encourage_think, ::shared_vo_encourage_think );
    replacefunc( maps\mp\zm_tomb_vo::play_sam_promises_conversation, ::shared_vo_promises_conversation );
    replacefunc( maps\mp\zm_tomb_vo::wunderfizz_used_vo, ::shared_vo_wunderfizz );
    replacefunc( maps\mp\zm_tomb_vo::tank_left_behind_vo, ::shared_vo_tank_left_behind );
    replacefunc( maps\mp\zm_tomb_ee_side::tablet_cleanliness_chastise, ::shared_vo_tablet_chastise );
    replacefunc( maps\mp\zm_tomb_teleporter::play_teleporter_samantha_chamber_line, ::shared_vo_chamber_line );
}

// False only in a segment start before its release, while setup triggers would be heard.
shared_story_live()
{
    return !isdefined(level.segment) || is_true(level.shared_story_live);
}

// OVERRIDE: maps\mp\zm_tomb_vo::sam_promises_watch. Vanilla rolls 20% per zombie blood pickup for a promise
// conversation, which takes story_vo_playing and makes that blood's clue check fail. The roll only runs with the
// sam_promises cfg key on (default off), read on every pickup.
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

// The clue's state struct, created on first use.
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
    if(state == CLUE_LOCK_PARTIAL || state == CLUE_LOCK_FULL || state == CLUE_STUCK_DOWN) level.shared_story_stuck = true;
    if(state == CLUE_LOCK_FULL) level.shared_story_full = true; // sam_talking stays set too: she never speaks again
}

// A Quote Skip mode's clue: its box shows from the release on, unless two others are busy while it is not.
shared_story_pin(str_notify)
{
    level.shared_story_pin = str_notify;
}

// Waits until the segment's release flag exists, then until it is set.
shared_wait_story_release()
{
    release = level.segment.story_release;
    while(!isdefined(level.flag) || !isdefined(level.flag[release])) wait 0.05;
    flag_wait(release);
}

/*##############################################################################
                              Clue threads
##############################################################################*/
// OVERRIDE: maps\mp\zm_tomb_main_quest::biplane_clue, vanilla's loop, recording its rolled delay for the HUD. It sees a
// round change within 1 s, waits 5 to 15 s, then triggers the plane clue. Only round changes after the plane spawns
// count, so its first trigger comes a round after it appears. A segment start waits for its release, so the setup's
// round skip does not count as a round end.
shared_story_biplane_clue()
{
    self endon("death");
    level endon("biplane_down");

    if(isdefined(level.segment)) shared_wait_story_release();
    c = shared_story_clue_get("sam_clue_biplane");
    while(true)
    {
        cur_round = level.round_number;
        while(level.round_number == cur_round) wait 1.0;

        delay = randomfloatrange(5.0, 15.0);
        c.roll_delay = delay;
        c.roll_at = gettime() + int(delay * 1000);
        wait(delay);
        a_players = getplayers();
        foreach(e_player in a_players) level notify("sam_clue_biplane", e_player);
    }
}

// OVERRIDE: maps\mp\zm_tomb_main_quest::zone_capture_clue, vanilla's loop, recording its 1 s poll for the HUD (the 5 s
// wait after a trigger is not shown).
shared_story_zone_capture_clue( str_zone )
{
    level endon( "staff_piece_capture_complete" );

    c = shared_story_clue_get("sam_clue_zonecap");
    while ( true )
    {
        c.poll_at = undefined;
        wait 5.0;

        while ( !level.zones[str_zone].is_occupied )
        {
            c.poll_at = gettime() + 1000;
            wait 1.0;
        }

        a_players = getplayers();

        foreach ( e_player in a_players )
            level notify( "sam_clue_zonecap", e_player );
    }
}

// OVERRIDE: maps\mp\zm_tomb_vo::watch_one_shot_samantha_clue, plus the HUD state and level.shared_story_heard (segment
// starts: a clue whose step the route has done stays silent). Every wait and flag is in vanilla's order.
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
            shared_story_clue_set(c, CLUE_QUOTE); // from here its end event leaves story_vo_playing set: the partial lock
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
            shared_story_clue_set(c, CLUE_LINE); // from here it also leaves sam_talking and dontspeak set: the full lock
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
                              Who speaks and who waits
##############################################################################*/
// story_vo_playing only says that some story line has its turn, not whose voice it is. The copied lines record it:
// level.shared_vo_now is the voice of the line holding the flag, level.shared_vo_waits is true until its sound starts,
// and level.shared_vo_queue holds one entry per line still waiting for its turn.
// Vanilla has three kinds of voice:
//   - Story lines take story_vo_playing, one at a time, then set every player's dontspeak and wait until every running
//     quote is over (set_players_dontspeak).
//   - Samantha's other lines (finds, puzzles, encouragement, EE blood hints) only set dontspeak: the player's character is
//     blocked, the flag stays free. Richtofen's first Wunderfizz lines do the same. Maxis's drone, generator and robot
//     lines block nobody.
//   - Ordinary quotes (create_and_play_dialog) set isspeaking on their player. Every line above waits for them.
// A quote's isspeaking outlasts its sound by 0.25 s, or by 15 silent seconds when the sound ends within 5 s of the end of
// that player's last quote (do_player_or_npc_playvox). New quotes and Samantha wait out those 15 s too, and the HUD
// counts them down as SILENT.

shared_vo_queue(who)
{
    q = spawnstruct();
    q.who = who;
    level.shared_vo_queue[level.shared_vo_queue.size] = q;
    return q;
}

shared_vo_unqueue(q)
{
    arrayremovevalue(level.shared_vo_queue, q);
}

// Waits for and takes story_vo_playing as vanilla's story lines do, queued meanwhile.
shared_vo_take(who)
{
    q = shared_vo_queue(who);
    flag_waitopen("story_vo_playing");
    flag_set("story_vo_playing");
    shared_vo_unqueue(q);
    shared_vo_hold(who);
}

// The line has taken story_vo_playing, who speaks first, its sound not started yet.
shared_vo_hold(who)
{
    level.shared_vo_now = who;
    level.shared_vo_waits = true;
}

// who starts speaking now.
shared_vo_says(who)
{
    level.shared_vo_now = who;
    level.shared_vo_waits = false;
}

shared_vo_release()
{
    shared_vo_reset();
    flag_clear("story_vo_playing");
}

// level.shared_vo_quotes: the story line sets isspeaking itself. level.shared_vo_quoter: its speaker, if a real quote.
shared_vo_reset()
{
    level.shared_vo_now = undefined;
    level.shared_vo_waits = false;
    level.shared_vo_quotes = false;
    level.shared_vo_quoter = undefined;
}

// self = a player. Character name by characterindex.
shared_vo_name()
{
    if(!isdefined(self.characterindex)) return "PLAYER";
    switch(self.characterindex)
    {
        case 0: return "DEMPSEY";
        case 1: return "NIKOLAI";
        case 2: return "RICHTOFEN";
        case 3: return "TAKEO";
    }
    return "PLAYER";
}

// Speaker of the players' own story lines: the solo player's name, else CREW.
shared_vo_crew()
{
    players = getplayers();
    if(players.size == 1) return players[0] shared_vo_name();
    return "CREW";
}

/*##############################################################################
                              Story line overrides
##############################################################################*/
// samanthasay called from a story line that holds the flag. samanthasay reads and clears the mark before it can yield.
shared_vo_story_sam(vox_line, e_source, b_wait_for_nearby_speakers, intro_line)
{
    level.shared_vo_story_call = true;
    maps\mp\zm_tomb_vo::samanthasay(vox_line, e_source, b_wait_for_nearby_speakers, intro_line);
}

// OVERRIDE: maps\mp\zm_tomb_vo::samanthasay. A story call notes Samantha as the holder, any other call is queued.
shared_vo_samanthasay(vox_line, e_source, b_wait_for_nearby_speakers, intro_line)
{
    story = is_true(level.shared_vo_story_call);
    level.shared_vo_story_call = false;
    if(!isdefined(b_wait_for_nearby_speakers)) b_wait_for_nearby_speakers = 0;
    if(!isdefined(intro_line)) intro_line = 0;
    level endon("end_game");

    if(!intro_line && !flag("samantha_intro_done")) return false;
    else if(intro_line && flag("samantha_intro_done")) return false;

    q = undefined;
    if(story) shared_vo_hold("SAMANTHA");
    else q = shared_vo_queue("SAMANTHA");
    while(is_true(level.sam_talking))
    {
        if(isdefined(q)) q.seen = gettime();
        wait_network_frame();
    }
    level.sam_talking = 1;

    if(b_wait_for_nearby_speakers)
    {
        nearbyplayers = get_array_of_closest(e_source.origin, get_players(), undefined, undefined, 256);
        if(isdefined(nearbyplayers) && nearbyplayers.size > 0)
        {
            foreach(player in nearbyplayers)
            {
                while(isdefined(player) && is_true(player.isspeaking))
                {
                    if(isdefined(q)) q.seen = gettime();
                    wait 0.05;
                }
            }
        }
    }

    if(story) shared_vo_says("SAMANTHA");
    else shared_vo_unqueue(q);
    level thread shared_vo_samanthasay_play(e_source, vox_line, !story);
    level waittill("SamanthaSay_vo_finished");
    return true;
}

// Copy of samanthasayvoplay. level.shared_vo_sam_free: she speaks a line that is not a story line.
shared_vo_samanthasay_play(e_source, vox_line, free)
{
    level.shared_vo_sam_free = free;
    e_source playsoundwithnotify(vox_line, "sound_done" + vox_line);
    e_source waittill("sound_done" + vox_line);
    level.shared_vo_sam_free = false;
    level.sam_talking = 0;
    level notify("SamanthaSay_vo_finished");
}

// OVERRIDE: maps\mp\zm_tomb_vo::set_players_dontspeak. A line that blocks the players without holding the story flag is
// queued while it waits for their quotes, as Samantha or as level.shared_vo_mute_who if the caller set it.
shared_vo_set_players_dontspeak(bool)
{
    who = "SAMANTHA";
    if(isdefined(level.shared_vo_mute_who)) who = level.shared_vo_mute_who;
    level.shared_vo_mute_who = undefined;
    players = getplayers();

    if(bool)
    {
        foreach(player in players)
        {
            if(!isdefined(player)) continue;
            player.dontspeak = 1;
            player setclientfieldtoplayer("isspeaking", 1);
        }

        q = undefined;
        // Before her intro Samantha's lines return unplayed. A line that holds the flag shows as STORY VO instead.
        if((!flag("story_vo_playing") || is_true(level.shared_story_stuck)) && (who != "SAMANTHA" || flag("samantha_intro_done")))
            q = shared_vo_queue(who);
        foreach(player in players)
        {
            while(isdefined(player) && is_true(player.isspeaking))
            {
                if(isdefined(q)) q.seen = gettime();
                wait 0.1;
            }
        }
        if(isdefined(q)) shared_vo_unqueue(q);
    }
    else
    {
        foreach(player in players)
        {
            if(!isdefined(player)) continue;
            player.dontspeak = 0;
            player setclientfieldtoplayer("isspeaking", 0);
        }
    }
}

// OVERRIDE: maps\mp\zm_tomb_vo::start_samantha_intro_vo. Segment starts skip the intro: their release sets
// samantha_intro_done.
shared_vo_samantha_intro()
{
    if(isdefined(level.segment)) return;
    while(true)
    {
        level waittill("start_of_round");
        if(level.round_number == 5) shared_vo_samantha_intro_1();
        else if(level.round_number == 6) maps\mp\zm_tomb_vo::samantha_intro_2(); // co-op with Richtofen only
        else if(level.round_number == 7)
        {
            shared_vo_samantha_intro_3();
            flag_set("samantha_intro_done");
            break;
        }
    }
}

// Copy of samantha_intro_1 (round 5).
shared_vo_samantha_intro_1()
{
    players = getplayers();
    if(!isdefined(players[0])) return;
    shared_vo_take("SAMANTHA");
    maps\mp\zm_tomb_vo::set_players_dontspeak(1);
    shared_vo_story_sam("vox_sam_sam_help_5_0", players[0], 1, 1);
    players = getplayers();
    foreach(player in players)
    {
        if(player.character_name == "Richtofen") continue;
        shared_vo_says(player shared_vo_name());
        player maps\mp\zm_tomb_vo::play_category_on_player_character_if_present("hear_samantha_1", player.character_name);
        wait 1;
        if(isdefined(maps\mp\zm_tomb_vo::get_player_character_if_present("Richtofen"))) shared_vo_says("RICHTOFEN");
        maps\mp\zm_tomb_vo::play_line_on_player_character_if_present("vox_plr_2_hear_samantha_1_0", "Richtofen");
        break;
    }
    maps\mp\zm_tomb_vo::set_players_dontspeak(0);
    shared_vo_release();
}

// Copy of samantha_intro_3 (round 7).
shared_vo_samantha_intro_3()
{
    players = getplayers();
    if(!isdefined(players[0])) return;
    shared_vo_take("SAMANTHA");
    maps\mp\zm_tomb_vo::set_players_dontspeak(1);
    shared_vo_story_sam("vox_sam_hear_samantha_3_0", players[0], 1, 1);
    players = getplayers();
    player = players[randomintrange(0, players.size)];
    if(isdefined(player))
    {
        shared_vo_says(player shared_vo_name());
        player maps\mp\zm_tomb_vo::play_category_on_player_character_if_present("hear_samantha_3", player.character_name);
    }
    maps\mp\zm_tomb_vo::set_players_dontspeak(0);
    shared_vo_release();
}

// OVERRIDE: maps\mp\zm_tomb_teleporter::play_teleporter_samantha_chamber_line
shared_vo_chamber_line(e_player)
{
    if(level.sam_chamber_line_played) return;
    level.sam_chamber_line_played = 1;
    shared_vo_take("SAMANTHA");
    maps\mp\zm_tomb_vo::set_players_dontspeak(1);
    shared_vo_story_sam("vox_sam_enter_chamber_1_0", e_player, 1);
    shared_vo_story_sam("vox_sam_enter_chamber_2_0", e_player);
    maps\mp\zm_tomb_vo::set_players_dontspeak(0);
    shared_vo_release();
}

// OVERRIDE: maps\mp\zm_tomb_vo::all_staffs_crafted_vo (self = the crafter): Samantha and the player in turn
shared_vo_all_staffs_crafted()
{
    q = shared_vo_queue("SAMANTHA");
    while(flag("story_vo_playing")) wait_network_frame();
    shared_vo_unqueue(q);
    a_convo = maps\mp\zm_tomb_vo::build_all_staffs_crafted_vo();
    flag_set("story_vo_playing");
    shared_vo_hold("SAMANTHA");
    maps\mp\zm_tomb_vo::set_players_dontspeak(1);

    for(i = 0; i < a_convo.size; i++)
    {
        index = "line_" + (i + 1);
        if(isdefined(a_convo[index]["Sam"]))
        {
            shared_vo_story_sam(a_convo[index]["Sam"], self);
            continue;
        }
        shared_vo_says(self shared_vo_name());
        line = a_convo[index][self.character_name];
        self playsoundwithnotify(line, "sound_done" + line);
        self waittill("sound_done" + line);
    }

    maps\mp\zm_tomb_vo::set_players_dontspeak(0);
    shared_vo_release();
}

// OVERRIDE: maps\mp\zm_tomb_vo::samantha_encourage_think. Takes no story flag, but waits for it and the player's quote.
shared_vo_encourage_think()
{
    original_list = array("vox_sam_generic_encourage_0", "vox_sam_generic_encourage_1", "vox_sam_generic_encourage_2", "vox_sam_generic_encourage_3", "vox_sam_generic_encourage_4", "vox_sam_generic_encourage_5");
    available_list = [];
    n_min_time = 60000 * 5;
    n_max_time = 60000 * 10;
    next_encouragement = 0;
    level thread maps\mp\zm_tomb_vo::samantha_encourage_watch_good_lines();

    while(true)
    {
        if(available_list.size == 0) available_list = arraycopy(original_list);
        e_player = undefined;
        say_something = 0;
        level waittill("quest_progressed", e_player, say_something);
        maps\mp\zm_tomb_vo::samantha_discourage_reset();
        if(gettime() < next_encouragement) continue;
        if(!is_true(say_something)) continue;
        if(!isdefined(e_player)) continue;
        if(!is_player_valid(e_player)) continue;
        if(is_true(level.sam_talking)) continue;

        q = undefined;
        if(flag("samantha_intro_done")) q = shared_vo_queue("SAMANTHA"); // before it the line returns unplayed
        while(flag("story_vo_playing") || is_true(e_player.isspeaking)) wait_network_frame();
        if(isdefined(q)) shared_vo_unqueue(q);

        line = random(available_list);
        arrayremovevalue(available_list, line);
        maps\mp\zm_tomb_vo::set_players_dontspeak(1);
        if(maps\mp\zm_tomb_vo::samanthasay(line, e_player, 1))
        {
            maps\mp\zm_tomb_vo::set_players_dontspeak(0);
            e_player maps\mp\zombies\_zm_audio::create_and_play_dialog("puzzle", "encourage_respond");
            next_encouragement = gettime() + randomintrange(n_min_time, n_max_time);
        }
        maps\mp\zm_tomb_vo::set_players_dontspeak(0);
    }
}

// OVERRIDE: maps\mp\zm_tomb_vo::play_sam_promises_conversation (self = the player in zombie blood). It ends with the
// blood, then the caller clears the flags.
shared_vo_promises_conversation(a_promises)
{
    for(i = 0; i < a_promises.size; i++)
    {
        self endon("zombie_blood_over");
        self endon("disconnect");

        if(issubstr(a_promises[i], "sam_sam") || issubstr(a_promises[i], "samantha"))
        {
            // Vanilla's test also matches the player's hear_samantha and sam_ lines, the speaker name tells them apart
            if(issubstr(a_promises[i], "vox_sam_")) shared_vo_says("SAMANTHA");
            else shared_vo_says(self shared_vo_name());
            self thread maps\mp\zm_tomb_vo::sam_promises_conversation_ended_early(a_promises[i]);
            self playsoundtoplayer(a_promises[i], self);
            n_duration = soundgetplaybacktime(a_promises[i]);
            wait(n_duration / 1000);
            self notify("promises_VO_end_early");
        }
        else
        {
            shared_vo_says(self shared_vo_name());
            self playsoundwithnotify(a_promises[i], "player_done");
            self waittill("player_done");
        }
        wait 0.3;
    }
}

// OVERRIDE: maps\mp\zm_tomb_vo::wunderfizz_used_vo. Richtofen's three lines at his first Wunderfizz block everyone
// without the story flag and without isspeaking.
shared_vo_wunderfizz()
{
    self endon("death");
    self endon("disconnect");
    if(is_true(self.has_used_perk_random)) return;
    if(isdefined(self.character_name) && self.character_name != "Richtofen") return;
    if(flag("story_vo_playing")) return;
    if(is_true(self.dontspeak)) return;

    level.shared_vo_mute_who = "RICHTOFEN";
    maps\mp\zm_tomb_vo::set_players_dontspeak(1);
    self.has_used_perk_random = 1;
    self.shared_vo_fizz = true;
    for(i = 1; i < 4; i++)
    {
        vox_line = "vox_plr_2_discover_wonder_" + i + "_0";
        self playsoundwithnotify(vox_line, "sound_done" + vox_line);
        self waittill("sound_done" + vox_line);
        wait 0.1;
    }
    self.shared_vo_fizz = false;
    maps\mp\zm_tomb_vo::set_players_dontspeak(0);
}

// OVERRIDE: maps\mp\zm_tomb_vo::tank_left_behind_vo (co-op). Both lines set isspeaking by hand, they are not quotes.
shared_vo_tank_left_behind(e_victim, e_rider)
{
    if(!isdefined(e_victim) || !isdefined(e_rider)) return;
    if(flag("story_vo_playing")) return;
    flag_set("story_vo_playing");
    shared_vo_hold(e_victim shared_vo_name());
    maps\mp\zm_tomb_vo::set_players_dontspeak(1);
    shared_vo_says(e_victim shared_vo_name());
    level.shared_vo_quotes = true;
    e_victim.isspeaking = 1;
    e_rider.isspeaking = 1;
    str_plea_line = e_victim maps\mp\zm_tomb_vo::get_left_behind_plea();
    e_victim playsoundwithnotify(str_plea_line, "sound_done" + str_plea_line);
    e_victim waittill("sound_done" + str_plea_line);
    shared_vo_says(e_rider shared_vo_name());
    str_rider_line = e_rider maps\mp\zm_tomb_vo::get_left_behind_response(e_victim);
    e_victim playsoundwithnotify(str_rider_line, "sound_done" + str_rider_line);
    e_victim waittill("sound_done" + str_rider_line);
    e_victim.isspeaking = 0;
    e_rider.isspeaking = 0;
    maps\mp\zm_tomb_vo::set_players_dontspeak(0);
    shared_vo_release();
}

// OVERRIDE: maps\mp\zm_tomb_ee_side::tablet_cleanliness_chastise. Samantha, heard by that player only.
shared_vo_tablet_chastise(e_player, b_cleaned)
{
    if(!isdefined(b_cleaned)) b_cleaned = 0;
    if(!isdefined(e_player) || is_true(level.sam_talking) || flag("story_vo_playing")) return;
    flag_set("story_vo_playing");
    shared_vo_hold("SAMANTHA");
    e_player maps\mp\zm_tomb_vo::set_player_dontspeak(1);
    level.sam_talking = 1;
    shared_vo_says("SAMANTHA");
    str_line = "vox_sam_generic_chastise_7";
    if(b_cleaned) str_line = "vox_sam_generic_chastise_8";
    if(isdefined(e_player)) e_player playsoundtoplayer(str_line, e_player);
    n_duration = soundgetplaybacktime(str_line);
    wait(n_duration / 1000);
    level.sam_talking = 0;
    shared_vo_release();
    if(isdefined(e_player)) e_player maps\mp\zm_tomb_vo::set_player_dontspeak(0);
}

/*##############################################################################
                              Quote tracking
##############################################################################*/
// Records when this player's quote sound ends (vanilla notifies "speaking" as one starts).
shared_vo_quote_watch()
{
    self endon("disconnect");
    while(true)
    {
        self waittill("speaking");
        length = soundgetplaybacktime("vox_plr_" + self.characterindex + "_" + self.speakingline);
        if(!isdefined(length)) length = 0;
        else if(length < 0) length = 1000;
        self.shared_quote_sound_end = gettime() + length;
    }
}

// Milliseconds until this player's quote releases isspeaking (sound plus hold). Undefined if its start was not seen.
// Below -1000 it is truly stuck: the thread that clears isspeaking is gone.
shared_vo_quote_left()
{
    if(!isdefined(self.shared_quote_sound_end)) return undefined;
    sound_end = self.shared_quote_sound_end;
    hold = 250;
    if(isdefined(self.last_vo_played_time) && sound_end < self.last_vo_played_time + 5000) hold = 15000;
    if(gettime() > sound_end + 1000) hold = 15000; // still held, so it is the long one
    return sound_end + hold - gettime();
}

// "DEMPSEY", "DEMPSEY (SILENT 12.3)" while the 15 s hold runs after the sound, or "DEMPSEY (STUCK)".
shared_vo_quote_name()
{
    name = self shared_vo_name();
    left = self shared_vo_quote_left();
    if(!isdefined(left) || gettime() < self.shared_quote_sound_end) return name;
    if(left < -1000) return name + " (STUCK)";
    if(gettime() > self.shared_quote_sound_end + 1000 || left > 1000) return name + " (SILENT " + shared_story_tenths(left) + ")";
    return name;
}

// The player whose ordinary quote runs: self first, else anyone (story lines wait for all of them).
shared_vo_quote_player()
{
    if(is_true(level.shared_vo_quotes)) return undefined; // the story line itself is a quote
    if(is_true(self.isspeaking)) return self;
    foreach(player in getplayers())
    {
        if(isdefined(player) && is_true(player.isspeaking)) return player;
    }
    return undefined;
}

/*##############################################################################
                              Story VO panel text
##############################################################################*/
// STORY VO: who speaks the story line that holds the flag, (QUOTE WAIT) while it waits for a player's quote, (WAITING)
// while it waits for another line of Samantha's, STUCK once a clue's end event left the flag set. Green only for a clue
// that can be interrupted now, matching INTERRUPTIBLE: YES.
shared_vo_story_text()
{
    if(!flag("story_vo_playing")) return "^7NO";
    if(is_true(level.shared_story_stuck)) return "^1STUCK";
    holder = shared_story_holder();
    if(isdefined(holder))
    {
        if(holder.state == CLUE_LINE) return "^2SAMANTHA";
        return "^2SAMANTHA (QUOTE WAIT)";
    }
    if(isdefined(level.shared_vo_quoter) && is_true(level.shared_vo_quoter.isspeaking)) return "^3" + level.shared_vo_quoter shared_vo_quote_name();
    who = level.shared_vo_now;
    waits = is_true(level.shared_vo_waits);
    if(!isdefined(who))
    {
        // Lines not copied here: the players' own narration in rounds 1 and 2 and the co-op conversations
        who = shared_vo_crew();
        waits = isdefined(self shared_vo_quote_player());
    }
    if(!waits) return "^3" + who;
    if(!shared_vo_sam_side_line() && isdefined(self shared_vo_quote_player())) return "^5" + who + " (QUOTE WAIT)";
    return "^5" + who + " (WAITING)";
}

// QUOTE: the voice outside the story line. Yellow: a player's quote, which story lines and clues wait for. Red: a line
// that blocks this player's character. White: a voice that does not block this player. BLOCKED: dontspeak with nothing else
// to name (a story line plays, or a full lock), so a new quote is dropped (create_and_play_dialog returns) and the
// client skips effort sounds. Nothing already playing is cut off.
shared_vo_quote_text()
{
    speaker = self shared_vo_quote_player();
    if(isdefined(speaker)) return "^3" + speaker shared_vo_quote_name();
    foreach(player in getplayers())
    {
        if(isdefined(player) && is_true(player.shared_vo_fizz) && is_true(self.dontspeak)) return "^1RICHTOFEN";
    }
    if(shared_vo_sam_side_line())
    {
        if(is_true(self.dontspeak)) return "^1SAMANTHA";
        return "^7SAMANTHA";
    }
    if(is_true(self.dontspeak)) return "^1BLOCKED";
    if(is_true(level.maxis_talking)) return "^7MAXIS";
    return "^7NO";
}

// Samantha speaks a line that is not the story line holding the flag: one through samanthasay, or an EE blood hint,
// which sets sam_talking itself.
shared_vo_sam_side_line()
{
    if(!is_true(level.sam_talking) || is_true(level.shared_story_full)) return false;
    if(is_true(level.shared_vo_sam_free)) return true;
    holder = shared_story_holder();
    if(isdefined(holder) && holder.state == CLUE_LINE) return false;
    if(shared_vo_promise_playing()) return false; // it holds sam_talking from its wait to its end, replies included
    if(!flag("story_vo_playing") || is_true(level.shared_story_stuck)) return true;
    return !isdefined(level.shared_vo_now) || level.shared_vo_now != "SAMANTHA" || is_true(level.shared_vo_waits);
}

// A promise conversation holds sam_talking while it waits for the player's quote, and takes the story flag after it.
shared_vo_promise_waits()
{
    return !flag("story_vo_playing") && is_true(level.sam_talking) && shared_vo_promise_playing();
}

shared_vo_promise_playing()
{
    foreach(player in getplayers())
    {
        if(isdefined(player) && is_true(player.vo_promises_playing)) return true;
    }
    return false;
}

// QUEUED: whose lines wait for their turn, at most two distinct names.
shared_vo_queue_text()
{
    names = [];
    foreach(q in level.shared_vo_queue)
    {
        if(isdefined(q.seen) && gettime() - q.seen > 1000) continue; // its thread was ended while it waited
        names[names.size] = q.who;
    }
    foreach(c in level.shared_story_clues)
    {
        if(c.state == CLUE_VO_WAIT) names[names.size] = "SAMANTHA";
    }
    if(shared_vo_promise_waits()) names[names.size] = "SAMANTHA";
    if(!names.size) return "^7NO";
    text = "^5" + names[0];
    foreach(name in names)
    {
        if(name != names[0]) return text + ", " + name;
    }
    return text;
}

/*##############################################################################
                              HUD monitor
##############################################################################*/
// Threaded once from the map's run hook. Builds, updates or removes the panels for every player each frame, so the
// HUD setting applies at once and each co-op player gets their own.
shared_story_hud_monitor()
{
    level endon("end_game");
    while(true)
    {
        if(!isdefined(level.flag) || !isdefined(level.flag["samantha_intro_done"]))
        {
            wait 0.05;
            continue;
        }
        if(!flag("story_vo_playing"))
        {
            level.shared_story_stuck = false;
            level.shared_story_full = false;
            shared_vo_reset();
        }
        show = shared_story_hud_wanted();
        boxes = [];
        if(show) boxes = shared_story_boxes();
        foreach(player in get_players())
        {
            if(!isdefined(player)) continue;
            if(!is_true(player.shared_quote_watched))
            {
                player.shared_quote_watched = true;
                player thread shared_vo_quote_watch();
            }
            if(show) player shared_story_hud_update(boxes);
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

// The clues to show, lowest box first, at most STORY_HUD_BOXES.
shared_story_boxes()
{
    shown = [];
    if(!shared_story_clues_open()) return shown;
    if(isdefined(level.shared_story_pin)) shared_story_clue_get(level.shared_story_pin);
    for(i = 0; i < STORY_HUD_BOXES; i++)
    {
        best = undefined;
        best_rank = 0;
        best_due = 0;
        foreach(c in level.shared_story_clues)
        {
            if(shown.size && shown[0].notify_name == c.notify_name) continue;
            rank = shared_story_rank(c);
            if(!rank) continue;
            due = shared_story_sort_key(c);
            if(isdefined(best) && (rank > best_rank || (rank == best_rank && due >= best_due))) continue;
            best = c;
            best_rank = rank;
            best_due = due;
        }
        if(!isdefined(best)) break;
        shown[shown.size] = best;
    }

    // A clue keeps its box while both show: a failed check must not swap them
    last = level.shared_story_shown;
    level.shared_story_shown = shown;
    if(shown.size < 2 || !isdefined(last) || !last.size) return shown;
    swap = last[0].notify_name == shown[1].notify_name;
    if(!swap && last.size > 1 && last[0].notify_name != shown[0].notify_name) swap = last[1].notify_name == shown[0].notify_name;
    if(swap) level.shared_story_shown = array(shown[1], shown[0]);
    return level.shared_story_shown;
}

// A clue can play from samantha_intro_done on. In a full game its check can start during her round 7 intro.
shared_story_clues_open()
{
    if(flag("samantha_intro_done")) return true;
    return !isdefined(level.segment) && level.round_number >= 7;
}

// Box priority: 1 holds story VO (the one to interrupt), 2 busy or counting down to its trigger, 3 pinned by the mode,
// 4 went quiet a few seconds ago, 0 not shown.
shared_story_rank(c)
{
    if(c.state == CLUE_QUOTE || c.state == CLUE_LINE) return 1;
    if(shared_story_busy(c.state) || shared_story_armed(c)) return 2;
    if(isdefined(level.shared_story_pin) && level.shared_story_pin == c.notify_name) return 3;
    if(c.state == CLUE_IDLE || c.state == CLUE_HEARD) return 0;
    if(c.state == CLUE_ENDED && !is_true(c.source_seen)) return 0; // never triggered, nothing to tell
    hold = STORY_HUD_HOLD_MS;
    if(c.state == CLUE_LOCK_PARTIAL || c.state == CLUE_LOCK_FULL || c.state == CLUE_STUCK_DOWN) hold = STORY_HUD_LOCK_HOLD_MS;
    if(gettime() - c.state_time < hold) return 4;
    return 0;
}

// Order within a rank, lowest first: the next check first, the latest result first.
shared_story_sort_key(c)
{
    if(shared_story_armed(c)) return c.roll_at + 10000;
    if(shared_story_busy(c.state)) return c.check_at;
    return 0 - c.state_time;
}

// The plane clue between its delay roll at a round end and its trigger.
shared_story_armed(c)
{
    if(!isdefined(c.roll_at) || gettime() >= c.roll_at + 100 || is_true(c.ended)) return false; // 100 ms: until its trigger is seen
    if(isdefined(level.shared_story_heard) && isdefined(level.shared_story_heard[c.notify_name])) return false;
    return !shared_story_busy(c.state) && c.state != CLUE_PLAYED && c.state != CLUE_HEARD;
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

/*##############################################################################
                              HUD elements
##############################################################################*/
shared_story_hud_destroy()
{
    if(!isdefined(self.story_hud)) return;
    foreach(elem in self.story_hud) elem destroy();
    self.story_hud = undefined;
    for(i = 0; i < STORY_HUD_BOXES; i++) self shared_story_box_destroy(i);
}

// The Story VO panel, four HUD elements: background, INTERRUPTIBLE, YES or NO, one text for the three detail lines. A clue
// box above it is four more, made only while it shows (the menu shares the HUD element limit).
shared_story_hud_build()
{
    hud = [];
    hud["vo_bg"] = self shared_story_hud_bg(STORY_HUD_VO_TOP + STORY_HUD_VO_HEIGHT / 2, STORY_HUD_VO_HEIGHT);
    hud["vo_head"] = self shared_story_hud_text(STORY_HUD_VO_TOP + 18, 1.4);
    hud["vo_head"] setText("INTERRUPTIBLE");
    hud["vo_head"].color = (0.85, 0.85, 0.85);
    hud["vo_state"] = self shared_story_hud_text(STORY_HUD_VO_TOP + 44, 2.6);
    // Top aligned, three lines of about 14.4 px each (12 px a line at scale 1)
    hud["vo_detail"] = self shared_story_hud_text(STORY_HUD_VO_TOP + 62, 1.2);
    hud["vo_detail"].aligny = "top";
    self.story_hud = hud;
    self.story_boxes = [];
}

// Clue box i (0 right above the Story VO panel): background, title with the clue's state, two lines of information.
shared_story_box_build(i)
{
    y = STORY_HUD_CLUE_Y - i * STORY_HUD_BOX_STEP;
    box = [];
    box["bg"] = self shared_story_hud_bg(y, 80);
    box["head"] = self shared_story_hud_text(y - 25, 1.2);
    box["a"] = self shared_story_hud_text(y - 1, 1.2);
    box["b"] = self shared_story_hud_text(y + 23, 1.2);
    self.story_boxes[i] = box;
}

shared_story_box_destroy(i)
{
    if(!isdefined(self.story_boxes) || !isdefined(self.story_boxes[i])) return;
    foreach(elem in self.story_boxes[i]) elem destroy();
    self.story_boxes[i] = undefined;
}

shared_story_hud_bg(y, height)
{
    bg = newclienthudelem(self);
    bg.horzalign = "left";
    bg.vertalign = "middle";
    bg.alignx = "left";
    bg.aligny = "middle";
    bg.x = STORY_HUD_X; // clear of the split timer rows on the left (LIGHTNING plus a time is the widest)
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

shared_story_hud_update(boxes)
{
    if(!isdefined(self.story_hud)) self shared_story_hud_build();
    hud = self.story_hud;

    // Story VO panel: YES while a clue holds story VO, so its end event now locks it (the clue box shows which)
    if(isdefined(shared_story_holder())) shared_story_hud_set(hud["vo_state"], "YES", (0.3, 1, 0.35));
    else shared_story_hud_set(hud["vo_state"], "NO", (1, 0.3, 0.3));
    // ^7 each line: a colour carries over the newline
    detail = "^7STORY VO: " + self shared_vo_story_text();
    detail += "\n^7QUEUED: " + shared_vo_queue_text();
    detail += "\n^7QUOTE: " + self shared_vo_quote_text();
    shared_story_hud_set(hud["vo_detail"], detail, (1, 1, 1));

    for(i = 0; i < STORY_HUD_BOXES; i++)
    {
        if(i >= boxes.size)
        {
            self shared_story_box_destroy(i);
            continue;
        }
        if(!isdefined(self.story_boxes[i])) self shared_story_box_build(i);
        c = boxes[i];
        box = self.story_boxes[i];
        shared_story_hud_set(box["head"], shared_story_clue_name(c.notify_name) + ": " + shared_story_state_text(c), shared_story_state_color(c));
        lines = self shared_story_clue_info(c);
        shared_story_hud_set(box["a"], lines[0], lines[1]);
        shared_story_hud_set(box["b"], lines[2], lines[3]);
    }
}

/*##############################################################################
                              Clue panel text
##############################################################################*/
// Box title for a clue's trigger notify.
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
    if(shared_story_armed(c)) return "TRIGGER " + shared_story_tenths(c.roll_at - t);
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
        case CLUE_VO_WAIT: return "STORY VO WAIT";
        case CLUE_QUOTE:
            // The quote she waits for, with its hold: how long the partial lock can still be had
            if(isdefined(c.player) && is_true(c.player.isspeaking))
            {
                left = c.player shared_vo_quote_left();
                if(isdefined(left) && left > 0) return "QUOTE WAIT " + shared_story_tenths(left);
            }
            return "QUOTE WAIT";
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

// Blue: a countdown. Green: the end event locks story VO now, or it did. Red: it can't be interrupted, because the clue
// waits for another voice (its end event would only end it) or because it failed.
shared_story_state_color(c)
{
    if(shared_story_armed(c)) return (0.45, 0.75, 1);
    switch(c.state)
    {
        case CLUE_CHECK:
            return (0.45, 0.75, 1);
        case CLUE_SAM_WAIT:
        case CLUE_VO_WAIT:
        case CLUE_FAIL_PROMISE:
        case CLUE_FAIL_COOLDOWN:
        case CLUE_FAIL_BLOOD:
        case CLUE_FAIL_INTRO:
        case CLUE_STUCK_DOWN:
            return (1, 0.3, 0.3);
        case CLUE_QUOTE:
        case CLUE_LINE:
        case CLUE_LOCK_PARTIAL:
        case CLUE_LOCK_FULL:
            return (0.3, 1, 0.35);
    }
    return (0.85, 0.85, 0.85);
}

// Two lines about the clue (text, color, text, color), for the player looking at them: how far its end event is and what
// its trigger needs. Once it has triggered, the trigger line gives way to the zombie blood the check asks for.
shared_story_clue_info(c)
{
    lines = self shared_story_trigger_info(c);
    if(c.state != CLUE_CHECK && c.state != CLUE_SAM_WAIT) return lines;
    who = self;
    if(isdefined(c.source) && isplayer(c.source)) who = c.source; // only the player who triggered it is checked
    blood = who shared_story_blood_text();
    if(c.notify_name == "sam_clue_zonecap") return array(blood[0], blood[1], lines[2], lines[3]);
    return array(lines[0], lines[1], blood[0], blood[1]);
}

shared_story_trigger_info(c)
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

// Sent 5 to 16 s after a round ends with the plane up (the delay it rolls, and up to 1 s until it notices). The title counts
// down to it. Its end is the plane shot down.
shared_story_info_plane(c)
{
    if(is_true(c.ended)) return array("PLANE DOWN", (0.85, 0.85, 0.85), "", (1, 1, 1));
    if(!isdefined(c.roll_delay)) return array("AFTER ROUND END", (0.85, 0.85, 0.85), "5 TO 16 S", (0.85, 0.85, 0.85));
    a = "DELAY " + shared_story_tenths_text(int(c.roll_delay * 10)) + " S";
    b = "THEN 10 S TO THE CHECK";
    if(!shared_story_armed(c)) b = "TRIGGERED";
    return array(a, (0.85, 0.85, 0.85), b, (0.85, 0.85, 0.85));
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
        else if(isdefined(c.poll_at))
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
    if(isdefined(self.in_giant_robot_head)) return array(a, (0.85, 0.85, 0.85), "IN A ROBOT HEAD", (1, 0.3, 0.3));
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

// Staff pieces picked up for craftable, at most 3.
shared_story_parts(craftable)
{
    if(!isdefined(level.num_staffpieces_picked_up) || !isdefined(level.num_staffpieces_picked_up[craftable])) return 0;
    return int(min(level.num_staffpieces_picked_up[craftable], 3));
}

// The player's zombie blood: seconds left, or none (text, color).
shared_story_blood_text()
{
    if(!is_true(self.zombie_vars["zombie_powerup_zombie_blood_on"])) return array("NO BLOOD", (1, 0.3, 0.3));
    tenths = int(max(0, self.zombie_vars["zombie_powerup_zombie_blood_time"]) * 10);
    return array("BLOOD " + shared_story_tenths_text(tenths), (0.3, 1, 0.35));
}

// Seconds with one decimal ("9.0", not "9"), negative reads as 0.
shared_story_tenths(ms)
{
    return shared_story_tenths_text(int(max(0, ms) / 100));
}

// A count of tenths as seconds with one decimal: 95 reads "9.5".
shared_story_tenths_text(tenths)
{
    return int(tenths / 10) + "." + (tenths % 10);
}

// "m:ss", negative reads as 0.
shared_story_minutes(ms)
{
    s = int(max(0, ms) / 1000);
    sec = s % 60;
    if(sec < 10) return int(s / 60) + ":0" + sec;
    return int(s / 60) + ":" + sec;
}
