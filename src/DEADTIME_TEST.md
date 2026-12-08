# Dead-time test

This test checks whether the 3rd harmonic in `i_c_pos` (about 12 % at 5 A peak in the
PQ search of 2026-12-03) comes from the dead time of the full bridge.

It runs with your normal PQ-search sequence. The firmware lets MATLAB change the dead
time over ThingSet, so you flash once and do not edit any code between runs.

## 1. Why the dead time

During the dead time, both MOSFETs of a leg are off and the current flows through a
diode. The leg voltage is then set by the sign of the current, not by the PWM. Over one
50 Hz period, this adds a square wave in phase with the current to v_m:

    amplitude = 2 x Udc x t_dead x f_sw

The data of 2026-12-03 match this:

- **Source on the inverter side.** The 3rd harmonic power at v_c is positive (from the
  inverter to the PA) at every point, for P from -47 W to +45 W.
- **Shape.** The current is pulled toward zero at each zero crossing. The 3rd harmonic is
  in phase with this shape (-8 deg).
- **Saturation.** I3 grows with I1, then stays at about 0.6 A once the current is high
  enough to finish each commutation inside the dead time.

**Important: the gate driver sets the dead time, not the firmware.** Each leg of the
TWIST has a UCC21222 gate driver. Its DT pin has R207 = 20 kOhm, and the datasheet gives
DT = 10 ns/kOhm x R_DT = **200 ns** (160 to 240 ns). The driver applies the longer of
its own dead time and the dead time of its input signals. So:

- The `setDeadTime(LEG, 20, 20)` in `main.cpp` has no effect on the bridge. The bridge
  runs at about 200 ns.
- With 200 ns, 40 V and 200 kHz, the square wave is 3.2 V and its 3rd harmonic is
  1.4 V. You measured about 0.9 V at v_c. The difference is the time each commutation
  takes inside the dead time.
- **To change the dead time of the bridge, the HRTIM dead time must be above about
  240 ns.** The HRTIM limit is about 375 ns (its prescaler is fixed at start-up), so
  the test uses 250, 300 and 350 ns.

## 2. What the firmware adds

In `user_data_objects.h` and `main.cpp`:

| ThingSet item | Use |
|---|---|
| `Config/wDeadTime_ns` | HRTIM dead time of both legs, ns (20 to 350; boot value 20, as before) |
| `Config/wDtComp` | dead-time compensation gain: 0 = off (default), +1 or -1 = full correction, values in between = part of it (limited to ±1.5) |
| `Measurements/rDeadTime_ns` | dead time applied now |
| `Measurements/rI1Peak_A` | peak \|I1\| over the last 20 ms |

- **Low current only.** A new dead time is applied only while the peak of I1 over one
  grid period is below 1 A, so it cannot change during a PQ line. If you ask for a new
  value at high current, it waits, and `rDeadTime_ns` keeps the old value.
- **Compensation.** It adds back the voltage that the dead time removes:
  `duty += comp x sat(I1 / 0.5 A) x t_dead x f_sw`, with t_dead = max(HRTIM, 200 ns).
  The sign that works depends on the sign of the I1 sensor, so the test tries both signs.
  Since 2026-12-08, `comp` is a gain (a float), not only a sign: see section 4.1.
- **No change to the existing scripts.** With the boot values (20 ns, compensation off),
  the converter does what it did before.

## 3. Before the first session

1. Flash the firmware of this commit (PlatformIO env `USB`).
2. In the ThingSet shell, with the PWM stopped, check the dead time:

   ```
   ?Measurements/rDeadTime_ns          -> 20
   =Config {"wDeadTime_ns":250}
   ?Measurements/rDeadTime_ns          -> 250
   =Config {"wDeadTime_ns":20}
   ```

   The supervisor script also does this check at start-up, and stops if the firmware does
   not have the dead-time items.

## 4. Running the test

Run `main_supervisor_script_deadtimetest_HAAS_20261207.m`. It is
`main_supervisor_script_HAAS_20261125.m` with one change: after the Jacobian, the PQ
search runs the angle lines of `theta_list` once for each case of `deadTimeCases`.

- **Same sequence.** Start-up, v_c regulation, v_s alignment, switch closing,
  VCVPAREGMODE, Jacobian, PQ search, switch opening and all the prompts are the same.
- **Where the dead time changes.** At the start point (Mp0, phi_m0), where the current is
  low.
- **Stop rule.** Each line stops at `If_lim` = 4 A rms, as before.

Default settings (in the user settings block of the script):

| Case | HRTIM dead time | Bridge dead time | Compensation | Purpose |
|---|---|---|---|---|
| DT20 | 20 ns | ~200 ns | off | reference (as on 2026-12-03) |
| DT100 | 100 ns | ~200 ns | off | driver floor: must equal DT20 |
| DT250 | 250 ns | 250 ns | off | Test A |
| DT300 | 300 ns | 300 ns | off | Test A |
| DT350 | 350 ns | 350 ns | off | Test A |
| DT20b | 20 ns | ~200 ns | off | DT20 again: bench drift |
| Cp | 20 ns | ~200 ns | +1 | Test C |
| Cm | 20 ns | ~200 ns | -1 | Test C |

