extends "res://tests/test_case.gd"

const CODE := "SLT1C.AbC+/9=="


func test_invite_message_ends_with_code_and_mentions_web_version() -> void:
	var message := Share.invite_message(CODE)
	assert_true(message.ends_with("\n\n" + CODE))
	assert_true(message.contains(Share.WEB_URL))


func test_whatsapp_url_encodes_the_text() -> void:
	var url := Share.whatsapp_url("Oi! a+b/c=\nfim")
	assert_eq(url, "https://wa.me/?text=Oi%21%20a%2Bb%2Fc%3D%0Afim")


func test_android_intent_uri() -> void:
	var uri := Share.android_intent_uri("a+b\nc")
	assert_eq(uri, "intent:#Intent;action=android.intent.action.SEND;type=text/plain;S.android.intent.extra.TEXT=a%2Bb%0Ac;end")
