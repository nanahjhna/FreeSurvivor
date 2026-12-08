class_name CharacterManifest
extends Resource

## Explicit runtime manifest for exported builds where directory enumeration
## can be unavailable. CharacterData remains the source of truth for each ID.
@export var characters: Array[CharacterData] = []
