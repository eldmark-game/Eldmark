-- Talents are not stored anywhere else: a character that goes back to the previous schema loses them (test data).
drop table character_talents;

-- The entries of the respecs (ref_kind 7, 8 and 9) cannot exist under the old constraint and the ledger is
-- append-only: with any of them this migration does not go down (Postgres refuses the constraint and nothing changes).
alter table ledger_entries drop constraint ledger_entries_ref_kind_check;
alter table ledger_entries add constraint ledger_entries_ref_kind_check check (ref_kind between 0 and 4);
