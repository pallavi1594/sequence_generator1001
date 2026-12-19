# Sequence Generator and "1001" Detector on FPGA

A sequence generator sends a bit pattern one bit at a time, and two FSMs (finite state machines), one **Moore** and one **Mealy**, detect every occurrence of the pattern **1001**, including overlapping ones. The design runs on the **Boolean FPGA Board** (AMD Spartan-7), showing the bits, the detector outputs and a running count on the LEDs and 7-segment displays.

Written in **Verilog**, simulated and implemented in **Xilinx Vivado**.

---

## Highlights
- **Programmable generator:** any 8-bit pattern set on the switches, sent one bit at a time and repeated.
- **Two detectors side by side:** a Moore FSM (5 states) and a Mealy FSM (4 states), so their timing difference is visible on the board.
- **Overlapping detection:** `1001001` counts as **2** matches.
- **Automatic or manual stepping:** 2 bits per second, or one bit per button press.
- **Live display:** the last 4 bits received and a 4-digit detection count.
- **Thorough verification:** every possible 10-bit input stream tested, full state coverage, and a whole-design testbench. **0 errors.**

---

## How the detection works

![Moore and Mealy state diagrams](docs/fsm_state_diagrams.png)

| | Moore | Mealy |
|---|---|---|
| States | 5 (IDLE, S1, S10, S100, S1001) | 4 (IDLE, S1, S10, S100) |
| Output depends on | the state only | the state **and** the input |
| Says "detected" | one step **after** the 4th bit | **while** the 4th bit is on the input |
| Output | glitch-free, registered | faster, but follows the input |

**Overlap:** after `1001`, the last `1` is also the first bit of the next possible match. So from the final state, a `1` goes to S1 and a `0` goes to S10, never back to IDLE.

---

## Design

| File | What it does |
|---|---|
| `rtl/top_seq.v` | Top module: connects everything to the board |
| `rtl/seq_generator.v` | 8-bit circular shift register that sends the pattern |
| `rtl/seq_detector_moore.v` | Moore FSM for `1001` (overlapping) |
| `rtl/seq_detector_mealy.v` | Mealy FSM for `1001` (overlapping) |
| `rtl/tick_gen.v` | Step pulse twice a second from the 100 MHz clock (a clock enable, not a new clock) |
| `rtl/debounce.v` | Cleans the push buttons (10 ms) and gives one pulse per press |
| `rtl/bcd_counter.v` | Counts detections directly in decimal, `0000`–`9999` |
| `rtl/seg7_dual.v` | Drives the two 4-digit displays |
| `constraints/boolean_seq.xdc` | Pin assignments for the Boolean board |

### Board controls
| Control | Function |
|---|---|
| `btn[0]` | Reset |
| `btn[1]` | Load the pattern from `sw[7:0]` (also clears the count) |
| `btn[2]` | Step one bit (manual mode) |
| `sw[7:0]` | Pattern to send, `sw[7]` goes first |
| `sw[15]` | `0` = automatic, `1` = manual |

| Output | Shows |
|---|---|
| Left display | Last 4 bits received, e.g. `1001` |
| Right display | Number of `1001` detections |
| `led[0]` | Current bit |
| `led[1]` | Moore detector output |
| `led[2]` | Mealy detector output |
| `led[7:3]` | Moore state (one LED per state) |
| `led[15:8]` | Generator shift register |

---

## Verification (Vivado XSim)

Two self-checking testbenches: each compares the design against a reference model and prints PASS or FAIL.

### 1. Detector testbench (`sim/tb_seq_detector.v`)
- **8 directed cases:** basic, overlap, double overlap, back to back, leading 1s, near-miss, no match, all zeros
- **2,000 random bits**
- **Exhaustive:** every possible 10-bit stream (1,024 streams)
- **Every bit checked:** Mealy must fire *with* the 4th bit and Moore *right after* it
- **Reset** in the middle of a pattern must clear it
- **Coverage:** every state × input combination of both FSMs must be exercised

```
=== Directed tests ===
  PASS basic 1001                4 bits -> 1 detection(s)
  PASS overlap 1001001           7 bits -> 2 detection(s)
  PASS double overlap 100100100  9 bits -> 2 detection(s)
  PASS back to back 10011001     8 bits -> 2 detection(s)
  PASS leading 1s 1101001        7 bits -> 1 detection(s)
  PASS near-miss 1000100101     10 bits -> 1 detection(s)
  PASS no match 101010101        9 bits -> 0 detection(s)
  PASS zeros 0000                4 bits -> 0 detection(s)

=== 2000 random bits ===
  random stream: 118 detections checked bit by bit

=== Exhaustive: every possible 10-bit stream (1024 streams) ===
  1024 streams x 10 bits: 448 detections checked bit by bit

=== Reset in the middle of a pattern ===
  100 | reset | 1 -> no detection (checked)

=== Coverage ===
  Moore state x input pairs hit: 1111111111 (all 1s = complete)
  Mealy state x input pairs hit: 11111111 (all 1s = complete)

*** DETECTOR TESTS PASSED: 12302 bits, 575 detections, 0 errors ***
```

