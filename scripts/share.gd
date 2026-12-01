class_name Share
## Sends text through the device's share sheet, so players can send invite
## and reply codes to friends through any app.
##
## - Browsers: the Web Share API (the share sheet on phones).
## - Android: the system share sheet (Intent.ACTION_SEND), through Godot's
##   AndroidRuntime singleton and JavaClassWrapper.
## - Elsewhere, or if those aren't available: a WhatsApp link with the
##   message filled in.

## Where friends can play in the browser, mentioned in shared invites.
const WEB_URL := "https://hhldiniz.github.io/soletrada/"

# The browser calls these back later; kept here so they aren't freed before.
static var _web_callbacks: Array[JavaScriptObject] = []


## The message for sharing an invite. The code goes last, so pasting the whole
## message into the game still works (see SignalingCode.decode).
static func invite_message(code: String) -> String:
	return "Bora jogar Soletrada! No jogo, toque em Jogar › On-line, cole este convite e toque em Entrar. " \
		+ "Precisamos estar na mesma rede Wi-Fi. Para jogar no navegador: %s\n\n%s" % [WEB_URL, code]


static func reply_message(code: String) -> String:
	return "Minha resposta para entrar na sua sala do Soletrada. Cole em \"Cole aqui a resposta\" e toque em Conectar:\n\n%s" % code


static func share_text(text: String, title: String) -> void:
	if OS.has_feature("web") and _share_on_web(text, title):
		return
	if OS.get_name() == "Android" and _share_on_android(text, title):
		return
	OS.shell_open(whatsapp_url(text))


static func whatsapp_url(text: String) -> String:
	return "https://wa.me/?text=" + text.uri_encode()


## An intent: URI for Intent.parseUri that shares the text as plain text.
static func android_intent_uri(text: String) -> String:
	return "intent:#Intent;action=android.intent.action.SEND;type=text/plain;S.android.intent.extra.TEXT=%s;end" \
		% text.uri_encode()


static func _share_on_web(text: String, title: String) -> bool:
	var navigator := JavaScriptBridge.get_interface("navigator")
	if navigator == null or navigator.share == null:
		return false
	var data: JavaScriptObject = JavaScriptBridge.create_object("Object")
	data.title = title
	data.text = text
	# The promise rejects when the player closes the sheet; that's fine, but
	# needs a handler so the browser doesn't log it as an error.
	var ignore_error := JavaScriptBridge.create_callback(func(_args: Array) -> void: pass)
	_web_callbacks.append(ignore_error)
	navigator.share(data).catch(ignore_error)
	return true


static func _share_on_android(text: String, title: String) -> bool:
	if not Engine.has_singleton("AndroidRuntime"):
		return false
	var activity: Variant = Engine.get_singleton("AndroidRuntime").getActivity()
	var intent_class := JavaClassWrapper.wrap("android.content.Intent")
	if activity == null or intent_class == null:
		return false
	# Static methods only: Intent.parseUri builds the ACTION_SEND intent and
	# Intent.createChooser wraps it in the system share sheet.
	var intent: Variant = intent_class.parseUri(android_intent_uri(text), 0)
	if intent == null:
		return false
	var chooser: Variant = intent_class.createChooser(intent, title)
	if chooser == null:
		return false
	activity.startActivity(chooser)
	return true
