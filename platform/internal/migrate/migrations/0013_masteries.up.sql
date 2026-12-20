-- Masteries (advancement.md §6 and §13.3, PRG-18): the XP of each weapon family, which the zone carries in the
-- record (progress_format 2). Like the other state tables it hangs from characters on delete cascade.
create table character_masteries (
  character_id bigint not null references characters on delete cascade,
  family text not null check (family ~ '^[a-z0-9_]{1,64}$'),
  xp integer not null check (xp >= 0),
  primary key (character_id, family)
);
