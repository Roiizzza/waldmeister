class_name Sim
extends RefCounted
# Reine Spielregeln ohne Grafik. Rolle 0 = Zwirn, Rolle 1 = Flick.
const DIRS := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
const SOLID := ["spool", "cord", "lever", "damm", "key"]

var lv: Dictionary
var nr := 0
var w := 0
var h := 0
var n := 0
var base := [[], []]       # Zeichen je Rolle und Zelle (ohne Objekte)
var at := [[], []]         # Objektnummer je Rolle und Zelle, sonst -1
var objs: Array[Dictionary] = []
var zone := {}             # Zelle -> true (Lichtzone)
var st: Array = []
var seq: Array = []
var slots := 0
var size_slot := -1
var seq_slot := -1
var start := [0, 0]
var star := -1
var goals: Array[int] = []
var crates: Array[int] = []
var plates: Array[int] = []
var by := {}

func setup(num: int, folge := [], eigen := {}) -> void:
	nr = num
	lv = Levels.ALLE[num] if eigen.is_empty() else eigen
	var maps := [lv.map, lv.get("map2", lv.map)]
	h = maps[0].size()
	w = (maps[0][0] as String).length()
	n = w * h
	for ch in lv.o:
		by[ch] = objs.size()
		var d: Array = lv.o[ch]
		objs.append({"k": d[0], "ch": ch, "a": d.slice(1), "cells": [[], []], "slot": -1})
	var links := {}
	for i in objs.size():
		if objs[i].k in ["soil", "damm"]:
			for ch in objs[i].a[0]: links[ch] = [i, 1]
			for ch in objs[i].a[1]: links[ch] = [i, 0]
	for r in 2:
		base[r].resize(n)
		at[r].resize(n)
		at[r].fill(-1)
		for y in h:
			assert((maps[r][y] as String).length() == w, "Zeile falsch: %d/%d" % [num, y])
			for x in w:
				var c := y * w + x
				var ch: String = maps[r][y][x]
				if by.has(ch):
					at[r][c] = by[ch]
					objs[by[ch]].cells[r].append(c)
					ch = "."
				elif links.has(ch):
					at[r][c] = links[ch][0]
					var nm := "on" if links[ch][1] == 1 else "off"
					if not objs[links[ch][0]].has(nm): objs[links[ch][0]][nm] = []
					objs[links[ch][0]][nm].append(c)
					ch = "+" if links[ch][1] == 1 else "-"
				elif ch == "A" or ch == "B":
					start[0 if ch == "A" else 1] = c
					ch = "."
				elif ch == "*":
					star = c
					ch = "."
				elif ch == "Z" and r == 0: goals.append(c)
				elif ch == "o": zone[c] = true
				base[r][c] = ch
	for i in objs.size():
		var o := objs[i]
		match o.k:
			"thread":
				var a := xy(o.cells[0][0])
				var b := xy(o.cells[0][1])
				var s := (b - a).sign()
				o.on = []
				var p: Vector2i = a + s
				while p != b:
					o.on.append(id(p))
					for r in 2: at[r][id(p)] = i
					p += s
				slot(o, 0)
			"cord", "lever", "soil", "damm": slot(o, 0)
			"crate":
				crates.append(i)
				slot(o, o.cells[0][0])
				for r in 2: at[r][o.cells[0][0]] = -1
			"plate": plates.append(i)
			"door":
				o.need = []
				if o.a[0] != "?":
					for ch in o.a[0]: o.need.append(by[ch])
	if lv.get("size", false):
		size_slot = slots
		st.append(0)
		slots += 1
	if lv.has("seq"):
		seq_slot = slots
		st.append(0)
		slots += 1
		seq = folge
		if seq.is_empty():
			var last := -1
			for i in int(lv.seq):
				var v := randi() % 4
				while v == last: v = randi() % 4
				seq.append(v)
				last = v

func slot(o: Dictionary, v: int) -> void:
	o.slot = slots
	st.append(v)
	slots += 1

func xy(c: int) -> Vector2i: return Vector2i(c % w, c / w)
func id(p: Vector2i) -> int: return p.y * w + p.x
func big(r: int, s: Array) -> bool: return size_slot >= 0 and s[size_slot] == r

func lit(c: int, s: Array) -> bool:
	var x := c % w
	var y := c / w
	for ch in lv.get("lamps", {}):
		for q in lv.lamps[ch][s[objs[by[ch]].slot]]:
			if x >= q[0] and x < q[0] + q[2] and y >= q[1] and y < q[1] + q[3]: return true
	return false

