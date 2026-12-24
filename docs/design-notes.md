# Design and interface notes

## UART acquisition

The command consists of four bytes: `69 MM SS 42` (hexadecimal). Minutes are binary values 0–60, seconds 0–59; neither is ASCII or BCD. A nonzero time starts transmission; an all-zero duration command during acquisition stops it. Invalid commands are discarded. The timer deasserts acquisition at the tick that reaches zero, and an explicit stop takes priority over the tick. The display converter clamps malformed values above 60.

Samples are signed 24-bit two's-complement. The compressor emits sign bit 15, exponent bits 14–11 and mantissa bits 10–0. With exponent zero the mantissa contains the magnitude directly. For a nonzero exponent `e`, an approximate magnitude is `(2048 + mantissa) * 2^(e-1)`. The sign is applied afterward. The least significant discarded bits are not preserved. UART byte order depends on the external stream-width converter and UART IP configuration; verify against the authorized integration before writing a host decoder. At 44.1 kHz stereo with 16-bit compressed words and 8N1 UART, the theoretical minimum line rate is 1.764 Mbaud excluding gaps.

The acquisition stream uses TLAST=0 for left, TLAST=1 for right. A stopped partial stereo pair is discarded; a complete pair already buffered may finish transmission. These semantics avoid crossing acquisition boundaries.

## Real-time path

The joystick controls balance and volume in one mode, and external reverb gain and delay in the other. Neutral balance and unity volume correspond to the center of the 10-bit axis. Values are retained when switching modes. The separate output selector cycles through stereo, mute, left/left, right/right, sum/sum, difference/difference, sum/difference and difference/sum; arithmetic is clipped to the configured signed limits. If the stream loses frame alignment, unexpected right samples are dropped and a new left replaces a pending left.

The joystick SPI controller sends five bytes, captures five response bytes and advances each interface on the corresponding valid/ready event. If the exchange never completes, the transaction is abandoned, outputs retain the last complete coordinates and link recovery requires system reset. The original SPI intertransaction timing is retained.

The level meter is an approximate visual indicator. It deliberately does not backpressure the audio path; samples arriving during its four computation cycles are ignored. Signed minimum magnitude is calculated after widening. The original reverb depends on a separate delay primitive and uses the live gain input; the legacy gain-initialization generic does not override the live control. The included reverb test checks bypass, not the delay line's impulse response.

## Verification checklist

- Run the optional standalone test suite; inspect every assertion. The script has not been executed for this snapshot.
- Recreate the Vivado integration with authorized files and validate module references.
- Verify clock domains and constraints, setup/hold/pulse-width timing, then program the FPGA and check I²S, UART, joystick, display and switches.
- Test actual acquisition boundaries, saturation, stereo routing, and the reverb impulse response with the authorized delay block.
- The integration export retains its original requested clocks (including a 200 MHz processing clock). That setting is not a measured Fmax. Do not publish a performance guarantee without fresh timing evidence tied to this revision.
