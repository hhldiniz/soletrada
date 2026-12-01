class_name Platform
## Platform-specific capabilities.


## Whether the game should offer a way to quit.
## Web builds can't close the browser tab, and iOS apps must not quit
## themselves (App Store guidelines), so the option is hidden there.
static func supports_quit() -> bool:
	return not (OS.has_feature("web") or OS.has_feature("ios"))


## Whether the game runs on a desktop OS, where window modes apply.
static func is_desktop() -> bool:
	return OS.has_feature("pc") and not OS.has_feature("web")
