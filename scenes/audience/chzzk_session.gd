extends Node
## 방송자 PC에서만 동작하는 치지직 사용자 세션. 토큰과 세션 URL은 메모리에만 둔다.
## https://chzzk.gitbook.io/chzzk/chzzk-api/session

signal chat(sender: String, command: String)
signal donation(amount: int)
signal state_changed(message: String, online: bool)

const API := "https://openapi.chzzk.naver.com"
const PORT := 18755
const REDIRECT := "http://127.0.0.1:18755/callback"
const CONFIG := "user://chzzk.cfg"
const LOGIN := "https://chzzk.naver.com/account-interlock"
const MAX_RETRIES := 5

var _id := ""
var _secret := ""
var _token := ""
var _refresh := ""
var _state := ""
var _expires := 0
var _server := TCPServer.new()
var _browser: StreamPeerTCP
var _request_line := ""
var _browser_timeout := 0
var _socket: WebSocketPeer
var _session_key := ""
var _channel := ""
var _with_donation := false
var _online := false
var _pending := false
var _deadline := 0
var _retry_at := 0
var _retries := 0
var _next_ping := 0
var _ping_interval := 25000
var _ping_timeout := 20000
var _pong_due := 0
var _http := HTTPRequest.new()


func _ready() -> void:
	_http.timeout = 10
	_http.max_redirects = 0
	_http.body_size_limit = 262144
	add_child(_http)
	set_process(false)


static func local_settings() -> Dictionary:
	var id := OS.get_environment("CHZZK_CLIENT_ID").strip_edges()
	var secret := OS.get_environment("CHZZK_CLIENT_SECRET").strip_edges()
	if id.is_empty() and secret.is_empty() and FileAccess.file_exists(CONFIG):
		var cfg := ConfigFile.new()
		if cfg.load(CONFIG) == OK:
			id = str(cfg.get_value("chzzk", "client_id", "")).strip_edges()
			secret = str(cfg.get_value("chzzk", "client_secret", "")).strip_edges()
	return {"id": id, "secret": secret}


static func valid_id(value: String) -> bool:
	# 잘못 붙여 넣은 시크릿이나 URL이 브라우저 기록에 들어가지 않게 한다.
	return RegEx.create_from_string("(?i)^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$").search(value) != null


func start(with_donation: bool, client_id: String, client_secret: String) -> void:
	_with_donation = with_donation
	if not valid_id(client_id) or client_secret.is_empty():
		_fail("Client ID와 Client Secret을 확인하세요.")
		return
	_id = client_id
	_secret = client_secret
	if _server.listen(PORT, "127.0.0.1") != OK:
		_fail("로그인 포트 18755가 사용 중입니다.")
		return
	_state = Crypto.new().generate_random_bytes(24).hex_encode()
	var url := "%s?clientId=%s&redirectUri=%s&state=%s" % [LOGIN, _id.uri_encode(), REDIRECT.uri_encode(), _state]
	if OS.shell_open(url) != OK:
		_fail("기본 브라우저를 열 수 없습니다.")
		return
	_deadline = Time.get_ticks_msec() + 180000
	state_changed.emit("브라우저에서 방송자 계정으로 승인하세요.", false)
	set_process(true)


func _process(_delta: float) -> void:
	var now := Time.get_ticks_msec()
	if _server.is_listening():
		if now >= _deadline:
			_fail("로그인 시간이 지났습니다. 다시 연결하세요.")
		else:
			_poll_login()
	elif _retry_at > 0 and now >= _retry_at:
		_retry_at = 0
		_open_session()
	elif _socket:
		_poll_socket(now)


func _poll_login() -> void:
	if not _browser and _server.is_connection_available():
		_browser = _server.take_connection()
		_browser_timeout = Time.get_ticks_msec() + 3000
		_request_line = ""
	if not _browser:
		return
	_browser.poll()
	if Time.get_ticks_msec() >= _browser_timeout or _browser.get_status() != StreamPeerTCP.STATUS_CONNECTED:
		_browser = null
		return
	var count := _browser.get_available_bytes()
	if count == 0:
		return
	_request_line += _browser.get_string(mini(count, 8192))
	if _request_line.length() > 8192:
		_browser = null
		return
	if not _request_line.contains("\r\n\r\n"):
		return
	var code := _callback_code(_request_line.get_slice("\r\n", 0))
	var message := "Login received. Return to Show to the Remilia." if code else "Invalid request."
	var response := "HTTP/1.1 %s\r\nContent-Type: text/plain\r\nCache-Control: no-store\r\nReferrer-Policy: no-referrer\r\nConnection: close\r\n\r\n%s"
	_browser.put_data((response % ["200 OK" if code else "400 Bad Request", message]).to_utf8_buffer())
	_browser.disconnect_from_host()
	_browser = null
	_request_line = ""
	if not code.is_empty():
		_server.stop()
		_authorize(code)


