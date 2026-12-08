# I2C-Controlled 4-bit Digital GPIO

## Overview
This project implements an I2C slave interface that receives write transactions and controls four registered digital GPIO outputs. The RTL samples the I2C bus using a 100 MHz FPGA clock and detects synchronized SCL edges and START/STOP conditions.

## RTL architecture
- `sc584_i2c_gpio.v` — I2C slave receiver and four GPIO output registers.
- `tb_sc584_i2c_gpio.v` — testbench that models an open-drain SDA line and generates I2C write transactions.

The RTL module name is `sc584_i2c_dgpio`.

## Interface
| Signal | Direction | Width | Description |
|---|---|---:|---|
| `clk_100mhz` | Input | 1 | FPGA sampling clock |
| `rst_n` | Input | 1 | Asynchronous active-low reset |
| `i2c_scl` | Input | 1 | I2C serial clock |
| `i2c_sda` | Inout | 1 | Open-drain I2C data line |
| `dgpio0`–`dgpio3` | Output | 1 each | Four registered digital outputs |

The configurable 7-bit slave address defaults to `7'h20`.

## Bus handling and transaction format
The RTL uses two-stage synchronizers for SCL and SDA, with delayed samples for edge detection. It detects START and STOP conditions while SCL is high. The state machine contains states for idle, address reception, address ACK, register-address reception, register ACK, data reception, and data ACK.

The supplied testbench generates a nominal 400 kHz I2C clock using a 1.25 µs half-period. Its write task sends:
1. START
2. Slave address plus write bit (`8'h40`, corresponding to 7-bit address `7'h20`)
3. Register-address byte
4. Data byte
5. STOP

The testbench releases SDA for the ACK bit and checks whether the slave pulls the line low.

## GPIO update behavior in the supplied RTL
The RTL captures the received register-address byte into `register_addr`. In the supplied data state, the four GPIO registers are assigned from bits `[3:0]` of the received data byte. The captured `register_addr` is not used to select different GPIO registers in the shown implementation. Therefore, document this as a single received data byte controlling all four output bits, rather than assuming a fully decoded register map.

## Supplied test scenarios
The testbench initializes all GPIO outputs low, then performs several writes and checks the expected four-bit GPIO pattern. It maintains test and error counters and prints a final pass/fail summary. The checks cover reset and several data patterns.

## Run the simulation
Compile `sc584_i2c_gpio.v` and `tb_sc584_i2c_gpio.v`, set `tb_sc584_i2c_dgpio` as the simulation top, and run the simulation.

## Scope and limitations
The implementation shown supports write reception; the RTL comments explicitly state that read transactions are not supported. The testbench checks ACK behavior and output values, but the source report does not provide a complete I2C compliance suite. Review ACK timing, repeated START handling, multi-byte writes, invalid addresses, and bus recovery before production use.

## Future improvements
- Define and implement an explicit register map if register-addressed GPIO control is required.
- Add tests for wrong slave addresses, read requests, repeated START, and interrupted transfers.
- Verify timing and open-drain behavior against the intended I2C mode and target device.
