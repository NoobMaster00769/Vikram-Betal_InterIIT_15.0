extends RefCounted

enum Element { AGNI, JAL, PRITHVI, VAYU }

const NAMES: Array[String] = ["Agni", "Jal", "Prithvi", "Vayu"]
const COLOURS: Array[Color] = [Color("a34539"), Color("40588c"), Color("48745a"), Color("8b631f")]
const ICONS: Array[Texture2D] = [
	preload("res://assets/castle/icon_agni.svg"),
	preload("res://assets/castle/icon_jal.svg"),
	preload("res://assets/castle/icon_prithvi.svg"),
	preload("res://assets/castle/icon_vayu.svg"),
]
