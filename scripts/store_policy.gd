extends RefCounted






const HIDE_REAL_MONEY_ON_PLAY: = false

static func is_play() -> bool:
	return OS.has_feature("play")


static func hide_real_money() -> bool:
	return HIDE_REAL_MONEY_ON_PLAY and is_play()

static func store_name() -> String:
	return "play" if is_play() else "site"
