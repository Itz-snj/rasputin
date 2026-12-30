import json
settings = json.load(open("settings.json"))
settings["theme"] = "dark"
with open("settings.json", "w") as f:
    json.dump(settings, f)
