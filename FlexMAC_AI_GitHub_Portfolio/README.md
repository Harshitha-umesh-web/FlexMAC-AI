# FlexMAC-AI | 45 nm matrix accelerator

**Harshitha Umesh · Graduate VLSI design project · Northeastern University**

A 4 × 4 signed INT8 matrix accelerator with sparsity-aware operand isolation, an independent Python golden model, controlled synthesis experiments, and an academic 45 nm RTL-to-GDSII implementation.

## Architecture

```mermaid
flowchart LR
    H[Byte-wide host interface] --> A[Matrix A registers]
    H --> B[Matrix B registers]
    H --> F[Controller / FSM]
    A --> M[16 parallel MAC PEs]
    B --> M
    F --> M
    M --> R[18-bit accumulators]
    R --> O[Indexed raw / saturation / ReLU readback]
    M --> S[Zero-product skip counter]
    S --> O
```

The array computes 16 outputs over four inner-dimension steps. Each PE detects zero operands and isolates the multiplier inputs while retaining the accumulator. The fixed schedule is unchanged by sparsity. This is operand gating, not clock gating or a variable-latency sparse scheduler.

## Key results

| Metric | Archived result |
|---|---:|
| Functional regression | 1,008 cases per variant; 2,016 executions; 98,784 comparisons |
| Potential MAC suppression at 75% nominal sparsity | 93.86% |
| Controlled synthesis sparse-power reduction | 15.10% (estimated) |
| Controlled synthesis dense-power overhead | 7.46% (estimated) |
| Mapped-area overhead | 3.25% |
| Final V14 core | 206.15 × 205.01 µm; 0.042263 mm² |
| Core reduction versus proposal | 32.38% |
| Final logic / filler instances | 7,531 / 12,146 |
| Peak equivalent throughput | 1.6 GMAC/s at 100 MHz |
| Sustained preloaded throughput | 0.914 GMAC/s; excludes loading/readback |
| Typical extracted setup / hold slack | +1.078 / +0.035 ns |
| Full-chip LVS | MATCH |
| V7-to-V14 formal equivalence | 566/566 points |

## Controlled synthesis experiment

Same vectors, library and clock, with the PE implementation as the distinguishing RTL change.

| Variant | Mapped cells | Cell area (µm²) | Dense power (mW) | Sparse power (mW) |
|---|---:|---:|---:|---:|
| Ungated | 6,320 | 26,962.693 | 5.11868 | 4.20526 |
| Gated | 6,799 | 27,839.815 | 5.50040 | 3.57040 |

The V14 physical build is separate from the controlled re-synthesis. Post-layout estimates of 6.73360 mW (dense) and 3.13230 mW (sparse) characterize workload dependence, not an isolated gating comparison. These are EDA estimates, not silicon measurements.

## Verification and reproducibility

- `variants/gated` and `variants/ungated`: archived RTL, testbenches, vector generator, vectors, normalized activity traces and synthesis scripts.
- `evidence/`: selected archived synthesis reports and regression summary excerpts.
- `docs/`: physical implementation and verification scope.
- `scripts/run_regression.sh`: new convenience wrapper for the archived regression.

Python 3 and a compatible, licensed Cadence Xcelium installation are required to rerun the hardware regression. From the repository root:

```bash
bash scripts/run_regression.sh gated
bash scripts/run_regression.sh ungated
```

The vector generator uses the Python standard library and seed 7353. It produces 1,000 randomized and eight directed cases. The 49 checks per case are 16 raw outputs, 16 saturated outputs, 16 ReLU outputs and one skip count. Archived vector and CSV files were independently regenerated and compared byte-for-byte during repository preparation; Cadence simulation was not rerun.

For the controlled synthesis runs, use a licensed Cadence Genus installation and an independently obtained, authorized GSCL45nm timing library. Example (adjust the local directory):

```bash
export GSCL45_LIB_DIR=/path/to/authorized/library
cd variants/gated/synth/normalized_dense
mkdir -p reports outputs
genus -batch -files run_power.tcl
```

Repeat with the other workload/variant directories. The archived scripts were changed only to parameterize the university-specific library path. This command is a documented starting point; Genus execution was not tested in the repository-preparation environment.

## Physical implementation and limitations

See [physical implementation notes](docs/physical-implementation.md). Geometry and antenna checks (167 rules) reported zero violations, and LVS matched. The native enclosure check (7 rules) reported zero while a separate Boolean diagnostic reported 1,884 capped markers; equivalence to the source SVRF rules was not established. The 1,461 maximum-capacitance findings remain. Timing covers the typical analysis view; direct post-layout activity coverage was 6.01%. Extraction is estimated, not calibrated foundry signoff. INT4 was a deferred stretch goal.

## Publication and dependencies

This repository is prepared as a private-first portfolio draft. Review university course policy, ownership and third-party redistribution permissions before making it public. Technology libraries, PDK decks, mapped netlists, proprietary databases, full logs, GDS, reports/PDFs containing potentially restricted screenshots, and licensed software are not bundled. The separate academic submission package remains unchanged. No open-source license has been assigned; the owner should choose a license only after confirming rights.

## References

1. N. P. Jouppi et al., *In-Datacenter Performance Analysis of a Tensor Processing Unit*, ISCA 2017. https://doi.org/10.1145/3079856.3080246
2. S. Han et al., *EIE: Efficient Inference Engine on Compressed Deep Neural Network*, ISCA 2016. https://doi.org/10.1109/ISCA.2016.30
3. B. Jacob et al., *Quantization and Training of Neural Networks for Efficient Integer-Arithmetic-Only Inference*, CVPR 2018. https://doi.org/10.1109/CVPR.2018.00286
4. FreePDK45 educational PDK and GSCL45nm standard-cell library, used in the Northeastern University Cadence EDA environment.
