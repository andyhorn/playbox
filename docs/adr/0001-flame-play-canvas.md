# Use Flame for the play canvas inside a Flutter shell

Status: accepted

Playbox needs smooth 60–120fps sprite dragging, multi-touch tolerance, particle effects (water spray, dirt puffs), and tweened animations inside each World, alongside accessible UI overlays for the Home Hub and Parent Corner. We decided to render each World on a Flame 2D `GameWidget` canvas while keeping the Home Hub, navigation chrome, and Parent Corner in standard Flutter widgets, rather than building the entire play canvas out of Flutter `Stack`/`Draggable` widgets or writing the entire UI inside Flame. Switching away from Flame later would require rewriting the play canvas and input handling, so this boundary is kept explicit by isolating domain/world state from Flame rendering components.
