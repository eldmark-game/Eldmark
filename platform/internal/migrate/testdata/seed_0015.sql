-- Talent seed for schema 0015 (docs/advancement.md §7 and §13.3, PRG-19): the talents of Aneira.
insert into character_talents (character_id, family, nodes)
select character_id, 'sword_shield', array['ss_b0_bash_stun', 'ss_b0_solid_guard', 'ss_b1_rush_knockback'] from characters
where name_key = 'aneira';
