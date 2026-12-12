// Cheats menus Give Weapon and Give Perk, for every map and mode.

#include maps\mp\_utility;
#include common_scripts\utility;
#include maps\mp\zombies\_zm_utility;

#include scripts\zm\utility_core\menu_base;
#include scripts\zm\utility_core\victis;

// Give Weapon is one list of the map's weapons, read from what vanilla registered. A gun has a row for itself, one for
// its first Pack-a-Punch and one for each attachment a further Pack-a-Punch can put on it.
// Optional fields of the map descriptor (practice_map):
//   extra_weapons        more melee rows in the format of giveitems_weapon_types, not checked against the map
//   give_weapon(weapon)  returns true when the map gave the weapon itself

#define GIVE_LAST_GUN_TYPE  7   // Types 0 to this are guns, the only ones with Pack-a-Punch rows.
#define GIVE_MELEE_TYPE     9   // Type that extra_weapons rows join.

/*##############################################################################
                              Weapon list
##############################################################################*/
// Each type as "weapon=Name" or "weapon=Name=tag", in list order. Names are at most 15 characters, where the tag
// column starts (MENU_TAG_X).
giveitems_weapon_types()
{
    types = [];
    // Wonder weapons
    types[0] = "ray_gun_zm=Ray Gun,raygun_mark2_zm=Ray Gun Mark II,staff_water_zm=Ice Staff,staff_water_upgraded_zm=Ice Staff=upgraded,staff_air_zm=Wind Staff,staff_air_upgraded_zm=Wind Staff=upgraded,staff_fire_zm=Fire Staff,staff_fire_upgraded_zm=Fire Staff=upgraded,staff_lightning_zm=Lightning Staff,staff_lightning_upgraded_zm=Lightning Staff=upgraded,blundergat_zm=Blundergat,blundersplat_zm=Acid Gat,slowgun_zm=Paralyzer,slipgun_zm=Sliquifier,slipgun_upgraded_zm=Sliquifier=upgraded,jetgun_zm=Jet Gun";
    // Pistols
    types[1] = "m1911_zm=M1911,c96_zm=Mauser,beretta93r_zm=B23R,beretta93r_extclip_zm=B23R Ext Clip,fiveseven_zm=Five-seven,fivesevendw_zm=Five-seven DW,judge_zm=Executioner,kard_zm=KAP-40,python_zm=Python,rnma_zm=Remington";
    // Submachine guns
    types[2] = "ak74u_zm=AK74u,ak74u_extclip_zm=AK74u Ext Clip,qcw05_zm=Chicom,mp5k_zm=MP5,mp40_zm=MP40,mp40_stalker_zm=MP40 Adj Stock,pdw57_zm=PDW-57,evoskorpion_zm=Skorpion EVO,thompson_zm=M1927,uzi_zm=Uzi";
    // Shotguns
    types[3] = "870mcs_zm=Remington 870,srm1216_zm=M1216,saiga12_zm=S12,ksg_zm=KSG,rottweil72_zm=Olympia";
    // Rifles
    types[4] = "ak47_zm=AK47,an94_zm=AN-94,fnfal_zm=FAL,galil_zm=Galil,m14_zm=M14,m16_zm=M16,xm8_zm=M8A1,tar21_zm=MTAR,scar_zm=SCAR-H,saritch_zm=SMR,mp44_zm=STG-44,type95_zm=Type 25";
    // Snipers
    types[5] = "ballista_zm=Ballista,barretm82_zm=Barrett M82A1,dsr50_zm=DSR 50,svu_zm=SVU";
    // Machine guns
    types[6] = "minigun_alcatraz_zm=Death Machine,hamr_zm=HAMR,lsat_zm=LSAT,mg08_zm=MG08/15,rpd_zm=RPD";
    // Launchers. The Ballistic Knife follows the melee weapon held, as in vanilla.
    types[7] = "m32_zm=War Machine,usrpg_zm=RPG,knife_ballistic_zm=Ballistic Knife";
    // Grenades and mines
    types[8] = "frag_grenade_zm=Frag Grenades,sticky_grenade_zm=Semtex,claymore_zm=Claymores,cymbal_monkey_zm=Monkey Bombs,emp_grenade_zm=EMP Grenades,beacon_zm=G-Strike,time_bomb_zm=Time Bomb,bouncing_tomahawk_zm=Tomahawk,upgraded_tomahawk_zm=Tomahawk=upgraded";
    // Melee, with the map's own
    types[GIVE_MELEE_TYPE] = "bowie_knife_zm=Bowie Knife,tazer_knuckles_zm=Galvaknuckles,spoon_zm_alcatraz=Spoon,spork_zm_alcatraz=Golden Spork";
    // Equipment
    types[10] = "riotshield_zm=Zombie Shield,alcatraz_shield_zm=Zombie Shield,tomb_shield_zm=Zombie Shield,equip_turbine_zm=Turbine,equip_turret_zm=Turret,equip_electrictrap_zm=Electric Trap,equip_springpad_zm=Trample Steam,equip_subwoofer_zm=Resonator,equip_headchopper_zm=Head Chopper";
    return types;
}

