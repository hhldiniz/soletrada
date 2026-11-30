class_name MatchResults
## Final standings of a match, from each player's score.


## Players who won: those with the highest score. Empty if nobody scored.
static func winners(scores: Array[int]) -> Array[int]:
	var best := 0
	for score in scores:
		best = maxi(best, score)
	var result: Array[int] = []
	if best == 0:
		return result
	for i in scores.size():
		if scores[i] == best:
			result.append(i)
	return result


## Players ordered by score (ties keep the original order), each with their
## position. Tied players share a position, and the next one skips ahead
## (1, 1, 3). Each entry: { "player": index, "score": int, "position": int }.
static func ranking(scores: Array[int]) -> Array[Dictionary]:
	var order: Array[int] = []
	for i in scores.size():
		order.append(i)
	# sort_custom isn't stable, so break ties by player index.
	order.sort_custom(func(a: int, b: int) -> bool:
		return scores[a] > scores[b] or (scores[a] == scores[b] and a < b))

	var result: Array[Dictionary] = []
	for rank in order.size():
		var player := order[rank]
		var position := rank + 1
		if rank > 0 and scores[player] == result[rank - 1].score:
			position = result[rank - 1].position
		result.append({ "player": player, "score": scores[player], "position": position })
	return result
