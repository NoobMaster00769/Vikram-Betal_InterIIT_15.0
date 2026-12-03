extends RefCounted
## Sixteen distinct spreads, ordered from the back of the chronicle to its start.
## Each printed side has a different primary illustration, not just a new caption.
const SPREADS := [
	[
		{"title": "Vikram's victory", "caption": "Vikram stands as the Tantrik's spell breaks.", "art": "finale/d_vikram_weary", "setting": "finale/r2_mid"},
		{"title": "The Tantrik falls", "caption": "The summoner falls, and his hold over Betal ends.", "art": "finale/d_ascetic_collapse", "setting": "finale/r2_mid"},
	],
	[
		{"title": "Pabuji's duty", "caption": "A promise calls the warrior to the road.", "art": "pabuji_intro/p4_pabuji"},
		{"title": "The faithful mare", "caption": "A restless companion is ready to ride.", "art": "pabuji_intro/p5_mare"},
	],
	[
		{"title": "Spear against the sky", "caption": "The journey begins with a single step.", "art": "pabuji_intro/p5_pabuji", "setting": "pabuji_intro/p5_mid"},
		{"title": "The sleeping citadel", "caption": "Stone towers watch over the darkened hills.", "art": "intro/s01_mid"},
	],
	[
		{"title": "The messenger", "caption": "A call for help arrives before the vows are done.", "art": "pabuji_intro/p3_messenger"},
		{"title": "The waiting bride", "caption": "A quiet figure remains as the hero departs.", "art": "pabuji_intro/p4_bride"},
	],
	[
		{"title": "The sacred flame", "caption": "A small fire bears witness to a promise.", "art": "pabuji_intro/p2_firepit"},
		{"title": "The wedding vows", "caption": "Two lives pause beside the ceremonial fire.", "art": "pabuji_intro/p2_pabuji", "setting": "pabuji_intro/p2_mid", "companion": "pabuji_intro/p2_bride"},
	],
	[
		{"title": "A village celebrates", "caption": "Music and laughter fill the gathering.", "art": "pabuji_intro/p1_crowd"},
		{"title": "Beneath the canopy", "caption": "Garlands wait beneath the wedding pavilion.", "art": "pabuji_intro/p1_mid"},
	],
	[
		{"title": "Marvi's resolve", "caption": "Her answer belongs to the distant dunes.", "art": "marvi_intro/q5_marvi"},
		{"title": "Beyond the lattice", "caption": "Through a narrow window, the world goes on.", "art": "marvi_intro/q6_marvi_look", "setting": "marvi_intro/q6_window"},
	],
	[
		{"title": "Gold and silver", "caption": "Treasure cannot purchase a longing for home.", "art": "marvi_intro/q5_treasure"},
		{"title": "The king's offer", "caption": "An outstretched hand asks for an answer.", "art": "marvi_intro/q5_umar"},
	],
	[
		{"title": "The fortress gates", "caption": "High walls cast long shadows over the road.", "art": "marvi_intro/q4_fort"},
		{"title": "The royal procession", "caption": "A line of banners approaches the palace.", "art": "marvi_intro/q4_cavalcade"},
	],
	[
		{"title": "Far from home", "caption": "The desert road takes an unwilling traveller.", "art": "marvi_intro/q3_abduct"},
		{"title": "The village stands", "caption": "Those left behind refuse to fall silent.", "art": "marvi_intro/q3_villagers"},
	],
	[
		{"title": "Banners on the sand", "caption": "Hoofbeats disturb the quiet horizon.", "art": "marvi_intro/q2_riders"},
		{"title": "The riders gather", "caption": "Dust rises in the wake of the horses.", "art": "marvi_intro/q3_riders"},
	],
	[
		{"title": "The water bearer", "caption": "Marvi knows the paths that lead to home.", "art": "marvi_intro/q1_marvi"},
		{"title": "A burden of stories", "caption": "The king walks on with a spirit at his shoulder.", "art": "intro/s05_carry", "setting": "intro/s05_ground"},
	],
	[
		{"title": "The village of Malir", "caption": "Small homes beneath the sheltering trees.", "art": "marvi_intro/q1_mid"},
		{"title": "The village well", "caption": "A rope, a jar, and the day's first water.", "art": "marvi_intro/q1_well"},
	],
	[
		{"title": "The forest path", "caption": "Vikram follows the road beyond the last light.", "art": "intro/s03_vikram", "setting": "intro/s03_mid"},
		{"title": "The spirit in the tree", "caption": "Among the banyan's branches, a story waits.", "art": "intro/s04_betal", "setting": "intro/s04_tree"},
	],
	[
		{"title": "The wandering ascetic", "caption": "A stranger arrives with an unusual request.", "art": "intro/s02_ascetic"},
		{"title": "The king's promise", "caption": "One oath opens the way to a thousand tales.", "art": "intro/s02_vikram", "setting": "intro/s02_mid"},
	],
	[
		{"title": "The threshold", "caption": "A question at the edge of the world.", "art": "intro/s06c_subject"},
		{"title": "Keeper of the crossing", "caption": "Beyond the gates, the patient guardian waits.", "art": "intro/s06c_yama_buffalo"},
	],
]
