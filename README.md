# EE 354L Gold Miner

A Verilog game for the Digilent Nexys A7-100T. Press Down to start, then press it again to launch the swinging hook. Bring back gold and rocks to score points before the 45-second timer expires. Collect all 11 objects for 535 points and a finish time. Up resets the game.

## How the rope is drawn

In `gold_miner_core.v`, `hook_grid` converts one of seven directions and the current step into a hook-tip position. In `gold_renderer.v`, each grid cell maps to 16 pixels on the 640 × 480 VGA screen. For each screen pixel, the renderer checks how close it is to the line segment from the pivot at (320, 80) to the tip. It colors that segment white and draws a small claw at the end.

## Running the project

In Vivado, add the design Verilog files as Design Sources, select `gold_miner_top` as the top module, and add `gold_miner_board.xdc` as the constraints file. Generate the bitstream and program the board. For behavioral simulation, add `tb_gold_miner.v` as a Simulation Source and run `tb_gold_miner_top`.

The game controller advances the outgoing or empty hook every 50 ms, a hook carrying gold every 100 ms, and a hook carrying rock every 400 ms.
