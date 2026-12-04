Medieval Weapons & Items - FBX + PNG
====================================

The weapons, shields and item models of a top-down medieval RPG: 60 weapons (35 plus 20 enchanted
copies and 5 orc-made), 10 shields, and 116 item models (armour on the ground, jewellery, potions,
scrolls, tomes, gems, gold, food, herbs, crafting materials, creature parts, ammunition, bags),
with 203 item icons.

Contents
- Weapons/Models/*.fbx         one weapon or shield per file. *_Rune = the enchanted copy.
- Weapons/Models/weapons.json, shields.json
                               per model: holding hand, triangle count, bounds, enchanted or not
- Weapons/Textures/            T_Weapons (colour atlas, 2048x2048), _MS (metallic in R, smoothness in A,
                               Unity's layout; for roughness use 1 - A), _Glow (rune glow mask), _Spark
                               (particle sprite); T_Shields the same for the shields
- Items/Models/IT_*.fbx        one item per file, lying or standing as it sits on the ground
- Items/Models/T_*.png         the textures the FBX files name (the armour's baked colour textures,
                               512x512, and four herbs' leaves), beside them so importers find them
- Items/Textures/Kit/          textures some items share (a goods atlas, paper, bark, ores)
- Items/materials.json         every material name in the FBX files: its colour (sRGB), metallic,
                               smoothness, and texture if it has one. Most items are plain colours.
                               The herbs' leaf cards carry alphaCutoff + doubleSided: cut the texture's
                               alpha out and draw both faces
                               IT_Tint is a placeholder colour: give it the item's own (a potion's draught, a
                               scroll's seal, a gem); the colours are in items.json
- Items/items.json             every item: id, name, kind, group, model + fbx, icon, glow mask, tint colour
                               (paths in both JSON files are relative to this MedievalItems folder)
- Items/IconSheet.png          every icon on one sheet, grouped, with its item's name
- Items/Icons/*.png            128x128 icons with transparent backgrounds; Outline/ holds a glow mask
                               per icon (white where a magic item's glow goes)

Things to know
- Units are metres. Weapons: the origin is where the hand closes on the grip, +Y along the handle.
  Items: the origin is on the ground under the model.
- Made to be seen from a top-down game camera. The armour pieces are the characters' own worn
  garments laid down and pressed flat (1,000 to 4,000 triangles); most other items are a few hundred.
- Some icons show items whose models are in my other packs (goblin weapons in Humanoids, mushrooms
  and a candlestick in the Medieval Village Kit). Their icons are here; their models are there.

How it was made: AI-generated. An AI coding assistant (Claude, via Claude Code) wrote the
Blender Python scripts that build the models and bake their textures, and the Unity scripts that
render the icons, directed and reviewed by a person. No image model was used.
Weapons source: https://github.com/danielgruginski/Weapons
Items source (Blender scripts + the icon renderer): https://github.com/danielgruginski/Items

Licence: CC0 1.0 (see LICENSE.txt).
