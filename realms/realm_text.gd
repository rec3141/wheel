class_name RealmText
extends RefCounted
## On-screen lines from realm data. An entry is a plain string or
## {text, source, rights, alt}. Lines whose rights are "US" (public domain in
## the US only, e.g. Evans-Wentz 1927) are replaced by `alt` when Tuning
## "text.worldwide" is true, for a worldwide release.

static func line(data: Dictionary, key: String) -> String:
	return of(data.get("text", {}).get(key, ""))

static func of(v) -> String:
	if v is Dictionary:
		if bool(Tuning.v("text.worldwide", false)) and String(v.get("rights", "")) == "US":
			return String(v.get("alt", ""))
		return String(v.get("text", ""))
	return String(v)