- **Angle lines.** `theta_list = [0 180]`: one line in inverter mode (P > 0) and one in
  rectifier mode (P < 0), so 16 lines in total. To make the session shorter, set
  `theta_list = 0`.
- **Points saved.** Each PQ-search point is saved as
  `PQpoint_<date>_<time>_Mp…_phim…_DTtest_<case>.mat`, with the usual variables plus
  `dead_time_ns`, `dt_comp`, `dt_case` and `dt_theta`.
- **If a dead time is not applied.** If the current at the start point is not below 1 A,
  the script warns, stops the test and goes on to the switch opening steps.
- **ERRORMODE.** It is handled as before.
- **At the end.** The dead time goes back to 20 ns with compensation off, and the
  analysis runs on the current folder.

### 4.1 Test C as a gain sweep (since 2026-12-08)

**Why.** On 2026-12-07, Cp (compensation +1 switched on at the start point) made the
current jump to about 7 A at the first step of each line, so each line stopped after one
point. At those points I3 was only 3-4 % of I1, so +1 is probably the right sign, but
I3 could not be compared at 5 A. The compensation adds back about 4 V at 50 Hz, in phase
with the current. In open loop, this changes the operating point a lot, and near zero
current it acts like a negative resistance.

**What the sweep does.** The case `CpSweep` runs the line **without** compensation up to
`compSweepIrms` (2.5 A rms, about 3.5 A peak). Then, at that same (Mp, phi_m), the
script raises `wDtComp` in the steps of `sweep` (0.1, 0.2, ... 1.2) and saves one point
per step, with `dt_comp` = the gain. It stops at `If_lim` (4 A rms), at `compSweepIpk`
(8 A peak, from `rI1Peak_A`) or in ERRORMODE. Then it sets the gain back to 0 step by
step and ramps back to the start point.

The analysis compares each sweep point with the points without compensation at the
**same I1**, because the current changes when the gain changes.

**This needs the new firmware** (wDtComp as a float): flash it once (PlatformIO env
`USB`). Writing +1 or -1 gives the same behavior as before.

**Test B (DC voltage)** needs other sessions:

1. Run the same script with the DC supply at 30 V, then at 50 V, with
   `deadTimeCases` reduced to the DT20 case:
   `struct('name', {'DT20'}, 'dt_ns', {20}, 'comp', {0}, 'sweep', {[]})`.
   **Duty limit at 30 V.** The firmware clamps the duty to 0.1-0.9, so the PWM stays
   linear only up to Mp = 0.8. At 40 V the DT20 lines reached 5.7 A at Mp = 0.54, which
   gives about 0.72 at 30 V. Check the last Mp of each line: if it goes above about
   0.78, the clipping itself adds 3rd harmonic. Then use 33-35 V instead of 30 V.
2. Keep all the files in the same folder.
3. The analysis groups the points by the measured `Udc_mean`.

## 5. Analysis

    R = fcn_analyse_deadtime_test(pwd);                 % or the data folder(s)
    R = fcn_analyse_deadtime_test(pwd, 'I1_ref', 4.5);  % if a case does not reach 5 A peak

It uses only the files with `dead_time_ns`, so the other files of the folder (before
v_c regulation, Jacobian, and so on) are ignored. For each case it compares I3 at the
same fundamental current (`I1_ref`, 5 A peak), on each line, and prints a verdict and
four plots.

## 6. Decision

Reference from 2026-12-03 (bridge at ~200 ns, 40 V): **I3 = 0.62 A** at I1 = 5 A.

| Check | Dead time is the cause if… | Dead time is not the cause if… |
|---|---|---|
| Driver floor | DT20 and DT100 give the same I3 (within 15 %) | (if they differ: check R207 on the board, and the drift) |
| Test A | I3 at DT350 is 1.75 to 2.5 x I3 at DT20 (about 1.1 to 1.55 A); PASS from 1.375 x | ratio below 1.15 |
| Test B | I3 at 50 V / I3 at 30 V is close to 1.67; PASS from 1.33 | ratio below 1.1 |
| Test C | one sign reduces I3 by half or more, the other increases it (sweep: I3 at the same I1 falls as the gain goes up, with a minimum near gain 1) | neither sign changes I3 |
| Drift | DT20 and DT20b within 15 % | (if not: the bench drifted, compare with care) |

The fit of Test A gives I3 = k x (t_dead_bridge - t_c). t_c is the time each commutation
takes inside the dead time; about 70 ns is expected from the 0.9 V measured at v_c.

If the result is positive, the fix is the compensation (the sign that passes Test C),
not a shorter HRTIM dead time. Below 200 ns the driver sets the dead time, unless
R207 is changed on the board.
