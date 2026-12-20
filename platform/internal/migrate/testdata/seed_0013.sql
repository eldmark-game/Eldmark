-- Mastery seed for schema 0013 (docs/advancement.md §6 and §13.3, PRG-18): the masteries of Aneira.
insert into character_masteries (character_id, family, xp)
select character_id, 'sword_shield', 5580 from characters where name_key = 'aneira';
insert into character_masteries (character_id, family, xp)
select character_id, 'bow', 1310 from characters where name_key = 'aneira';
