extends RefCounted

# 声音的原料：每一样都是按采样点算出来的短波形，不带任何音频文件。
# 噪声用固定公式出，同一个位置每次算出来都一样，不碰随机数。

const MIX_RATE := 22050

# 每种声音多长、多大音量，都写在这里。
const LEN_WALK := 0.11
const LEN_RUN := 0.10
const LEN_CROUCH := 0.07
const LEN_DOOR := 0.40
const LEN_UNLOCK := 0.18
const LEN_THUD := 0.28
const LEN_POWER_DOWN := 1.00
const LEN_ALERT := 0.30
const LEN_GUNSHOT := 0.26
const WIN_NOTES := [523.25, 659.25, 783.99, 1046.50]
const LOSE_NOTES := [392.00, 311.13, 233.08]
const LEN_NOTE := 0.17
const LEN_NOTE_LOSE := 0.22

const AMP_WALK := 0.30
const AMP_RUN := 0.52
const AMP_CROUCH := 0.13
const AMP_DOOR := 0.34
const AMP_UNLOCK := 0.42
const AMP_THUD := 0.62
const AMP_POWER_DOWN := 0.34
const AMP_ALERT := 0.34
const AMP_GUNSHOT := 0.80
const AMP_NOTE := 0.32


static func build_all() -> Dictionary:
	return {
		"walk": _step(LEN_WALK, 118.0, AMP_WALK, 0.30),
		"run": _step(LEN_RUN, 92.0, AMP_RUN, 0.55),
		"crouch": _step(LEN_CROUCH, 155.0, AMP_CROUCH, 0.14),
		"door": _door(),
		"unlock": _unlock(),
		"thud": _thump(LEN_THUD, 58.0, AMP_THUD),
		"power_down": _power_down(),
		"alert": _alert(),
		"gunshot": _gunshot(),
		"win": _notes(WIN_NOTES, LEN_NOTE),
		"lose": _notes(LOSE_NOTES, LEN_NOTE_LOSE),
	}


# ---------- 小工具 ----------

static func _buf(seconds: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int(seconds * float(MIX_RATE)))
	out.fill(0.0)
	return out


static func _noise(i: int) -> float:
	# 固定公式出的噪声，-1 到 1，每次都一样。
	var x: float = sin(float(i) * 12.9898) * 43758.5453
	return (x - floor(x)) * 2.0 - 1.0


static func _to_wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		var v: int = int(round(clampf(samples[i], -1.0, 1.0) * 31000.0))
		bytes.encode_s16(i * 2, v)
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = MIX_RATE
	stream.stereo = false
	stream.data = bytes
	return stream


# ---------- 脚步、门、闸、警报、枪 ----------

static func _step(seconds: float, freq: float, amp: float, noise: float) -> AudioStreamWAV:
	# 一步踩地：低频闷响加一点沙沙，尾巴快快掉下去。
	var s := _buf(seconds)
	var n: int = s.size()
	for i in n:
		var t: float = float(i) / float(MIX_RATE)
		var p: float = float(i) / float(n)
		var env: float = pow(1.0 - p, 2.6)
		var tone: float = sin(TAU * freq * t * (1.0 - 0.25 * p))
		s[i] = (tone * (1.0 - noise) + _noise(i) * noise) * env * amp
	return _to_wav(s)


static func _door() -> AudioStreamWAV:
	# 开门：一声往下滑的木响，带点抖。
	var s := _buf(LEN_DOOR)
	var n: int = s.size()
	var phase: float = 0.0
	for i in n:
		var p: float = float(i) / float(n)
		var f: float = lerpf(520.0, 210.0, p) * (1.0 + 0.06 * sin(p * 38.0))
		phase += TAU * f / float(MIX_RATE)
		var env: float = sin(PI * minf(p * 1.6, 1.0)) * pow(1.0 - p, 1.4)
		var v: float = sin(phase) * 0.7 + _noise(i) * 0.3
		s[i] = v * env * AMP_DOOR
	return _to_wav(s)


