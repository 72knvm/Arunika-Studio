extends RefCounted
## Two ordered searches, with a checkpoint after each successful inspection.

enum Phase { WAIT_FIRST, WARN_FIRST, APPROACH_FIRST, INSPECT_FIRST, LEAVE_FIRST,
	WAIT_SECOND, WARN_SECOND, APPROACH_SECOND, INSPECT_SECOND, LEAVE_SECOND,
	CLEARED, SUSPENDED }

const BUSHES := [1350.0,2100.0]
const TRIGGERS := [620.0,1750.0]
const DIALOGUE := [
	[[0,"Kau dengar itu? Seperti ada orang di jalan."],
	 [1,"Dari arah semak-semak itu? Coba kau periksa."],
	 [0,"Baik. Kau tunggu di sini."]],
	[[1,"Sudah cukup lama... mengapa ia belum kembali?"],
	 [1,"Barangkali ia menemukan sesuatu. Baiklah, akan kuperiksa."]]
]

var host
var phase := Phase.WAIT_FIRST
var checkpoint := 0
var passed := [false,false]
var active_index := -1
var generation := 0
var bark_time := 0.0
var inspection_age := 0.0


func _init(owner_tree) -> void:
	host = owner_tree


func reset() -> void:
	generation += 1
	passed = [checkpoint >= 1,checkpoint >= 2]
	active_index = -1
	bark_time = 0
	inspection_age = 0
	phase = [Phase.WAIT_FIRST,Phase.WAIT_SECOND,Phase.CLEARED][checkpoint]
	host.guards[0].position.x = 500.0 if passed[0] else host.ENTRY_X - 240.0
	host.guards[1].position.x = 1100.0 if passed[1] else host.ENTRY_X - 80.0
	for guard in host.guards:
		guard.facing = -1
		guard.advance(0,false)
	host.saka.position.x = [450.0,1670.0,2370.0][checkpoint]
	host.saka.left_limit = 1570.0 if checkpoint == 1 else 320.0
	host.saka.right_limit = host.ENTRY_X if checkpoint == 2 else BUSHES[checkpoint] + 200.0
	host.objective.text = ["Cari jalan melewati penjagaan","Lewati penjaga yang masih berjaga","Masuk gudang rempah"][checkpoint]


func cancel() -> void:
	generation += 1
	phase = Phase.SUSPENDED
	host.breath.cancel()
	host.cinematic(false)


func can_detect(index: int) -> bool:
	return index == active_index and phase in [Phase.APPROACH_FIRST,Phase.INSPECT_FIRST,Phase.LEAVE_FIRST,
		Phase.APPROACH_SECOND,Phase.INSPECT_SECOND,Phase.LEAVE_SECOND]


func safe_to_leave(index: int) -> bool:
	return passed[index] and host.guards[index].position.x < BUSHES[index] - 160.0


func is_clear() -> bool:
	return phase == Phase.CLEARED


func tick(delta: float) -> void:
	var suspended: bool = phase == Phase.SUSPENDED or host.state in [host.State.CAUGHT,host.State.TRANSITION,host.State.DONE]
	var approaching := phase in [Phase.APPROACH_FIRST,Phase.APPROACH_SECOND]
	var inspecting := phase in [Phase.INSPECT_FIRST,Phase.INSPECT_SECOND]
	var arrived := false
	if inspecting and not suspended:
		inspection_age += delta
	for index in range(2):
		var guard = host.guards[index]
		# One pose update per actor preserves the walking animation's frame progress.
		if suspended:
			guard.advance(delta,false)
		elif passed[index]:
			guard.move_toward_position(500.0 if index == 0 else 1100.0,delta)
		elif approaching and index == active_index:
			arrived = guard.move_toward_position(BUSHES[index] + 95.0,delta)
		else:
			if inspecting and index == active_index:
				guard.facing = -1 if int(inspection_age / 1.15) % 2 == 0 else 1
			guard.advance(delta,false)
	if suspended:
		return
	if bark_time > 0:
		bark_time -= delta
		if bark_time <= 0:
			host.bubble.hide()
	if phase == Phase.WAIT_FIRST and host.state == host.State.PLAY and host.saka.position.x >= TRIGGERS[0]:
		warn(0)
	elif phase == Phase.WAIT_SECOND and host.state == host.State.PLAY and host.saka.position.x >= TRIGGERS[1]:
		warn(1)
	elif approaching and arrived:
		inspect()
	elif phase == Phase.LEAVE_FIRST and safe_to_leave(0):
		phase = Phase.WAIT_SECOND
		host.objective.text = "Lanjutkan ke semak berikutnya"
	elif phase == Phase.LEAVE_SECOND and safe_to_leave(1):
		phase = Phase.CLEARED
		host.saka.right_limit = host.ENTRY_X
		host.objective.text = "Masuk gudang rempah"
		host.say("Saka (batin): Sekarang. Sebelum mereka balik lagi.",3.5)
		host.mark("dua_penjaga_terlewati")


