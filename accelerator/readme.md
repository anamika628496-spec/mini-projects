# Systolic Array Matrix Multiplication Accelerator

## What I built

This project consists of an output-stationary, parametrized systolic array which performs matrix multiplication `C = A x B`, with input being signed INT8 and output being signed INT32. The simulations involved comparison of parameter `N`, which indicates the number of processing elements (PEs) in each row or column, for metrics like how many cycles it takes to compute as compared to sequential processing, utilization factor, and how much time is spent in loading inputs and outputs vs actual compute, and therefore identifying the actual bottleneck.

I built this project to understand how data moves inside a systolic array and why only counting the multiplication cycles is not enough. For the 4x4 case, loading and output together took more cycles than the actual computation.

## How it works

The first component is the controller. It stores the input rows, applies skewing while feeding the systolic array, and makes sure input data is stored only when it is valid and output data is sent only when the receiving device is ready. Row `i` of A is delayed by `i` cycles and column `j` of B is delayed by `j` cycles, so that the correct A and B values reach the same PE in the same cycle.

Each PE takes one input from the left and one input from the top. It multiplies them and adds the product to the value already stored in its accumulator. The left input is then passed to the PE on the right, and the top input is passed to the PE below.

For an `N x N` array, the compute phase takes `3N - 2` cycles. If the first compute cycle is counted as cycle 0, the last product is completed in cycle `3N - 3`. The extra cycles are because values need time to travel across the rows and down the columns, and because each PE has to process `N` products one after another.

What I found interesting is that the time taken to load the input and send the output is comparable to the compute time, which makes data movement a bottleneck in this design. The tradeoff between hardware size and processing time, and techniques like tiling for bigger matrices, are next on my list to explore.

## Verification

I simulated the design using Icarus Verilog and checked the waveform in GTKWave.

| Test | Result |
| --- | --- |
| Processing element tests | 8/8 passed |
| 2x2 array test | Passed, `C = [19 22; 43 50]` |
| Top-level test with identity matrix and output backpressure | Passed, total = 24, compute = 10, stall = 2 cycles |
| Regression test, `N = 2` | 104/104 passed |
| Regression test, `N = 4` | 104/104 passed |
| Regression test, `N = 8` | 104/104 passed |

In each regression run, there were 4 directed tests and 100 random matrices. The directed tests included zero matrix, identity matrix and extreme signed values like -128 and 127. Random gaps were added in the input, and random backpressure was added at the output, so the design was also checked when data does not come continuously. Every output element was compared with the expected matrix multiplication result, and the compute cycles were checked against `3N - 2` in every test.

## Performance comparison

The table below does not include stall cycles. In sequential processing, I have assumed one multiply-accumulate operation per cycle, so an `N x N` matrix multiplication needs `N^3` compute cycles.

| N | PEs | Load cycles | Compute cycles | Output cycles | Total cycles | Peak MACs/cycle | Sequential compute cycles | Compute speedup | PE utilization |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 2 | 4 | 4 | 4 | 2 | 10 | 4 | 8 | 2.0x | 50.0% |
| 4 | 16 | 8 | 10 | 4 | 22 | 16 | 64 | 6.4x | 40.0% |
| 8 | 64 | 16 | 22 | 8 | 46 | 64 | 512 | 23.3x | 36.4% |

PE utilization is not 100% because of skewing. In the beginning, some PEs are still waiting for their first values, and towards the end, some PEs have already finished their work. So all PEs are not doing useful multiplication in every compute cycle.

The main observation for me was that for `N = 4`, compute takes 10 cycles, but loading and output together take 12 cycles out of the total 22 cycles. So in this design, moving the data is taking more time than the actual multiplication. This is the main bottleneck of the present design.

## Waveform

![Top-level GTKWave waveform](results/accelerator wave.png)

This waveform is from the top-level test. It shows the controller going from LOAD to COMPUTE to OUTPUT and then DONE. It also shows input handshaking during loading and output backpressure during output. In this test, compute cycles reached 10 and stall cycles reached 2.

## Limitations and future work

At present, A and B are loaded one after the other through the same input stream, so loading itself takes `2N` cycles. This can be improved by loading A and B in parallel, using a wider interface.

The array presently computes one `N x N` tile at a time. For bigger matrices, tiling control will be needed.

There is no activation or requantisation stage in this design. Adding ReLU and converting the INT32 output back to INT8 with saturation will make it closer to a neural network layer.

