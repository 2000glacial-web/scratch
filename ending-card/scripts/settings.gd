extends RefCounted
## 가격, 확률, 속도는 모두 설정.txt 한 파일에 있다. 게임 파일 옆에 같은 이름의 파일이 있으면 그것이 우선이다

const FILE := "설정.txt"
const LOOKS := ["평범", "인쇄 어긋남", "톱니 색 다름", "은박 비침", "빛바램"]
const TOOLS := ["큰 손", "돋보기", "금속 탐지기", "자동 개봉기", "컨베이어", "트럭"]
const MADE := 4 ## 이번 시험판에서 실제로 작동하는 도구 수
const GRADES := ["일반", "고급", "반짝", "대박", "엔딩"]
static var _v := {}


static func read(text: String, into: Dictionary, known: Dictionary = {}) -> void:
	for raw in text.replace("\uFEFF", "").split("\n"):
		var l := raw.strip_edges()
		if l.begins_with("#") or l.begins_with("[") or not l.contains("="): continue
		var k := l.get_slice("=", 0).strip_edges()
		var nums := []
		for p in l.get_slice("=", 1).split("/"):
			var q := p.replace(",", "").replace("_", "").replace("%", "").replace("원", "").strip_edges()
			if not q.is_valid_float() or float(q) < 0: nums.clear(); break
			nums.append(float(q))
		if nums.is_empty(): continue
		if known and (not known.has(k) or known[k].size() != nums.size()): continue
		into[k] = nums


static func setup(outside := "") -> void:
	_v = {}
	read(FileAccess.get_file_as_string("res://" + FILE), _v)
	if outside == "" and not OS.has_feature("editor"): outside = OS.get_executable_path().get_base_dir().path_join(FILE)
	if outside and FileAccess.file_exists(outside):
		var d := _v.duplicate()
		read(FileAccess.get_file_as_string(outside), _v, d)
		if _v["전체 팩 수"][0] < 1: _v["전체 팩 수"] = d["전체 팩 수"]
		if _v["시험용 팩 수"][0] < 1: _v["시험용 팩 수"] = d["시험용 팩 수"]
		if LOOKS.all(func(l): return _v[l][0] <= 0): for l in LOOKS: _v[l] = d[l]


static func all(k: String) -> Array:
	if _v.is_empty(): setup()
	return _v[k]


static func num(k: String) -> float: return all(k)[0]
static func whole(k: String) -> int: return int(all(k)[0])
static func price(tool: int) -> int: return whole(TOOLS[tool] + " 가격")
static func worth(grade: int) -> int: return 0 if grade > 3 else whole(GRADES[grade] + " 값")


## 도구를 n개 가졌을 때의 값
static func at_level(k: String, n: int) -> float:
	var a := all(k)
	return a[mini(n, a.size() - 1)]


static func comma(n: int) -> String:
	var s := str(absi(n))
	var i := s.length() - 3
	while i > 0:
		s = s.insert(i, ",")
		i -= 3
	return ("-" if n < 0 else "") + s


static func won(n: int) -> String: return comma(n) + "원"
