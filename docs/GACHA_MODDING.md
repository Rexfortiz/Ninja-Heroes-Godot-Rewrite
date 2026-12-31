# Gacha Mechanics & Modding Guide

This guide explains how the offline gacha probability system works in **Ninja Heroes Offline (Godot 4.8)** and exactly which files and constants to edit if you want to customize drop rates or pools.

---

## 1. Overview

- **Ninja Hut (`bid = 1`)**, **Special Claw (`bid = 17`)**, and **Ninjutsu School (`bid = 2`)** share tier-weighted probability tables derived from the original APK's `Catchninja.json` high-tier distribution (`SS 9.00%`, `SSS 2.00%`, `UR 0.60%` max).
- **All 220 D–UR Ninjas Included:** Every role in `data/tables/Role.json` (including the 4 UR roles that originally had `gacha = 0`) is enabled with `"gacha": 1`.
- **Progressive Building-Level UR Scaling:** At **Lv.1**, the UR drop chance starts at **0.06%** and increases linearly by **+0.06% per building upgrade** until reaching the full **0.60%** rate at **Lv.10**.
  - On each roll, the unused UR weight `(60 - ur_weight)` is automatically added to the **lowest tier** in that pool (`B` for Advanced, `A` for 10-combo guarantee slot, `S` for Special Claw) so the total weight is always exactly **10,000 (`100.00%`)**.
- **Pity / Guarantees:**
  - **Ninja Hut 10-Combo:** Guarantees at least one **Class A+** ninja per 10 pulls.
  - **50-Pull Guarantee UR Pity:** Always grants a **UR (`quality = 8`)** ninja regardless of building level (random UR in Ninja Hut; player-selected UR in Special Claw).
  - **Special Claw 50x (`14,900 Gold`):** Grants 5 guaranteed UR ninjas plus 45 rolls using the scaled Special Claw table.
- **Independent Systems (NOT affected by these tables):**
  - **Scroll Train** (`roll_scroll_skill`) — Always grants a **100%** match for the scroll's exact grade.
  - **Summon School** (`roll_summon_skill`) — Uses its own separate logic and is unaffected by `GACHA_RATES_*` or building levels.

---

## 2. Default Drop Rate Tables

All weights are integers out of **10,000 (`100.00%`)**, so `100` = `1.00%`, `60` = `0.60%`, and `6` = `0.06%`.

### Tier Weights by Mode (at Building Lv.10)

| Mode | D (`1`) | C (`2`) | B (`3`) | A (`4`) | S (`5`) | SS (`6`) | SSS (`7`) | UR (`8`) |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| **Basic** (Ninja Hut & Ninjutsu School) | 45.00% (`4500`) | 35.00% (`3500`) | 15.00% (`1500`) | 4.00% (`400`) | 1.00% (`100`) | — | — | — |
| **Advanced** (Ninja Hut & Ninjutsu School) | — | — | 40.00% (`4000`) | 32.00% (`3200`) | 16.40% (`1640`) | **9.00%** (`900`) | **2.00%** (`200`) | **0.60%** (`60`) |
| **Adv 10-Combo Guarantee A+** (slot 10 fallback) | — | — | — | 40.00% (`4000`) | 48.40% (`4840`) | **9.00%** (`900`) | **2.00%** (`200`) | **0.60%** (`60`) |
| **Special Claw** (`Catchninja.json` exact) | — | — | — | — | **88.40%** (`8840`) | **9.00%** (`900`) | **2.00%** (`200`) | **0.60%** (`60`) |

### Progressive UR Rate by Building Level (`1`–`10`)

Applies independently to **Ninja Hut (`bid = 1`)**, **Ninjutsu School (`bid = 2`)**, and **Special Claw (`bid = 17`)**:

| Building Level | UR Weight (`/10000`) | UR Chance | Extra Weight Added to Lowest Tier |
|---:|---:|---:|---:|
| Lv.1 | `6` | **0.06%** | `+54` (`+0.54%`) |
| Lv.2 | `12` | **0.12%** | `+48` (`+0.48%`) |
| Lv.3 | `18` | **0.18%** | `+42` (`+0.42%`) |
| Lv.4 | `24` | **0.24%** | `+36` (`+0.36%`) |
| Lv.5 | `30` | **0.30%** | `+30` (`+0.30%`) |
| Lv.6 | `36` | **0.36%** | `+24` (`+0.24%`) |
| Lv.7 | `42` | **0.42%** | `+18` (`+0.18%`) |
| Lv.8 | `48` | **0.48%** | `+12` (`+0.12%`) |
| Lv.9 | `54` | **0.54%** | `+6` (`+0.06%`) |
| Lv.10 | `60` | **0.60%** | `0` (`0.00%`) |

