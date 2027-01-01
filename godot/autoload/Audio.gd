## Autoload. Plays a named game moment. Built on the same principle as
## autoload/Art.gd: the game is fully playable with zero audio files present,
## a missing sound is silence rather than an error, and it improves piece by
## piece as real audio lands.
##
## THE SOUNDS THAT SHIP ARE PLACEHOLDERS. They are made by arithmetic out of the
## things on the table (tests/gen_sounds.py, tests/gen_music.py), nobody has
## listened to them, and they are meant to be replaced. Every entry in
## data/base/sounds.json carries a `status` for that reason, and
## docs/SOUND_GUIDE.md is the composer-facing half of this.
##
## HOW A MOMENT GETS HERE, three ways:
##
##   somebody says so       Audio.play("card_lay"), from the screen it happens on
##   Feel says so           an entry in data/base/feel.json with a `sound`: what sparks
##                          or shakes is heard on the same instant, from one list
##   this file notices      what no screen announces: somebody walking in, a card put
##                          back, a page of the Minitel. See "WHAT IS NOTICED"
##
## The registry rides the ordinary mod pipeline (a "sounds" dict category), so
## a mod repoints a sound the same way it overrides a card, and a mod adding
## its own event just adds a key.
extends Node

const AUDIO_ROOT := "res://assets/audio/"

## WHAT A CUE'S `status` MAY SAY. The authority: both registries are checked
## against this and so is docs/SOUND_GUIDE.md, because the vocabulary was
## written down in three places and two of them already disagreed — the guide
## offered "placeholder or final" while music.json's own comment offered
## "placeholder | wip | final". A composer reading the guide would have had no
## word for the take that exists but is not the one that ships.
const STATUSES := {
	"placeholder": "a synthesised stand-in from tests/gen_sounds.py, meant to be replaced",
	"wip": "a real recording, but not the one that ships",
	"final": "delivered",
}

## The status that means NOBODY HAS MADE THIS YET, and the answer assumed for an
## entry that does not say. Conservative on purpose, the same way Art.UNDELIVERED
## is "missing": a cue that forgets to declare itself is counted as outstanding
## work rather than quietly credited as finished.
const UNDELIVERED := "placeholder"

## The moments the game can announce, and what each one is FOR. This is the
## authority: data/base/sounds.json must cover exactly these keys and no
## others, which tests/test_audio.gd asserts — otherwise a renamed event would
## silently stop playing, and a registry entry for an event nobody fires would
## sit there looking like it worked.
const EVENTS := {
	"card_draw": "a card arriving in hand — fires once per card dealt",
	"card_lay": "a card leaving the hand for the table",
	"card_raise": "a card standing up under the pointer, to be read",
	"card_back": "the last card taken back off the table",
	"card_discard": "the hand being swept at the end of a reading",
	"card_link": "read out: a card carrying on the line. One note, that climbs as the line does",
	"card_pierce": "read out: a card going straight through their denial",
	"wall_hold": "read out: their denial holding — not a no, a not yet",
	"ember": "read out: a ONCE card spoken for good",
	"reading_resolve": "a reading being read — the one moment that should feel like an event",
	"reading_held": "the same moment, when nothing gets through to them",
	"light_runs": "light on its way down the crack in their face",
	"sitter_win": "they go home whole",
	"sitter_lose": "they leave as they came",
	"door_open": "the door behind them, letting somebody in or out",
	"door_shut": "and closing again",
	"unfold": "a paper person opening in the doorway, or getting up",
	"step": "a paper foot on the floor",
	"sit": "somebody coming down into the chair",
	"sip": "your own cup: off the saucer, a breath, and back",
	"cup": "a cup put down for somebody",
	"coat": "their coat going up on the hook",
	"petals": "the light coming down in petals, behind somebody mended",
	"chair": "the chair, kicked over",
	"coin": "centimes changing hands",
	"mark_on": "a mark coming onto your hand, to stay",
	"note_found": "a scrap of paper with a Minitel code on it",
	"burn": "a card going in the fire, by choice",
	"minitel_page": "a page coming down the line",
	"knock": "somebody at the front door — the sound the whole run is counted in",
	"ui_move": "keyboard/gamepad focus moving between things",
	"ui_press": "a button or row being activated",
}

## How many sounds may overlap. A hand of five cards deals five draws in a
## row, so one player would cut off four of them; and somebody walks out while the tune
## they leave to is still ringing.
const VOICES := 12

