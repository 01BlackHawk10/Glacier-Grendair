extends Node
## Persistent per-player JSON storage.
##
## Uses the Pillowfort host bridge when available, falls back to browser
## `window.localStorage` on standalone web deployments (e.g. Render), and uses
## `user://glacier_storage.json` on native builds.

const _BRIDGE_GLOBAL := "pillowfortGodotBridge"
const _LOCAL_HELPER_GLOBAL := "__glacierLocalStorage"
const _LOCAL_PREFIX := "glacier_grenadier:"
const _NATIVE_SAVE_PATH := "user://glacier_storage.json"

var _bridge: JavaScriptObject
var _bridge_checked := false
var _local_helper: JavaScriptObject
var _local_helper_checked := false
var _local_unload_cb: JavaScriptObject
var _local_unload_bound := false

var _next_request_id := 1
var _next_local_sub_id := 1
var _pending_callbacks: Dictionary = {}
var _auto_save_callbacks: Dictionary = {}
var _local_auto_save_subs: Dictionary = {}
var _native_cache: Dictionary = {}
var _native_loaded := false


class _PendingRequest extends RefCounted:
	signal completed(result: Dictionary)
	var done := false
	var result: Dictionary = {}

	func resolve(res: Dictionary) -> void:
		if done:
			return
		done = true
		result = res
		completed.emit(res)


func _exit_tree() -> void:
	var bridge := _get_bridge()
	if bridge != null:
		for sub_id in _auto_save_callbacks.keys():
			bridge.storageUnsubscribeAutoSave(sub_id)
	_auto_save_callbacks.clear()
	_pending_callbacks.clear()

	for sub_id in _local_auto_save_subs.keys():
		var entry: Dictionary = _local_auto_save_subs[sub_id]
		var t: Variant = entry.get("timer", null)
		if t is Timer and is_instance_valid(t):
			(t as Timer).queue_free()
	_local_auto_save_subs.clear()
	_local_unload_cb = null


## Reads stored JSON for `key`, returning `default_value` in `data` when unset.
func get_value(key: String, default_value: Variant = null) -> Dictionary:
	var bridge := _get_bridge()
	if bridge != null:
		return await _call_bridge("get", {"key": key, "defaultValue": default_value})

	var ls := _get_local_helper()
	if ls != null:
		var raw_val: Variant = ls.getItem(_LOCAL_PREFIX + key)
		if raw_val == null:
			return {"ok": true, "data": default_value, "error": ""}
		var raw_str := str(raw_val)
		if raw_str.is_empty():
			return {"ok": true, "data": default_value, "error": ""}
		var json := JSON.new()
		if json.parse(raw_str) != OK:
			return {"ok": true, "data": default_value, "error": ""}
		return {"ok": true, "data": json.data, "error": ""}

	_ensure_native_loaded()
	if _native_cache.has(key):
		return {"ok": true, "data": _native_cache[key], "error": ""}
	return {"ok": true, "data": default_value, "error": ""}


## Saves JSON-serializable `value` under `key`.
func set_value(key: String, value: Variant) -> Dictionary:
	var bridge := _get_bridge()
	if bridge != null:
		return await _call_bridge("set", {"key": key, "value": value})

	var json_str := JSON.stringify(value)
	var ls := _get_local_helper()
	if ls != null:
		var ok := bool(ls.setItem(_LOCAL_PREFIX + key, json_str))
		if not ok:
			return {"ok": false, "data": null, "error": "localStorage write failed"}
		return {"ok": true, "data": value, "error": ""}

	_ensure_native_loaded()
	_native_cache[key] = value
	var saved := _save_native_cache()
	if not saved:
		return {"ok": false, "data": null, "error": "Native file save failed"}
	return {"ok": true, "data": value, "error": ""}


## Deletes a single stored key.
func delete_key(key: String) -> Dictionary:
	var bridge := _get_bridge()
	if bridge != null:
		return await _call_bridge("delete", {"key": key})

	var ls := _get_local_helper()
	if ls != null:
		ls.removeItem(_LOCAL_PREFIX + key)
		return {"ok": true, "data": null, "error": ""}

	_ensure_native_loaded()
	_native_cache.erase(key)
	_save_native_cache()
	return {"ok": true, "data": null, "error": ""}


