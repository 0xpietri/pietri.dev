# BlenderKit plants (local only)

The `.glb` files here are **not committed**. They are marcos's free BlenderKit downloads under
BlenderKit's *Royalty Free* licence, which allows using them inside our work but not handing
them out as files, and this repository is public.

Rebuild them (downloads into `/mnt/ai-models/outputs/raw/blenderkit/`, then crops, thins,
scales and exports here):

```
/home/marcos/.local/bin/blender --background --factory-startup --disable-autoexec \
    --python scripts/studio/build_blenderkit_plants.py
/home/marcos/.local/bin/godot --headless --path studio --import
```

| File | BlenderKit asset | Author | Used as |
| --- | --- | --- | --- |
| `hydrangea.glb` | Hydrangea light yellow (`0a565b11-2f7a-4925-939d-1a9048824fae`) | Alexander Novgorodtsev | bush on the kitchen's top shelf |
| `hanging_ivy.glb` | Wall Artificial Hanging Plants (`54987938-400a-4229-bc85-77cc2acfbccf`) | Pandora Land | hanging from the top shelf |
| `climbing_roses.glb` | Climbing Roses Wall Grow Top yellow (`3b52534c-47ac-4e41-aeb7-41897c94bc6f`) | Pandora Land | hanging from the top shelf |
| `ivy_wall.glb` | Wall Artificial Hanging Plants (`54987938-400a-4229-bc85-77cc2acfbccf`), lower bush | Pandora Land | leaf wall along the top shelf |
| `olive_tree.glb` | Indoor Plant Kit.002 (`c6fe876b-4d09-4c10-9f03-4f004d0e1e7d`) | Arsha Flora | olive tree by the fridge |

Without these files the studio still runs; `Furniture/Greenery` just stays empty.