func _callback_code(line: String) -> String:
	if not line.begins_with("GET /callback?") or _state.is_empty():
		return ""
	var params := {}
	for pair in line.get_slice(" ", 1).get_slice("?", 1).split("&"):
		params[pair.get_slice("=", 0)] = pair.substr(pair.find("=") + 1).uri_decode()
	return params.get("code", "") if params.get("state") == _state else ""


func _json(value: String) -> Dictionary:
	var parser := JSON.new()
	if parser.parse(value) == OK and parser.data is Dictionary:
		return parser.data
	return {}


func _api(path: String, method: int, payload := {}) -> Dictionary:
	var headers := PackedStringArray(["Content-Type: application/json"])
	if not path.begins_with("/auth/"):
		headers.append("Authorization: Bearer " + _token)
	var body := JSON.stringify(payload) if not payload.is_empty() else ""
	if _http.request(API + path, headers, method, body) != OK:
		return {"status": 0}
	var result: Array = await _http.request_completed
	var status := int(result[1]) if result[0] == HTTPRequest.RESULT_SUCCESS else 0
	var parsed := _json(result[3].get_string_from_utf8())
	var content: Variant = parsed.get("content", parsed)
	if status == 200 and int(parsed.get("code", 200)) >= 400:
		status = int(parsed.code)
	return {"status": status, "data": content if content is Dictionary else {}}


func _authorize(code := "") -> void:
	state_changed.emit("치지직 인증 중", false)
	var body := {"clientId": _id, "clientSecret": _secret}
	if code.is_empty():
		body.merge({"grantType": "refresh_token", "refreshToken": _refresh})
	else:
		body.merge({"grantType": "authorization_code", "code": code, "state": _state})
		_state = ""
	var result := await _api("/auth/v1/token", HTTPClient.METHOD_POST, body)
	if result.status != 200 or not result.data.get("accessToken") is String or result.data.accessToken.is_empty():
		_fail("인증에 실패했습니다. 앱 설정과 권한을 확인하세요.")
		return
	_token = result.data.accessToken
	_refresh = result.data.get("refreshToken", "")
	_expires = Time.get_ticks_msec() + maxi(60, int(result.data.get("expiresIn", 86400)) - 90) * 1000
	_open_session()


func _open_session() -> void:
	if Time.get_ticks_msec() >= _expires:
		if _refresh.is_empty():
			_fail("인증이 만료됐습니다. 다시 연결하세요.")
		else:
			_authorize()
		return
	state_changed.emit("방송 채널 연결 중", false)
	var result := await _api("/open/v1/sessions/auth", HTTPClient.METHOD_GET)
	if result.status != 200:
		_request_error(result.status)
		return
	var address := _socket_address(result.data.get("url", ""))
	if address.is_empty():
		_fail("치지직 세션 주소를 확인할 수 없습니다.")
		return
	_socket = WebSocketPeer.new()
	_socket.inbound_buffer_size = 1048576
	_socket.max_queued_packets = 512
	_deadline = Time.get_ticks_msec() + 15000
	if _socket.connect_to_url(address) != OK:
		_retry()


## 공식 Socket.IO 2.0.3 호환. Engine.IO 3의 웹소켓 전송 방식만 사용한다.
func _socket_address(url: String) -> String:
	if not (url.begins_with("https://") or url.begins_with("wss://")):
		return ""
	var host := url.get_slice("://", 1).get_slice("?", 0).trim_suffix("/").trim_suffix(":443")
	var query := url.get_slice("?", 1)
	if not host.ends_with(".naver.com") or host.contains("/") or host.contains("@") or host.contains(":") or query.is_empty():
		return ""
	return "wss://%s/socket.io/?%s&EIO=3&transport=websocket" % [host, query]


func _poll_socket(now: int) -> void:
	_socket.poll()
	if _pending:
		return
	if _socket.get_ready_state() == WebSocketPeer.STATE_CLOSED:
		_retry()
		return
	if (not _online and now >= _deadline) or (_pong_due > 0 and now > _pong_due):
		_retry()
		return
	if _online and now >= _expires:
		_retry()
		return
	if _socket.get_ready_state() != WebSocketPeer.STATE_OPEN:
		return
	if _next_ping > 0 and now >= _next_ping and _pong_due == 0:
		_socket.send_text("2")
		_pong_due = now + _ping_timeout
	for i in mini(32, _socket.get_available_packet_count()):
		var packet := _socket.get_packet()
		if packet.size() <= 65536 and _socket.was_string_packet():
			_handle_frame(packet.get_string_from_utf8())
		if not _socket or _pending:
			break


