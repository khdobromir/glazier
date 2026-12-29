class_name GlazierSaveStore
extends RefCounted
## Versioned resume + death-safe generations, always published together.
const VERSION := 1
const MAX_BYTES := 8 * 1024 * 1024
var path: String = ""
var last_error: String = ""
var _ledger
var _generation: int = 0
var snapshot_validator: Callable

func configure(file_path: String,ledger: RefCounted) -> void:
	path = ProjectSettings.globalize_path(file_path)
	_ledger = ledger
	_generation = 0

func _error(reason: String) -> bool:
	last_error = reason
	return false

func _failure(status: String) -> Dictionary:
	return {"status":status,"generation":0}

func _plain(value: Variant) -> Variant:
	if value is Vector2:
		return [value.x,value.y]
	if value is Rect2:
		return [value.position.x,value.position.y,value.size.x,value.size.y]
	if value is Dictionary:
		var result: Dictionary = {}
		for key: Variant in value:
			result[str(key)] = _plain(value[key])
		return result
	if value is Array:
		var result: Array = []
		for v: Variant in value:
			result.append(_plain(v))
		return result
	return value

func _snapshot_ok(s: Variant) -> bool:
	if not s is Dictionary or not s.get("room") is String or not s.get("flags") is Dictionary:
		return false
	if not _ledger.room_exists(s["room"]) or not _ledger.position_valid(s["room"],s.get("pos")):
		return false
	if not _ledger.validate_snapshot(s.get("ledger")):
		return false
	if s["ledger"]["room"] != s["room"]:
		return false
	for key: Variant in s["flags"]:
		if not key is String or not _ledger.flag_exists(key) or not s["flags"][key] is bool:
			return false
	for flag: String in _ledger.ABILITIES:
		if bool(s["flags"].get(flag,false)) != (flag in s["ledger"]["abilities"]):
			return false
	if s.has("visited"):
		if not s["visited"] is Array: return false
		for rid: Variant in s["visited"]:
			if not rid is String or not _ledger.room_exists(rid): return false
	if s.has("memory"):
		if not s["memory"] is Dictionary: return false
		for rid: Variant in s["memory"]:
			if not rid is String or not _ledger.room_exists(rid) or not s["memory"][rid] is Dictionary: return false
		for p: Dictionary in s["ledger"]["plates"].values():
			if p["tag"]!="carried": continue
			var room_memory: Dictionary=s["memory"].get(p["room"],{})
			var defeated: Variant=room_memory.get("defeated",{})
			if not defeated is Dictionary or defeated.get(p["carrier"],false): return false
	if s.has("ending") and (not s["ending"] is String or not _ledger.ending_exists(s["ending"])): return false
	if s["flags"].get("credits",false) and str(s.get("ending","")).is_empty(): return false
	if s.has("active_ticks"):
		var t: Variant = s["active_ticks"]
		if not (t is int or t is float) or not is_finite(float(t)) or t<0 or t>2147483647 or floorf(float(t))!=t: return false
	return not snapshot_validator.is_valid() or bool(snapshot_validator.call(s))

func _pair_ok(resume: Variant,safe: Variant) -> bool:
	if not _snapshot_ok(resume) or not _snapshot_ok(safe): return false
	if int(safe["ledger"]["tick"]) > int(resume["ledger"]["tick"]): return false
	for flag: String in safe["flags"]:
		if safe["flags"][flag] and not resume["flags"].get(flag,false): return false
	return true

func _decode(where: String) -> Dictionary:
	if not FileAccess.file_exists(where):
		return _failure("empty")
	var f: FileAccess = FileAccess.open(where,FileAccess.READ)
	if f == null or f.get_length() <= 0 or f.get_length() > MAX_BYTES:
		return _failure("damaged")
	var parsed: JSON = JSON.new()
	var parse_result: Error = parsed.parse(f.get_as_text())
	f.close()
	if parse_result != OK or not parsed.data is Dictionary: return _failure("damaged")
	var raw: Dictionary = parsed.data
	var version: Variant = raw.get("version")
	if not (version is int or version is float): return _failure("damaged")
	if version > VERSION: return _failure("incompatible")
	if version != VERSION: return _failure("incompatible")
	if raw.get("content_revision") != _ledger.content_revision: return _failure("incompatible")
	if not raw.get("payload") is String or not raw.get("sha256") is String:
		return _failure("damaged")
	var payload: String = raw["payload"]
	if payload.sha256_text() != raw["sha256"]: return _failure("damaged")
	if parsed.parse(payload) != OK or not parsed.data is Dictionary:
		return _failure("damaged")
	var bundle: Dictionary = parsed.data
	var generation: Variant = bundle.get("generation")
	if not (generation is int or generation is float) or not is_finite(float(generation)) or floorf(float(generation)) != generation or generation < 1 or generation > 2147483647:
		return _failure("damaged")
	if not _pair_ok(bundle.get("resume"),bundle.get("safe")):
		return _failure("damaged")
	bundle["status"] = "ok"
	bundle["generation"] = int(generation)
	return bundle

