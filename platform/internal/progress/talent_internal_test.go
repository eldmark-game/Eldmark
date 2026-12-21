package progress

import (
	"encoding/json"
	"errors"
	"strings"
	"testing"

	"eldmark/platform/internal/gamedata"
	"eldmark/platform/internal/persistence"
)

// S10 (INV-16, advancement.md §7.3 and §13.4) over the parsed section and the exported trees, without a database:
// the family has a tree in talent_trees and its nodes exist in it without repeats, at most max_points and at most
// one capstone; each node's row is open by points of its branch in the rows under it and by the character's level,
// and a node with requires has it chosen.
func TestCheckTalentsRule(t *testing.T) {
	rules, err := LoadRules(gamedata.Raw())
	if err != nil {
		t.Fatal(err)
	}
	if len(rules.TalentTrees.Trees) != 2 || rules.TalentTrees.Trees[0].Family != "bow" ||
		rules.TalentTrees.Trees[1].Family != "sword_shield" {
		t.Fatalf("talent_trees: %+v", rules.TalentTrees)
	}
	if gates := rules.TalentTrees.Gates; gates.MaxPoints != 20 || len(gates.Points) != 6 || len(gates.Levels) != 6 {
		t.Fatalf("talent_trees.gates: %+v", gates)
	}
	twentyOne := make([]string, 0, 21)
	for _, n := range rules.TalentTrees.Trees[1].Nodes {
		if len(twentyOne) == 21 {
			break
		}
		twentyOne = append(twentyOne, n.ID)
	}
	// A valid capstone of each branch: 10 points in the branch's lower rows (level 25) and the capstone.
	capstoneBranch0 := []string{
		"ss_b0_bash_stun", "ss_b0_solid_guard",
		"ss_b1_rush_knockback", "ss_b1_hardness", "ss_b1_repression",
		"ss_b2_challenge", "ss_b2_firmness",
		"ss_b3_wall_cost", "ss_b3_reprisal", "ss_b3_firm_footing",
		"ss_b5_unbreakable",
	}
	capstoneBranch1 := []string{
		"ss_s0_final_slash", "ss_s0_sharp_edge",
		"ss_s1_bash_damage", "ss_s1_punish", "ss_s1_from_behind",
		"ss_s2_rending_thrust", "ss_s2_thrust_vulnerable",
		"ss_s3_rush_slow", "ss_s3_momentum", "ss_s3_finisher",
		"ss_s5_thirst_for_steel",
	}
	// Four points under row 2 in branch 0 (two of row 0 and two of row 1) plus the A node and the node that requires it.
	tier2WithRequires := []string{"ss_b0_bash_stun", "ss_b0_solid_guard", "ss_b1_rush_knockback", "ss_b1_hardness",
		"ss_b2_challenge", "ss_b2_challenge_fortified"}
	// The bow (N7): 10 points in the lower rows of the Tracker branch (level 25) and its capstone.
	bowTrackerCapstone := []string{
		"bw_t0_evasive_damage", "bw_t0_harass",
		"bw_t1_slowing_duration", "bw_t1_elusive", "bw_t1_tainted_tip",
		"bw_t2_poison_arrow", "bw_t2_toxins",
		"bw_t3_volley_poison", "bw_t3_hit_and_run", "bw_t3_venom_rush",
		"bw_t5_plague",
	}
	cases := []struct {
		name   string
		family string
		level  int64
		nodes  []string
		check  string // "" = accepted
		detail string
		xp     int64 // mastery XP of the family in the body: 0 = the whole curve (level 20), -1 = none
	}{
		{"no families", "", 1, nil, "", "", 0},
		{"empty nodes", "sword_shield", 1, []string{}, "", "", 0},
		{"one row 0 node", "sword_shield", 1, []string{"ss_b0_bash_stun"}, "", "", 0},
		{"row 1 with two points below", "sword_shield", 1, []string{"ss_b0_bash_stun", "ss_b0_solid_guard",
			"ss_b1_rush_knockback"}, "", "", 0},
		{"row 2 with its requires", "sword_shield", 8, tier2WithRequires, "", "", 0},
		{"capstone of branch 0", "sword_shield", 25, capstoneBranch0, "", "", 0},
		{"capstone of branch 1", "sword_shield", 25, capstoneBranch1, "", "", 0},
		{"unknown family", "hatchet", 60, []string{"ss_b0_bash_stun"}, "S10", "no tiene árbol en talent_trees", 0},
		{"unknown node", "sword_shield", 60, []string{"ss_b0_nope"}, "S10", "no existe en el árbol de sword_shield", 0},
		{"repeated node", "sword_shield", 1, []string{"ss_b0_bash_stun", "ss_b0_bash_stun"}, "S10", "está repetido", 0},
		{"more than max_points", "sword_shield", 60, twentyOne, "S10", "21 nodos y caben 20", 0},
		{"more than the mastery level", "sword_shield", 60, []string{"ss_b0_bash_stun", "ss_b0_solid_guard",
			"ss_b1_rush_knockback"}, "S10", "3 nodos y caben 2", 540},
		{"no mastery at all", "sword_shield", 60, []string{"ss_b0_bash_stun"}, "S10", "1 nodos y caben 0", -1},
		{"two capstones", "sword_shield", 60, []string{"ss_b5_unbreakable", "ss_s5_thirst_for_steel"}, "S10",
			"piedras angulares y cabe 1", 0},
		{"closed row by points", "sword_shield", 60, []string{"ss_b0_bash_stun", "ss_b1_rush_knockback"}, "S10",
			"pide 2 puntos en la rama y hay 1", 0},
		{"points of the other branch do not open the row", "sword_shield", 60, []string{"ss_s0_final_slash",
			"ss_s0_sharp_edge", "ss_b1_rush_knockback"}, "S10", "pide 2 puntos en la rama y hay 0", 0},
		{"closed row by level", "sword_shield", 7, []string{"ss_b0_bash_stun", "ss_b0_solid_guard",
			"ss_b1_rush_knockback", "ss_b1_hardness", "ss_b2_challenge"}, "S10", "pide nivel 8 y el personaje es 7", 0},
		{"missing requires", "sword_shield", 8, []string{"ss_b0_bash_stun", "ss_b0_solid_guard",
			"ss_b1_rush_knockback", "ss_b1_hardness", "ss_b2_challenge_fortified"}, "S10",
			"requiere el nodo ss_b2_challenge", 0},
		{"bow row 0 node", "bow", 1, []string{"bw_m0_drawn_damage"}, "", "", 0},
		{"bow row 2 with its requires", "bow", 8, []string{"bw_m0_drawn_damage", "bw_m0_steady_eye",
			"bw_m1_volley_damage", "bw_m1_flanking", "bw_m2_piercing_shot", "bw_m2_piercing_damage"}, "", "", 0},
		{"bow capstone of branch 1", "bow", 25, bowTrackerCapstone, "", "", 0},
		{"bow with a node of the other tree", "bow", 60, []string{"ss_b0_bash_stun"}, "S10",
			"no existe en el árbol de bow", 0},
	}
	for _, c := range cases {
		family := c.family
		if family == "" && c.name != "no families" {
			family = "sword_shield"
		}
		var body []talent
		if c.name != "no families" {
			body = []talent{{family, c.nodes}}
		} else {
			body = []talent{}
		}
		sec := &section{hasTalents: true, level: c.level, talents: body}
		xp := c.xp
		if xp == 0 {
			xp = 21110 // the whole curve: mastery 20
		}
		if xp > 0 {
			sec.hasMasteries = true
			sec.masteries = []mastery{{family: family, xp: xp}}
		}
		a := &apply{s: &Store{rules: rules}, sec: sec}
		err := a.checkTalents()
		var invalid *persistence.InvalidSaveError
		switch {
		case c.check == "" && err != nil:
			t.Errorf("%s: %v", c.name, err)
		case c.check != "" && !errors.As(err, &invalid):
			t.Errorf("%s: accepted, expected %s", c.name, c.check)
		case c.check != "" && invalid.Check != c.check:
			t.Errorf("%s: %s (%s), expected %s", c.name, invalid.Check, invalid.Detail, c.check)
		case c.check != "" && c.detail != "" && !strings.Contains(invalid.Detail, c.detail):
			t.Errorf("%s: %s (%s), expected detail containing %q", c.name, invalid.Check, invalid.Detail, c.detail)
		}
	}
	// A body without the key leaves the stored rows alone, whatever they are.
	a := &apply{s: &Store{rules: rules}, sec: &section{hasTalents: false}}
	if err := a.checkTalents(); err != nil {
		t.Errorf("a body without talents: %v", err)
	}
}

