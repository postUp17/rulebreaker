extends RefCounted

# Stable IDs index immutable offer metadata. Each rule can be drafted once.
const MASTERY = ["rift", "aegis", "tempo"]
const DATA = {
	"double": ["Double Dash", "COMMON", "Store two dash charges. Each takes 2 seconds to refill.", "mobility"],
	"momentum": ["Momentum", "COMMON", "Keep moving for 2 seconds to build up to 30% more speed. Stop to reset.", "mobility"],
	"trail": ["Ghost Trail", "COMMON", "Dashes leave a 2.8-second trail that slows moving hazards to 20% speed.", "mobility"],
	"reflect": ["Reflector", "RARE", "Deflect an approaching moving hazard. Recharges in 7.5 seconds.", "guard"],
	"bubble": ["Bubble Wrap", "COMMON", "Absorb one hit from any hazard. The bubble reforms in 15 seconds.", "guard"],
	"guardian": ["Guardian", "RARE", "An orbiting satellite deflects moving hazards. Recharges in 3 seconds.", "guard"],
	"frozen": ["Frozen Time", "COMMON", "Hold still for 0.6 seconds to slow nearby moving hazards and impacts for 1.6 seconds. Recharges in 8 seconds.", "time"],
	"clock": ["Clockbreaker", "RARE", "Every fifth dash freezes nearby moving hazards and impacts for 1 second.", "time"],
	"repel": ["Repulsion", "COMMON", "Moving hazards curve away from you within 95 pixels. Near misses recharge 0.35 seconds of dash.", "reality"],
	"conversion": ["Conversion", "EPIC", "Every 5 interceptions or vortex captures restores a heart.", "reality"],
	"domino": ["Domino Effect", "EPIC", "A deflection shatters up to 3 nearby moving hazards. Recharges in 4 seconds.", "reality"],
	"blackhole": ["Black Hole", "RARE", "A vortex pulls nearby balls and gears for 3 seconds and can swallow 2. Recharges in 11 seconds.", "reality"],
	"rift": ["Rift Wake", "MASTERY", "Each dash ends with a pulse that breaks one nearby moving hazard. Fracture gears resist it.", "mobility"],
	"aegis": ["Prism Aegis", "MASTERY", "A near miss earns a shield that absorbs your next hit. Recharges 9 seconds after earning a shield.", "guard"],
	"tempo": ["Stolen Tempo", "MASTERY", "A near miss freezes nearby moving hazards for 0.75 seconds. Recharges in 4.5 seconds.", "time"],
	"overclock": ["Overclock", "EPIC", "Automatic rule cooldowns recover 40% faster. Dash recharge keeps its own rhythm.", "time"],
}

const LINKS = [
	["foundry", "Paradox Foundry", ["blackhole", "domino", "conversion"], "A vortex capture chains into two nearby hazards. Each shard feeds Conversion. Shares Domino’s cooldown."],
	["afterimage", "Frozen Afterimage", ["trail", "frozen"], "Dash trails last 3.4 seconds and slow hazards to 8% speed."],
	["accretion", "Accretion Engine", ["blackhole", "conversion"], "Each vortex capture feeds Conversion."],
	["relay_clock", "Clockwork Satellite", ["guardian", "overclock"], "Guardian recharges 40% faster and reaches farther."],
	["cascade", "Mirror Cascade", ["reflect", "domino"], "Reflector extends Domino’s reach and shortens its cooldown to 3 seconds."],
	["relay", "Shield Relay", ["guardian", "conversion"], "Guardian feeds Conversion with each interception."],
	["corridor", "Still Corridor", ["trail", "clock"], "Each fifth dash leaves a frozen trail for 2 seconds."],
	["immortal", "The Immortal Guardian", ["reflect", "guardian", "conversion"], "Conversion restores a heart every 3 interceptions."],
]

static func offer(owned: Dictionary, rng: RandomNumberGenerator, seconds: float, exclude: Array = []) -> Array:
	var candidates: Array = []
	for id in DATA:
		if id in MASTERY or owned.has(id) or exclude.has(id):
			continue
		if id == "domino" and not (owned.has("reflect") or owned.has("guardian")):
			continue
		if id == "conversion" and not (owned.has("reflect") or owned.has("guardian") or owned.has("blackhole")):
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
