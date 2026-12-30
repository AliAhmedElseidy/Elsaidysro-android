extends "res://scripts/ui/beta_dialog.gd"






const Txt: = preload("res://scripts/ui/login/login_text.gd")

var _busy: = false
var _url: = ""

func setup(_arg) -> void :
	_busy = false
	_url = ""
	title = "Change password"
	body = "We e-mail you a link. You set the new password on the website."
	buttons = [["ok", "Send link", true], ["cancel", "Cancel", true]]

func on_button(id: String) -> void :
	if id == "cancel":
		close()
		return
	if id == "web":
		if _url != "":
			OS.shell_open(_url)
		close()
		return
	if id != "ok" or _busy:
		return
	_busy = true
	buttons = [["ok", "…", false], ["cancel", "Cancel", true]]
	queue_redraw()
	var net: = get_node_or_null("/root/Net")
	var r: Dictionary = await net._http(HTTPClient.METHOD_POST, "/api/v1/auth/password/request", {}, true) if net != null else {"code": 0}
	_busy = false
	var b: Dictionary = r.get("body") if r.get("body") is Dictionary else {}
	if int(r.get("code", 0)) == 200:
		var m: = str(b.get("message", "")).strip_edges() if b.get("message") != null else ""
		if m == "":
			m = ("We sent a link to %s." % str(b.sentTo)) if b.get("sentTo") != null else "We sent you a link."
		body = m
		buttons = [["cancel", "Close", true]]
	elif str(b.get("code", "")) == "err.account.no_email" or str(b.get("error", "")) == "err.account.no_email":
		_url = str(b.get("url", "")) if b.get("url") != null else ""
		body = Txt.p_acc_err(r)
		buttons = [["web", "Open website", _url != ""], ["cancel", "Close", true]]
	else:
		body = Txt.p_acc_err(r)
		buttons = [["ok", "Send link", true], ["cancel", "Cancel", true]]
	queue_redraw()