## Which moments play on the "UI" bus; everything else plays on "SFX". The
## split is what makes the two volume sliders worth having — a keyboard player
## hears ui_move on every single focus change, and being able to turn that down
## without losing the game's sounds is the point. An event missing from here
## goes to SFX, the right default for a sound a mod added.
const UI_EVENTS := ["ui_move", "ui_press"]

## THE LOOPING HALF. `play()` above is for moments; these two channels are for
## the things that carry on — the score, and the room you are sitting in.
##
## ONE AT A TIME PER CHANNEL, and a change is a crossfade rather than a cut: the
## old track fades down while the new one comes up, both over the incoming
## track's `fade` seconds. Asking for what is already playing does nothing at
## all, which is what makes it safe to call from a screen's _ready() — every
## screen announces what it wants and only a real change costs anything.
##
## THE SAME CONTRACT AS play(): an unknown cue, a missing file and an empty
## registry are silence. The game is playable with no music at all, which is
## exactly the state it ships in today.
const CHANNELS := {"music": "MUSIC", "ambience": "AMBIENCE"}

## What each channel is playing, by cue name. Read by tests and by the cue
## logic; "" means nothing.
var playing: Dictionary = {"music": "", "ambience": ""}

var _loops: Dictionary = {}
var _fades: Dictionary = {}

## Which of a channel's two players is the audible one. Tracked explicitly
## rather than worked out from their volumes: a fade is a tween, so between the
## call and the next frame both players still read -60 dB and "whichever is
## louder" picks the same one twice — which restarts the track it was supposed
## to be fading out of and never brings the other one up.
var _at: Dictionary = {}


## Every event this has actually played, and how many times. Kept because a
## headless test has no ears: "the door knocks even with animation turned off"
## is a real promise (turning motion off should not make the game go quiet) and
## there was no way to assert it. Costs one dictionary entry per event.
var played: Dictionary = {}


var _players: Array[AudioStreamPlayer] = []
var _next := 0
var _cache: Dictionary = {}

## What each voice last played, and when each moment last sounded, in ms.
var _voiced: Array = []
var _last_at: Dictionary = {}
## Which take of each moment came last, so that it is never the same twice running.
var _take: Dictionary = {}
## How far up its scale a moment that climbs has got.
var _rung: Dictionary = {}
## Its own dice. The game's are pinned by a seed, and how a card sounded must not
## change which one is drawn next.
var _dice := RandomNumberGenerator.new()

## A BROWSER PLAYS NOTHING UNTIL IT HAS BEEN TOUCHED, and it keeps what was asked for
## meanwhile: the first tap would let go everything the menu had said, at once.
var _awake := not OS.has_feature("web")


func _ready() -> void:
	# Re-sync whenever content is rebuilt; see Content.reloaded.
	Content.reloaded.connect(reload)
	for i in VOICES:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)
		_voiced.append(["", 0])
	set_process_input(not _awake)
	# Two players per looping channel, so a crossfade has something to fade out
	# of and something to fade into. Named, so a test can find them.
	for channel in CHANNELS:
		var pair: Array[AudioStreamPlayer] = []
		for i in 2:
			var p := AudioStreamPlayer.new()
			p.name = "%s_%d" % [channel, i]
			p.bus = CHANNELS[channel]
			p.volume_db = -60.0
			add_child(p)
			pair.append(p)
		_loops[channel] = pair
		_at[channel] = 0

	# EXPLICITLY, not through the signal above. Content is earlier in the
	# autoload order, so it has already loaded and already emitted `reloaded` by
	# the time this runs — connecting to a signal that has finished firing means
	# reload() does not happen at boot at all. That was harmless while it only
	# cleared an empty cache, and is not harmless now that it is also the check.
	_say_what_does_not_resolve()
	# The autoloads this one listens to come after it.
	_listen_to_the_others.call_deferred()


## Drops every cached stream, so a mod repointing a sound takes effect on the
## next play rather than at the next launch. Wired to Content.reloaded in
## _ready(), so no caller has to remember it.
func reload() -> void:
	_cache.clear()
	_say_what_does_not_resolve()


