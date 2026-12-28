class_name Eingabe
extends RefCounted
## Steuerung für alle Einsätze gleich: Stick links, Tasten A B C rechts.

var stick := Vector2.ZERO     # x rechts, y vor/hoch
var a := false
var b := false
var c := false
var a_neu := false            # gerade erst gedrückt
var b_neu := false
var c_neu := false
