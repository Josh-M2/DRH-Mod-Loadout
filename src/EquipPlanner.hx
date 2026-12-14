package mods.loadout;

class EquipPlanner {
	public static function shortest(current:Array<Null<String>>, wanted:Array<Null<String>>, freeStorage:Int):Null<Array<EquipStep>> {
		if (matches(current, wanted)) return [];
		var best:Null<Array<EquipStep>> = null;
		var equippedBefore = equippedCount(current);
		// The caller checked for duplicate weapons. Each branch fixes a slot without disturbing a match.
		for (slot in 0...wanted.length) {
			if (current[slot] == wanted[slot]) continue;
			var after = current.copy();
			var weapon = wanted[slot];
			if (weapon != null) {
				var from = current.indexOf(weapon);
				if (from >= 0) after[from] = null;
			}
			after[slot] = weapon;

			// A move from storage can make room for a later swap. A move that sends a
			// weapon to storage needs room at the time of that move.
			var freeAfter = freeStorage + equippedCount(after) - equippedBefore;
			if (freeAfter < freeStorage && freeAfter < 0) continue;
			var remaining = shortest(after, wanted, freeAfter);
			if (remaining == null) continue;
			remaining.unshift(new EquipStep(slot, after));
			if (best == null || remaining.length < best.length) best = remaining;
		}
		return best;
	}

	public static function matches(left:Array<Null<String>>, right:Array<Null<String>>):Bool {
		if (left.length != right.length) return false;
		for (slot in 0...left.length) if (left[slot] != right[slot]) return false;
		return true;
	}

	static function equippedCount(slots:Array<Null<String>>):Int {
		var count = 0;
		for (weapon in slots) if (weapon != null) count++;
		return count;
	}
}