## A CUE THE REGISTRY LISTS AND NOTHING CAN PLAY IS WORTH ONE LINE.
##
## The missing-file contract at the top of this file is deliberate and stays:
## the game must run with no audio at all. But "a missing file is silence"
## quietly covers a second case it was never meant to — a cue that IS supposed
## to have a file, whose file the build did not carry — and that case is
## indistinguishable from working, by design, in the one place it matters most.
##
## So the contract keeps its promise at PLAY time and this says so once at LOAD
## time. tests/run_all.sh and tests/smoke_export.sh both fail on an unexpected
## warning, which means the exported artefact is now checked for this too.
func _say_what_does_not_resolve() -> void:
	var quiet: Array[String] = []
	# Kept as they load, so that nothing is read off the disk at the moment it is due.
	for event in Content.sounds:
		for take in takes_of(event, Content.sounds[event]).size():
			if _stream_for(event, Content.sounds[event], take) == null:
				quiet.append(event if take == 0 else "%s (take %d)" % [event, take + 1])
	for cue in Content.music:
		if _loop_stream(cue, Content.music[cue]) == null:
			quiet.append(cue)
	_from_feel = {}
	for moment in Content.feel:
		var said := str((Content.feel[moment] as Dictionary).get("sound", ""))
		if said == "":
			continue
		_from_feel[moment] = said
		if not Content.sounds.has(said):
			quiet.append("%s, which feel.json asks for at '%s'" % [said, moment])
	if not quiet.is_empty():
		push_warning("[Audio] %d registered cue(s) resolve to no file and will be silent: %s"
			% [quiet.size(), ", ".join(quiet)])


## Plays `event`, `quieter` dB from what the registry says. Unknown events, missing
## files and an empty registry are all silence — never an error, never a crash.
##
## NOT EVERY TIME IT IS ASKED. What the registry may say of a moment, beyond its file:
##
##   takes         how many recordings there are of it: never the same twice running
##   pitch_jitter  how far each play is bent from the last
##   gap           seconds in which a second one is not heard. A reading is announced as
##                 it lands and again as the screen changes, and it is one reading
##   over          what it stands in for, if that began on the same touch: a card laid is
##                 not a button pressed AND a card laid
##   climb         semitones, one further along at each play until it has rested
##                 (CLIMB_RESTS): a line that holds together goes up
func play(event: String, quieter: float = 0.0) -> void:
	if event == "reading_resolve" and _reaches_nobody():
		event = "reading_held"
	var now := Time.get_ticks_msec()
	var rec: Dictionary = Content.sounds.get(event, {})
	var gap := float(rec.get("gap", 0.0)) * 1000.0
	if _last_at.has(event) and now - int(_last_at[event]) < gap:
		return
	var rested: bool = now - int(_last_at.get(event, -100000)) > CLIMB_RESTS * 1000.0
	_last_at[event] = now
	played[event] = int(played.get(event, 0)) + 1
	_what_comes_of(event)
	if rec.is_empty() or not _awake:
		return
	var stream: AudioStream = _stream_for(event, rec, _pick_take(event, rec))
	if stream == null:
		return
	for i in _players.size():
		if now - int(_voiced[i][1]) <= SAME_TOUCH and _voiced[i][0] in rec.get("over", []):
			_players[i].stop()
	var p := _players[_next]
	_voiced[_next] = [event, now]
	_next = (_next + 1) % _players.size()
	# Set per play, not once per player: voices are reused round-robin, so a
	# voice has to carry the bus of whatever it is playing right now.
	p.bus = "UI" if UI_EVENTS.has(event) else "SFX"
	p.stream = stream
	p.volume_db = float(rec.get("gain_db", 0.0)) - quieter
	var jitter := float(rec.get("pitch_jitter", 0.0))
	p.pitch_scale = 1.0 if jitter <= 0.0 else _dice.randf_range(1.0 - jitter, 1.0 + jitter)
	var climb: Array = rec.get("climb", [])
	if not climb.is_empty():
		_rung[event] = 0 if rested else mini(int(_rung.get(event, -1)) + 1, climb.size() - 1)
		p.pitch_scale *= pow(2.0, float(climb[_rung[event]]) / 12.0)
	p.play()


## Two sounds this close together, in ms, came from one touch of the hand.
const SAME_TOUCH := 60
## A line read out slowly is still one line; the next reading is another.
const CLIMB_RESTS := 2.6


func _pick_take(event: String, rec: Dictionary) -> int:
	var n := takes_of(event, rec).size()
	if n < 2:
		return 0
	var last := int(_take.get(event, -1))
	var take := _dice.randi_range(0, n - 1) if last < 0 else (last + _dice.randi_range(1, n - 1)) % n
	_take[event] = take
	return take


