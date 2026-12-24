extends SceneTree

## SMTP client test against a local fake mail server:
##   python3 tools/fake_smtp.py 2525 /tmp/opencode/smtp_message.txt &
##   ~/bin/godot-bin --headless --path . -s res://tests/test_mail.gd

const PORT := 2525


func _initialize() -> void:
	var settings := {
		"host": "127.0.0.1",
		"port": PORT,
		"tls": false,
		"user": "tester",
		"pass": "secret",
		"from": "from@example.com",
	}
	var mailer := Mailer.new(settings)
	var err := mailer.send("to@example.com", "Marriage activation code", "तपाईंको कोड: 123456")
	print("MAIL_RESULT: ", err if err != "" else "ok")

	var unconfigured := Mailer.new({})
	var err2 := unconfigured.send("to@example.com", "x", "y")
	print("UNCONFIGURED_RESULT: ", err2 if err2 != "" else "ok")
	quit(0)
