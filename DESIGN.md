---
name: Tokis
description: How the Tokis world looks and feels, for anyone (person or agent) building the viewer, the UI or a recipe. Read it before any visual work.
---

# Tokis design

Section order follows the [DESIGN.md](https://github.com/google-labs-code/design.md) draft. This file evolves with every visual decision. Until the production viewer exists, the reference implementation is the prototype at `prototypes/code-assets/index.html`. Once production code exists, palette values live in code and this file names the roles.

## Overview

**Soft Clay Diorama.** The world is a handcrafted matte-clay miniature seen from above: chunky rounded forms, generous bevels, flat matte color per material and soft, even light. It is warm and tactile, like a model someone cares for, polished and modern, and **never blocky or Minecraft-like**.

**Every visual asset is code.** No image generators, no 3D-model generators, no hand-made art. Every object, from a palm tree to a toki to an invention nobody has seen yet, is a **declarative JSON recipe** of rounded primitives that the viewer builds. This direction won over three others (painted storybook, smooth low-poly, tilt-shift miniature) and over an image → Tripo/Meshy pipeline for three reasons:
- it is the most consistent across hundreds of AI-made assets
- it reads best at small isometric size
- it makes an invention pure text, so the guardian's AI Gateway key pays for all of it

The camera is **isometric and orthographic**: the viewer can rotate around the island, tilt within limits and zoom. The default frames the whole island; zooming in rewards with detail. Each island reads as a diorama tile with a visible earth cross-section at its edges.

## Colors

Recipes reference **palette keys**, never raw hex values.

| Group | Keys (hex) | Use |
|---|---|---|
| Nature base | `green1` #86a65c, `green2` #5f8a55, `green3` #b3c47a, `sand1` #ecd9ad, `sand2` #d9bd8c, `earth1` #9a6b4c, `earth2` #6f4c3b, `stone1` #b0aaa0, `stone2` #86827d, `water1` #86d6c8, `water2` #43a9b8, `offwhite` #f5eee0 | Terrain, vegetation, rocks, water. Fixed forever: nature is the anchor |
| Flower accents | `petalPink` #eda6ad, `petalYellow` #f3d36e | Color richness in vegetation, so the world doesn't look plastic |
| Building materials | `wood` #a67c56, `woodDark` #7b5a41, `mud` #bf9a78, `clay` #a3806a, `straw` #dcc272, `reed` #c4a968, `cloth` #d8c7a0, `linen` #efe6d0, `leather` #8d5e41, `fur` #cdbb9f, `shade` #3f322c, `charcoal` #4b423d | Structures, tools, clothing |
| Plant dyes | `dyeMadder` #b9604f, `dyeIndigo` #5f72a0, `dyeMoss` #7d8f58 | Dyed cloth, once dyeing exists |
| Light | `ember` #f58a3c, `flame` #ffc55c, `glowWarm` #f6d691, `glowMoss` #bdecc0 | Fire, lit windows, glowing things (with `glow`) |
| Toki range (reserved) | skins `skinPeach` #f3c9a7, `skinSun` #e6ab82, `skinTan` #cf8d63, `skinCocoa` #a8623f, `skinUmber` #784631; blush `blushRose` #ee9d95, `blushClay` #c9674f, `blushDeep` #93503f; hair `hairInk` #3b2d2b, `hairUmber` #5e3d2c, `hairRust` #b3542e, `hairSand` #d8b46a, `hairAsh` #cfc9bd; `ink` #2b2422 | Tokis only. No building uses these, so tokis always stand out |
| Era accents | bronze: `amber` #e8a63a, `bronze` #c9984c (hammered metal); shell and steam: `coral` #f2907f, `coralDeep` #dc6f6c, `nacre` #efe6f1, `kelp` #3f6f5a | One saturated color plus one signature material per era |

- **70 / 20 / 10:** about 70% nature and neutrals, 20% building materials, 10% era accent.
- **Era accents are open-ended.** The starting castaway era has none (fibers and leaves only). When the historian declares a new era, it gets a free hue from the color wheel and a signature material; these are added to the palette and to the recipe-writing brief as `era accent: <color>, signature material: <material>`. Nothing has to be redesigned.
- **`tone`** (−3…3) varies lightness within a key, and **`jitter`** adds seeded variation, so twenty palm trees are never identical.

## Typography

- **UI:** a rounded sans-serif (`ui-rounded`, SF Pro Rounded, Nunito as fallback) for panels and data.
- **World documents:** a warm serif for the gazettes and the Almanac, so they feel like documents of the world. Not chosen yet.

## Layout

- **The world is the star:** the scene fills the screen and the UI floats over it in small cards at the corners. No sidebars, no chrome.
- **Prototype layout:** the title card is top left with the info card under it, the Actions card is under that, the Recipe lab is top right, and the time bar is bottom center.
- **Cards never cover the center** of the default view.

## Motion

- **Day and night:** a slow cycle with four states: pink **dawn**, clean **noon**, **golden hour** (the "cover" state) and lavender-blue **night**. Night stays readable (the terrain is still visible), and fires, windows, torches and lanterns become warm points of light. Night lights show a civilization's progress better than any panel.
- **Tokis are never frozen:** idle bobbing, blinking, glancing around. Between ticks the viewer interpolates walking and working so everything looks continuous.
- **Animations are generic by type,** never per object. A new invention reuses an existing animation (see Imagery, Sockets and grips).
- **Projects** fill in part by part. The next part is tinted brighter and pops slightly when it lands, the builders work in sync, and they cheer when it is done.
- **Declarative animation** (`spin`, `sway`, `bob`, `pulse`, `flicker`, `puff`) is all a recipe can ask for.
- **Camera:** it glides to a focused toki, and the glide should be quick (the prototype's is too slow).

## Elevation & Depth

- **Assets carry no baked light.** All light comes from the viewer, so one asset library works at any hour.
- **Lighting:** one soft directional sun, high ambient light and a strong ambient-occlusion feel, which is what gives the miniature look. A soft contact shadow sits under every object.
- **Cards:** warm cream, with soft drop shadows.
- **Tilt-shift:** only a very light one, optional, at far zoom, and off while rotating.

## Shapes

- **Everything is rounded.** Every primitive is built with bevels; cylinders and cones are bevelled lathes, and open torus arcs get caps. **A recipe cannot produce a hard edge.**
- **Chunky over fine:** thin things (ropes, spears, antennae) are thickened, and loose things (single hairs, loose straw) are merged into masses.
- **Silhouette first:** every object should be recognizable as a dark shape at mid zoom.

## Components

All cards share one family: cream, rounded corners, soft shadow, rounded sans.

- **Info card:** opens when a toki is clicked. It shows name, era and outfit, current activity, and a one-line thought.
- **Project card:** opens when a construction site is clicked. It shows what is being built, the stage ("Laying the stone base · 3 tokis building"), who proposed it and who helps, and a progress bar.
- **Time bar:** dawn, noon, golden and night, plus a slider and play/pause.
- **Brain card** (planned): a toki's public configuration, edit history, diary and relationships.
- **Gazette and Almanac** (planned): world documents set in the serif.
- **Actions card and Recipe lab:** prototype-only development tools. The first makes a toki perform an action; the second validates and spawns a pasted recipe.

## Imagery

### Recipes

A recipe is **data only**. In the real world an LLM writes recipes at runtime, and model-written code never runs in a viewer's browser. One generic renderer, `buildFromRecipe`, always runs `validateRecipe` first:
- unknown shapes, keys, palette keys or pivot names are rejected
- numbers are clamped and reported as warnings
- counts are capped (160 parts, 700 meshes after expansion, 24 pivots, 2 lights)
- objects spawned at runtime are fitted to a bounding box

```
recipe = {
  name, kind: prop | building | toki | invention, era, note,
  scale (0.2–3), contact (soft ground-shadow radius),
  pivots: { <name>: { at, rot, parent, anim: { type, axis, speed, amp, phase } } },
  lights: [ { at, color: <palette key>, intensity, range, flicker } ],   // driven by night
  parts:  [ part, ... ]
}
part = {
  shape: roundedBox{size,bevel} | sphere{r} | capsule{r,h} | cylinder{r|rTop,rBottom,h,bevel}
       | cone{r,h,bevel} | torus{r,tube,arc} | lathe{profile:[[radius,y],...],smooth},
  at, rot (degrees), scale, color: <palette key>, tone, glow (0–1), pivot, jitter,
  ring:   { count, radius, start, arc },     // copies around the Y axis
  repeat: { count, at, rot, scale }          // cumulative steps: spirals, stacks, tapering chains
}
```

- **Size guide:** a toki is about 30 parts; a hut is 26–32; a complex invention is about 50.
- **Accuracy:** simple inventions (10–20 parts) usually land in one shot. Complex ones need a second critique pass, and later a thumbnail check by a vision model.
- **Ground terrain and water** are the only non-recipe meshes.

### Recipe-writing brief

This is the style prompt every recipe writer (agent or person) follows. The era's descriptor from the historian is appended when it exists.

```
Write a Tokis recipe: declarative JSON only, using the documented shapes and palette keys.
Style: Soft Clay Diorama. Chunky rounded forms, generous bevels, simplified shapes with no
fine detail, flat matte color per material. Thicken anything thin; merge anything loose.
Strong, readable silhouette at small isometric size. Charming and a little lopsided, as if
handmade. Use tone and jitter for natural variation. Nature keys for natural parts, building
keys for built parts, the era accent for at most ~10% of the object. Never use the toki skin,
blush or hair keys on objects. Parts must touch: nothing floats, nothing is buried.
Upgrades of an existing object keep its footprint and doorway.
Era accent: <color>. Signature material: <material>. Era notes: <historian's descriptor>.
```

### The toki body

Tokis are stylized humans, a design chosen from five prototyped options (rounder humans, otter folk, mushroom folk and tortoise folk were the others). There is one toki body; individuals differ only by the traits below.

- **Proportions:** stylized humans about 2.5 heads tall, with a neck, longer legs and visible arms with hands. Proportions never change between individuals.
- **Face:** oval ink eyes with a white highlight, brows, a small nose bump, a small smile, blush on the cheeks. Stylized and warm, never uncanny.
- **Individuality:** skin tone (5), hair color (5), hair style (crop, swaying ponytail, curls, bob, topknot), an optional full beard, sash color, and height (0.93–1.07) and build (0.92–1.1) variation. All are generated at creation.
- **Pivots:** `body`, `head`, `eyes`, `armL/R` and `legL/R`, always present. Hair can carry its own swaying pivot.
- **Template:** the race is a data template (`RACES.toki`), and `makeRaceRecipe(race, traits)` expands it into plain recipe JSON.

### Outfits and eras

- **Clothing is invention:** only the starting loincloth exists at first. Every garment is recipe parts attached to body pivots, made from what the island knows (shells and kelp on one island, furs and metal on another).
- **Prototyped outfits:**
  - castaway loincloth
  - woven fiber
  - leather and fur
  - bronze: linen tunic, sash, hammered chest disc with an amber boss, arm bands, sandals, bronze circlet
- **A sash or belt carries through every era's outfit,** a nod to the first loincloth.
- **A brow band** is a woven headband in a weaving era and a hammered circlet in a metal era.
- **Each toki wears what it owns.** Fashion spreads by imitation, so each island develops its own look.

### Sockets and grips (planned)

- **Body sockets:** right hand, left hand, back, waist, head and shoulder. They are fixed points on the rig and move with the animations.
- **Every carryable recipe declares** its **grip point**, its **hold type** (one-handed, two-handed, shoulder, back, waist, on the head) and its **use animation** from a fixed list: thrust, strike, chop, throw, dig, carry, and so on.
- **The viewer aligns** the grip point with the socket. When not in use, a tool moves to the back or shoulder socket.
- **The judge checks the combination makes sense** (a basket can't "thrust"). Any future invention is held and used correctly with no new code.

### Placement (planned)

Every building or object declares how it is placed. The server's placement solver finds the nearest valid exact spot from a toki's rough intent, or explains why there is none.

| Type | Examples | Solver |
|---|---|---|
| Ground | houses, kilns | Needs near-flat land: levels the soil under the footprint, or rejects slopes that are too steep |
| Shore | docks | Finds the land–water edge and orients perpendicular to it, half on land and half over water |
| Span | bridges | Finds two facing banks and stretches to the gap (repeats planks by length) |
| Floating | rafts, boats | Floats at water level |
| Draped | paths, fields, fences | Conforms to the terrain surface |
| Hillside | mine entrances | Sets into a hill face |

- **"Reach ground":** parts marked with it (dock pilings, stilts, tower legs) **stretch down until they touch the bottom or the terrain**, so the same dock looks right in a shallow river or a deep bay.
- **Footprints are regular** (square or round) so objects fit the grid.

### Terrain and water

- **Terrain** is a height grid with materials (see docs/vision.md), drawn as a diorama tile with a banded earth cross-section and embedded pebbles at the edges. Only changed chunks are redrawn.
- **Water** uses its own simple shader: a depth tint, a wobbling stylized foam rim and gentle motion, the same in every era.

### Performance

- **Static scenery** is baked into a few vertex-colored meshes, one per material class. Materials are shared by surface class (roughness and metalness), never by color.
- **Animated objects** get one mesh per pivot and material class.
- **Lights:** recipes declare lights, but only about 8 real point lights exist, assigned to the ones nearest the camera focus. Every light also gets a cheap glow decal on the ground.
- **Shadows:** one shadow map that follows the camera target and tightens with zoom.
- **Measured:** the prototype island (about 900 objects, 30 tokis) holds 60 fps on an Apple M4 Pro.
- **Main risk:** triangle count on weak GPUs. The first levers are a lower device pixel ratio and a smaller shadow map.

## Do's and Don'ts

- **Do** keep recipes pure data, and validate before building anything.
- **Do** design for silhouette and color at mid zoom first, and detail last.
- **Do** keep nature on the fixed base palette and let eras speak through accents and materials.
- **Do** make upgrades keep the original footprint, so a building reads as the same place grown.
- **Don't** make anything blocky, faceted or Minecraft-like.
- **Don't** bake light or shadow into an asset.
- **Don't** use toki skin, blush or hair colors on objects.
- **Don't** make the night dark; make it lavender and lit.
- **Don't** let roofs or tall props permanently hide tokis at the default angle.
- **Don't** rely on tiny props (a fishing line, a small basket) to tell what a toki is doing. Exaggerate them.
- **Don't** use emojis as assets or icons.