## Whether the reading on the table is all held off. Asked as it is announced, which is
## before Run.read_it() has cleared it away.
func _reaches_nobody() -> bool:
	var f: Dictionary = Run.state.get("f", {})
	return not f.is_empty() and Run.state.get("res", {}).is_empty() \
			and int(Rules.simulate(Run.run_ctx(), f).get("applied", 0)) <= 0


func _stream_for(event: String, rec: Dictionary, take: int = 0) -> AudioStream:
	var key := event if take == 0 else "%s#%d" % [event, take]
	if _cache.has(key):
		return _cache[key]
	var stream: AudioStream = _load_stream(takes_of(event, rec)[take])
	_cache[key] = stream
	return stream


## Every recording of `event`, as paths: `card_lay`, then `card_lay_2`, `card_lay_3`, as
## many as its `takes` says. One that names its own `file` has that one.
func takes_of(event: String, rec: Dictionary) -> Array[String]:
	var out: Array[String] = [sound_path(event, rec)]
	if str(rec.get("file", "")) == "":
		for i in range(2, int(rec.get("takes", 1)) + 1):
			out.append(_resolve("", "%s_%d" % [event, i], [".wav"]))
	return out


## WHERE A CUE'S AUDIO LIVES, as a path, whether or not anything is there.
##
## Split out of the two loaders so that tests/test_audio.gd can reconcile the
## files on disk against the registries by ASKING THE GAME WHERE IT LOOKS rather
## than keeping its own copy of the naming rule. A second copy of a convention is
## exactly how a delivered file ends up in a folder nothing ever reads: the copy
## in the test would agree with the file and the game would still be silent.
func sound_path(event: String, rec: Dictionary) -> String:
	return _resolve(str(rec.get("file", "")), event, [".wav"])


## The same for a looping cue, which may also arrive as an .ogg — a three-minute
## track is worth compressing and a half-second door knock is not.
func loop_path(cue: String, rec: Dictionary) -> String:
	return _resolve(str(rec.get("file", "")), cue, [".ogg", ".wav"])


## `file` wins if the entry states one: a res:// or user:// path is taken as-is
## (that is how a mod points at its own folder), a bare filename resolves under
## assets/audio/. With no `file`, the cue's own name plus each extension in turn,
## the first that exists — and the FIRST OF THE LIST when none does, so a caller
## reporting the gap names the file somebody was supposed to deliver instead of
## an empty string.
func _resolve(file: String, cue_name: String, extensions: Array) -> String:
	if file != "":
		if file.begins_with("res://") or file.begins_with("user://"):
			return file
		return AUDIO_ROOT + file
	for ext in extensions:
		var path: String = AUDIO_ROOT + cue_name + str(ext)
		if FileAccess.file_exists(path) or ResourceLoader.exists(path):
			return path
	return AUDIO_ROOT + cue_name + str(extensions[0])


## COUNTS BY STATUS across both registries — the one-shots and the loops are one
## body of work to whoever is making them, and the credits screen says so in one
## line. Same shape as Art.status_summary(), and read by the same code.
func status_summary() -> Dictionary:
	var out := {}
	for registry in [Content.sounds, Content.music]:
		for key in registry:
			var rec = registry[key]
			var st := UNDELIVERED
			if rec is Dictionary:
				st = str(rec.get("status", UNDELIVERED))
			out[st] = int(out.get(st, 0)) + 1
	return out


## Decodes an audio file from BYTES rather than going through load().
##
## load() only works for assets the editor has imported — it needs the .import
## file and the pre-converted resource in .godot/imported/. That is fine for
## something baked into an export and useless for everything else: a sound a
## mod ships in user://mods/ has never been near the editor and never will be,
## and neither has a file a composer has just dropped into assets/audio/. Going
## through the bytes makes both work, and makes "drop a file in and it plays"
## true rather than nearly true.
func _load_stream(path: String) -> AudioStream:
	if not FileAccess.file_exists(path):
		return _imported(path)
	match path.get_extension().to_lower():
		"wav":
			return _load_wav(path)
		"ogg":
			return AudioStreamOggVorbis.load_from_file(path)
		"mp3":
			var mp3 := AudioStreamMP3.new()
			mp3.data = FileAccess.get_file_as_bytes(path)
			return mp3 if not mp3.data.is_empty() else null
	push_warning("[Audio] %s is not a format this loads (wav, ogg, mp3)." % path)
	return null