## Clears all stored keys for this game.
func clear() -> Dictionary:
	var bridge := _get_bridge()
	if bridge != null:
		return await _call_bridge("clear", {})

	var ls := _get_local_helper()
	if ls != null:
		ls.clearPrefix(_LOCAL_PREFIX)
		return {"ok": true, "data": null, "error": ""}

	_ensure_native_loaded()
	_native_cache.clear()
	_save_native_cache()
	return {"ok": true, "data": null, "error": ""}


## Lists stored keys (`data` is an Array of String).
func keys() -> Dictionary:
	var bridge := _get_bridge()
	if bridge != null:
		return await _call_bridge("keys", {})

	var ls := _get_local_helper()
	if ls != null:
		var raw_keys: Variant = ls.keysPrefix(_LOCAL_PREFIX)
		if raw_keys != null:
			var parsed: Variant = JSON.parse_string(str(raw_keys))
			if parsed is Array:
				return {"ok": true, "data": parsed, "error": ""}
		return {"ok": true, "data": [], "error": ""}

	_ensure_native_loaded()
	var out: Array[String] = []
	for k in _native_cache.keys():
		out.append(str(k))
	return {"ok": true, "data": out, "error": ""}


## Runs `callback(reason: String)` on tab hide/close, host flush, and every
## `intervalMs` (default 10000, min 1000; 0 disables timer).
func on_auto_save(callback: Callable, options: Dictionary = {}) -> Callable:
	if not callback.is_valid():
		return func() -> void: pass

	var bridge := _get_bridge()
	if bridge != null:
		var js_cb := JavaScriptBridge.create_callback(func(js_args: Array) -> void:
			if not callback.is_valid():
				return
			var raw_reason: Variant = js_args[0] if js_args.size() > 0 else null
			var reason := str(raw_reason) if raw_reason != null else ""
			var payload: Variant = callback.call(reason)
			if payload == null:
				return
			var json := JSON.stringify(payload)
			if js_args.size() > 1 and js_args[1] != null:
				js_args[1].submit(json)
		)
		var sub_id := int(bridge.storageSubscribeAutoSave(JSON.stringify(options), js_cb))
		if sub_id == 0:
			return func() -> void: pass
		_auto_save_callbacks[sub_id] = js_cb
		return func() -> void:
			if not _auto_save_callbacks.has(sub_id):
				return
			_auto_save_callbacks.erase(sub_id)
			var current_bridge := _get_bridge()
			if current_bridge != null:
				current_bridge.storageUnsubscribeAutoSave(sub_id)

	var sub_id := _next_local_sub_id
	_next_local_sub_id += 1
	var single_key := str(options.get("key", ""))
	var raw_interval := int(options.get("intervalMs", 10000))
	var timer: Timer = null
	if raw_interval > 0:
		var wait_sec := maxf(1.0, float(raw_interval) / 1000.0)
		timer = Timer.new()
		timer.wait_time = wait_sec
		timer.autostart = true
		timer.one_shot = false
		timer.timeout.connect(func() -> void:
			_run_local_auto_save(sub_id, "interval")
		)
		add_child(timer)

	_local_auto_save_subs[sub_id] = {
		"callback": callback,
		"key": single_key,
		"timer": timer,
	}
	_bind_local_unload_listener()

	return func() -> void:
		if not _local_auto_save_subs.has(sub_id):
			return
		var entry: Dictionary = _local_auto_save_subs[sub_id]
		var t: Variant = entry.get("timer", null)
		if t is Timer and is_instance_valid(t):
			(t as Timer).queue_free()
		_local_auto_save_subs.erase(sub_id)


func _run_local_auto_save(sub_id: int, reason: String) -> void:
	if not _local_auto_save_subs.has(sub_id):
		return
	var entry: Dictionary = _local_auto_save_subs[sub_id]
	var cb: Callable = entry.get("callback", Callable())
	if not cb.is_valid():
		return
	var payload: Variant = cb.call(reason)
	if payload == null:
		return
	var single_key := str(entry.get("key", ""))
	if not single_key.is_empty():
		set_value(single_key, payload)
	elif payload is Dictionary:
		for k in (payload as Dictionary).keys():
			set_value(str(k), (payload as Dictionary)[k])


func _flush_all_local_auto_saves(reason: String) -> void:
	for sub_id in _local_auto_save_subs.keys():
		_run_local_auto_save(int(sub_id), reason)