func warn(index: int) -> void:
	active_index = index
	phase = Phase.WARN_FIRST if index == 0 else Phase.WARN_SECOND
	var token := generation
	host.state = host.State.CUTSCENE
	host.cinematic(true)
	host.prompt.hide()
	host.say("",0)
	if index == 1:
		host.saka.left_limit = 1570.0
	host.mark("percakapan_penjaga_%d" % (index + 1))
	await host.focus_guards(index)
	if token != generation:
		return
	host.begin_guard_conversation("Dua penjaga mendengar langkah di dekat semak. Salah satu dari mereka pergi memeriksa." if index == 0 else
		"Penjaga kedua mulai curiga karena temannya belum kembali. Ia meninggalkan pintu gudang untuk menyusul.")
	for line in DIALOGUE[index]:
		await host.guard_line(host.guards[line[0]],line[1])
		if token != generation:
			return
	# He starts walking during the pan back, giving the search a continuous motion.
	phase = Phase.APPROACH_FIRST if index == 0 else Phase.APPROACH_SECOND
	await host.focus_player()
	if token != generation:
		return
	host.cinematic(false)
	host.state = host.State.PLAY
	host.objective.text = "Bersembunyi di semak pertama" if index == 0 else "Bersembunyi di semak berikutnya"
	host.say("Saka (batin): Sial, mereka dengar langkah gua. Sembunyi dulu." if index == 0 else
		"Saka (batin): Yang satu lagi ke sini... semak di depan itu.",4.0)
	host.mark("penjaga_%d_mencari" % (index + 1))


func inspect() -> void:
	phase = Phase.INSPECT_FIRST if active_index == 0 else Phase.INSPECT_SECOND
	if host.hiding_spot != active_index:
		host.caught()
		return
	host.state = host.State.BREATH
	host.prompt.hide()
	host.bubble.show_line(host.guards[active_index],"Siapa di sana?" if active_index == 0 else "Ke mana ia pergi...?")
	host.say("Saka (batin): Pelan-pelan... jangan sampai kedengeran.",3.5)
	host.objective.text = "Penjaga sedang memeriksa semak"
	inspection_age = 0
	host.breath.begin(8.0 if active_index == 0 else 9.0)
	host.mark("tahan_napas_%d" % (active_index + 1))


func inspection_completed() -> void:
	if phase not in [Phase.INSPECT_FIRST,Phase.INSPECT_SECOND]:
		return
	passed[active_index] = true
	checkpoint = active_index + 1
	if checkpoint == 1:
		host.saka.right_limit = BUSHES[1] + 200.0
	phase = Phase.LEAVE_FIRST if active_index == 0 else Phase.LEAVE_SECOND
	host.state = host.State.PLAY
	host.bubble.show_line(host.guards[active_index],"Tak ada orang... rupanya hanya angin." if active_index == 0 else
		"Tidak ada siapa-siapa. Akan kucari di sebelah sana.")
	bark_time = 3.0
	host.say("Saka (batin): Tahan dulu... biar dia lewat.",3.0)
	host.objective.text = "Tunggu penjaga menjauh"
	host.mark("napas_%d_berhasil_checkpoint_%d" % [active_index + 1,checkpoint])
	print("BREATH_RESULT guard=",active_index + 1," hits=",host.breath.hits," misses=",host.breath.misses," air=",snappedf(host.breath.air,0.1))