## THE OTHER HALF OF THE PROMISE, and the half that was missing.
##
## Reading bytes is what makes a file dropped into assets/audio/ — or shipped by
## a mod in user://mods/ — play without going near the editor. It is also why
## THE SHIPPED GAME HAD NO SOUND AT ALL. An export does not carry the .wav: the
## importer converts it, the pack holds assets/audio/coin.wav.import and a
## .sample under .godot/imported/, and assets/audio/coin.wav itself is not in
## there. So FileAccess.file_exists() was false for all seventeen cues, and the
## missing-file contract at the top of this file turned that into silence —
## exactly as designed, for a case it was never meant to cover.
##
## Nothing caught it because the suite runs from the source tree, where the .wav
## is a real file. It was found by listing what the exported binary actually
## contains and comparing that with what the game asks for at runtime.
##
## Not fixable in the build: `include_filter` does not force the raw form of a
## file the importer already handles, `.gdignore` takes it out of the export
## altogether, and the `importer="keep"` sidecar is in .gitignore as a
## regenerated file, so it would not survive a clone. It belongs here anyway —
## the imported resource IS the file, in the form that build carries.
func _imported(path: String) -> AudioStream:
	if not ResourceLoader.exists(path):
		return null
	var res = ResourceLoader.load(path)
	return res if res is AudioStream else null


## Minimal RIFF/WAVE reader — enough for uncompressed PCM, which is what every
## tool exports by default and what AudioStreamWAV wants anyway. Anything it
## does not understand returns null and is therefore silent, per the contract
## at the top of this file.
func _load_wav(path: String) -> AudioStreamWAV:
	var bytes := FileAccess.get_file_as_bytes(path)
	if bytes.size() < 44 or bytes.slice(0, 4).get_string_from_ascii() != "RIFF" \
			or bytes.slice(8, 12).get_string_from_ascii() != "WAVE":
		push_warning("[Audio] %s is not a RIFF/WAVE file." % path)
		return null

	var channels := 0
	var rate := 0
	var bits := 0
	var pcm := PackedByteArray()
	var at := 12
	while at + 8 <= bytes.size():
		var id := bytes.slice(at, at + 4).get_string_from_ascii()
		var size := bytes.decode_u32(at + 4)
		var body := at + 8
		if id == "fmt ":
			if bytes.decode_u16(body) != 1:
				push_warning("[Audio] %s is compressed WAV; only PCM is read." % path)
				return null
			channels = bytes.decode_u16(body + 2)
			rate = bytes.decode_u32(body + 4)
			bits = bytes.decode_u16(body + 14)
		elif id == "data":
			pcm = bytes.slice(body, min(body + size, bytes.size()))
		# Chunks are word-aligned: an odd size carries a pad byte.
		at = body + size + (size & 1)

	if pcm.is_empty() or channels < 1 or channels > 2 or rate <= 0:
		push_warning("[Audio] %s has no usable PCM data." % path)
		return null
	var stream := AudioStreamWAV.new()
	match bits:
		8:
			stream.format = AudioStreamWAV.FORMAT_8_BITS
		16:
			stream.format = AudioStreamWAV.FORMAT_16_BITS
		_:
			push_warning("[Audio] %s is %d-bit; only 8- and 16-bit PCM are read." % [path, bits])
			return null
	stream.mix_rate = rate
	stream.stereo = channels == 2
	stream.data = pcm
	return stream


## Puts `cue` on `channel` ("music" or "ambience"), crossfading from whatever is
## there. An empty cue fades the channel out and leaves it empty.
##
## Idempotent on purpose — see the CHANNELS comment. Called from Nav for every
## screen change, so the common case is "already playing this" and has to cost
## nothing.
func play_loop(channel: String, cue: String) -> void:
	if not CHANNELS.has(channel):
		push_warning("[Audio] no such channel '%s'" % channel)
		return
	if str(playing.get(channel, "")) == cue:
		return
	var rec: Dictionary = Content.music.get(cue, {}) if cue != "" else {}
	if cue != "" and rec.is_empty():
		# A cue nobody has written a track for yet: leave what is playing alone
		# rather than dropping to silence, which is the wrong half of "a missing
		# file changes nothing".
		return
	playing[channel] = cue
	var pair: Array = _loops.get(channel, [])
	if pair.size() < 2:
		return

	var stream: AudioStream = null
	if cue != "":
		stream = _loop_stream(cue, rec)
		if stream == null:
			playing[channel] = ""
	var seconds := float(rec.get("fade", 2.0))
	var gain := float(rec.get("gain_db", -14.0))

	# The one that is up goes down; the other one takes the new track.
	var at: int = int(_at.get(channel, 0))
	var out: AudioStreamPlayer = pair[at]
	var into: AudioStreamPlayer = pair[1 - at]
	_at[channel] = 1 - at
	_fade(channel + "_out", out, -60.0, seconds, true)
	if stream != null:
		into.stream = stream
		into.volume_db = -60.0
		into.play()
		_fade(channel + "_in", into, gain, seconds, false)
	_set_layers()


