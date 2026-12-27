# Synchronous FIFO — RTL Design & Verification

## Overview

This project implements and verifies a **parameterized Synchronous FIFO (First-In-First-Out)** using **Verilog**.

The FIFO operates within a **single clock domain (`clk`)**, allowing data to be written and read in strict FIFO order using shared-clock pointer logic. The design uses **binary read/write pointers with an extra MSB toggle bit** to handle pointer wrap-around, full detection, and empty detection.

The verification testbench checks full, empty, overflow, underflow, and concurrent read/write scenarios using `+testname` plusarg selection.

---

## ⚙️ FIFO Features

- Parameterized FIFO depth and data width
- Single clock domain (`clk`) for both read and write operations
- Binary read and write pointers (`wr_ptr`, `rd_ptr`) with wrap-around toggle bit
- FIFO full detection (`fifo_full`)
- FIFO empty detection (`fifo_empty`)
- Write overflow detection (`wr_error`)
- Read underflow detection (`rd_error`)
- Explicit pointer wrap-around at `DEPTH - 1`
- Simultaneous read and write operation (`fork...join`)
- Synchronous active-high reset (`rst`) clearing pointers, output, and memory
- Directed verification testbench with reusable tasks
- `$display`-based transaction logging
- Simulation logs and timing waveforms

---

## FIFO Configuration

The FIFO design is parameterized to make the depth and data width configurable.

| Parameter | Description | Simulation Value |
|-----------|-------------|------------------|
| `DEPTH` | Number of entries in the FIFO | `16` |
| `WIDTH` | Width of each FIFO data entry | `8` |
| `PTR_SIZE` | Pointer address width derived from FIFO depth | `$clog2(DEPTH)` |

Therefore, the FIFO used in this project can store **16 entries of 8-bit data**.

---

## 🔌 Interface Signals

### Write Side

| Signal | Direction | Description |
|--------|-----------|-------------|
| `clk` | Input | Shared system clock |
| `data_i` | Input | Data to be written into the FIFO |
| `wr_valid` | Input | Write request |
| `fifo_full` | Output | Indicates that the FIFO is full |
| `wr_error` | Output | Indicates a write attempt when the FIFO is full |

### Read Side

| Signal | Direction | Description |
|--------|-----------|-------------|
| `clk` | Input | Shared system clock |
| `rd_valid` | Input | Read request |
| `data_o` | Output | Data read from the FIFO |
| `fifo_empty` | Output | Indicates that the FIFO is empty |
| `rd_error` | Output | Indicates a read attempt when the FIFO is empty |

### Reset

| Signal | Direction | Description |
|--------|-----------|-------------|
| `rst` | Input | Synchronous active-high reset signal |

---

## 🏗️ FIFO Operation

The synchronous FIFO contains a memory array, separate read and write pointers updated on `posedge clk`, and combinational status/error flag logic.

```text
                  SYNCHRONOUS FIFO (Single clk)

                 ┌─────────────────────────────┐
   data_i ──────►│                             │──────► data_o
 wr_valid ──────►│      FIFO MEMORY (mem)      │◄────── rd_valid
                 │         [DEPTH-1:0]         │
                 └──────────────┬──────────────┘
                                │
                 ┌──────────────┴──────────────┐
                 ▼                             ▼
              wr_ptr                        rd_ptr
          [PTR_SIZE:0]                  [PTR_SIZE:0]
                 │                             │
                 └──────────► Compare ◄────────┘
                                │
                 ┌──────────────┴──────────────┐
                 ▼                             ▼
        fifo_full / wr_error         fifo_empty / rd_error
```

The FIFO follows the basic First-In-First-Out principle:

```text
Write:  Data A → Data B → Data C → Data D

Read:   Data A → Data B → Data C → Data D
```

---

## 1. Write Operation

A write occurs on `posedge clk` when:

```text
wr_valid  = 1
fifo_full = 0
```

The input data is stored in `mem` at the address given by the lower bits of `wr_ptr`.