func _bind_local_unload_listener() -> void:
	if _local_unload_bound:
		return
	var ls := _get_local_helper()
	if ls == null:
		return
	_local_unload_bound = true
	_local_unload_cb = JavaScriptBridge.create_callback(func(js_args: Array) -> void:
		var reason := str(js_args[0]) if js_args.size() > 0 and js_args[0] != null else "hide"
		_flush_all_local_auto_saves(reason)
	)
	ls.bindUnload(_local_unload_cb)


func _get_bridge() -> JavaScriptObject:
	if _bridge_checked:
		return _bridge
	_bridge_checked = true
	if OS.has_feature("web"):
		_bridge = JavaScriptBridge.get_interface(_BRIDGE_GLOBAL)
	return _bridge


func _get_local_helper() -> JavaScriptObject:
	if _local_helper_checked:
		return _local_helper
	_local_helper_checked = true
	if not OS.has_feature("web"):
		return null
	JavaScriptBridge.eval("""
		(function() {
			if (window.__glacierLocalStorage) return;
			window.__glacierLocalStorage = {
				getItem: function(k) {
					try { return window.localStorage.getItem(k); } catch (e) { return null; }
				},
				setItem: function(k, v) {
					try { window.localStorage.setItem(k, v); return true; } catch (e) { return false; }
				},
				removeItem: function(k) {
					try { window.localStorage.removeItem(k); } catch (e) {}
				},
				clearPrefix: function(prefix) {
					try {
						var toRemove = [];
						for (var i = 0; i < window.localStorage.length; i++) {
							var k = window.localStorage.key(i);
							if (k && k.indexOf(prefix) === 0) toRemove.push(k);
						}
						for (var j = 0; j < toRemove.length; j++) {
							window.localStorage.removeItem(toRemove[j]);
						}
					} catch (e) {}
				},
				keysPrefix: function(prefix) {
					try {
						var out = [];
						for (var i = 0; i < window.localStorage.length; i++) {
							var k = window.localStorage.key(i);
							if (k && k.indexOf(prefix) === 0) out.push(k.slice(prefix.length));
						}
						return JSON.stringify(out);
					} catch (e) { return "[]"; }
				},
				bindUnload: function(cb) {
					try {
						document.addEventListener("visibilitychange", function() {
							if (document.visibilityState === "hidden") cb("visibility_hidden");
						});
						window.addEventListener("pagehide", function() { cb("pagehide"); });
					} catch (e) {}
				}
			};
		})();
	""", true)
	_local_helper = JavaScriptBridge.get_interface(_LOCAL_HELPER_GLOBAL)
	return _local_helper


func _ensure_native_loaded() -> void:
	if _native_loaded:
		return
	_native_loaded = true
	if not FileAccess.file_exists(_NATIVE_SAVE_PATH):
		return
	var f := FileAccess.open(_NATIVE_SAVE_PATH, FileAccess.READ)
	if f == null:
		return
	var txt := f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(txt)
	if parsed is Dictionary:
		_native_cache = parsed as Dictionary


func _save_native_cache() -> bool:
	var f := FileAccess.open(_NATIVE_SAVE_PATH, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(_native_cache))
	f.close()
	return true


func _call_bridge(method: String, args: Dictionary) -> Dictionary:
	var bridge := _get_bridge()
	if bridge == null:
		return {"ok": false, "data": null, "error": "Storage bridge unavailable"}
	var req := _PendingRequest.new()
	var req_id := _next_request_id
	_next_request_id += 1
	var cb := JavaScriptBridge.create_callback(func(js_args: Array) -> void:
		_pending_callbacks.erase(req_id)
		var raw_arg: Variant = js_args[0] if js_args.size() > 0 else null
		var raw := str(raw_arg) if raw_arg != null else ""
		req.resolve(_parse_result(raw))
	)
	_pending_callbacks[req_id] = cb
	bridge.storageCall(method, JSON.stringify(args), cb)
	if not req.done:
		await req.completed
	return req.result


func _parse_result(raw: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(raw) if not raw.is_empty() else null
	if parsed is Dictionary:
		return {
			"ok": bool(parsed.get("ok", false)),
			"data": parsed.get("data", null),
			"error": str(parsed.get("error", "")),
		}
	return {"ok": false, "data": null, "error": "Malformed storage bridge response"}