func music(cue: String) -> void:
	play_loop("music", cue)


func ambience(cue: String) -> void:
	play_loop("ambience", cue)


## Silences both channels — the one thing a hard cut is right for, since it is
## used when the game is going away.
func hush() -> void:
	for channel in CHANNELS:
		play_loop(channel, "")


func _fade(key: String, player: AudioStreamPlayer, to_db: float, seconds: float, stop_after: bool) -> void:
	var old: Tween = _fades.get(key, null)
	if old != null and old.is_valid():
		old.kill()
	# INSTANT when the player has asked for no motion, the same rule every other
	# animation in the game follows — somebody who turned animation off did not
	# ask for three seconds of fade either.
	# The setting read directly, not through UIKit.motion_off(): an autoload
	# cannot preload a scene script (see Content.gd's header), and this is the
	# same one line that function is.
	if seconds <= 0.0 or Settings.animation_scale() <= 0.01:
		player.volume_db = to_db
		if stop_after:
			player.stop()
		return
	var tween := create_tween()
	tween.tween_property(player, "volume_db", to_db, seconds)
	if stop_after:
		tween.tween_callback(player.stop)
	_fades[key] = tween


## A looping stream. Same loader as the one-shots, plus the loop itself: a WAV
## has to be TOLD to loop (Godot defaults it off), and an .ogg carries its own
## loop flag which this sets for the same reason.
func _loop_stream(cue: String, rec: Dictionary) -> AudioStream:
	var key := "loop:" + cue
	if _cache.has(key):
		return _cache[key]
	var stream := _load_stream(loop_path(cue, rec))
	if stream != null and bool(rec.get("loop", true)):
		if stream is AudioStreamWAV:
			var wav: AudioStreamWAV = stream
			wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
			wav.loop_begin = 0
			wav.loop_end = 0
		elif stream is AudioStreamOggVorbis:
			(stream as AudioStreamOggVorbis).loop = true
		elif stream is AudioStreamMP3:
			(stream as AudioStreamMP3).loop = true
	_cache[key] = stream
	return stream


# ── WHAT PLAYS OVER A CUE, AND FOLLOWS THEM ──────────────────────────────
#
# An entry in data/base/music.json with a `with` is not a track of its own: it plays
# while any cue it names does, begun on the same instant, so two files of one length stay
# in step. How loud it is, is how mended whoever sits there is: from `least` of itself at
# nothing to all of itself at whole. That is the whole of the "adaptive" score: one more
# player, and a volume.

## Seconds for the sound of them to come most of the way to where they are now.
const WARMS_IN := 1.8

## By cue: {"player", "gain", "least", "up"}, `up` being 0..1 of the fade in or out.
var _layers: Dictionary = {}
## What the layers have got to, on their way to how_they_are().
var _warm := 0.0


## 0..1, how mended whoever is at the table is; nobody there is 0.
func how_they_are() -> float:
	var res: Dictionary = Run.state.get("res", {})
	if not res.is_empty():
		return 1.0 if str(res.get("kind", "")) == "win" else 0.0
	var f: Dictionary = Run.state.get("f", {})
	return clampf(float(f.get("hp", 0)) / maxf(1.0, float(f.get("max", 1))), 0.0, 1.0)