```text
Write Enable (wr_valid)
     │
     ▼
Check fifo_full
     │
     ├── Full → No Write (wr_error = 1)
     │
     └── Not Full
            │
            ▼
   mem[wr_ptr[PTR_SIZE-1:0]] <= data_i
            │
            ▼
      Update wr_ptr
 (wrap at DEPTH - 1, toggle MSB)
```

---

## 2. Read Operation

A read occurs on `posedge clk` when:

```text
rd_valid   = 1
fifo_empty = 0
```

The data is read from `mem` into `data_o` using the lower bits of `rd_ptr`.

```text
Read Enable (rd_valid)
     │
     ▼
Check fifo_empty
     │
     ├── Empty → No Read (rd_error = 1)
     │
     └── Not Empty
            │
            ▼
   data_o <= mem[rd_ptr[PTR_SIZE-1:0]]
            │
            ▼
      Update rd_ptr
 (wrap at DEPTH - 1, toggle MSB)
```

---

## 3. Binary Pointers & Wrap-Around

The design uses separate binary pointers for writing and reading:

```verilog
reg [PTR_SIZE:0] wr_ptr, rd_ptr;
```

An extra MSB bit (`PTR_SIZE`) is used for wrap-around detection, while the lower bits (`[PTR_SIZE-1:0]`) address the FIFO memory. When a pointer reaches `DEPTH - 1`, its lower bits reset to `0` and its MSB toggles:

```verilog
if (wr_ptr[PTR_SIZE-1:0] == DEPTH - 1) begin
    wr_ptr[PTR_SIZE-1:0] <= 0;
    wr_ptr[PTR_SIZE]     <= ~wr_ptr[PTR_SIZE];
end
else begin
    wr_ptr <= wr_ptr + 1'b1;
end
```

---

## 4. Full Detection

The FIFO is full when the lower address bits of `wr_ptr` and `rd_ptr` match, while their MSBs differ:

```verilog
assign fifo_full =
    (wr_ptr[PTR_SIZE-1:0] == rd_ptr[PTR_SIZE-1:0]) &&
    (wr_ptr[PTR_SIZE]     != rd_ptr[PTR_SIZE]);
```

When `fifo_full = 1`, further writes are blocked and `wr_error` asserts on any write attempt.

---

## 5. Empty Detection

The FIFO is empty when both pointers (including the MSB) are equal:

```verilog
assign fifo_empty = (wr_ptr == rd_ptr);
```

When `fifo_empty = 1`, further reads are blocked and `rd_error` asserts on any read attempt.

---

## 6. Overflow Detection

A write overflow occurs when a write is attempted while the FIFO is full:

```verilog
assign wr_error = wr_valid && fifo_full;
```

```text
wr_valid  = 1
fifo_full = 1
     ↓
wr_error  = 1
```

---

## 7. Underflow Detection

A read underflow occurs when a read is attempted while the FIFO is empty:

```verilog
assign rd_error = rd_valid && fifo_empty;
```

```text
rd_valid   = 1
fifo_empty = 1
     ↓
rd_error   = 1
```

---

# 🧪 Verification

The testbench (`tb.v`) uses a 10 ns clock (`forever #5 clk = ~clk`), drives stimulus on `@(negedge clk)`, and samples outputs after `@(posedge clk)` + `#1` delay using reusable tasks (`reset_fifo`, `write_fifo`, `read_fifo`).

Five directed testcases are implemented via `+testname` plusargs:

1. `test_full`
2. `test_empty`
3. `test_overflow`
4. `test_underflow`
5. `test_concurrent_wr_rd`

---

## 1. `test_full` — Full Condition

Writes `DEPTH` (16) values into the FIFO and verifies that `fifo_full` asserts.

```verilog
write_fifo(DEPTH);
```

---

## 2. `test_empty` — Empty Condition

Writes `DEPTH` (16) values, then reads all `DEPTH` (16) values back and verifies that `fifo_empty` asserts.

```verilog
write_fifo(DEPTH);
read_fifo(DEPTH);
```

---

## 3. `test_overflow` — Write Overflow

Attempts `DEPTH + 1` (17) writes. The final write occurs when the FIFO is full, asserting `wr_error`.

Expected condition:

```text
fifo_full = 1
wr_error  = 1
```

---

## 4. `test_underflow` — Read Underflow

