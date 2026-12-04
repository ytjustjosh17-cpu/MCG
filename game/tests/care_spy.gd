extends Sfx
## care_test.gd: a sound player that only writes down what it was asked to play.
var log_to: Array = []


func _ready() -> void:
	pass


func play(n: String) -> void:
	log_to.append(n)
