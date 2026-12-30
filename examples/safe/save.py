import json, os
settings = json.load(open("settings.json"))
settings["theme"] = "dark"
with open("settings.json.tmp", "w") as f:
    json.dump(settings, f)
os.replace("settings.json.tmp", "settings.json")
