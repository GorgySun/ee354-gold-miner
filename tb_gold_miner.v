`timescale 1ns / 1ps
module tb_gold_miner_top;
    reg clk = 0, up = 1, down = 0;
    wire hs, vs;
    wire [3:0] red, green, blue;
    always #5 clk = ~clk;

    gold_miner_top #(.MOVE_CYCLES(32), .SECOND_CYCLES(640), .POPUP_CYCLES(12), .DEBOUNCE_CYCLES(2)) dut (
        .clk(clk), .BtnU(up), .BtnD(down), .hSync(hs), .vSync(vs),
        .vgaR(red), .vgaG(green), .vgaB(blue)
    );

    task press_down;
        begin
            down = 1;
            repeat (8) @(negedge clk);
            down = 0;
            repeat (8) @(negedge clk);
        end
    endtask

    // Sample a pixel through the actual VGA output mux.
    task check_letter;
        input [9:0] x, y;
        input [7:0] expected;
        begin
            force dut.pixel_x = x;
            force dut.pixel_y = y;
            #1;
            if ((expected == " " && dut.text_on !== 0) ||
                (expected != " " && dut.labels.character !== expected))
                $fatal(1,"Text at (%d,%d) should be %c",x,y,expected);
            if (dut.text_on && {red,green,blue} !== 12'hfff) $fatal(1,"Text overlay");
            release dut.pixel_x;
            release dut.pixel_y;
        end
    endtask

    task check_portrait;
        begin
            force dut.pixel_x = 160;
            force dut.pixel_y = 220;
            #1;
            if (dut.portrait_on !== 1 || {red,green,blue} !== dut.portrait_color)
                $fatal(1,"Final portrait");
            release dut.pixel_x;
            release dut.pixel_y;
        end
    endtask

    // Simulated button timing is shorter; the ratio of travel to round time
    // matches the board (20 movement ticks per game second).
    task collect;
        input [2:0] aim;
        input [3:0] expected_id;
        input integer expected_value;
        input rock;
        integer before_score, seconds_phase, pause_edges, move_edges;
        reg [4:0] previous_step;
        begin
            wait (dut.state == dut.controller.PENDING_LAUNCH && dut.direction == aim);
            @(negedge clk);
            before_score = dut.score;
            press_down();
            wait (dut.carrying);
            @(negedge clk);
            if (dut.carried_id !== expected_id || dut.score !== before_score ||
                (dut.state == dut.controller.RETRACT_ROCK) !== rock)
                $fatal(1,"Wrong pickup for id %d", expected_id);
            move_edges = 0;
            while (dut.carrying) begin
                previous_step = dut.step;
                if (dut.move_tick) move_edges = move_edges + 1;
                @(negedge clk);
                if (previous_step != dut.step) begin
                    if (move_edges != (rock ? 8 : 2)) $fatal(1,"Loaded retract speed");
                    move_edges = 0;
                end
            end
            if (dut.popup !== 1 || dut.score !== before_score + expected_value ||
                dut.step !== 0 || dut.object_available[expected_id] !== 0)
                $fatal(1,"Wrong delivery");
            check_letter(340,48,"+");
            seconds_phase = dut.second_count;
            pause_edges = 0;
            while (dut.popup) begin
                if (dut.second_count !== seconds_phase || dut.step !== 0 ||
                    dut.score !== before_score + expected_value) $fatal(1,"Popup freeze");
                pause_edges = pause_edges + 1;
                @(negedge clk);
            end
            if (pause_edges != 12) $fatal(1,"Popup duration");
        end
    endtask

    integer saved_time;
    initial begin
        repeat (5) @(negedge clk);
        up = 0;
        repeat (5) @(negedge clk);
        if (!dut.title || dut.seconds_left !== 45) $fatal(1,"Reset");
        press_down();
        collect(3,5,25,0);
        collect(3,6,70,0);
        press_down();
        wait (dut.state == dut.controller.RETRACT_EMPTY);
        wait (dut.state == dut.controller.PENDING_LAUNCH);
        if (dut.score != 95) $fatal(1,"Empty return scored");
        wait (dut.finished);
        if (dut.cleared || dut.score !== 95 || dut.seconds_left !== 0)
            $fatal(1,"Timeout ending");
        check_letter(304,156," ");
        check_letter(304,208,"S");
        check_letter(304,254," ");
        check_portrait();

        press_down();
        if (dut.object_available !== 11'h7ff || dut.score !== 0 || dut.seconds_left !== 45)
            $fatal(1,"Restart");
        collect(3,5,25,0);
        collect(3,6,70,0);
        collect(4,7,45,0);
        collect(5,8,15,1);
        collect(5,9,80,0);
        collect(6,10,75,0);
        collect(2,3,15,1);
        collect(2,4,100,0);
        collect(1,2,60,0);
        collect(0,0,30,0);
        collect(0,1,20,1);
        if (!dut.cleared || dut.score !== 535 || dut.seconds_left == 0 ||
            dut.object_available !== 0) $fatal(1,"Cleared ending");
        check_letter(304,156,"C");
        check_letter(304,254,"T");
        check_portrait();
        saved_time = dut.seconds_left;
        repeat (700) @(negedge clk);
        if (dut.seconds_left !== saved_time || dut.score !== 535) $fatal(1,"Final hold");
        press_down();
        if (dut.score !== 0 || dut.seconds_left !== 45) $fatal(1,"Cleared restart");
        up = 1;
        repeat (5) @(negedge clk);
        if (!dut.title) $fatal(1,"Up reset");
        $display("PASS: 11 objects, 535 points, gold/rock speeds, delivery freeze, timeout and clear endings");
        $finish;
    end
    initial begin
        #1000000;
        $fatal(1,"Timed out waiting for game state");
    end
endmodule