// The shape of talents is S1 (section.go): a list of objects with exactly family and nodes, the family and each node
// with the format of an id and no family repeated; how many and which nodes is S10.
func TestParseTalentsShape(t *testing.T) {
	cases := []struct {
		raw    string
		accept bool
	}{
		{`[]`, true},
		{`[{"family":"sword_shield","nodes":["ss_b0_bash_stun"]}]`, true},
		{`[{"family":"sword_shield","nodes":[]}]`, true},
		{`[{"family":"sword_shield","nodes":["ss_b0_bash_stun","ss_b0_bash_stun"]}]`, true},
		{`[{"family":"sword_shield","nodes":["ss_b0_bash_stun","ss_b0_solid_guard","ss_b1_rush_knockback"]}]`, true},
		{`{}`, false},
		{`null`, false},
		{`[10]`, false},
		{`[{"family":"sword_shield","nodes":["ss_b0_bash_stun"],"branch":0}]`, false},
		{`[{"family":"sword_shield"}]`, false},
		{`[{"nodes":["ss_b0_bash_stun"]}]`, false},
		{`[{"family":1,"nodes":[]}]`, false},
		{`[{"family":"Sword_Shield","nodes":["ss_b0_bash_stun"]}]`, false},
		{`[{"family":"","nodes":["ss_b0_bash_stun"]}]`, false},
		{`[{"family":"sword_shield","nodes":"ss_b0_bash_stun"}]`, false},
		{`[{"family":"sword_shield","nodes":null}]`, false},
		{`[{"family":"sword_shield","nodes":["SS B0"]}]`, false},
		{`[{"family":"sword_shield","nodes":[1]}]`, false},
		{`[{"family":"sword_shield","nodes":[null]}]`, false},
		{`[{"family":"sword_shield","nodes":[]},{"family":"sword_shield","nodes":["ss_b0_bash_stun"]}]`, false},
	}
	for _, c := range cases {
		list, err := parseTalents(json.RawMessage(c.raw))
		var invalid *persistence.InvalidSaveError
		if c.accept && err != nil {
			t.Errorf("%s: %v", c.raw, err)
		}
		if !c.accept && (!errors.As(err, &invalid) || invalid.Check != "S1") {
			t.Errorf("%s: accepted (%v), expected S1", c.raw, err)
		}
		if c.accept && len(list) == 0 && c.raw != `[]` {
			t.Errorf("%s: nothing read", c.raw)
		}
	}
}

