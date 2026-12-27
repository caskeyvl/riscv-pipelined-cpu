# RISC-V 5 stage pipelined CPU
--- 
## Project Overview

This was built in stages over the course of a semester for CU Boulder's Computer Organization course. The course provided top-level wiring, the register file, instruction memory, testbench, test programs, and starter templates for each stage. I wrote the logic inside the five pipeline stages (decoding, the ALU, data forwarding, branches, and pipeline flushing).

Note that per the requirements (and due to a lack of data memory) load and store instructions are not fully implemented and just get decoded. However, arithmetic, logic, branching, and jump instructions are all fully implemented.

## Running it

You'll need [Icarus Verilog](https://github.com/steveicarus/iverilog). From the main folder: 

```
iverilog -g2012 -f file_list.txt -o cpu.out
cp tests/phase6-test3a.mem init.mem
vvp cpu.out
```

