# Pcf8575-for-Nim

Native Nim driver for the **PCF8575** 16-bit I²C I/O expander, for the Raspberry Pi Pico / Pico 2 (RP2040 / RP2350) using [picostdlib](https://github.com/EmbeddedNim/picostdlib).

**Version:** 2.1.0  **License:** MIT

## Features

- 16 quasi-bidirectional ports: P00..P07 and P10..P17 (constants `p0`..`p7`, `p10`..`p17`)
- Write the whole port (`writeBytes`) or single pins / pin masks (`writeBit`)
- Read the whole port (`readBytes`) or a single pin (`readBit`)
- Inverted logic by default (`on` = pin low), so LEDs and relays wired to VCC work as expected
- An internal copy of the output register means no extra I²C read when changing one pin, and no write when nothing changes
- Write procs return `true` if the chip acknowledged; the result is `{.discardable.}`

## Requirements

- Nim 2.2.x or 2.4.x
- picostdlib >= 0.4.0
- External pull-up resistors on SDA/SCL (the example disables the internal ones)

## Wiring

| PCF8575 | Pico (example) |
|---------|----------------|
| SDA     | GP2 (I2C1 SDA) |
| SCL     | GP3 (I2C1 SCL) |
| VDD     | 3V3            |
| VSS     | GND            |
| A0..A2  | GND → address 0x20 (0x20..0x27 available) |

## Quick start

```nim
import picostdlib
import picostdlib/hardware/[gpio, i2c]
import pcf8575

discard init(i2c1, 400_000)
2.Gpio.setFunction(I2C)
3.Gpio.setFunction(I2C)

var expander = initExpander16(blokk = i2c1, expAddr = 0x20)

expander.setLow()                  # everything off (all pins high)
expander.writeBit(p0, on)          # P00 low  -> LED on
expander.writeBit(p10 or p17, on)  # several pins at once
expander.writeBit(p0, off)         # P00 high -> LED off

if not expander.writeBytes(0x00FF):
  echo "PCF8575 not responding"

let button = expander.readBit(p5)  # physical level of P05
```

## API

| Proc | Description |
|------|-------------|
| `initExpander16(blokk, expAddr = 0x20)` | Creates the driver object. Does not touch the bus. |
| `writeBytes(data, inverse = true): bool` | Writes all 16 pins. With `inverse = true`, a 1 bit sets the pin low. |
| `writeBit(pin, value): bool` | `on` = pin(s) low, `off` = pin(s) high. `pin` can be a mask (`p0 or p3`). |
| `setLow(): bool` / `setHigh(): bool` | Same as `writeBytes(0x0000)` / `writeBytes(0xFFFF)`. |
| `readBytes(): uint16` | Physical level of all 16 pins (bit 0 = P00 … bit 15 = P17). |
| `readBit(pin): bool` | Physical level of one pin: `true` = high. |

## Using pins as inputs

A PCF8575 pin can be read as an input only while it is written **high** (`writeBit(pin, off)`, which is also the power-on state). Reading never changes the outputs, so inputs and outputs can be mixed on the same chip.

## Changes in 2.1.0

- Fixed: the first `writeBit(x, on)` after start-up turned on all 16 pins.
- Fixed: reading the port could force an input pin low on the next write.
- Fixed: `readBit` crashed (`RangeDefect`) for any pin other than `p0`.
- Fixed: `writeBit(…, off)` with a mask of more than one pin.
- Removed floating-point `log2`, skipped redundant I²C writes, `Pcf8575` type is now exported.

## Datasheet

[TI PCF8575](https://www.ti.com/lit/ds/symlink/pcf8575.pdf)

## License

MIT, Copyright (c) 2023-2026 Martin Andrea (Martinix75). See the header of `pcf8575.nim`.