// sectionBody is a minimal save body in the given format, with the raw talents key when withTalents is not empty.
func sectionBody(format int, withTalents string) json.RawMessage {
	m := map[string]any{
		"active_weapon_slot": 0, "bag_slots": 30, "health": nil, "items": []any{}, "level": 1, "location": nil,
		"ops": []any{}, "played_seconds": 0, "progress_format": format, "realm_points": 0, "starter_granted": false,
		"timers": []any{}, "wallets": []any{}, "xp_total": 0,
	}
	if format == FormatVersion {
		m["attributes"] = map[string]any{"con": 0, "dex": 0, "foc": 0, "int": 0, "str": 0}
	}
	if withTalents != "" {
		m["talents"] = json.RawMessage(withTalents)
	}
	b, err := json.Marshal(m)
	if err != nil {
		panic(err)
	}
	return b
}

// talents is optional in a format 2 body (absent: the stored rows are kept) and format 1 rejects it as S1.
func TestTalentsInSection(t *testing.T) {
	valid := `[{"family":"sword_shield","nodes":["ss_b0_bash_stun","ss_b0_solid_guard"]}]`
	cases := []struct {
		name   string
		body   json.RawMessage
		check  string // "" = accepted
		detail string
		has    bool
	}{
		{"format 1 without talents", sectionBody(LegacyFormatVersion, ""), "", "", false},
		{"format 1 with talents", sectionBody(LegacyFormatVersion, `[]`), "S1",
			"no existe en un cuerpo en formato 1", false},
		{"format 2 without talents", sectionBody(FormatVersion, ""), "", "", false},
		{"format 2 with talents", sectionBody(FormatVersion, valid), "", "", true},
		{"format 2 with malformed talents", sectionBody(FormatVersion, `[{"family":"sword_shield"}]`), "S1",
			"falta nodes", false},
	}
	for _, c := range cases {
		sec, err := parseSection(c.body, "vado_gris")
		var invalid *persistence.InvalidSaveError
		switch {
		case c.check == "" && err != nil:
			t.Errorf("%s: %v", c.name, err)
		case c.check != "" && !errors.As(err, &invalid):
			t.Errorf("%s: accepted, expected %s", c.name, c.check)
		case c.check != "" && invalid.Check != c.check:
			t.Errorf("%s: %s (%s), expected %s", c.name, invalid.Check, invalid.Detail, c.check)
		case c.check != "" && c.detail != "" && !strings.Contains(invalid.Detail, c.detail):
			t.Errorf("%s: %s (%s), expected detail containing %q", c.name, invalid.Check, invalid.Detail, c.detail)
		case c.check == "" && sec.hasTalents != c.has:
			t.Errorf("%s: hasTalents %v, expected %v", c.name, sec.hasTalents, c.has)
		}
	}
	sec, err := parseSection(sectionBody(FormatVersion, valid), "vado_gris")
	if err != nil {
		t.Fatalf("format 2 with talents: %v", err)
	}
	if len(sec.talents) != 1 || sec.talents[0].family != "sword_shield" ||
		strings.Join(sec.talents[0].nodes, ",") != "ss_b0_bash_stun,ss_b0_solid_guard" {
		t.Errorf("talents parsed as %+v", sec.talents)
	}
}

