extends Node
## Score, statistics and player health for the current level. Holds no node
## references; the HUD and others listen to the signals.

signal score_changed(score: int)
signal health_changed(health: float, max_health: float)
signal stats_changed(letters: int, words: int, keys: int, mistakes: int)
signal player_died
signal grenades_changed(count: int)
## The player's shield bubble changed: fraction 1 at full size, 0 when there is none.
signal shield_changed(fraction: float)
## The selected weapon changed; reason is "pickup", "switch" (Tab) or "empty" (ammo ran out).
signal weapon_changed(weapon: int, reason: String)
## Ammo of a weapon changed (a shot, or a pickup).
signal ammo_changed(weapon: int, ammo: int)

const SCORE_LETTER := 1
const SCORE_WORD := 10

var score := 0
var max_health := 100.0
var health := 100.0
## The crewmate travelling with the player between levels: {} when none, else
## {"health": float, "max_health": float}. Set when a level completes with a living
## rescued companion; a companion that dies is simply gone.
var companion: Dictionary = {}
## Companion state when the current level started, restored by Try Again.
var companion_at_level_start: Dictionary = {}
var letters := 0
var words := 0
var keys := 0
var mistakes := 0
var grenades := 0
## Weapons (GDD 7): the standard gun has unlimited ammo; the others are unlocked by
## ammo pickups and carry their ammo across levels, as in the prototype. Auto-aim is
## the prototype's AutoAim: any key fires the correct next letter, one shot per key.
enum Weapon { STANDARD, AUTO_AIM, FLAMETHROWER, RIFLE }
var weapon: int = Weapon.STANDARD
var ammo := {Weapon.AUTO_AIM: 0, Weapon.FLAMETHROWER: 0, Weapon.RIFLE: 0}
## Set once a second weapon has ever been picked up; the HUD shows the weapon panel from then on.
var weapons_seen := false
## Shield bubble fraction (see PlayerShield); 0 when the player has none.
var shield := 0.0
## Health lost during the level ("Damage" on the results screen).
var damage_taken := 0.0
## Score when the level started; the results screen shows score gained this level.
var level_start_score := 0
var _dead := false


func add_score(points: int) -> void:
	score += points
	score_changed.emit(score)


func record_keypress() -> void:
	keys += 1
	_emit_stats()


func record_letter() -> void:
	letters += 1
	_emit_stats()


func record_word() -> void:
	words += 1
	_emit_stats()


func record_mistake() -> void:
	mistakes += 1
	_emit_stats()


func damage(amount: float) -> void:
	if _dead:
		return
	damage_taken += minf(amount, health)
	health = maxf(0.0, health - amount)
	health_changed.emit(health, max_health)
	if health <= 0.0:
		_dead = true
		player_died.emit()


func heal(amount: float) -> void:
	health = minf(max_health, health + amount)
	health_changed.emit(health, max_health)


func add_grenades(count: int) -> void:
	grenades += count
	grenades_changed.emit(grenades)


## Returns true if a grenade was available and consumed.
func use_grenade() -> bool:
	if grenades <= 0:
		return false
	grenades -= 1
	grenades_changed.emit(grenades)
	return true


func set_shield(fraction: float) -> void:
	shield = fraction
	shield_changed.emit(shield)


## Weapons the player may switch to: the standard gun and any with ammo left.
func enabled_weapons() -> Array[int]:
	var out: Array[int] = [Weapon.STANDARD]
	for w in ammo:
		if int(ammo[w]) > 0:
			out.append(w)
	return out


func has_ammo(w: int) -> bool:
	return w == Weapon.STANDARD or int(ammo.get(w, 0)) > 0


## An ammo pickup: adds shots and selects that weapon (the prototype's pickup_weapon).
func add_ammo(w: int, shots: int) -> void:
	if w == Weapon.STANDARD:
		return
	ammo[w] = int(ammo.get(w, 0)) + shots
	weapons_seen = true
	ammo_changed.emit(w, ammo[w])
	if weapon != w:
		weapon = w
	weapon_changed.emit(weapon, "pickup")


## Spend one shot of the current weapon. Returns false when it has none.
func use_shot() -> bool:
	return spend(weapon)


## Spend one shot of weapon `w` (auto-aim per key, flamethrower per completed word).
## When the last shot of the selected weapon goes, the standard gun comes back on its own.
func spend(w: int) -> bool:
	if w == Weapon.STANDARD:
		return true
	if int(ammo.get(w, 0)) <= 0:
		return false
	ammo[w] = int(ammo[w]) - 1
	ammo_changed.emit(w, ammo[w])
	if int(ammo[w]) == 0 and weapon == w:
		weapon = Weapon.STANDARD
		weapon_changed.emit(weapon, "empty")
	return true


## Tab: the next weapon that has ammo, wrapping to the standard gun.
func next_weapon() -> void:
	var enabled := enabled_weapons()
	if enabled.size() < 2:
		return
	var i := enabled.find(weapon)
	weapon = enabled[(i + 1) % enabled.size()]
	weapon_changed.emit(weapon, "switch")


func reset_level_stats() -> void:
	letters = 0
	words = 0
	keys = 0
	mistakes = 0
	health = max_health
	grenades = 0
	shield = 0.0
	damage_taken = 0.0
	level_start_score = score
	_dead = false
	_emit_stats()
	grenades_changed.emit(grenades)
	shield_changed.emit(shield)
	health_changed.emit(health, max_health)
	score_changed.emit(score)


func _emit_stats() -> void:
	stats_changed.emit(letters, words, keys, mistakes)
