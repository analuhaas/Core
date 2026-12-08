/*
 * Copyright (c) 2021-present LAAS-CNRS
 *
 *   This program is free software: you can redistribute it and/or modify
 *   it under the terms of the GNU Lesser General Public License as published by
 *   the Free Software Foundation, either version 2.1 of the License, or
 *   (at your option) any later version.
 *
 *   This program is distributed in the hope that it will be useful,
 *   but WITHOUT ANY WARRANTY; without even the implied warranty of
 *   MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
 *   GNU Lesser General Public License for more details.
 *
 *   You should have received a copy of the GNU Lesser General Public License
 *   along with this program.  If not, see <https://www.gnu.org/licenses/>.
 *
 * SPDX-License-Identifier: LGPL-2.1
 */

/**
 * @brief  ThingSet data object definitions for the serial-shell example:
 *         a read-only "Measurements" group and a writable "Config" group.
 */

/* uint32_t, float32_t and other fixed-width integer typedefs. */
#include <stdint.h>
/* memcpy/memset, used internally by some ThingSet item types. */
#include <string.h>

/* Core ThingSet macros: THINGSET_ADD_GROUP, THINGSET_ADD_ITEM_*, etc. */
#include <thingset.h>
/* ThingSet SDK context (thingset_context) used by the shell/CAN transports. */
#include <thingset/sdk.h>

/* Every ThingSet object tree has a root group with ID 0. */
#define ID_ROOT        0x00

/* "Measurements" group ID (child of root) and its items' IDs (children of
 * ID_MEAS). Each ID must be unique among the siblings under the same
 * parent, but groups and items can reuse numbers across different
 * parents. */
#define ID_MEAS        0x5
#define ID_MEAS_V_HIGH 0x50
#define ID_MEAS_I_HIGH 0x51
#define ID_MEAS_TEMP1  0x52
#define ID_MEAS_TEMP2  0x53
#define ID_MEAS_MODE   0x54
#define ID_MEAS_POWERP 0x55
#define ID_MEAS_POWERQ 0x56
#define ID_MEAS_SCOPE_STATE 0x57
#define ID_MEAS_MP     0x58
#define ID_MEAS_PHIM   0x59
#define ID_MEAS_MPAC   0x5A
#define ID_MEAS_PHIAC  0x5B
#define ID_MEAS_DEADTIME 0x5C
#define ID_MEAS_I1PEAK 0x5D

/* "Config" group ID (child of root) and its one writable item's ID. */
#define ID_CONFIG              0x6
#define ID_CONFIG_BLINK_PERIOD 0x60
#define ID_CONFIG_MP 0x61
#define ID_CONFIG_PHIM 0x62
#define ID_CONFIG_MODE 0x63
#define ID_CONFIG_MPAC 0x64
#define ID_CONFIG_PHIAC 0x65
#define ID_CONFIG_SCOPE_ARM 0x66
#define ID_CONFIG_SCOPE_DUMP 0x67
#define ID_CONFIG_DEADTIME 0x68
#define ID_CONFIG_DTCOMP 0x69

/* Subset bitmask: marks which items get included when a client asks for
 * a named subset of the tree (e.g. periodic reporting). Only one subset
 * is used in this example, so a single bit is enough. */
#define SUBSET_SER (1U << 0)

/* Backing storage for the "Measurements" group. ThingSet items only ever
 * store a pointer to these variables, so main.cpp updates them directly
 * (e.g. from sensor readings) and the new value is what GET returns. */
static float32_t I_high_value;
static float32_t V_high_value;
static float32_t temp_1_value;
static float32_t temp_2_value;
static float32_t power_d;
static float32_t power_q;

/* Scratch variable main.cpp reuses to fetch each sensor reading before
 * copying it into the corresponding *_value above. */
static float32_t meas_data;

enum ConverterState : uint8_t /* Holds the current state of the inverter */
{
    IDLEMODE = 0,  /* Idle mode: stops the converter power */
    POWERMODE = 1, /* Power mode: drives the H-bridge with sine PWM */
    ERRORMODE = 3,  /* Error mode: indicates an error condition */
    VCVMREGMODE = 4, /* Vc regulation mode: regulates the converter AC voltage */
    VCVPAREGMODE = 5, /* Vc regulation mode: regulates the converter AC voltage */
    VCREGTRANSITIONMODE = 6, /* Transition between VCVMREGMODE and VCVPAREGMODE (switch closing/opening):
                              * PWM on, Mp, phi_m, Mp_AC_source and phi_AC_source held at the values
                              * of the last regulation (no PI action) */
};
/* Variable that main.cpp uses to set in which mode the converter is
 * (IDLE, POWER, ERROR) */
static uint8_t mode = IDLEMODE;

/* Writable over the ThingSet shell: LED blink half-period, in seconds. */
static float32_t blink_period_s = 1.0f;