// Without the talent_trees section (an older rules file) every family has no tree: LoadRules succeeds and a body
// without talents keeps working, while a body carrying talents is S10.
func TestTalentsWithoutTheSectionInRules(t *testing.T) {
	var top map[string]json.RawMessage
	if err := json.Unmarshal(gamedata.Raw(), &top); err != nil {
		t.Fatal(err)
	}
	delete(top, "talent_trees")
	raw, err := json.Marshal(top)
	if err != nil {
		t.Fatal(err)
	}
	rules, err := LoadRules(raw)
	if err != nil {
		t.Fatalf("LoadRules without talent_trees: %v", err)
	}
	if len(rules.TalentTrees.Trees) != 0 {
		t.Errorf("without talent_trees there are trees: %+v", rules.TalentTrees)
	}
	a := &apply{s: &Store{rules: rules}, sec: &section{hasTalents: true, level: 60,
		talents: []talent{{"sword_shield", []string{"ss_b0_bash_stun"}}}}}
	err = a.checkTalents()
	var invalid *persistence.InvalidSaveError
	if !errors.As(err, &invalid) || invalid.Check != "S10" ||
		!strings.Contains(invalid.Detail, "no tiene árbol en talent_trees") {
		t.Errorf("a body with talents without talent_trees: %v, expected S10", err)
	}
	a = &apply{s: &Store{rules: rules}, sec: &section{hasTalents: false}}
	if err := a.checkTalents(); err != nil {
		t.Errorf("a body without talents and without talent_trees: %v", err)
	}
}
