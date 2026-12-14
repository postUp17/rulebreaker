extends RefCounted

# Stable IDs index immutable offer metadata. Each rule can be drafted once.
const DATA = {
	"double": ["Double Dash", "COMMON", "Store two dash charges. Each takes 2 seconds to refill.", "mobility"],
	"momentum": ["Momentum", "COMMON", "Keep moving for 2 seconds to build up to 30% more speed. Stop to reset.", "mobility"],
	"trail": ["Ghost Trail", "COMMON", "Dashes leave a trail for 2 seconds. Cogs crossing it move at 35% speed.", "mobility"],
	"reflect": ["Reflector", "RARE", "Every 9 seconds, deflect the first cog that comes within range.", "guard"],
	"bubble": ["Bubble Wrap", "COMMON", "Absorb one hit from any hazard. The bubble reforms in 15 seconds.", "guard"],
	"guardian": ["Guardian", "RARE", "An orbiting satellite deflects cogs it touches, at most once every 3 seconds.", "guard"],
	"frozen": ["Frozen Time", "COMMON", "Stand still for 0.6 seconds to slow nearby cogs and impacts for 1.6 seconds. Recharges in 8 seconds.", "time"],
	"clock": ["Clockbreaker", "RARE", "Every fifth dash freezes nearby cogs and impacts for 1 second.", "time"],
	"repel": ["Repulsion", "COMMON", "Moving cogs curve away from you within 95 pixels.", "reality"],
	"conversion": ["Conversion", "EPIC", "Every 5 cog interceptions restores a heart. Requires Reflector or Guardian.", "reality"],
	"domino": ["Domino Effect", "EPIC", "A deflected cog shatters up to 2 nearby hostile cogs. Recharges in 4 seconds.", "reality"],
	"overclock": ["Overclock", "EPIC", "Automatic rule cooldowns recover 40% faster. Dash recharge keeps its own rhythm.", "time"],
}

const LINKS = [
	["relay", "Shield Relay", ["guardian", "conversion"], "Guardian feeds Conversion with each interception."],
	["corridor", "Still Corridor", ["trail", "clock"], "Each fifth dash leaves a frozen trail for 2 seconds."],
	["immortal", "The Immortal Guardian", ["reflect", "guardian", "conversion"], "Conversion restores a heart every 3 interceptions."],
]

static func offer(owned: Dictionary, rng: RandomNumberGenerator, seconds: float, exclude: Array = []) -> Array:
	var candidates: Array = []
	for id in DATA:
		if owned.has(id) or exclude.has(id):
			continue
		if id in ["conversion", "domino"] and not (owned.has("reflect") or owned.has("guardian")):
			continue
		candidates.append(id)
	var result: Array = []
	while result.size() < 3 and not candidates.is_empty():
		var weights: Array[float] = []
		var total := 0.0
		for id in candidates:
			var rarity: String = DATA[id][1]
			var weight := 1.0
			if rarity == "RARE":
				weight = 0.68 + minf(seconds / 300.0, 0.32)
			elif rarity == "EPIC":
				weight = 0.24 + minf(seconds / 300.0, 0.52)
			for link in LINKS:
				if id in link[2]:
					for partner in link[2]:
						if owned.has(partner):
							weight *= 1.35
							break
			total += weight
			weights.append(weight)
		var roll := rng.randf() * total
		var index := 0
		while index < weights.size() - 1 and roll > weights[index]:
			roll -= weights[index]
			index += 1
		result.append(candidates.pop_at(index))
	return result

static func discover(owned: Dictionary) -> Array:
	var found: Array = []
	for link in LINKS:
		if link[2].all(func(id): return owned.has(id)):
			found.append(link)
	return found

static func hint(id: String, owned: Dictionary) -> String:
	if id == "domino":
		return "Reflector and Guardian can trigger this."
	for link in LINKS:
		if id not in link[2]:
			continue
		var has_partner := false
		var missing := 0
		for partner in link[2]:
			if partner != id:
				has_partner = has_partner or owned.has(partner)
				missing += int(not owned.has(partner))
		if has_partner and missing == 0:
			return link[1] + " · " + link[3]
	return ""
