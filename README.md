# 16-Bit Von Neumann CPU in Logisim

A 16-bit accumulator-based Von Neumann CPU built in Logisim. The project goes through defining the ISA, building the 16-bit Data Path, and designing the FSM Control Unit from state graphs and truth tables down to the final logic gates.

## Key Specifications

- 16-bit word size, 12-bit address bus (4096 x 16 RAM)
- 7 instructions (`NOP`, `LDA`, `STA`, `ADD`, `SUB`, `JMP`, `JZ`)
- Variable instruction length (3 to 6 cycles) using async counter reset
- Hardwired Mealy FSM control unit (19 logic gates + 2 decoders + 3-bit counter)

---

## Full CPU Schematic

<img src="docs\img\cpu_full_schematic.png" width="900">

---

## Instruction Set Architecture (ISA)

Instruction format: `[15:12]` 4-bit Opcode | `[11:0]` 12-bit Address.

| Opcode | Mnemonic | Cycles | Operation | Description |
| :--- | :--- | :---: | :--- | :--- |
| `0000` (0) | `NOP` | 3 | Do nothing |
| `0001` (1) | `LDA addr` | 6 | `ACC <- RAM[addr]` | Load word from memory into accumulator |
| `0010` (2) | `STA addr` | 5 | `RAM[addr] <- ACC` | Store accumulator into memory |
| `0011` (3) | `ADD addr` | 6 | `ACC <- ACC + RAM[addr]` | Add memory operand to accumulator |
| `0100` (4) | `SUB addr` | 6 | `ACC <- ACC + ~RAM[addr] + 1` | Subtract memory operand (two's compleme nt) |
| `0101` (5) | `JMP addr` | 4 | `PC <- addr` | Unconditional jump |
| `0110` (6) | `JZ addr` | 4 | `if (Z == 1) PC <- addr` | Jump if accumulator equals zero (`ACC == 0`) |

---

## Data Path Overview

The Data Path consists of five primary registers, main memory, two adders, a zero comparator, and four multiplexers controlled by 10 signals from the Control Unit:

* **Registers:**
  * `PC` (12-bit): Program Counter holding the address of the next instruction.
  * `MAR` (12-bit): Memory Address Register driving the `RAM` address bus.
  * `MDR` (16-bit): Memory Data Register buffering data read from `RAM`.
  * `IR` (16-bit): Instruction Register split into `IR[15:12]` (Opcode) and `IR[11:0]` (Operand Address).
  * `ACC` (16-bit): Accumulator register for arithmetic and memory transfer operations.
* **Arithmetic & Flags:**
  * `PC_ADDER`: Dedicated 12-bit adder incrementing `PC` by `0x001` during fetch.
  * `ALU_adder` & `ALU_MUX`: 16-bit adder performing `ACC + MDR` when `ALU_sub = 0`, and two's complement subtraction `ACC + ~MDR + 1` when `ALU_sub = 1` (by routing `ALU_sub` simultaneously to `ALU_MUX` select and `c_in`).
  * `Zero_CMP`: 16-bit comparator checking `ACC == 0x0000` to drive the `Z` (Zero) flag.
* **Memory Interface:**
  * `RAM` (`4096 × 16`) with a tri-state write buffer (`WR_Buf`) enabled by `WR` and read-enable pin `ld` driven by `RAM_ld = ~WR`.

### Control Signal Reference (10 Outputs)

| Signal | Target | Behavior |
| :--- | :--- | :--- |
| `PC_en` | `PC` | Enables writing to `PC` on rising `CLK` edge |
| `PC_sel` | `PC_MUX` | `0`: `PC + 1` \| `1`: `IR[11:0]` (branch target) |
| `MAR_en` | `MAR` | Enables writing to `MAR` |
| `MAR_sel` | `MAR_MUX` | `0`: `PC` (instruction fetch) \| `1`: `IR[11:0]` (data access) |
| `MDR_en` | `MDR` | Latches data from `RAM` into `MDR` |
| `IR_en` | `IR` | Latches fetched instruction from `MDR` into `IR` |
| `ACC_en` | `ACC` | Enables writing to `ACC` |
| `ACC_sel` | `ACC_MUX` | `0`: `ALU_adder` result \| `1`: `MDR` direct load (`LDA`) |
| `WR` | `WR_Buf`, `RAM` | `1`: Write `ACC` to `RAM[MAR]` (`RAM_ld = ~WR`) |
| `ALU_sub` | `ALU_MUX`, `ALU_adder` | `0`: Addition (`+ MDR`) \| `1`: Subtraction (`+ ~MDR + 1`) |

---

## Control Unit Design (Mealy FSM)

### 1. State Encoding & Transition Graph

There are 6 active states (`T0`-`T5`), so I used a 3-bit counter `SC` (`V2, V1, V0`). `T6` (`110`) is used as a reset trigger, and `T7` (`111`) is unused.

| State | V2 V1 V0 | Phase | Condition | Micro-operation |
| :---: | :---: | :--- | :--- | :--- |
| `T0` | `000` | Fetch 1 | always | `MAR <- PC` |
| `T1` | `001` | Fetch 2 | always | `MDR <- RAM[MAR]; PC <- PC + 1` |
| `T2` | `010` | Decode | always | `IR <- MDR` |
| `T3` | `011` | Exec 1 | `LDA, STA, ADD, SUB` | `MAR <- IR[11:0]` |
| | | | `JMP` or `(JZ & Z)` | `PC <- IR[11:0]` |
| | | | `JZ & ~Z` | no op (`PC` stays `PC + 1`) |
| `T4` | `100` | Exec 2 | `LDA, ADD, SUB` | `MDR <- RAM[MAR]` |
| | | | `STA` | `RAM[MAR] <- ACC` |
| `T5` | `101` | Exec 3 | `LDA` | `ACC <- MDR` |
| | | | `ADD` | `ACC <- ACC + MDR` |
| | | | `SUB` | `ACC <- ACC + ~MDR + 1` |
| `T6` | `110` | Reset | always | `SC <- 000` (async reset) |

<img src="docs\img\fsm_state_graph.png" width="900">

---

### 2. Transitions

```text
t1: T0 -> T1   (always)               -> SC + 1
t2: T1 -> T2   (always)               -> SC + 1
t3: T2 -> T0   (NOP)                  -> async SC_clr on T3
t4: T2 -> T3   (~NOP)                 -> SC + 1
t5: T3 -> T0   (JMP + JZ)             -> async SC_clr on T4
t6: T3 -> T4   (LDA + STA + ADD + SUB)-> SC + 1
t7: T4 -> T0   (STA)                  -> async SC_clr on T5
t8: T4 -> T5   (LDA + ADD + SUB)      -> SC + 1
t9: T5 -> T0   (always)               -> async SC_clr on T6
```

Note on `t5`: `JZ` always resets to `T0` after `T3` regardless of `Z`. The `Z` flag only controls whether `PC` gets overwritten or not.

---

### 3. FSM Architecture & Control Tables

<img src="docs\img\fsm_architecture.png" width="900">

| State | Condition | PC_en | PC_sel | MAR_en | MAR_sel | MDR_en | IR_en | ACC_en | ACC_sel | WR | ALU_sub |
| :---: | :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| `T0` | always | 0 | 0 | 1 | 0 | 0 | 0 | 0 | 0 | 0 | X |
| `T1` | always | 1 | 0 | 0 | 0 | 1 | 0 | 0 | 0 | 0 | X |
| `T2` | always | 0 | 0 | 0 | 0 | 0 | 1 | 0 | 0 | 0 | X |
| `T3` | `LDA, STA, ADD` | 0 | 0 | 1 | 1 | 0 | 0 | 0 | 0 | 0 | 0 |
| `T3` | `SUB` | 0 | 0 | 1 | 1 | 0 | 0 | 0 | 0 | 0 | 1 |
| `T3` | `JMP` or `JZ & Z` | 1 | 1 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| `T3` | `JZ & ~Z` | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| `T4` | `LDA, ADD` | 0 | 0 | 0 | 0 | 1 | 0 | 0 | 0 | 0 | 0 |
| `T4` | `SUB` | 0 | 0 | 0 | 0 | 1 | 0 | 0 | 0 | 0 | 1 |
| `T4` | `STA` | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 1 | 0 |
| `T5` | `LDA` | 0 | 0 | 0 | 0 | 0 | 0 | 1 | 1 | 0 | 0 |
| `T5` | `ADD` | 0 | 0 | 0 | 0 | 0 | 0 | 1 | 0 | 0 | 0 |
| `T5` | `SUB` | 0 | 0 | 0 | 0 | 0 | 0 | 1 | 0 | 0 | 1 |

---

### 4. Control Equations

Instead of decoding `V2, V1, V0` manually in every equation, I used a 3-to-8 decoder (`State_decd`) for `T0..T6` and a 4-to-16 decoder (`Opcode_Dec`) for the opcodes.

To avoid repeating the same OR gates, I grouped the memory instructions into two intermediate signals:

```text
M_RD   = LDA + ADD + SUB
M_ADDR = M_RD + STA
```

Control outputs:

```text
PC_sel  = (JMP + (JZ * Z)) * T3
PC_en   = T1 + PC_sel
MAR_sel = M_ADDR * T3
MAR_en  = T0 + MAR_sel
MDR_en  = T1 + (M_RD * T4)
IR_en   = T2
ACC_en  = M_RD * T5
ACC_sel = LDA * T5
WR      = STA * T4
RAM_ld  = ~WR
ALU_sub = SUB
```

*(I left `ALU_sub` wired directly to `SUB` instead of `SUB * T5`. Since `ACC_en` is 0 on `T0-T4`, the ALU output is ignored before `T5`, so treating those cycles as don't-cares saved an extra AND gate.)*

Async counter reset (`SC_clr`):

```text
SC_clr = (NOP * T3) + ((JMP + JZ) * T4) + (STA * T5) + T6
```

---

### 5. Gate Count (Control Unit)

- 1x 3-bit Counter (`SC`)
- 1x 3-to-8 Decoder (`State_decd`), 1x 4-to-16 Decoder (`Opcode_Dec`)
- 10x 2-input AND
- 6x 2-input OR, 1x 3-input OR, 1x 4-input OR
- 1x 1-bit NOT (`RAM_ld`)

Total: 19 combinational gates.

## Assembler & Example Programs

`assembler.py` is a small Python assembler that supports labels, `;` comments, and `DATA` definitions, outputting Logisim's hex format.

```bash
python assembler.py examples/multiply.asm
python assembler.py examples/fibonacci.asm
```

Included examples:
- **`examples/multiply.asm`** — computes `6 * 4` via repeated addition. Halts at `0x008` with result `0x0018` (24) in `RES` (`0x00C`).
- **`examples/fibonacci.asm`** — computes `F(10)` in a loop. Halts at `0x00C` with `F(10) = 0x0037` (55) at `0x00F` and `F(11) = 0x0059` (89) at `0x010`.

Snippet (`examples/multiply.asm`):

```asm
LOOP:
    LDA B       ; load counter
    JZ  DONE    ; if B == 0, finish
    SUB ONE     ; B = B - 1
    STA B

    LDA RES     ; RES = RES + A
    ADD A
    STA RES
    JMP LOOP

DONE:
    JMP DONE    ; halt

A:   DATA 6
B:   DATA 4
ONE: DATA 1
RES: DATA 0
```

## Running the Circuit

1. Open `circuit/cpu_16bit.circ` in Logisim.
2. Reset registers.
3. Right-click `RAM` -> **Load Image...** and select a `.hex` file from `examples/` (e.g., `examples/fibonacci.hex`).
4. Step manually or enable clock ticks (raise frequency in **Simulate -> Tick Frequency** for loops).

## Repo Structure

```text
16bit-logisim-cpu/
├── README.md
├── assembler.py
├── circuit/
│   └── cpu_16bit.circ
├── docs/
│   └── img/
│       ├── cpu_full_schematic.png
│       ├── fsm_state_graph.png
│       └── fsm_architecture.png
└── examples/
    ├── multiply.asm
    ├── multiply.hex
    ├── fibonacci.asm
    └── fibonacci.hex
```