Writes `DEPTH` (16) values, then attempts `DEPTH + 1` (17) reads. The final read occurs when the FIFO is empty, asserting `rd_error`.

Expected condition:

```text
fifo_empty = 1
rd_error   = 1
```

---

## 5. `test_concurrent_wr_rd` — Simultaneous Read and Write

Executes `write_fifo(DEPTH)` and `read_fifo(DEPTH)` in parallel using `fork...join`:

```text
write_fifo(16) ───────────────►
                      FIFO
read_fifo(16)  ◄──────────────
```

---

# 📊 Verification Summary

| Testcase | Verification Scenario | Expected Result |
|----------|------------------------|-----------------|
| `test_full` | Write `DEPTH` entries | `fifo_full = 1` |
| `test_empty` | Write `DEPTH`, then read `DEPTH` | `fifo_empty = 1` |
| `test_overflow` | Write `DEPTH + 1` entries | `fifo_full = 1`, `wr_error = 1` |
| `test_underflow` | Write `DEPTH`, then read `DEPTH + 1` | `fifo_empty = 1`, `rd_error = 1` |
| `test_concurrent_wr_rd` | Simultaneous read/write (`fork...join`) | Data transferred concurrently |

---

# 📈 Simulation Results

Simulation logs and timing waveforms can be stored in `Sim_log_files/` and `Timing_waves/` for each verification scenario.

The simulation results are used to analyze:

- FIFO write and read operations
- Full and empty flag transitions
- Write overflow (`wr_error`) and read underflow (`rd_error`)
- Pointer wrap-around at `DEPTH - 1`
- Concurrent read/write behavior
- Synchronous reset initialization

---

# 📁 Repository Structure

```text
Synchronous_FIFO/
│
├── Design_Code/
│   └── sync_fifo.v
│
├── Testbench/
│   └── tb.v
│
├── Sim_log_files/
│   ├── test_full.txt
│   ├── test_empty.txt
│   ├── test_overflow.txt
│   ├── test_underflow.txt
│   └── test_concurrent_wr_rd.txt
│
├── Timing_waves/
│   ├── test_full.png
│   ├── test_empty.png
│   ├── test_overflow.png
│   ├── test_underflow.png
│   └── test_concurrent_wr_rd.png
│
└── README.md
```

---

# 🛠️ Tools Used

- **Verilog** — RTL design and testbench development
- **QuestaSim / Synopsys VCS** — RTL simulation and waveform analysis
- **Git / GitHub** — Version control and project documentation

---

# ▶️ Running the Simulation

Select a testcase at runtime using the `testname` plusarg:

```text
+testname=test_full
+testname=test_empty
+testname=test_overflow
+testname=test_underflow
+testname=test_concurrent_wr_rd
```

---

# 🔍 Verification Approach

```text
                    FIFO Verification
                           │
        ┌──────────────────┼──────────────────┐
        │                  │                  │
        ▼                  ▼                  ▼
  Boundary Tests      Error Tests      Concurrent R/W
        │                  │                  │
  Full / Empty        Overflow /         fork...join
                      Underflow         (write + read)
```

---

# 🚀 Future Improvements

- Self-checking scoreboard for automatic data integrity checking
- SystemVerilog Assertions (SVA)
- Functional coverage
- Constrained-random stimulus
- UVM-based verification environment

---

# 👨‍💻 Author

## Jammula Hruday

**Electronics and Communication Engineering | RTL Design & Verification | VLSI**

[GitHub](https://github.com/JammulaHruday) • [LinkedIn](https://www.linkedin.com/in/jammulahruday) • [Email](mailto:jammulahruday@gmail.com)

---

## ⭐ Project Highlights

This project demonstrates practical experience with:

- Synchronous FIFO architecture
- Parameterized RTL design in Verilog
- Binary pointer wrap-around with MSB toggle bit
- Full/empty and overflow/underflow detection
- Synchronous reset clearing memory and pointers
- Concurrent read/write verification (`fork...join`)
- Directed testbench development with `@negedge` stimulus timing
- QuestaSim / Synopsys VCS simulation
- Timing waveform analysis
- GitHub-based project documentation
