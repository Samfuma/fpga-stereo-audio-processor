# FPGA Stereo Audio Processor

A university team project implementing stereo digital signal processing on a Digilent Basys 3 FPGA. Written in VHDL, the system combines real-time audio effects, AXI4-Stream data paths, I²S audio interfaces, a UART acquisition interface and hardware controls.

## Architecture

```mermaid
flowchart LR
    Audio[I²S input] --> Split[AXI4-Stream broadcaster]
    Split --> A[Acquisition and compression]
    UARTcmd[PC UART commands] --> A
    A --> UARTout[PC UART output]
    A --> Countdown[Seven-segment countdown]
    Split --> R[Reverb]
    R --> F[Moving average]
    F --> S[Channel selection]
    S --> B[Stereo balance]
    B --> V[Volume]
    V --> Out[I²S output]
    V --> Meter[LED level meter]
    Controls[Joystick and switches] --> R & F & S & B & V
```

- **Acquisition:** a PC sends a timed acquisition command. Signed 24-bit samples are encoded into 16-bit words and emitted as complete stereo pairs over UART. The four-digit display shows the remaining time.
- **Real-time effects:** the second path supports reverberation, moving-average filtering, channel routing and combination, balance and volume. A Pmod joystick and switches control the effects; its RGB LED indicates the routing mode and the board LEDs display the approximate audio level.

## Hardware and tools

- Digilent Basys 3 (Artix-7 `xc7a35tcpg236-1`), board definition v1.1.
- Pmod I2S2 audio interface, Pmod JSTK2 joystick, configured on the local XDC's JB and JA connectors respectively.
- Vivado 2020.2 with Artix-7 support; VHDL-2008 for the application RTL and testbenches.
- UART is configured at 2 Mbaud in the original integration. Clock settings are retained from the integration export; no validated maximum frequency is claimed for this revision.

## Repository layout

| Directory | Contents |
| --- | --- |
| `rtl/acquisition/` | UART command decoder, stream gating, compression, decimal converter and display driver |
| `rtl/processing/` | Joystick, effect control, filtering, reverberation, stereo routing, balance, volume and level meter |
| `sim/` | Thirteen module-level testbenches |
| `scripts/` | Project recreation, integration compatibility mapping, optional standalone RTL regression |
| `docs/` | Data formats, controls and implementation notes |
| `external/` | Instructions for separately supplied local dependencies |
| `build/` | Generated Vivado projects (ignored by Git) |

## Recreate the Vivado project

The application-specific RTL is included. The integrated hardware project requires the original block design export, XDC and several separate IP blocks. These files are **not distributed here**. Obtain authorized copies and preserve their licensing terms; see [external/README.md](external/README.md).

1. Install Vivado 2020.2 and the Basys 3 v1.1 board support.
2. Place the authorized dependency files in `external/` as documented.
3. At the repository root, run:

   ```sh
   vivado -mode batch -source scripts/create_project.tcl
   ```

4. Open `build/fpga_audio/fpga_audio.xpr`. The script adapts the seven incompatible pin references on a generated copy of the external block design, registers the IP catalog, generates the HDL wrapper and loads sources, constraints and testbenches. It does not launch synthesis or implementation.
5. Before programming hardware, check the block-design validation, clock and I/O constraints, and verify synthesis, implementation and timing.

The original external files are never overwritten. The script refuses to overwrite an existing project or silently use an unexpected block-design export.

## Module-level tests

With GHDL supporting VHDL-2008 installed, run the optional standalone regression:

```sh
bash scripts/run_rtl_tests.sh
```

It analyzes and executes the twelve testbenches without proprietary FPGA IP. The reverb bypass test requires the authorized delay primitive and should be run in Vivado. GitHub Actions also includes a **manually triggered** RTL test workflow. Each successful test must reach its completion report; assertion errors or timeouts cause the standalone regression to fail. No synthesis/implementation is performed by that workflow.

## Project status

The original team demonstrated an integrated implementation. This source snapshot incorporates compatibility and robustness corrections identified during a later static review. It has not been re-synthesized, simulated or tested on hardware since those corrections; no passing CI badge, timing guarantee or measured performance claim is made. The repository provides reproducible source organization and an import procedure conditional on availability of the authorized integration dependencies. See [design notes](docs/design-notes.md).

## Attribution and rights

The original design and application RTL were developed collaboratively as a university project. This snapshot preserves that team's work, with later maintenance corrections. No third-party or separately supplied IP, original private conversations, generated bitstreams, or personal contact information is included. No redistribution license is granted for those external materials. See [NOTICE](NOTICE.md).