/* Writable over the ThingSet shell: Modulation amplitude and phase, in pu and rad. */
static float32_t Mp = 0.0F;
static float32_t phi_m = 0.0F;
static float32_t Mp_AC_source = 0.0F;
static float32_t phi_AC_source = 0.0F;
static uint8_t mode_asked = IDLEMODE;

/* ScopeMimicry control over the ThingSet shell. The captured data are
 * dumped on the console port (printk), not on the ThingSet port.
 * scope_state: 0 = waiting for trigger, 1 = recording, 2 = capture complete.
 * Writing 1 to scope_arm_asked re-arms and triggers a new capture; writing 1
 * to scope_dump_asked dumps the captured buffer. Both are cleared by main.cpp
 * once handled. */
static uint8_t scope_state = 0;
static uint8_t scope_arm_asked = 0;
static uint8_t scope_dump_asked = 0;

/* Dead time of the HRTIM, both legs, rising = falling [ns], for the dead-time test.
 * dead_time_asked_ns is written over ThingSet (Config/wDeadTime_ns); main.cpp applies
 * it only at low current and copies the applied value in dead_time_ns
 * (Measurements/rDeadTime_ns). 20 ns is the boot value used before this test.
 * Note: the UCC21222 gate driver of the TWIST adds its own dead time of 200 ns
 * (R207 = 20 kOhm, 160 to 240 ns), so the bridge sees max(HRTIM dead time, ~200 ns). */
static uint16_t dead_time_ns = 20;
static uint16_t dead_time_asked_ns = 20;
/* Dead-time compensation gain (Config/wDtComp): 0 = off, +1 or -1 = full correction
 * with either sign, values in between (e.g. 0.3) = part of the correction. main.cpp
 * clamps it to +/-DT_COMP_MAX. */
static float32_t dt_comp = 0.0F;
/* [A] Peak |I1| over the last grid period (Measurements/rI1Peak_A) */
static float32_t I1_peak = 0.0F;

/* Register the "Measurements" group as a child of the root (ID_ROOT),
 * with its own ID (ID_MEAS) and display name. THINGSET_NO_CALLBACK means
 * no function runs before/after this group is accessed. */
THINGSET_ADD_GROUP(ID_ROOT, ID_MEAS, "Measurements", THINGSET_NO_CALLBACK);

/* Each THINGSET_ADD_ITEM_FLOAT below takes: parent group ID, item ID,
 * ThingSet name, pointer to the backing variable, number of decimal
 * places to show, access mode, and subset bitmask. Names follow the
 * ThingSet convention "r<Name>_<Unit>": leading "r" marks it read-only,
 * the suffix after "_" is the physical unit. THINGSET_ANY_R allows GET
 * from any authentication level (there's no write access here). */


/* High-side (bus) voltage, in volts. */
THINGSET_ADD_ITEM_FLOAT(ID_MEAS, ID_MEAS_V_HIGH, "rVHigh_V", &V_high_value, 2,
                        THINGSET_ANY_R, SUBSET_SER);
/* High-side (bus) current, in amps. */
THINGSET_ADD_ITEM_FLOAT(ID_MEAS, ID_MEAS_I_HIGH, "rIHigh_A", &I_high_value, 2,
                        THINGSET_ANY_R, SUBSET_SER);
/* Temperature sensor 1, in degrees Celsius. */
THINGSET_ADD_ITEM_FLOAT(ID_MEAS, ID_MEAS_TEMP1, "rTemp1_degC", &temp_1_value, 2,
                        THINGSET_ANY_R, SUBSET_SER);
/* Temperature sensor 2, in degrees Celsius. */
THINGSET_ADD_ITEM_FLOAT(ID_MEAS, ID_MEAS_TEMP2, "rTemp2_degC", &temp_2_value, 2,
                        THINGSET_ANY_R, SUBSET_SER);

THINGSET_ADD_ITEM_UINT8(ID_MEAS, ID_MEAS_MODE, "rMode", &mode,
                        THINGSET_ANY_R, SUBSET_SER);
/* Active power, in W. */
THINGSET_ADD_ITEM_FLOAT(ID_MEAS, ID_MEAS_POWERP, "rPowerP_W", &power_d, 2,
                        THINGSET_ANY_R, SUBSET_SER);
/* Reactive power, in VAr. */
THINGSET_ADD_ITEM_FLOAT(ID_MEAS, ID_MEAS_POWERQ, "rPowerQ_VAr", &power_q, 2,
                        THINGSET_ANY_R, SUBSET_SER);
/* ScopeMimicry state: 0 = waiting for trigger, 1 = recording, 2 = capture complete. */
THINGSET_ADD_ITEM_UINT8(ID_MEAS, ID_MEAS_SCOPE_STATE, "rScopeState", &scope_state,
                        THINGSET_ANY_R, SUBSET_SER);
/* Operating point applied by the board (same variables as Config/wMp, wphi_m,
 * wMpAC, wphi_AC, which the v_c regulation also writes), with 4 decimals. */
