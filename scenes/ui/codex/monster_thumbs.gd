# scenes/ui/codex/monster_thumbs.gd
# 몬스터 일러스트의 작은 그림을 다른 스레드에서 만든다. 원본이 커서 그대로 읽으면 스크롤이 끊긴다.
extends RefCounted

const MAX_SIDE := 320  # 썸네일 최장변 (원본 거대 → VRAM/디코드 절감)

static var _cache: Dictionary = {}  # path → ImageTexture. 세션 내 재사용.

var _mutex := Mutex.new()
var _ready_images: Dictionary = {}  # path → Image (워커 완료, 메인에서 텍스처화 대기). mutex 보호.
var _tasks: Dictionary = {}  # path → task_id (진행 중)
var _waiters: Dictionary = {}  # path → Array[TextureRect] (텍스처 대기 중인 대상)


# 캐시에 있으면 즉시 적용, 아니면 워커 스레드에 생성 의뢰
func request(path: String, target: TextureRect) -> void:
	if _cache.has(path):
		target.texture = _cache[path]
		return
	if not _waiters.has(path):
		_waiters[path] = []
	_waiters[path].append(target)
	if _tasks.has(path):
		return  # 이미 로딩 중
	_tasks[path] = WorkerThreadPool.add_task(_work.bind(path))
	var tree := Engine.get_main_loop() as SceneTree
	if not tree.process_frame.is_connected(_collect):
		tree.process_frame.connect(_collect)


# 진행 중 워커가 사라진 self 에 접근하지 않도록 완료 대기 (잠깐 블록)
func close() -> void:
	for task_id: int in _tasks.values():
		WorkerThreadPool.wait_for_task_completion(task_id)
	_tasks.clear()
	_stop_collecting()


# [워커 스레드] 거대 PNG → 다운스케일 Image. 텍스처화(GPU 업로드)는 메인에서.
func _work(path: String) -> void:
	var img := _load_small(path)
	_mutex.lock()
	_ready_images[path] = img
	_mutex.unlock()


static func _load_small(path: String) -> Image:
	if not ResourceLoader.exists(path):
		return null
	var tex: Texture2D = ResourceLoader.load(
		path, "Texture2D", ResourceLoader.CACHE_MODE_IGNORE
	)
	var img: Image = tex.get_image() if tex != null else null
	if img == null:
		return null
	if img.is_compressed():
		img.decompress()
	var size := img.get_size()
	var longest := maxi(size.x, size.y)
	if longest > MAX_SIDE:
		var ratio := float(MAX_SIDE) / float(longest)
		img.resize(
			maxi(1, int(size.x * ratio)), maxi(1, int(size.y * ratio)), Image.INTERPOLATE_BILINEAR
		)
	return img


# 완료된 워커 폴링 — Image → ImageTexture(메인) 후 대기 중 대상에 적용
func _collect() -> void:
	for path: String in _tasks.keys():
		if WorkerThreadPool.is_task_completed(_tasks[path]):
			WorkerThreadPool.wait_for_task_completion(_tasks[path])
			_tasks.erase(path)
			_deliver(path)
	if _tasks.is_empty():
		_stop_collecting()


func _deliver(path: String) -> void:
	_mutex.lock()
	var img: Image = _ready_images.get(path, null)
	_ready_images.erase(path)
	_mutex.unlock()
	var waiters: Array = _waiters.get(path, [])
	_waiters.erase(path)
	if img == null:
		return
	_cache[path] = ImageTexture.create_from_image(img)
	for target: Variant in waiters:
		if is_instance_valid(target):
			target.texture = _cache[path]


func _stop_collecting() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree.process_frame.is_connected(_collect):
		tree.process_frame.disconnect(_collect)
