class_name DeviceTts
extends RefCounted
## Ponte fina com o sintetizador do sistema (DisplayServer.tts_*).
## O projeto precisa de `audio/general/text_to_speech` ligado.


func enabled() -> bool:
	return bool(ProjectSettings.get_setting("audio/general/text_to_speech", false)) and DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH)


func voices() -> Array:
	return DisplayServer.tts_get_voices()


func connect_events(done: Callable) -> void:
	if enabled():
		for e: DisplayServer.TTSUtteranceEvent in [DisplayServer.TTS_UTTERANCE_ENDED, DisplayServer.TTS_UTTERANCE_CANCELED]:
			DisplayServer.tts_set_utterance_callback(e, done)


func say(text: String, voice: String, volume: int, pitch: float, rate: float, id: int) -> void:
	DisplayServer.tts_speak(text, voice, volume, pitch, rate, id, false)


func speaking() -> bool:
	return DisplayServer.tts_is_speaking()


func stop() -> void:
	DisplayServer.tts_stop()


func pause() -> void:
	DisplayServer.tts_pause()


func resume() -> void:
	DisplayServer.tts_resume()
