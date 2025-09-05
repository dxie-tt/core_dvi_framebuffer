# DVI Framebuffer Simulation Makefile

# Simulator selection (vcs, iverilog, modelsim, vivado)
SIM ?= vcs

# Source files
VERILOG_SOURCES = src_v/dvi_framebuffer_defs.v \
                  src_v/dvi_framebuffer_fifo.v \
                  src_v/dvi_tmds_encoder.v \
                  src_v/dvi_serialiser.v \
                  src_v/dvi_resync.v \
                  src_v/dvi.v \
                  src_v/dvi_framebuffer.v \
                  src_v/xilinx_sim_models.v \
                  src_v/tb_dvi_framebuffer.v

# Testbench
TB_MODULE = tb_dvi_framebuffer

# Output directory
BUILD_DIR = build

# Default target
all: sim

# Create build directory
$(BUILD_DIR):
	mkdir -p $(BUILD_DIR)

# VCS simulation
ifeq ($(SIM),vcs)
sim: $(BUILD_DIR)
	cd $(BUILD_DIR) && \
	vcs -full64 -debug_access+all -sverilog +v2k -timescale=1ns/1ps \
	    +incdir+../src_v -o $(TB_MODULE) $(addprefix ../,$(VERILOG_SOURCES)) && \
	./$(TB_MODULE)

wave: $(BUILD_DIR)
	cd $(BUILD_DIR) && \
	vcs -full64 -debug_access+all -sverilog +v2k -timescale=1ns/1ps \
	    +incdir+../src_v +define+VCD_DUMP -o $(TB_MODULE) $(addprefix ../,$(VERILOG_SOURCES)) && \
	./$(TB_MODULE) && \
	dve -vpd vcdplus.vpd &

fsdb: $(BUILD_DIR)
	cd $(BUILD_DIR) && \
	vcs -full64 -debug_access+all -kdb -sverilog +v2k -timescale=1ns/1ps \
	    +incdir+../src_v +define+FSDB_DUMP -P $${VERDI_HOME}/share/PLI/VCS/LINUX64/novas.tab \
	    $${VERDI_HOME}/share/PLI/VCS/LINUX64/pli.a -o $(TB_MODULE) $(addprefix ../,$(VERILOG_SOURCES)) && \
	./$(TB_MODULE)
endif

# Icarus Verilog simulation
ifeq ($(SIM),iverilog)
sim: $(BUILD_DIR)
	iverilog -o $(BUILD_DIR)/$(TB_MODULE) $(VERILOG_SOURCES)
	cd $(BUILD_DIR) && ./$(TB_MODULE)

wave: $(BUILD_DIR)
	iverilog -o $(BUILD_DIR)/$(TB_MODULE) $(VERILOG_SOURCES) -DVCD_DUMP
	cd $(BUILD_DIR) && ./$(TB_MODULE)
	gtkwave $(BUILD_DIR)/dump.vcd &
endif

# ModelSim simulation
ifeq ($(SIM),modelsim)
sim: $(BUILD_DIR)
	cd $(BUILD_DIR) && \
	vlib work && \
	vlog ../$(VERILOG_SOURCES) && \
	vsim -c -do "run -all; quit" $(TB_MODULE)
endif

# Vivado simulation
ifeq ($(SIM),vivado)
sim: $(BUILD_DIR)
	cd $(BUILD_DIR) && \
	vivado -mode batch -source ../scripts/vivado_sim.tcl
endif

# Clean build artifacts
clean:
	rm -rf $(BUILD_DIR)

# Test current R5G6B5 implementation
test_r5g6b5: sim

# Test RGBA8888 implementation (after conversion)
test_rgba8888: sim

.PHONY: all sim wave fsdb clean test_r5g6b5 test_rgba8888