-- Talents (advancement.md §7 and §13.3, PRG-19): the nodes chosen in the talent tree of each weapon family, which
-- the zone carries in the record (progress_format 2). Like the other state tables it hangs from characters on
-- delete cascade.
create table character_talents (
  character_id bigint not null references characters on delete cascade,
  family text not null check (family ~ '^[a-z0-9_]{1,64}$'),
  nodes text[] not null check (cardinality(nodes) <= 20),
  primary key (character_id, family)
);

-- Resetting a tree is charged with ref_kind 8 (talents); 7 (attributes) and 9 (specialization) are the other two
-- respecs of advancement.md §8.5, which share the RESPEC reason. 5 and 6 stay unused.
alter table ledger_entries drop constraint ledger_entries_ref_kind_check;
alter table ledger_entries add constraint ledger_entries_ref_kind_check
  check (ref_kind in (0, 1, 2, 3, 4, 7, 8, 9));
