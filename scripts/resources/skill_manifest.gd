class_name SkillManifest
extends Resource

## Explicit runtime manifest for active legacy character skills. Directory
## enumeration is unavailable in some exported/headless environments.
@export var skills: Array[SkillData] = []
