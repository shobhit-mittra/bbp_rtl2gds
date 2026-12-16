# 06 : timing closure

## At 20 ns, the first problem was fanout

Pre PnR STA (ideal clock) at 20 ns: tt -0.89 ns, ss -15.91 ns. Mid PnR the worst path was -17.7 ns. Only 2.72 ns of that was pre CTS clock skew. 19.1 ns was the clock to Q of a single flop, `Huffman_Tree_constr.state[7]`, driving 1,169 loads with a 26.4 ns slew. `Huffman_Tree_constr` declares `reg [2:0] state`, Yosys one hot encoded it, and each state branch writes all 32 entries of six arrays in one `for` loop, so one state bit enables ~2,600 register bits. That is wide fanout, a buffer tree fixes it, once the SDC asks for one ([05](05_constraints.md)).

## Then the real limit was depth

With fanout fixed, the worst ss path was one register bank in `Huffman_Sort` (`character_pool`): ~60-72 stages of alternating `a22oi` / `o22ai`, a ripple comparator chain. Cell delay ~25.8 ns, net delay ~0.15 ns. No wire to buffer, nothing for the resizer to do. Worst ss path in the final run:

![worst ss path, start](logs/06_worst_path_ss_head.png)

![worst ss path, end](logs/06_worst_path_ss_tail.png)

## Runs

| Run | Clock | Change | Worst setup @ max_ss |
|---|---|---|---|
| 1 | 20 ns | first full run | -6.45 ns |
| 2 | 28 ns | relaxed the clock | tt slack unchanged, tt data path 18.5 -> 26.5 ns |
| 3 | 28 ns | synthesis and resizer aimed at ss | -6.09 ns |
| 4 | 28 ns | setup slack margin 6.0 | -1.21 ns |
| 5 (v1.0) | 30 ns | same as 4 | +0.48 ns |
| v1.1 | 30 ns | met3/met4 PDN rule removed ([04](04_pdn.md)) | **+0.45 ns** |

Run 2: the flow closes to the constraint, it doesn't maximise speed. Given 8 more ns it mapped smaller cells and gave the slack back as area. Run 3 to 4: the resizer stopped at ~+0.05 ns of estimated slack, and signoff extraction then took 6.1 ns. With a 6 ns margin it pushed drive strength up and the gap shrank to 1.35 ns.

![sta summary, v1.1](logs/06_sta_summary.png)

The cost of closing this way is ~11.6k repair buffers on 34k logic cells:

![repair_design, v1.1](logs/06_repair_buffers.png)

<!--
WRITE:
- pre CTS artifact vs real: how you split 17.7 ns into 2.72 + 19.1, and the 4 months you believed it was all artifact
- fanout vs depth: how you tell them apart in a path report (delay per stage, net vs cell delay)
- why 20 ns is out of reach without RTL: 72 stages in ~13.5 ns = 0.188 ns/stage, best ever seen 0.382 at ss
- run 2 in your words: why the tool "spends" slack
- the ECO options you looked at and why none applied (single Vt, useful skew would need ~9 ns)
- the v1.1 worst path screenshot: is it still the sorter chain? count the stages
- next: pipelining the sorter compare chain, and what it would cost (latency, flops)
-->
