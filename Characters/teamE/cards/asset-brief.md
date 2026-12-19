ASSET      CH_Nailong, CH_Kanna, CH_Remita, CH_Pink, CH_Pide
CATEGORY   Character, rigid segmented bipeds
VIEWS      Arena/art/nailong.png and hero17–20.png, 360 px card height, near front orthographic. Screen casing drawn in perspective. Ground rows 350,351,350,351,353.
SCALE      0.24 game units per pixel, ground at Z=0, Blender -Y front. Native model range 82–84. No physical metre reference.
PROPORTIONS  Head widths 224/174/184/208/118, chin rows 198/168/204/204/195, grip rows 238/248/286/280/267. Hip rows 295/246/290/293/266. Centre columns 121/91/150/130/111. Other measured stations in build.py.
PARTS      LegL/R, Body including fixed garments and tail, ArmL/R, Head including ears, crest, hood and visor, independent weapons on the same grip as the arm. Rigid motion in actors/puppets.gd.
SILHOUETTE  Round yellow cheeks and tapered tail, double peaked fox hood, squared CRT and aerial, long paired pink locks under a white pet, lightning crest above swept cape.
MATERIALS  Original sRGB card UVs, vertex colour on uncovered surfaces, matte cloth and skin, painted hardware. Use the game's unlit toon shader.
ARTICULATION  Existing runtime pivots, no separate animation tracks. Empty hands at rest. Keep the trident on the back until the ultimate.
INFERRED   All depth profiles, hidden backs, seams, soles, weapon grips and action-only props. The robot screen faces forward while the housing wraps around the sides.
TARGET     Godot GLB, under 35k triangles per player per Characters/roundtrip.py. Orthographic preview 12°, game 53.5°, about 90 pixels high.
