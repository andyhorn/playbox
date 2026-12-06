# 04: Dig Site World sandbox

**What to build:** Implement the complete **Dig Site** **World** on the shared data-driven sandbox engine with three **Toys** (**Excavator**, **Dump Truck**, **Crane**) and three **Hotspots** (**Dirt Mounds**, **Block Pad**, **Traffic Cone**). The **Excavator** scoops **Dirt Mounds** with dirt-puff particles to uncover hidden rocks/bones (which auto-refill after cooldown), the **Dump Truck** collects uncovered items and tips its bed on tap, the **Crane** lifts and stacks up to three blocks onto the **Block Pad** (tappable to playfully knock down and reset), tapping the **Traffic Cone** wobbles and beeps, and **Wind-Down** dims the site to sleep.

**Blocked by:** 02: Parent Gate, Parent Corner, Quiet Mode, and Wind-Down persistence

**Status:** ready-for-agent

- [ ] **Excavator** drags within bounds and scoops **Dirt Mounds** to trigger dirt-puff particles and reveal hidden rocks or bones; cleared mounds refill after a short cooldown.
- [ ] **Dump Truck** accepts uncovered rocks/bones and tips its bed with a rumble and bounce animation when tapped.
- [ ] **Crane** lifts and stacks up to 3 blocks onto **Block Pad**, and tapping the stack or crane knocks/resets the blocks playfully.
- [ ] Tapping **Traffic Cone** plays a wobble animation and friendly beep (respecting **Master Volume** and **Quiet Mode**).
- [ ] During **Wind-Down**, **Dig Site** dims to night and **Toys** respond with gentle sleepy animations and chimes.
- [ ] Pure Dart `WorldController` tests verify scoop/reveal/refill loops, **Dump Truck** load-and-tip transitions, 3-block **Block Pad** stacking/reset, and **Wind-Down** behavior.