func _handle_frame(frame: String) -> void:
	var now := Time.get_ticks_msec()
	if frame.begins_with("0"):
		var hello := _json(frame.substr(1))
		_ping_interval = clampi(int(hello.get("pingInterval", 25000)), 1000, 60000)
		_ping_timeout = clampi(int(hello.get("pingTimeout", 20000)), 1000, 120000)
		_next_ping = now + _ping_interval
	elif frame == "3":
		_pong_due = 0
		_next_ping = now + _ping_interval
	elif frame == "2":
		_socket.send_text("3")
	elif frame in ["1", "41"] or frame.begins_with("44"):
		_retry()
	elif frame.begins_with("42"):
		var parser := JSON.new()
		if parser.parse(frame.substr(2)) != OK or not parser.data is Array or parser.data.size() < 2:
			return
		var event: Variant = parser.data[1]
		if event is String:
			event = _json(event)
		if event is Dictionary:
			_handle_event(str(parser.data[0]), event)


func _handle_event(kind: String, event: Dictionary) -> void:
	if kind == "SYSTEM":
		var data: Variant = event.get("data", {})
		if not data is Dictionary:
			return
		match event.get("type"):
			"connected":
				if _session_key.is_empty() and data.get("sessionKey") is String and not data.sessionKey.is_empty():
					_session_key = data.sessionKey
					_subscribe()
			"subscribed":
				if data.get("channelId") is String:
					_channel = data.channelId
			"revoked":
				_fail("치지직 권한이 해제됐습니다. 다시 승인하세요.")
			"unsubscribed":
				_retry()
		return
	# 유저 세션은 인증한 채널의 이벤트만 구독할 수 있다.
	if not _online or not event.get("channelId") is String or event.channelId.is_empty():
		return
	if not _channel.is_empty() and event.channelId != _channel:
		return
	if kind == "CHAT" and event.get("senderChannelId") is String and event.get("content") is String:
		chat.emit(event.senderChannelId, event.content.strip_edges())
	elif kind == "DONATION" and _with_donation and event.get("donationType") in ["CHAT", "VIDEO"]:
		var amount: Variant = event.get("payAmount")
		if amount is String and amount.is_valid_int() and amount.length() <= 10:
			amount = int(amount)
		if not (amount is int or amount is float):
			return
		if amount > 0 and amount <= 9999999999 and amount == floor(amount):
			donation.emit(int(amount))


func _subscribe() -> void:
	_pending = true
	var events := ["chat", "donation"] if _with_donation else ["chat"]
	for kind in events:
		var path := "/open/v1/sessions/events/subscribe/%s?sessionKey=%s" % [kind, _session_key.uri_encode()]
		var result := await _api(path, HTTPClient.METHOD_POST)
		if result.status < 200 or result.status >= 300:
			_pending = false
			_request_error(result.status)
			return
	_pending = false
	_online = true
	_retries = 0
	state_changed.emit("치지직 채팅과 후원 연결됨" if _with_donation else "치지직 채팅 연결됨", true)


func _request_error(status: int) -> void:
	if status == 401 and not _refresh.is_empty() and _retries == 0:
		_expires = 0
		_retry()
	elif status == 0 or status == 429 or status >= 500:
		_retry()
	else:
		_fail("연결 실패 (%d). 채팅·후원 조회 권한을 확인하세요." % status)


func _retry() -> void:
	_close_socket()
	_retries += 1
	if _retries > MAX_RETRIES:
		_fail("연결이 끊겼습니다. 잠시 후 다시 연결하세요.")
		return
	_retry_at = Time.get_ticks_msec() + (1 << _retries) * 1000
	state_changed.emit("치지직 재연결 중  %d / %d" % [_retries, MAX_RETRIES], false)


func _close_socket() -> void:
	if _socket:
		_socket.close()
	_socket = null
	_pending = false
	_session_key = ""
	_channel = ""
	_next_ping = 0
	_pong_due = 0
	_online = false


func _fail(message: String) -> void:
	shutdown()
	state_changed.emit(message, false)


func shutdown() -> void:
	set_process(false)
	_server.stop()
	_browser = null
	_http.cancel_request()
	_close_socket()
	_id = ""
	_secret = ""
	_token = ""
	_refresh = ""
	_state = ""
	_request_line = ""


func _exit_tree() -> void:
	shutdown()
