# Need for WiFi

A fast-paced 2D momentum action-platformer built in **Godot 4.8**, designed around movement tech, momentum canceling, parries, and mainly speedrunning.

🎮 **Play in your browser on itch.io:** [manumarcus.itch.io](https://manumarcus.itch.io/) *(update with your direct game link)*

---

## Gameplay & Mechanics

* **Momentum-Based Movement:** Chain air slides, wall bounces, and enemy parries to push past standard movement speed caps.
* **Shotgun Slide-Cancel:** Firing the shotgun during a ground or air slide cancels the slide state immediately, but also build up momentum in the opposite direction (aim dependant btw).
* **Timed Parry System:** Deflect flying enemies with tight timing windows, hitstop feedback, and directional knockback boosts.
* **Global Speedrun Leaderboard:** Integrated with **SilentWolf** (with automatic local fallback) to track and rank the fastest completion times.

---

## Controls

| Action | Input |
| :--- | :--- |
| **Move** | `A` / `D` |
| **Jump / Wall Bounce** | `Space` |
| **Slide / Air Slide** | `Q` |
| **Shoot (Shotgun)** | `Left Mouse Button` *(cancels slide)* |
| **Parry** | `Right Mouse Button` or `F` |
| **Submit Score / Continue** | `Enter` / `Space` |

---

## Technical Overview

* **Engine:** Godot 4.8 (GDScript)
* **Architecture:** Modular finite **State Machine** managing player states (`Grounded`, `Airborne`, `GroundSlide`, `AirSlide`, `WallBounce`) with jump buffering, coyote time, wall-coyote detection, and opposite-wall instant bounce resets.
* **Leaderboard Integration:** Custom `VictoryLeaderboard` controller communicating with SilentWolf APIs via inverted millisecond scoring for ascending time rankings, falling back to local storage when offline.

---

## Running the Project Locally

1. Clone this repository:
   ```bash
   git clone [https://github.com/manureis1704-alt/needforwifigamerepository.git](https://github.com/manureis1704-alt/needforwifigamerepository.git)