// The map's rows as parallel arrays (weapons, names, tags, types), built once per map.
giveitems_weapon_list()
{
    if(isdefined(level.giveitems_list)) return level.giveitems_list;

    list = spawnstruct();
    list.weapons = [];
    list.names = [];
    list.tags = [];
    list.types = [];
    types = giveitems_weapon_types();
    for(type = 0; type < types.size; type++)
    {
        foreach(entry in strtok(types[type], ","))
        {
            parts = strtok(entry, "=");
            if(giveitems_on_map(parts[0])) giveitems_add_weapon(list, parts, type);
        }
        if(type != GIVE_MELEE_TYPE || !isdefined(level.practice_map.extra_weapons)) continue;
        foreach(entry in strtok(level.practice_map.extra_weapons, ","))
            giveitems_add_weapon(list, strtok(entry, "="), type);
    }
    level.giveitems_list = list;
    return list;
}

giveitems_on_map(weapon)
{
    if(isdefined(level.zombie_weapons[weapon])) return true;
    if(isdefined(level.zombie_equipment) && isdefined(level.zombie_equipment[weapon])) return true;

    // Loaded but not in zombie_weapons: Mob's spoon and spork, and Die Rise's upgraded Sliquifier, which no machine gives.
    if((is_melee_weapon(weapon) || weapon == "slipgun_upgraded_zm") && isdefined(level.zombie_include_weapons[weapon])) return true;

    // The Bowie Knife exists only as a wall buy. Its registered melee name is not enough: Mob has it without the knife.
    if(!isdefined(level._melee_weapons)) return false;
    foreach(melee in level._melee_weapons)
        if(melee.weapon_name == weapon) return true;
    return false;
}

// parts: weapon, name and an optional tag. A gun also gets its Pack-a-Punch rows.
giveitems_add_weapon(list, parts, type)
{
    weapon = parts[0];
    tag = "";
    if(isdefined(parts[2])) tag = parts[2];
    giveitems_add_row(list, weapon, parts[1], tag, type);

    if(type > GIVE_LAST_GUN_TYPE) return;
    gun = level.zombie_weapons[weapon];
    if(!isdefined(gun) || !isdefined(gun.upgrade_name)) return;

    // The first Pack-a-Punch, with the attachment it comes with.
    tag = "PaP";
    if(isdefined(gun.default_attachment) && gun.default_attachment != "none")
        tag = giveitems_pap_tag(gun.default_attachment);
    giveitems_add_row(list, maps\mp\zombies\_zm_weapons::get_upgrade_weapon(weapon, 0), parts[1], tag, type);

    // A further Pack-a-Punch swaps the attachment on a gun with more than one (vanilla weapon_supports_attachments).
    if(!isdefined(gun.addon_attachments) || gun.addon_attachments.size < 2) return;
    foreach(attachment in gun.addon_attachments)
        if(!isdefined(gun.default_attachment) || attachment != gun.default_attachment)
            giveitems_add_row(list, gun.upgrade_name + "+" + attachment, parts[1], giveitems_pap_tag(attachment), type);
}

