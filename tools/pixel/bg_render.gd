extends SceneTree
# 배경 svg 를 2배 크기 png 로 그린다 (tools/pixel/bg.py --render 가 부른다). 출력 폴더는 환경 변수 BG_OUT.
const SRC := "res://assets/art/backgrounds/"


func _init() -> void:
	var out := OS.get_environment("BG_OUT")
	var n := 0
	for dir: String in [
		"objects/greek",
		"objects/norse",
		"objects/egyptian",
		"objects/buddhist",
		"objects/daoist",
		"objects/japanese",
		"critters",
	]:
		DirAccess.make_dir_recursive_absolute(out.path_join(dir))
		for f in DirAccess.get_files_at(SRC + dir):
			if f.get_extension() != "svg":
				continue
			var img := Image.new()
			if (
					img.load_svg_from_string(
							FileAccess.get_file_as_string(SRC + dir + "/" + f), 2.0
					) != OK
					or img.save_png(out.path_join(dir).path_join(f.get_basename() + ".png")) != OK
			):
				printerr("못 그림: ", dir, "/", f)
				quit(1)
				return
			n += 1
	print("svg ", n, "장 DONE")
	quit(0)
