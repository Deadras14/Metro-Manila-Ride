extends Node
## Shared wallet for every career. Reads and writes the single wallet block in
## SaveManager.profile and keeps a short transaction ledger.

signal wallet_changed(balance: int)
signal transaction_recorded(entry: Dictionary)

const LEDGER_LIMIT := 40

var _balance: int = 0


func _ready() -> void:
	if SaveManager.has_signal("profile_loaded"):
		SaveManager.profile_loaded.connect(_sync_from_profile)
	_sync_from_profile()


func _sync_from_profile() -> void:
	_balance = balance()
	wallet_changed.emit(_balance)


func balance() -> int:
	if not SaveManager.profile.has("wallet"):
		return 0
	return int(SaveManager.profile["wallet"].get("balance", 0))


func currency_symbol() -> String:
	return "₱"


func format_money(amount: int) -> String:
	var negative := amount < 0
	var digits := str(absi(amount))
	var out := ""
	while digits.length() > 3:
		out = "," + digits.substr(digits.length() - 3) + out
		digits = digits.substr(0, digits.length() - 3)
	out = digits + out
	return ("-" if negative else "") + currency_symbol() + out


func can_afford(amount: int) -> bool:
	return balance() >= amount


func credit(amount: int, reason: String, category: String = "income") -> bool:
	if amount <= 0 or not SaveManager.profile.has("wallet"):
		return false
	var wallet: Dictionary = SaveManager.profile["wallet"]
	wallet["balance"] = int(wallet.get("balance", 0)) + amount
	wallet["lifetime_earned"] = int(wallet.get("lifetime_earned", 0)) + amount
	_record_ledger(wallet, amount, reason, category)
	_after_change()
	return true


func debit(amount: int, reason: String, category: String = "expense") -> bool:
	if amount <= 0 or not SaveManager.profile.has("wallet"):
		return false
	var wallet: Dictionary = SaveManager.profile["wallet"]
	if int(wallet.get("balance", 0)) < amount:
		return false
	wallet["balance"] = int(wallet.get("balance", 0)) - amount
	wallet["lifetime_spent"] = int(wallet.get("lifetime_spent", 0)) + amount
	_record_ledger(wallet, -amount, reason, category)
	_after_change()
	return true


func _record_ledger(wallet: Dictionary, delta: int, reason: String, category: String) -> void:
	var ledger: Array = wallet.get("ledger", [])
	ledger.push_front({
		"delta": delta,
		"reason": reason,
		"category": category,
		"time": int(Time.get_unix_time_from_system()),
	})
	if ledger.size() > LEDGER_LIMIT:
		ledger.resize(LEDGER_LIMIT)
	wallet["ledger"] = ledger
	transaction_recorded.emit(ledger[0])


func recent_transactions() -> Array:
	if not SaveManager.profile.has("wallet"):
		return []
	return SaveManager.profile["wallet"].get("ledger", [])


func _after_change() -> void:
	_balance = balance()
	wallet_changed.emit(_balance)
	SaveManager.save_profile()