// "PaP (<attachment>)" with the Fridge menu's attachment label.
giveitems_pap_tag(attachment)
{
    return "PaP (" + victis_attachment_label(attachment) + ")";
}

giveitems_add_row(list, weapon, name, tag, type)
{
    row = list.weapons.size;
    list.weapons[row] = weapon;
    list.names[row] = name;
    list.tags[row] = tag;
    list.types[row] = type;
}

/*##############################################################################
                              Menus
##############################################################################*/
// Up and Down cannot repeat while held, so frag jumps to the next type. The rows are built once per player and kept
// across menu rebuilds.
build_give_weapon_menu(parent)
{
    if(isdefined(self.menu.title["give_weapon"]))
    {
        create_option(parent, ">Give Weapon", ::enter_menu, "give_weapon");
        return;
    }

    menu = add_submenu(parent, "give_weapon", "Give Weapon");
    list = giveitems_weapon_list();
    for(row = 0; row < list.weapons.size; row++)
    {
        create_option(menu, list.names[row], ::giveitems_give_weapon, row);
        if(list.tags[row] != "") set_option_tag(menu, "^3" + list.tags[row]);
        set_option_frag(menu, ::giveitems_next_type, "NEXT TYPE");
    }
}

// Frag action: moves the cursor to the first row of the next type, wrapping to the top.
giveitems_next_type(row)
{
    list = giveitems_weapon_list();
    next = row;
    while(next < list.types.size && list.types[next] == list.types[row]) next++;
    if(next >= list.types.size) next = 0;
    self.menu.cursor[self.menu.current] = next;
    self redraw_menu();
}

// Only perks the map runs: another map's perk icon is not registered, and setting it is a script error.
build_give_perk_menu(parent)
{
    menu = add_submenu(parent, "give_perk", "Give Perk");
    self giveitems_add_perk(menu, "Juggernog", "specialty_armorvest", level.zombiemode_using_juggernaut_perk);
    self giveitems_add_perk(menu, "Speed Cola", "specialty_fastreload", level.zombiemode_using_sleightofhand_perk);
    self giveitems_add_perk(menu, "Double Tap", "specialty_rof", level.zombiemode_using_doubletap_perk);
    self giveitems_add_perk(menu, "Quick Revive", "specialty_quickrevive", level.zombiemode_using_revive_perk);
    self giveitems_add_perk(menu, "Stamin-Up", "specialty_longersprint", level.zombiemode_using_marathon_perk);
    self giveitems_add_perk(menu, "Mule Kick", "specialty_additionalprimaryweapon", level.zombiemode_using_additionalprimaryweapon_perk);
    self giveitems_add_perk(menu, "Deadshot", "specialty_deadshot", level.zombiemode_using_deadshot_perk);
    self giveitems_add_perk(menu, "Tombstone", "specialty_scavenger", level.zombiemode_using_tombstone_perk);
    self giveitems_add_perk(menu, "Who's Who", "specialty_finalstand", level.zombiemode_using_chugabud_perk);
    self giveitems_add_perk(menu, "PhD Flopper", "specialty_flakjacket", isdefined(level._custom_perks["specialty_flakjacket"]));
    self giveitems_add_perk(menu, "Electric Cherry", "specialty_grenadepulldeath", isdefined(level._custom_perks["specialty_grenadepulldeath"]));
    self giveitems_add_perk(menu, "Vulture Aid", "specialty_nomotionsensor", isdefined(level._custom_perks["specialty_nomotionsensor"]));
}

giveitems_add_perk(menu, label, perk, on_map)
{
    if(!is_true(on_map)) return;
    create_option(menu, label, ::giveitems_give_perk, perk);
    if(self hasperk(perk)) set_option_tag(menu, "^2owned");
}

