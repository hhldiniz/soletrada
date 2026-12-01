class_name ClipboardReader
extends RefCounted
## Reads text from the clipboard for "Colar" (paste) buttons.
##
## On Android and desktop, Godot reads the clipboard directly. In browsers it
## must ask the page's JavaScript (navigator.clipboard.readText), which answers
## later and may be refused (e.g. Firefox); then the callback gets "", and the
## player can still paste into the field with the keyboard.
## Keep the reader referenced until the callback runs.

var _done: Callable
var _on_text: JavaScriptObject
var _on_error: JavaScriptObject


## Calls done(text) with the clipboard's text, now or later.
func read(done: Callable) -> void:
	if not OS.has_feature("web"):
		done.call(DisplayServer.clipboard_get())
		return
	_done = done
	_on_text = JavaScriptBridge.create_callback(_text_received)
	_on_error = JavaScriptBridge.create_callback(_text_refused)
	var navigator := JavaScriptBridge.get_interface("navigator")
	if navigator == null or navigator.clipboard == null:
		done.call("")
		return
	navigator.clipboard.readText().then(_on_text).catch(_on_error)


func _text_received(args: Array) -> void:
	_done.call(str(args[0]) if not args.is_empty() else "")


func _text_refused(_args: Array) -> void:
	_done.call("")
