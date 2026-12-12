# Physical implementation — V14

Academic design flow: Xcelium functional verification → Genus synthesis → Innovus floorplan, power planning, placement, clock-tree synthesis and routing → Pegasus DRC/LVS → Conformal formal equivalence → Innovus estimated post-route extraction and STA.

## Engineering corrections

- Metal-9 power-grid spacing: historical measured 0.790 µm versus 0.800 µm requirement; revised power-grid geometry and connectivity.
- FAX1 standard-cell discrepancy: 1,032 full adders replaced by 2,064 HAX1 and 1,032 OR2X1 cells. Two half adders and one OR preserve Sum and Carry. V7-to-V14 LEC confirms equivalence, not a direct RTL-to-final-netlist proof.
- Hold timing: targeted buffer ECO; final extracted typical hold slack +0.035 ns.

## Verification scope

| Check | Result |
|---|---|
| Geometry | 156 selected checks, zero |
| Antenna | 11 selected checks, zero |
| Native enclosure | 7 selected checks, zero |
| Boolean enclosure diagnostic | 1,884 capped markers; discrepancy unresolved |
| Connectivity | Zero findings |
| LVS | MATCH; 75,800 extracted transistors; 60,811 reduced matched devices; 22,171 nets; 33 ports |
| Conformal V7 vs V14 | 566/566 equivalent |
| Typical STA at 100 MHz | Setup +1.078 ns; hold +0.035 ns; TNS zero |
| Maximum capacitance | 1,461 findings remain |

Original SVRF equivalence is unverified. The original Calibre executable could not run in the available server environment. No calibrated Quantus deck was available; the Innovus estimated extraction was used. A supplementary uncalibrated model changed summed net capacitance from 63.153 to 20.742 pF on unchanged geometry; max-cap findings persisted. Full fabrication signoff is not claimed.

## Physical budget

Proposed core: 250 × 250 µm (0.062500 mm²). Final core: 206.15 × 205.01 µm (0.042263 mm²). Final reported placement density: 67.831% before fillers; 92.919% after fillers. Final die area 0.050949 mm²; 31 signal pins plus power and ground.

This page is a portfolio summary of archived results, not a new tool-generated verification report. Full original evidence is retained separately for university submission.
