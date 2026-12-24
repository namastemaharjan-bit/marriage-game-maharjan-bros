class_name Voice
extends RefCounted

## Voice-chat audio helpers. Captured frames (float stereo at the audio mix
## rate) are converted to 16 kHz mono 16-bit PCM for sending, and back for
## playback.

const SAMPLE_RATE := 16000

## Seconds of audio in a PCM packet.
static func packet_seconds(pcm: PackedByteArray) -> float:
	return (pcm.size() / 2.0) / SAMPLE_RATE


## Resamples captured stereo float frames down to mono 16-bit PCM.
static func downsample(frames: PackedVector2Array, from_rate: float) -> PackedByteArray:
	var out := PackedByteArray()
	if frames.is_empty() or from_rate <= 0.0:
		return out
	var ratio := from_rate / SAMPLE_RATE
	var i := 0.0
	var window := maxi(1, int(ratio))
	while i + ratio <= frames.size():
		var start := int(i)
		var sum := 0.0
		var count := 0
		for k in window:
			var idx := start + k
			if idx >= frames.size():
				break
			sum += (frames[idx].x + frames[idx].y) * 0.5
			count += 1
		var mono := sum / maxi(1, count)
		var offset := out.size()
		out.resize(offset + 2)
		out.encode_s16(offset, int(clampf(mono, -1.0, 1.0) * 32767.0))
		i += ratio
	return out


## Converts 16-bit mono PCM to stereo float frames for playback.
static func pcm_to_frames(pcm: PackedByteArray) -> PackedVector2Array:
	var frames := PackedVector2Array()
	var n := pcm.size() / 2
	frames.resize(n)
	for i in n:
		var f := pcm.decode_s16(i * 2) / 32768.0
		frames[i] = Vector2(f, f)
	return frames
