-- Loadouts (abilities.md §3.1 and §5.7, advancement.md §13.3, CMB-45): the abilities chosen for the bar of each
-- weapon family, which the zone carries in the record (progress_format 2). Like the other state tables it hangs
-- from characters on delete cascade.
create table character_loadouts (
  character_id bigint not null references characters on delete cascade,
  family text not null check (family ~ '^[a-z0-9_]{1,64}$'),
  abilities text[] not null check (cardinality(abilities) <= 3),
  primary key (character_id, family)
);