/* Modulation amplitude of the converter, in pu. */
THINGSET_ADD_ITEM_FLOAT(ID_MEAS, ID_MEAS_MP, "rMp_pu", &Mp, 4,
                        THINGSET_ANY_R, SUBSET_SER);
/* Modulation phase of the converter, in rad. */
THINGSET_ADD_ITEM_FLOAT(ID_MEAS, ID_MEAS_PHIM, "rPhiM_rad", &phi_m, 4,
                        THINGSET_ANY_R, SUBSET_SER);
/* Modulation amplitude of the AC source, in pu. */
THINGSET_ADD_ITEM_FLOAT(ID_MEAS, ID_MEAS_MPAC, "rMpAC_pu", &Mp_AC_source, 4,
                        THINGSET_ANY_R, SUBSET_SER);
/* Modulation phase of the AC source, in rad. */
THINGSET_ADD_ITEM_FLOAT(ID_MEAS, ID_MEAS_PHIAC, "rPhiAC_rad", &phi_AC_source, 4,
                        THINGSET_ANY_R, SUBSET_SER);

/* Dead time applied by the HRTIM, in ns (see dead_time_ns above). */
THINGSET_ADD_ITEM_UINT16(ID_MEAS, ID_MEAS_DEADTIME, "rDeadTime_ns", &dead_time_ns,
                         THINGSET_ANY_R, SUBSET_SER);
/* Peak |I1| over the last grid period, in A. A new dead time is applied only below 1 A. */
THINGSET_ADD_ITEM_FLOAT(ID_MEAS, ID_MEAS_I1PEAK, "rI1Peak_A", &I1_peak, 2,
                        THINGSET_ANY_R, SUBSET_SER);

/* Register the "Config" group as a child of the root. */
THINGSET_ADD_GROUP(ID_ROOT, ID_CONFIG, "Config", THINGSET_NO_CALLBACK);

/* LED blink half-period, in seconds. The leading "w" marks it writable
 * (not persisted to flash); THINGSET_ANY_RW allows both GET and UPDATE
 * from any authentication level. main.cpp reads this variable directly
 * to time the LED toggle, so writing it over the shell changes the
 * blink rate immediately. */
THINGSET_ADD_ITEM_FLOAT(ID_CONFIG, ID_CONFIG_BLINK_PERIOD, "wBlinkPeriod_s",
                        &blink_period_s, 2, THINGSET_ANY_RW, SUBSET_SER);

THINGSET_ADD_ITEM_FLOAT(ID_CONFIG, ID_CONFIG_MP, "wMp",
                        &Mp, 2, THINGSET_ANY_RW, SUBSET_SER);

THINGSET_ADD_ITEM_FLOAT(ID_CONFIG, ID_CONFIG_PHIM, "wphi_m",
                        &phi_m, 2, THINGSET_ANY_RW, SUBSET_SER);

THINGSET_ADD_ITEM_UINT8(ID_CONFIG, ID_CONFIG_MODE, "wmode",
                        &mode_asked, THINGSET_ANY_RW, SUBSET_SER);

THINGSET_ADD_ITEM_FLOAT(ID_CONFIG, ID_CONFIG_MPAC, "wMpAC",
                        &Mp_AC_source, 2, THINGSET_ANY_RW, SUBSET_SER);

THINGSET_ADD_ITEM_FLOAT(ID_CONFIG, ID_CONFIG_PHIAC, "wphi_AC",
                        &phi_AC_source, 2, THINGSET_ANY_RW, SUBSET_SER);

/* Write 1 to re-arm and trigger a new ScopeMimicry capture. */
THINGSET_ADD_ITEM_UINT8(ID_CONFIG, ID_CONFIG_SCOPE_ARM, "wScopeArm",
                        &scope_arm_asked, THINGSET_ANY_RW, SUBSET_SER);

/* Write 1 to dump the captured ScopeMimicry buffer on the console port. */
THINGSET_ADD_ITEM_UINT8(ID_CONFIG, ID_CONFIG_SCOPE_DUMP, "wScopeDump",
                        &scope_dump_asked, THINGSET_ANY_RW, SUBSET_SER);

/* Dead time asked for both legs, in ns (20 to 350). Applied by main.cpp only while
 * the peak |I1| is below 1 A; Measurements/rDeadTime_ns shows when it is applied. */
THINGSET_ADD_ITEM_UINT16(ID_CONFIG, ID_CONFIG_DEADTIME, "wDeadTime_ns",
                         &dead_time_asked_ns, THINGSET_ANY_RW, SUBSET_SER);

/* Dead-time compensation gain: 0 = off, +1 or -1 = full correction, in between = part. */
THINGSET_ADD_ITEM_FLOAT(ID_CONFIG, ID_CONFIG_DTCOMP, "wDtComp",
                        &dt_comp, 2, THINGSET_ANY_RW, SUBSET_SER);
