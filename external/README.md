# Authorized local integration dependencies

This directory is intentionally ignored by Git except for this README. Obtain these files from an authorized source. Do not commit separately supplied or encrypted code unless redistribution rights have been established.

```text
external/
├── bd/
│   └── design_1_bd.tcl
├── constraints/
│   └── Basys3_Constraints.xdc
├── ip_repo/
│   ├── AXI4-Stream_UART/component.xml
│   ├── axi4-stream-spi-master/component.xml
│   └── axi4-stream-dual-i2s/component.xml
└── rtl/
    ├── axis_fifo.vhd
    ├── edge_detector_trigger.vhd
    └── delay.vhd
```

Include the complete contents of each authorized IP package, not just its component.xml. The expected IP versions are UART 1.1, SPI master 1.0, and dual I²S 1.0. Install the Basys 3 v1.1 board definition separately.

An original BD, XCI configurations and wrapper can be retained as local reference files under `external/reference/`. They are not required as separate inputs to the recreation script: it creates a fresh wrapper from the adapted, authorized Tcl export. The script verifies seven expected pin references before adapting the local copy. No external file is overwritten by the compatibility pass.

The standalone GHDL test runner does not require these materials. The reverb integration and its bypass test need the separately supplied delay primitive, normally run in Vivado.