/*##############################################################################
                              Giving
##############################################################################*/
// False (with a message) while down, in afterlife or drinking: the game restores the old weapons afterwards.
giveitems_can_give()
{
    drinking = isdefined(self.is_drinking) && self.is_drinking > 0;
    if(is_player_valid(self) && !drinking && !is_true(self.afterlife)) return true;
    self iprintln("Not possible right now");
    return false;
}

giveitems_give_perk(perk)
{
    if(self hasperk(perk) || self maps\mp\zombies\_zm_perks::has_perk_paused(perk)) return;
    if(!self giveitems_can_give()) return;

    // Given as vanilla's free solo Quick Revive (as Who's Who does), so none of the solo machine's three uses is spent.
    if(perk == "specialty_quickrevive" && maps\mp\zombies\_zm_perks::use_solo_revive())
        level.solo_game_free_player_quickrevive = 1;
    self maps\mp\zombies\_zm_perks::give_perk(perk, 0);
    self refresh_menu();
}

giveitems_give_weapon(row)
{
    self endon("disconnect");
    if(!self giveitems_can_give()) return;

    weapon = giveitems_weapon_list().weapons[row];
    if(isdefined(level.practice_map.give_weapon) && self [[ level.practice_map.give_weapon ]](weapon)) return;
    if(is_equipment(weapon))
    {
        // equipment_buy renews the shields of TranZit and Mob only.
        if(issubstr(weapon, "shield") && isdefined(self.player_shield_reset_health)) self [[ self.player_shield_reset_health ]]();
        self maps\mp\zombies\_zm_equipment::equipment_buy(weapon);
        return;
    }
    if(is_melee_weapon(weapon))
    {
        self giveitems_give_melee(weapon);
        return;
    }
    // A time bomb is placed: its detonator holds the slot.
    if(weapon == "time_bomb_zm" && self hasweapon("time_bomb_detonator_zm")) return;

    if(!is_offhand_weapon(weapon)) self giveitems_make_room(weapon);
    self maps\mp\zombies\_zm_weapons::weapon_give(weapon, undefined, undefined, 0);
}

// Swaps the melee weapon as the wall buy does, without the flourish (as vanilla buried_start_loadout).
giveitems_give_melee(weapon)
{
    if(self hasweapon(weapon)) return;
    self giveweapon(weapon);
    gun = self maps\mp\zombies\_zm_melee_weapon::change_melee_weapon(weapon, self getcurrentweapon());
    if(self hasweapon("knife_zm")) self takeweapon("knife_zm");
    if(isdefined(gun) && self hasweapon(gun)) self switchtoweapon(gun);
}

// Takes any other version of the gun, so stepping through Pack-a-Punch rows swaps it and keeps the other guns.
// At the weapon limit vanilla weapon_give replaces the gun in hand, but replaces none with a shield or nothing in
// hand: then the last primary goes.
giveitems_make_room(weapon)
{
    current = self maps\mp\zombies\_zm_weapons::switch_from_alt_weapon(self getcurrentweapon());
    if(self hasweapon(weapon)) return;

    others = [];
    foreach(gun in self getweaponslistprimaries())
    {
        if(giveitems_same_gun(gun, weapon)) self giveitems_take_gun(gun);
        else others[others.size] = gun;
    }
    if(others.size < get_player_weapon_limit(self) || isinarray(others, current)) return;
    self giveitems_take_gun(others[others.size - 1]);
}

// Same base weapon, any Pack-a-Punch or attachment. Ballistic Knives of every melee count as one.
giveitems_same_gun(gun, other)
{
    if(issubstr(gun, "knife_ballistic_") && issubstr(other, "knife_ballistic_")) return true;
    return maps\mp\zombies\_zm_weapons::get_base_weapon_name(gun, 1) == maps\mp\zombies\_zm_weapons::get_base_weapon_name(other, 1);
}

giveitems_take_gun(gun)
{
    if(issubstr(gun, "knife_ballistic_")) self notify("zmb_lost_knife");
    self takeweapon(gun);
}