func load_bundle() -> Dictionary:
	last_error = ""
	var primary: Dictionary = _decode(path)
	var state: String = primary["status"]
	if state == "incompatible":
		_error("Сохранение создано несовместимой версией. Файл оставлен без изменений.")
		return primary
	if state == "ok":
		_generation = int(primary["generation"])
		return primary
	var backup: Dictionary = _decode(path+".bak")
	if backup["status"] == "incompatible":
		_error("Резервная копия создана несовместимой версией.")
		return backup
	if backup["status"] == "ok":
		_generation = int(backup["generation"])
		backup["status"] = "recovered"
		last_error = "Восстановлена последняя целая резервная копия (№%d)." % _generation
		return backup
	if state == "empty" and backup["status"] == "empty":
		return _failure("empty")
	_error("Сохранение и резервная копия повреждены. Файлы оставлены без изменений.")
	return _failure("damaged")

## FileAccess.flush covers userspace buffers, not power-loss durability. Linux target ships
## coreutils; sync -d flushes the file, sync -f flushes the containing filesystem after rename.
## No shell invocation or interpolation of a player-controlled filename into a command.
func _durable(file: String, directory: bool = false) -> bool:
	if OS.get_name() != "Linux":
		return _error("Для этой платформы ещё не проверена надёжная запись сохранения.")
	var result: int = OS.execute("sync",["-f" if directory else "-d", "--", file],[],true)
	if result != 0:
		return _error("Не удалось сбросить сохранение на диск.")
	return true

func _write(where: String, bytes: PackedByteArray) -> bool:
	var f: FileAccess = FileAccess.open(where,FileAccess.WRITE)
	if f == null:
		return _error("Не удалось открыть временное сохранение.")
	f.store_buffer(bytes)
	f.flush()
	var error: Error = f.get_error()
	f.close()
	if error != OK: return _error("Не удалось записать файл сохранения.")
	return _durable(where)

## Test-only optional interruption hook: no hook in production calls. A false result
## never acknowledges a new durable generation. Recovery checks the actual on-disk files.
func save_bundle(resume: Dictionary,safe: Dictionary, interrupt_at: String = "") -> bool:
	last_error = ""
	if path.is_empty() or _ledger == null: return _error("Хранилище не настроено.")
	var live: Dictionary = _decode(path)
	var previous: Dictionary = _decode(path+".bak")
	if live["status"] == "incompatible" or previous["status"] == "incompatible":
		return _error("Несовместимый файл нельзя перезаписать.")
	if live["status"] != "ok" and previous["status"] != "ok" and (live["status"] != "empty" or previous["status"] != "empty"):
		return _error("Повреждённые файлы оставлены для ручного восстановления.")
	var directory: String = path.get_base_dir()
	if DirAccess.make_dir_recursive_absolute(directory) != OK:
		return _error("Не удалось создать каталог сохранений.")
	var serial: int = maxi(maxi(_generation,int(live["generation"])),int(previous["generation"]))+1
	var data: Dictionary = {"generation":serial,"resume":_plain(resume),"safe":_plain(safe)}
	if not _pair_ok(data["resume"],data["safe"]):
		return _error("Игра ещё не находится в согласованном состоянии.")
	var payload: String = JSON.stringify(data,"",true,true)
	var envelope: String = JSON.stringify({"version":VERSION,"content_revision":_ledger.content_revision,"payload":payload,"sha256":payload.sha256_text()})
	var temporary: String = path+".tmp"
	if interrupt_at == "during-write":
		# Deliberate torn staging file for the isolated process-crash test. Production
		# never supplies this hook. The previous published generations stay untouched.
		var torn: FileAccess = FileAccess.open(temporary,FileAccess.WRITE)
		if torn == null: return _error("Не удалось открыть тестовый временный файл.")
		var bytes: PackedByteArray = envelope.to_utf8_buffer()
		torn.store_buffer(bytes.slice(0,int(bytes.size()*0.5)))
		torn.flush()
		torn.close()
		return false
	if not _write(temporary,envelope.to_utf8_buffer()):
		return false
	if interrupt_at == "written": return false
	if _decode(temporary)["status"] != "ok": return _error("Проверка временного сохранения не прошла.")
	if live["status"] == "ok":
		var old: PackedByteArray = FileAccess.get_file_as_bytes(path)
		if not _write(path+".bak.tmp",old): return false
		if interrupt_at == "backup-temp": return false
		if _decode(path+".bak.tmp")["status"] != "ok":
			return _error("Проверка резервной копии не прошла.")
		if DirAccess.rename_absolute(path+".bak.tmp",path+".bak") != OK:
			return _error("Не удалось обновить резервную копию.")
		if not _durable(directory,true): return false
	if interrupt_at == "backup-installed": return false
	if DirAccess.rename_absolute(temporary,path) != OK:
		return _error("Не удалось заменить сохранение.")
	if interrupt_at == "primary-installed": return false
	if not _durable(directory,true): return false
	if interrupt_at == "dir-flushed": return false
	_generation = serial
	return true

## Called only after explicit new-game confirmation. Preserve the old files for manual rollback.
func archive_slot() -> bool:
	if path.is_empty(): return false
	var suffix: String = ".manual-"+str(int(Time.get_unix_time_from_system()))+"-"+str(Time.get_ticks_usec())
	for ext: String in ["",".bak"]:
		if FileAccess.file_exists(path+ext) and DirAccess.rename_absolute(path+ext,path+ext+suffix) != OK:
			return _error("Не удалось сохранить прежний слот.")
	_generation = 0
	return _durable(path.get_base_dir(),true)