## Starts the layers of what is playing now and lets the others go.
func _set_layers() -> void:
	for cue in Content.music:
		var rec: Dictionary = Content.music[cue]
		if not rec.has("with"):
			continue
		var on := false
		for channel in playing:
			on = on or str(playing[channel]) != "" and str(playing[channel]) in rec["with"]
		var layer: Dictionary = _layers.get(cue, {})
		if layer.is_empty():
			if not on:
				continue
			var stream := _loop_stream(cue, rec)
			if stream == null:
				continue
			var p := AudioStreamPlayer.new()
			p.name = "layer_" + str(cue)
			p.bus = CHANNELS.get(str(rec.get("kind", "music")), "MUSIC")
			p.volume_db = -60.0
			p.stream = stream
			add_child(p)
			layer = {"player": p, "up": 0.0}
			_layers[cue] = layer
		if on and not bool(layer.get("on", false)):
			(layer["player"] as AudioStreamPlayer).play()
		layer["on"] = on
		layer["fade"] = maxf(0.05, float(rec.get("fade", 2.0)))
		layer["gain"] = float(rec.get("gain_db", -14.0))
		layer["least"] = float(rec.get("least", 0.0))


func _follow(delta: float) -> void:
	if _layers.is_empty():
		return
	var still := Settings.animation_scale() <= 0.01
	_warm = how_they_are() if still else lerpf(_warm, how_they_are(), 1.0 - exp(-delta / WARMS_IN))
	for cue in _layers:
		var layer: Dictionary = _layers[cue]
		var p: AudioStreamPlayer = layer["player"]
		if not p.playing:
			continue
		var to := 1.0 if layer["on"] else 0.0
		layer["up"] = to if still else move_toward(float(layer["up"]), to, delta / float(layer["fade"]))
		var amount := float(layer["up"]) * lerpf(float(layer["least"]), 1.0, _warm)
		p.volume_db = float(layer["gain"]) + linear_to_db(maxf(amount, 0.001))
		if not layer["on"] and float(layer["up"]) <= 0.0:
			p.stop()


# ── WHAT IS NOTICED ──────────────────────────────────────────────────────
#
# Moments no screen announces. Each is read off something that is already there and is
# the truth of it: the game's own state, or the one thing a screen keeps about itself.
# Everything here is a comparison with the frame before, and it speaks when they differ.

## Screens that keep a thing worth hearing change: [what it is called there, the moment,
## whether the screen opening is one too]. tests/test_audio.gd checks that they still do.
const WATCHED := {
	"res://scenes/Reading.tscn": [["_up", "card_raise", false]],
	"res://scenes/PickScreen.tscn": [["_burning", "burn", false]],
	"res://scenes/MinitelScreen.tscn": [["_page", "minitel_page", true], ["_last", "minitel_page", false]],
}
## A screen settles for this long before a change on it is somebody's doing: a reading is
## rebuilt at every card, and picks one up by itself.
const SETTLES := 0.25

## SOMEBODY COMES IN, on Feel.clock from the moment their screen opens: [seconds, moment,
## how much quieter]. The steps fall where Sitter.gd's _walk() puts a foot down, and the
## last of it is over by Sitter.ARRIVE.
const COMES_IN := [[0.0, "door_open", 0.0], [0.05, "unfold", 0.0], [0.46, "step", 3.0], [0.62, "step", 1.5], [0.86, "sit", 0.0], [0.94, "door_shut", 5.0]]

## Which moments are heard because Feel had them, by Feel's name for each.
var _from_feel: Dictionary = {}
var _felt: Dictionary = {}

## What is still to be heard: [when, on Feel.clock, moment, quieter, the screen it belongs
## to]. Whoever leaves a screen leaves its sounds; 0 belongs to none, and -1 to whichever
## is there on the next frame, for what is asked while a screen is still being built.
var _due: Array = []

var _screen := 0
var _opened := 0.0
var _seen_there: Dictionary = {}
var _visit := ""
var _run_was: Dictionary = {}


func _input(event: InputEvent) -> void:
	if event.is_pressed() and not event is InputEventMouseMotion:
		_awake = true
		set_process_input(false)


func _process(delta: float) -> void:
	_follow(delta)
	_hear_feel()
	_look()
	_say_what_is_due()


func _listen_to_the_others() -> void:
	Run.state_changed.connect(_look_at_the_run)
	# One found as somebody goes home waits for the end of their tune.
	Minitel.heard.connect(func(_code: String):
		if Run.state.get("res", {}).is_empty():
			play("note_found")
		else:
			later(2.2, "note_found"))


## `in_` seconds from now at the game's speed.
func later(in_: float, event: String, quieter: float = 0.0, screen: int = 0) -> void:
	_due.append([Feel.clock + in_, event, quieter, screen])


func _say_what_is_due() -> void:
	if _due.is_empty():
		return
	var left: Array = []
	var now: Array = []
	for d in _due:
		if int(d[3]) == -1:
			d[3] = _screen
		if int(d[3]) != 0 and int(d[3]) != _screen:
			continue
		(now if Feel.clock >= float(d[0]) else left).append(d)
	_due = left
	for d in now:
		play(d[1], d[2])


