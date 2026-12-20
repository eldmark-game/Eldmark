-- Loadout seed for schema 0014 (docs/abilities.md §3.1 and §5.7, CMB-45): the bar of the sword and shield of Aneira.
insert into character_loadouts (character_id, family, abilities)
select character_id, 'sword_shield', array['shield_rush', 'shield_bash', 'shield_wall'] from characters
where name_key = 'aneira';