# Bitmaske gedrueckter Platten. p0/p1 = -1: Spieler zaehlt nicht mit.
func pressed(s: Array, p0: int, p1: int) -> int:
	var m := 0
	for k in plates.size():
		var o := objs[plates[k]]
		var on: bool = (p0 >= 0 and p0 in o.cells[0] and (size_slot < 0 or big(0, s))) \
			or (p1 >= 0 and p1 in o.cells[1] and (size_slot < 0 or big(1, s)))
		for c in crates:
			if s[objs[c].slot] in o.cells[0]: on = true
		if on: m |= 1 << k
	return m

func door_open(o: Dictionary, s: Array, m: int) -> bool:
	if o.a[0] == "?": return s[seq_slot] >= seq.size()
	for i in o.need:
		if objs[i].k == "plate":
			if m & (1 << plates.find(i)): return true
		elif s[objs[i].slot] == 1: return true
	return false

func crate_at(c: int, s: Array) -> int:
	for i in crates:
		if s[objs[i].slot] == c: return i
	return -1

func filled(c: int, s: Array) -> bool:
	for i in crates:
		if s[objs[i].slot] == c + n: return true
	return false

func can(r: int, c: int, s: Array, m: int, planend := false) -> bool:
	if c < 0 or c >= n: return false
	var b: String = base[r][c]
	if b == "#": return false
	if not crates.is_empty() and crate_at(c, s) >= 0: return false
	var i: int = at[r][c]
	if b == "+": return s[objs[i].slot] == 1
	if b == "-": return s[objs[i].slot] == 0
	if b == " ":
		if i >= 0 and objs[i].k == "thread": return s[objs[i].slot] > 0
		return not crates.is_empty() and filled(c, s)
	if b == "o": return lit(c, s) == (r == 1)
	if b == "=": return big(r, s)
	if b == "n": return not big(r, s)
	if b == "x": return not planend
	if i >= 0:
		var o := objs[i]
		if o.k == "door": return door_open(o, s, m)
		if o.k == "cord": return s[o.slot] == 1
		if o.k in SOLID: return false
	return true

# Zelle, die sich nie veraendert (sicherer Stand)
func static_cell(r: int, c: int) -> bool:
	var b: String = base[r][c]
	if not (b == "." or b == "Z"): return false
	var i: int = at[r][c]
	return i < 0 or objs[i].k in ["plate", "thread", "soil", "crate"]

# Kann Rolle r Objekt i benutzen? Liefert neuen Zustand oder [].
func use(r: int, i: int, s: Array) -> Array:
	var o := objs[i]
	var t := s.duplicate()
	match o.k:
		"spool":
			if r != 0: return []
			var me: int = objs[by[o.a[0]]].slot
			if s[me] > 0: return []
			for q in objs:
				if q.k == "thread" and s[q.slot] == 1: t[q.slot] = 0
			t[me] = 1
		"thread":
			if r != 1 or s[o.slot] != 1: return []
			t[o.slot] = 2
		"cord":
			if r != 1 or s[o.slot] != 0: return []
			t[o.slot] = 1
		"lever":
			t[o.slot] = (s[o.slot] + 1) % int(o.a[0])
		"soil":
			if r != 0: return []
			t[o.slot] = 1 - s[o.slot]
		"damm":
			if r != 0 or s[o.slot] == 1: return []
			t[o.slot] = 1
		"key":
			if r != 1 or s[seq_slot] >= seq.size(): return []
			t[seq_slot] = s[seq_slot] + 1 if seq[s[seq_slot]] == o.a[0] else (1 if seq[0] == o.a[0] else 0)
		_: return []
	return t

func swap(s: Array, p0: int, p1: int) -> Array:
	if size_slot < 0: return []
	var t := s.duplicate()
	t[size_slot] = 1 - s[size_slot]
	if base[0][p0] in ["=", "n"] or base[1][p1] in ["=", "n"]: return []
	return t

# Kiste von Zelle c in Richtung d schieben
func push(r: int, c: int, d: Vector2i, s: Array) -> Array:
	var i := crate_at(c, s)
	if i < 0 or not big(r, s): return []
	var z := id(xy(c) + d)
	var b: String = base[0][z]
	if crate_at(z, s) >= 0: return []
	var t := s.duplicate()
	if b == " " and not filled(z, s): t[objs[i].slot] = z + n
	elif b == "." or b == "Z" or b == " ":
		var a: int = at[0][z]
		if a >= 0 and objs[a].k != "plate": return []
		t[objs[i].slot] = z
	else: return []
	return t

# Zellen, von denen aus Objekt i benutzbar ist
func spots(r: int, i: int) -> Array:
	var out := []
	for c in objs[i].cells[r]:
		if objs[i].k in SOLID:
			for d in DIRS:
				var q: Vector2i = xy(c) + d
				if q.x >= 0 and q.y >= 0 and q.x < w and q.y < h: out.append(id(q))
		else: out.append(c)
	return out
