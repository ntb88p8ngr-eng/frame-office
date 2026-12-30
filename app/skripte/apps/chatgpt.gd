extends "res://skripte/apps/webapp.gd"
## Die eigene Sitzung auf chatgpt.com ist unabhängig vom API-Key der Büro-Agents.


func vorgabe() -> Dictionary:
	return {"id": "web:chatgpt", "name": "ChatGPT", "symbol": "kachel:chat:086657", "web": "https://chatgpt.com/"}
