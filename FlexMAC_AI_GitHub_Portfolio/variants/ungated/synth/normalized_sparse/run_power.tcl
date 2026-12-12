# ============================================================
# FlexMAC-AI
# Sparse Activity-Based Power Analysis
# Cadence Genus / Joules Engine
# Technology: GSCL45nm
# ============================================================

set TOP flexmac_top

# ------------------------------------------------------------
# Library
# ------------------------------------------------------------

if {![info exists ::env(GSCL45_LIB_DIR)]} { error "Set GSCL45_LIB_DIR to your local authorized library directory" }
set LIB_PATH $::env(GSCL45_LIB_DIR)

set_db init_lib_search_path $LIB_PATH
set_db library gscl45nm.lib


# ------------------------------------------------------------
# Read RTL
# ------------------------------------------------------------

read_hdl -sv ../../rtl/mac_pe.sv
read_hdl -sv ../../rtl/matrix4x4.sv
read_hdl -sv ../../rtl/activation_unit.sv
read_hdl -sv ../../rtl/flexmac_top.sv


# ------------------------------------------------------------
# Elaborate
# ------------------------------------------------------------

elaborate $TOP

check_design -unresolved


# ------------------------------------------------------------
# Clock constraint
# 10 ns = 100 MHz
# ------------------------------------------------------------

read_sdc constraints.sdc


# ------------------------------------------------------------
# Synthesis
# ------------------------------------------------------------

puts ""
puts "============================================================"
puts " SYNTHESIZING FLEXMAC-AI FOR SPARSE POWER ANALYSIS"
puts "============================================================"
puts ""

syn_generic
syn_map
syn_opt


# ------------------------------------------------------------
# Read Xcelium switching activity
#
# VCD hierarchy:
# tb_power_activity.dut
#
# Design root in Genus:
# flexmac_top
# ------------------------------------------------------------

puts ""
puts "============================================================"
puts " READING SPARSE VCD ACTIVITY"
puts "============================================================"
puts ""

read_vcd \
    -vcd_scope tb_power_activity.dut \
    ../../results/power/sparse_normalized.vcd


# ------------------------------------------------------------
# Power reports
# ------------------------------------------------------------

puts ""
puts "============================================================"
puts " GENERATING SPARSE POWER REPORTS"
puts "============================================================"
puts ""

report_power \
    > reports/sparse_power_total.rpt

report_power -by_category \
    > reports/sparse_power_by_category.rpt

report_power -by_hierarchy \
    > reports/sparse_power_by_hierarchy.rpt


puts ""
puts "============================================================"
puts " FLEXMAC-AI SPARSE POWER ANALYSIS COMPLETE"
puts "============================================================"
puts ""


# Additional controlled PPA reports
report_area > reports/area_final.rpt
report_timing > reports/timing_final.rpt
report_gates > reports/gates_final.rpt

write_hdl > outputs/flexmac_top_mapped.v
write_sdc > outputs/flexmac_top_mapped.sdc

exit
