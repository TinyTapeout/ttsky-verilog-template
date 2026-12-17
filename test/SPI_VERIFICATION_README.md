# Standalone SPI Slave Verification

## Overview

This testbench verifies the three SPI slave modules in `src/spi_slave/`
independently of the CPU and mode controller. Mock memories and registers
allow us to check whether writes reach the correct address and whether reads
return the expected data over MISO.

CPU instruction execution is outside the scope of this testbench and will
need to be verified separately once the SPI slave and CPU are connected.

## Running the Testbench

Place the testbench in `test/tb_spi_slave.sv` without replacing the existing
testbench files. From the root of the cloned repository in Ubuntu or WSL, run:

```sh
sudo apt update
sudo apt install -y iverilog
mkdir -p /tmp/ieee-spi-test
iverilog -g2012 -s tb_spi_slave -o /tmp/ieee-spi-test/spi_test.vvp \
  src/spi_slave/spi_synchronizer.sv \
  src/spi_slave/spi_shift.sv \
  src/spi_slave/spi_slave.sv \
  test/tb_spi_slave.sv
(cd /tmp/ieee-spi-test && vvp spi_test.vvp)
```

If all checks pass, the expected output is:

`PASS: all standalone SPI protocol checks completed`

All standalone SPI protocol checks passed in Icarus Verilog. If a check fails, the
testbench stops and prints an error message. It also generates a VCD file
that can be opened in GTKWave to help identify the cause of a failure.

```sh
gtkwave /tmp/ieee-spi-test/spi_slave.vcd
```

## Test Coverage

- **SPI timing:** A 50 MHz system clock with Mode 0 SPI at 6.25 MHz (clk/8).
  Slower transfers and different relative clock phases are also tested.
- **Memory writes:** Writes to all four IMEM and DMEM addresses, checking
  both the address and data received by the mock memories.
- **Readback:** DMEM, register and status reads. The test checks the actual
  serial bits received over MISO rather than only the internal readback data.
- **START commands:** Bit 0 of the data byte is tested in both states to
  confirm that the remaining bits do not affect the START pulse.
- **Reserved commands:** These should not produce write or START pulses.
  Reserved read data is not compared because its value is unspecified.
- **Address aliasing:** Ignored command bits and address aliasing are checked.
- **Back-to-back transfers:** Multiple transactions are performed without
  deasserting CS_n between them.
- **Incomplete transactions:** Traffic while the slave is deselected and
  every incomplete write length (1–15 bits) are tested.
- **Interrupted transfers:** A pause between the command and data bytes
  is tested, along with a reset during an ongoing transfer.
- **Data coverage:** All 256 possible 8-bit values are written and read back
  at one DMEM address.
- **Control pulses:** Write enables and START pulses are checked to ensure
  they last one system clock cycle and do not overlap.

## CPU Integration

The SPI slave currently generates write and START pulses without knowing
whether the CPU is running. The CPU-side logic needs to ignore memory writes
and START commands during execution. It also needs to provide combinational
readback for DMEM and registers, as well as the actual CPU status byte.

The mock memories in this testbench deliberately do not enforce these rules.
Once the full top level is available, system-level verification can load a
real instruction sequence over SPI, start the CPU, wait for DONE and read
the execution results back over SPI.

Based on the newer decisions in the team document, 0x83 is a NOP rather
than HALT. Normal execution completes when the last instruction slot retires
without a taken branch. This affects the CPU and mode controller but does
not change the SPI command protocol.