## Feel keeps when each of its moments last happened.
func _hear_feel() -> void:
	for moment in _from_feel:
		var at = Feel._when.get(moment)
		if at != null and _felt.get(moment) != at:
			_felt[moment] = at
			play(_from_feel[moment])


## What follows from a moment by itself.
func _what_comes_of(event: String) -> void:
	if Settings.animation_scale() <= 0.01:
		return
	match event:
		"reading_resolve":
			later(float(_sitter().get("RUN", 0.28)), "light_runs")
		"sitter_win":
			_goes_out(_sitter().get("HOME", [1.75, 1.25]), 3, 0.0)
		"sitter_lose":
			_goes_out(_sitter().get("AWAY", [0.75, 1.75]), 4, 4.0)


## Somebody gets up and goes out: `plan` is when, and how long the walk is.
func _goes_out(plan: Array, strides: int, quieter: float) -> void:
	var up := float(plan[0])
	var walk := float(plan[1])
	later(up, "unfold", 6.0 + quieter, -1)
	for i in range(1, strides + 1):
		later(up + walk * footfall(float(i) / strides), "step", quieter + 2.0 * i / strides, -1)
	later(up + walk - 0.35, "door_open", 3.0 + quieter, -1)
	later(up + walk + 0.62, "door_shut", 3.0 + quieter, -1)


## When, 0..1 of a walk, somebody is `way` 0..1 along it. They start and stop gently
## (smoothstep, in Sitter.gd), so their feet do not fall evenly, and this is that undone.
static func footfall(way: float) -> float:
	return 0.5 - sin(asin(1.0 - 2.0 * way) / 3.0)


## Their timings, from the script that moves them: a second copy would drift.
func _sitter() -> Dictionary:
	return (load("res://scenes/Sitter.gd") as GDScript).get_script_constant_map()


## The screen that is up, against the frame before.
func _look() -> void:
	var there := get_tree().current_scene
	if there == null:
		return
	var path := there.scene_file_path
	var fresh := there.get_instance_id() != _screen
	if fresh:
		_screen = there.get_instance_id()
		_opened = Feel.world
		_seen_there = {}
		if path == "res://scenes/Reading.tscn":
			_somebody_new()
	for w in WATCHED.get(path, []):
		var now = _short_of(there.get(w[0]))
		var before = _seen_there.get(w[0])
		_seen_there[w[0]] = now
		if fresh:
			if w[2]:
				play(w[1])
		elif now != before and (w[2] or now) and Feel.world - _opened >= SETTLES:
			play(w[1])


## A value small enough to keep and compare, and that outlives what it was read off.
static func _short_of(v: Variant) -> Variant:
	if v is Object:
		return (v as Object).get_instance_id() if is_instance_valid(v) else 0
	if v is Dictionary:
		return "%s %s" % [v.get("kind", ""), v.get("code", "")] if not (v as Dictionary).is_empty() else ""
	return v if v != null else 0


func _somebody_new() -> void:
	var f: Dictionary = Run.state.get("f", {})
	var visit := "%s %s" % [Run.visit(), f.get("sitter", {}).get("name", "")]
	if f.is_empty() or visit == _visit:
		return
	_visit = visit
	if Settings.animation_scale() <= 0.01:
		# They are simply there. The chair still says so.
		play("sit")
		return
	for c in COMES_IN:
		later(c[0], c[1], c[2], _screen)


## The run, against what it was before the last thing done in it.
func _look_at_the_run() -> void:
	var st: Dictionary = Run.state
	var f: Dictionary = st.get("f", {})
	var now := {"evening": [Run.evening, st.get("seed", "")], "marks": st.get("marks", []).size(), "step": [st.get("night", 0), st.get("step", 0), f.get("turn", 0)],
		"laid": f.get("cross", []).size(), "held": f.get("hand", []).size()}
	var was := _run_was
	_run_was = now
	if was.is_empty() or was["evening"] != now["evening"]:
		return
	if now["marks"] > was["marks"]:
		# Off a hard one, it comes while they are still getting up: after the tune.
		later(0.0 if st.get("res", {}).is_empty() else 2.4, "mark_on")
	if now["step"] == was["step"] and now["laid"] == was["laid"] - 1 and now["held"] > was["held"]:
		play("card_back")
