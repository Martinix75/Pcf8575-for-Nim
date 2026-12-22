#[
  pcf8575.nim
  ===========
  Description : Native Nim driver for the PCF8575 16-bit I/O expander.
                16 quasi-bidirectional ports (P00..P07, P10..P17): writing 0
                drives the pin low (strong sink), writing 1 leaves it high
                with a weak pull-up, so the pin can also be used as input.
                Write procs use inverted logic by default (on = pin low),
                ideal for LEDs/relays wired to VCC.
  Target      : Raspberry Pi Pico / Pico 2 (RP2040 / RP2350)
  Depends     : picostdlib >= 0.4.0
  Bus         : I2C, up to 400 kHz, address 0x20..0x27 (pins A2..A0)
  Datasheet   : https://www.ti.com/lit/ds/symlink/pcf8575.pdf
  Version     : 2.1.0
  Tested      : Nim 2.2.x; logic shared with pcf8574 2.1.0 (tested on RP2040).
                Not yet tested on PCF8575 hardware.
  Author      : Martin Andrea (Martinix75)
  Repository  : https://github.com/Martinix75/Pcf8575-for-Nim

  The MIT License (MIT)

  Copyright (c) 2023-2026 Martin Andrea (Martinix75)

  Permission is hereby granted, free of charge, to any person obtaining a copy
  of this software and associated documentation files (the "Software"), to deal
  in the Software without restriction, including without limitation the rights
  to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
  copies of the Software, and to permit persons to whom the Software is
  furnished to do so, subject to the following conditions:

  The above copyright notice and this permission notice shall be included in
  all copies or substantial portions of the Software.

  THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
  IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
  FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
  AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
  LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
  OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
  SOFTWARE.
]#

import picostdlib
import picostdlib/pico/[stdio, time]
import picostdlib/hardware/[gpio, i2c]

const
  pcf8575Ver* = "2.1.0" # for picoStdLib >= 0.4.0
  p0*: uint16 = 0x0001
  p1*: uint16 = p0 shl 1
  p2*: uint16 = p0 shl 2
  p3*: uint16 = p0 shl 3
  p4*: uint16 = p0 shl 4
  p5*: uint16 = p0 shl 5
  p6*: uint16 = p0 shl 6
  p7*: uint16 = p0 shl 7
  p10*: uint16 = p0 shl 8
  p11*: uint16 = p0 shl 9
  p12*: uint16 = p0 shl 10
  p13*: uint16 = p0 shl 11
  p14*: uint16 = p0 shl 12
  p15*: uint16 = p0 shl 13
  p16*: uint16 = p0 shl 14
  p17*: uint16 = p0 shl 15

type
  Pcf8575* = object #creata the Pcf8575 object ver 2.0.0 no REF.
    expAddr: uint8
    blokk: ptr I2cInst
    data: uint16 = 0xFFFF # copy of the output register (physical level); power-on = all high

proc sendData(self: var Pcf8575; value: uint16): bool =
  var buf: array[2, uint8] = [uint8(value and 0xFF), uint8(value shr 8)] # low byte first (P07..P00), then P17..P10
  result = writeBlocking(self.blokk, self.expAddr.I2cAddress, buf[0].addr, 2, false) == 2
  if result: # update the copy only if the chip received the data
    self.data = value

proc writeBytes*(self: var Pcf8575; data: uint16; inverse: bool = true): bool {.discardable.} =
  let value = if inverse: not data else: data #invereti perche è opencolector ed i numeri  (0=1, e 1=0)
  result = self.sendData(value)

proc writeBit*(self: var Pcf8575; pin: uint16; value: bool): bool {.discardable.} =
  let newData = if value: self.data and not pin else: self.data or pin # on = pin low, off = pin high
  if newData == self.data: # nothing changes: no I2C traffic
    return true
  result = self.sendData(newData)

proc readBytes*(self: Pcf8575): uint16 =
  var buf: array[2, uint8]
  discard readBlocking(self.blokk, self.expAddr.I2cAddress, buf[0].addr, 2, false)
  result = (uint16(buf[1]) shl 8) or uint16(buf[0]) # does NOT touch self.data

proc readBit*(self: Pcf8575; pin: uint16): bool =
  result = (self.readBytes() and pin) != 0


proc setLow*(self: var Pcf8575): bool {.discardable.} =
  result = self.writeBytes(data = 0x0000)

proc setHigh*(self: var Pcf8575): bool {.discardable.} =
  result = self.writeBytes(data = 0xFFFF)

proc initExpander16*(blokk: ptr I2cInst; expAddr: uint8 = 0x20): Pcf8575 =
  result = Pcf8575(blokk: blokk, expAddr: expAddr)
  # da valutare se inizializzare i pin i2c qui.. ma forse no meglio indipendente

when isMainModule:
  stdioInitAll()
  sleepMs(1500)
  print("Partenza....")
  var expander = initExpander16(blokk = i2c1, expAddr = 0x20)
  const
    sda = 2.Gpio
    scl = 3.Gpio
  discard init(i2c1,50_000)
  sda.setFunction(I2C); sda.disablePulls()
  scl.setFunction(I2C); scl.disablePulls()
  let timeSl: uint32 = 200
  var supercar: uint16 = 0x01
  while true:
    for _ in countUp(0, 14):
      expander.writeBytes(supercar)
      supercar = supercar shl 1
      sleepMs(timeSl)
    for _ in countUp(0, 14):
      expander.writeBytes(supercar)
      supercar = supercar shr 1
      sleepMs(timeSl)
    #[print("Spengo tutto...")
    expander.setLow()
    sleepMs(2000)
    print("Accendo led p2 & p1..")
    expander.writeBytes(0x0006) #1 byte ttto 1
    sleepMs(2500)
    print("Accendo Led (p2 & p1) + p0")
    expander.writeBit(p0, on)
    sleepMs(2500)
    print("Spengo P2...")
    expander.writeBit(p2, off)
    sleepMs(2000)
    print("-------------")
    print("Ora provo a leggere il bit 0......")
    let lettura = expander.readBit(p0)
    print("Ho letto: " & $lettura)
    sleepMs(2000) ]#

