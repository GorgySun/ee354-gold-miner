module game_controller #(parameter POPUP_CYCLES = 37_500_000) (
    input wire clk, reset, press, move_tick, time_up, hit, hit_rock,
    input wire [3:0] hit_id,
    input wire [4:0] max_step,
    output reg [3:0] state,
    output reg [2:0] direction,
    output reg [4:0] step,
    output reg [10:0] object_available,
    output reg [3:0] carried_id,
    output wire title, finished, cleared, popup, playing, start_round, carrying, update_score
);
    localparam [3:0] TITLE = 0, PENDING_LAUNCH = 1, LAUNCHED = 2,
                     RETRACT_GOLD = 3, RETRACT_ROCK = 4, RETRACT_EMPTY = 5,
                     SCORE_POPUP = 6, FINAL_SCORE = 7, MINE_CLEARED = 8;
    reg swinging_right;
    reg [1:0] retract_phase;
    reg [1:0] aim_phase;
    reg [25:0] pause_count;

    assign title = state == TITLE;
    assign cleared = state == MINE_CLEARED;
    assign finished = cleared || state == FINAL_SCORE;
    assign playing = !title && !finished;
    assign start_round = press && (title || finished);
    assign carrying = state == RETRACT_GOLD || state == RETRACT_ROCK;
    assign popup = state == SCORE_POPUP;
    // Step every tick when empty, every second tick with gold, or every fourth with rock.
    wire retract_tick = move_tick && (state == RETRACT_EMPTY ||
                                      (state == RETRACT_GOLD && retract_phase[0]) ||
                                      (state == RETRACT_ROCK && retract_phase == 2'd3));
    // Award once, on the same edge that brings a loaded hook home.
    assign update_score = carrying && retract_tick && step <= 1 && !time_up;

    always @(posedge clk) begin
        if (reset || start_round) begin
            state            <= reset ? TITLE : PENDING_LAUNCH;
            direction        <= 3'd3;
            swinging_right   <= 1'b1;
            step             <= 0;
            object_available <= 11'h7ff;
            carried_id       <= 0;
            retract_phase <= 0;
            aim_phase <= 0;
            pause_count <= 0;
        end else if (playing && time_up) begin
            state <= FINAL_SCORE;
        end else begin
            case (state)
                TITLE, FINAL_SCORE, MINE_CLEARED: begin
                    // Wait for start_round.
                end
                PENDING_LAUNCH: begin
                    if (move_tick) aim_phase <= aim_phase + 1'b1;
                    if (press)
                        state <= LAUNCHED;
                    else if (move_tick && aim_phase == 3) begin
                        if (direction == 6) begin
                            direction <= 5;
                            swinging_right <= 0;
                        end else if (direction == 0) begin
                            direction <= 1;
                            swinging_right <= 1;
                        end else if (swinging_right)
                            direction <= direction + 1'b1;
                        else
                            direction <= direction - 1'b1;
                    end
                end
                LAUNCHED: begin
                    if (hit) begin
                        carried_id <= hit_id;
                        object_available[hit_id] <= 0;
                        retract_phase <= 0;
                        state <= hit_rock ? RETRACT_ROCK : RETRACT_GOLD;
                    end else if (step == max_step)
                        state <= RETRACT_EMPTY;
                    else if (move_tick)
                        step <= step + 1'b1;
                end
                RETRACT_GOLD, RETRACT_ROCK, RETRACT_EMPTY: begin
                    if (move_tick && carrying) retract_phase <= retract_phase + 1'b1;
                    if (retract_tick) begin
                        if (step <= 1) begin
                            step <= 0;
                            state <= carrying ? SCORE_POPUP : PENDING_LAUNCH;
                            aim_phase <= 0;
                        end else
                            step <= step - 1'b1;
                    end
                end
                SCORE_POPUP: begin
                    if (pause_count == POPUP_CYCLES-1) begin
                        pause_count <= 0;
                        state <= object_available == 0 ? MINE_CLEARED : PENDING_LAUNCH;
                    end else pause_count <= pause_count + 1'b1;
                end
                default:  state <= TITLE;
            endcase
        end
    end
endmodule