static func _unlock() -> AudioStreamWAV:
	# 开锁：两下干脆的咔哒。
	var s := _buf(LEN_UNLOCK)
	var n: int = s.size()
	for i in n:
		var t: float = float(i) / float(MIX_RATE)
		var v: float = 0.0
		for at in [0.0, 0.085]:
			var d: float = t - at
			if d >= 0.0 and d < 0.05:
				var e: float = pow(1.0 - d / 0.05, 3.0)
				v += (sin(TAU * 1900.0 * d) * 0.6 + _noise(i) * 0.4) * e
		s[i] = v * AMP_UNLOCK
	return _to_wav(s)


static func _thump(seconds: float, freq: float, amp: float) -> AudioStreamWAV:
	# 拉闸那一记闷响：低频一下砸下去，尾巴拖短。
	var s := _buf(seconds)
	var n: int = s.size()
	for i in n:
		var t: float = float(i) / float(MIX_RATE)
		var p: float = float(i) / float(n)
		var env: float = pow(1.0 - p, 1.8)
		var f: float = freq * (1.0 + 1.4 * exp(-t * 26.0))
		s[i] = sin(TAU * f * t) * env * amp
	return _to_wav(s)


static func _power_down() -> AudioStreamWAV:
	# 断电的嗡一声：从高往低滑下去，越来越轻。
	var s := _buf(LEN_POWER_DOWN)
	var n: int = s.size()
	var phase: float = 0.0
	for i in n:
		var p: float = float(i) / float(n)
		var f: float = lerpf(300.0, 46.0, pow(p, 0.75))
		phase += TAU * f / float(MIX_RATE)
		var env: float = minf(p * 30.0, 1.0) * pow(1.0 - p, 1.1)
		# 三角波加一点二次谐波，听着像电器的嗡。
		var tri: float = 2.0 / PI * asin(sin(phase))
		s[i] = (tri * 0.82 + sin(phase * 2.0) * 0.18) * env * AMP_POWER_DOWN
	return _to_wav(s)


static func _alert() -> AudioStreamWAV:
	# 敌人看见人：两个往上跳的短音。
	var s := _buf(LEN_ALERT)
	var n: int = s.size()
	for i in n:
		var t: float = float(i) / float(MIX_RATE)
		var v: float = 0.0
		for k in 2:
			var at: float = float(k) * 0.13
			var d: float = t - at
			if d >= 0.0 and d < 0.12:
				var f: float = 880.0 if k == 0 else 1320.0
				var e: float = sin(PI * (d / 0.12)) * 0.9
				v += sin(TAU * f * d) * e
		s[i] = v * AMP_ALERT
	return _to_wav(s)


static func _gunshot() -> AudioStreamWAV:
	# 枪声：一记噪声爆开，底下垫一层低频的震。
	var s := _buf(LEN_GUNSHOT)
	var n: int = s.size()
	for i in n:
		var t: float = float(i) / float(MIX_RATE)
		var p: float = float(i) / float(n)
		var env: float = pow(1.0 - p, 3.2)
		var crack: float = _noise(i) * pow(1.0 - p, 6.0)
		var body: float = sin(TAU * 84.0 * t) * exp(-t * 22.0)
		s[i] = (crack * 0.85 + body * 0.55) * env * AMP_GUNSHOT
	return _to_wav(s)


static func _notes(freqs: Array, seconds: float) -> AudioStreamWAV:
	# 一小串音，一个个接着响，头和尾都圆一点。
	var total: float = seconds * float(freqs.size()) + 0.20
	var s := _buf(total)
	for i in s.size():
		var t: float = float(i) / float(MIX_RATE)
		var v: float = 0.0
		for k in freqs.size():
			var d: float = t - float(k) * seconds
			if d < 0.0 or d > seconds + 0.18:
				continue
			var e: float = minf(d * 60.0, 1.0) * exp(-d * 5.2)
			var f: float = float(freqs[k])
			v += (sin(TAU * f * d) * 0.72 + sin(TAU * f * 2.0 * d) * 0.20) * e
		s[i] = v * AMP_NOTE
	return _to_wav(s)
