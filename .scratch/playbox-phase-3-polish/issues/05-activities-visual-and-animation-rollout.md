# 05 — Activities Visual & Calm Animation Rollout (Shape Sorter, Move & Go)

Status: ready-for-agent
Blocked by: 01, 03

## Goal
Upgrade Shape Sorter and Move & Go to the cohesive Warm Picture-Book aesthetic and calm Montessori / Pok Pok animation polish while preserving all playtested mechanics (`52.5px` snap radius, 12 shapes, `5.2s` horizon obstacle approach, stumble-and-rub-head recovery).

## Scope
- **Shape Sorter:** Warm birch/beech wooden puzzle board resting on a soft linen playmat, hand-painted tactile wooden shape blocks with soft bevels & warm-brown edges, calm glowing snap feedback, and gentle floating paper-star + warm sunburst 3-of-3 celebration.
- **Move & Go:** Warm picture-book Forest Trail (painted pines, sunbeams, mossy logs, woodland archway) and Storybook Town Street (watercolor cottages/shops, painted cars, friendly pedestrians/pets, striped awnings), rear-facing storybook explorer (Rive slot + articulated Warm Picture-Book Flame fallback), and calm floating-star celebration.
- Smooth Wind-Down twilight & paper-grain overlay matching the Worlds.
- Wire this ticket's Actors through `RiveActorSlot` (`lib/flame/rive_actor_slot.dart`), following `docs/rive-contracts.md`. Ship a `.riv` only where it beats the sprite.