The exhaustive count is a built-in cross-check: `1001` can start at 7 positions in a 10-bit stream, and each position appears in 2⁶ = 64 streams, so 7 × 64 = **448**.

![Detector waveform](docs/vivado_detector_waveform.png)

`st_moore` steps 0 → 1 → 2 → 3 → **4** on `1001`, and after a match a `0` goes to state 2 (the overlap path). `hist` reaching **9** means the last 4 bits were `1001`. Each narrow `det_mealy` pulse comes just before a wider `det_moore` pulse.

### 2. Whole-design testbench (`sim/tb_top_seq.v`)
It runs the real top module, pressing buttons and setting switches the way a user would:

```
=== 1. Default pattern 1001_0010, automatic ===
  PASS generator sends 10010010 MSB first
  PASS 40 steps of 10010010   matches=10  display count=0010

=== 2. Pattern 1111_0000 ===
  PASS generator sends 11110000 MSB first
  PASS 32 steps of 11110000   matches=0   display count=0000

=== 3. Pattern 1001_1001 ===
  PASS generator sends 10011001 MSB first
  PASS 32 steps of 10011001   matches=8   display count=0007

=== 4. Manual mode, pattern 1001_0000, step by button ===
  PASS no step without a button press
  PASS 4th bit (1) on the input: Mealy=1 already, Moore=0
  PASS after the 4th bit: Moore=1 (one step later), Mealy=0
  PASS left display shows 1 0 0 1
  PASS state LEDs show state 1001
  PASS manual: 5 presses of 10010000   matches=1   display count=0001

*** TOP-LEVEL TESTS PASSED ***
```
In test 3 the display reads `0007` with 8 matches, because the 8th match was detected on the very last step and the counter adds it one step later.

![Whole-design run](docs/vivado_top_full_run.png)

The four phases are visible: the default pattern, `11110000` (the count stays at 0), `10011001`, and manual mode (`sw` = `8090`), where nothing moves until the button is pressed.

![First steps](docs/vivado_top_first_steps.png)

**Reading the `led` value at each step** (`led` = generator register · Moore state · Mealy · Moore · bit):

| `led` | Moore state | Mealy | Moore | Meaning |
|---|---|---|---|---|
| `9209` | IDLE | 0 | 0 | Reset, default pattern loaded |
| `2510` | S1 | 0 | 0 | Got `1` |
| `4a20` | S10 | 0 | 0 | Got `10` |
| `9445` | S100 | **1** | 0 | `100` and a `1` on the input: Mealy fires |
| `2982` | S1001 | 0 | **1** | Moore fires one step later |
| `5220` | S10 | 0 | 0 | Overlap: a `0` goes to S10, not IDLE |
| `a445` | S100 | **1** | 0 | Second match (overlapping) |
| `4982` | S1001 | 0 | **1** | Second match, Moore |

---

## How to run it

### Vivado project
1. **Create Project** → RTL Project → part **`xc7s50csga324-1`**.
2. Add `rtl/*.v` as design sources, `sim/*.v` as simulation sources, `constraints/boolean_seq.xdc` as constraints.
3. Set `top_seq` as the design top.

### Simulation
- **Detector test:** in the Tcl console, run `set_property top tb_seq_detector [get_filesets sim_1]`, then `launch_simulation` and `run all`.
- **Whole design:** run `set_property top tb_top_seq [get_filesets sim_1]`, then `launch_simulation` and `source <path-to-repo>/sim/wave_setup.tcl` (this builds a clean waveform view and runs the test). Click **Zoom Fit**.

### FPGA
1. **Run Synthesis → Run Implementation → Generate Bitstream.**
2. Connect the board, then **Open Hardware Manager → Open Target → Auto Connect → Program Device**.

### Board test
| Step | Do | Expected |
|---|---|---|
| 1 | Press `btn[0]` | Count `0000`; the default pattern `10010010` starts |
| 2 | Watch for 8 seconds | Bits on `led[0]`; left display shows `1001`; the count rises by 2 every 8 bits |
| 3 | `sw[7:0]` = `11110000`, press `btn[1]` | Count stays `0000` |
| 4 | `sw[7:0]` = `10011001`, press `btn[1]` | Count rises by 2 every 8 bits |
| 5 | `sw[15]` = 1, `sw[7:0]` = `10010000`, press `btn[1]`, then press `btn[2]` 5 times | Press 3: `led[2]` (Mealy) on · press 4: `led[1]` (Moore) on, left display `1001` · press 5: count `0001` |

**If the display looks wrong:** inverted digits → set `SEG_ACTIVE_LOW = 0` in `top_seq.v`; the two halves swapped → set `LEFT_IS_D1 = 0`.

---

## Tools
- **Verilog**
- **Xilinx Vivado** (simulation, synthesis, implementation, programming)
- **Boolean FPGA Board** (AMD Spartan-7 `xc7s50csga324-1`)