---

## 3. Files to Edit for Modding

| File | Symbol / Field | What It Controls |
|---|---|---|
| [`scripts/autoload/SaveManager.gd`](../scripts/autoload/SaveManager.gd) | `GACHA_RATES_BASIC` | Tier weights for Basic Capture (Ninja Hut) & Basic Train (Ninjutsu School) |
| [`scripts/autoload/SaveManager.gd`](../scripts/autoload/SaveManager.gd) | `GACHA_RATES_ADV` | Tier weights for Advanced Capture / 10-combo (Ninja Hut) & Advanced Train (Ninjutsu School) |
| [`scripts/autoload/SaveManager.gd`](../scripts/autoload/SaveManager.gd) | `GACHA_RATES_ADV_GUARANTEE_A` | Fallback weights for the guaranteed Class-A+ 10th pull in Ninja Hut 10-combo |
| [`scripts/autoload/SaveManager.gd`](../scripts/autoload/SaveManager.gd) | `GACHA_RATES_SPECIAL` | Tier weights for Special Claw (`1x`, `10x`, and 45 non-guaranteed rolls of `50x`) |
| [`scripts/autoload/SaveManager.gd`](../scripts/autoload/SaveManager.gd) | `GACHA_UR_WEIGHT_BY_LV` | Array of 10 UR weights for Building Lv.1..Lv.10 (`[6, 12, ..., 60]`) |
| [`scripts/autoload/SaveManager.gd`](../scripts/autoload/SaveManager.gd) | `get_scaled_gacha_rates()`, `raffle()`, `roll_ninjutsu_skill()` | Core scaling & roll logic (also handles `kind == 50` pity and `kind == 5` 50x pull) |
| [`scripts/autoload/SaveManager.gd`](../scripts/autoload/SaveManager.gd) | `roll_summon_skill()` | Separate Summon School rates (untouched by Ninja Hut scaling) |
| [`data/tables/Role.json`](../data/tables/Role.json) | `"gacha"`, `"quality"` | Toggle any ninja in (`1`) or out (`0`) of the gacha pool, or change its rarity (`1=D`..`8=UR`) |
| [`data/tables/Skill.json`](../data/tables/Skill.json) | `"type"`, `"quality"` | Skill category (`0` = Ninjutsu, `1` = Summon) and tier (`1=D`..`8=UR`) |
| [`scripts/ui/pages/PagesMisc.gd`](../scripts/ui/pages/PagesMisc.gd) | `open_upgrade()` | Displays `UR Rate: X.XX% -> Y.YY% (Lv.10: 0.60%)` on building upgrade screens for IDs `1`, `2`, `17` |

> **Tip:** If you change the Lv.10 cap in `GACHA_UR_WEIGHT_BY_LV`, also update the display string `(Lv.10: 0.60%)` in `scripts/ui/pages/PagesMisc.gd` so the UI text matches your new rate.

---

## 4. Quick Modding Examples

### Example A: Flat 5.00% UR at Every Building Level
In `scripts/autoload/SaveManager.gd`:
```gdscript
const GACHA_RATES_ADV := {3: 3800, 4: 3000, 5: 1600, 6: 900, 7: 200, 8: 500}
const GACHA_RATES_SPECIAL := {5: 8400, 6: 900, 7: 200, 8: 500}
const GACHA_UR_WEIGHT_BY_LV := [500, 500, 500, 500, 500, 500, 500, 500, 500, 500]
```
*(Remember to keep the sum of each dictionary equal to `10000`, and keep `GACHA_UR_WEIGHT_BY_LV[9]` equal to `base_rates[8]` so `delta` never goes negative.)*

### Example B: Faster Progression Up to 2.00% UR at Lv.10
```gdscript
const GACHA_RATES_ADV := {3: 3900, 4: 3160, 5: 1640, 6: 900, 7: 200, 8: 200}
const GACHA_RATES_SPECIAL := {5: 8700, 6: 900, 7: 200, 8: 200}
const GACHA_UR_WEIGHT_BY_LV := [20, 40, 60, 80, 100, 120, 140, 160, 180, 200]
```
Then update `(Lv.10: 0.60%%)` → `(Lv.10: 2.00%%)` in `scripts/ui/pages/PagesMisc.gd`.

### Example C: Exclude a Specific Ninja from Gacha
In `data/tables/Role.json`, set `"gacha": 0` on that role's entry.
*(If a tier somehow had zero roles with `gacha: 1`, `_pick_role_of_tier()` safely falls back to all roles in that tier.)*
