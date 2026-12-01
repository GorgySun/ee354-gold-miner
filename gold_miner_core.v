


module score_counter 
(
    input wire clk,
    input wire reset,
    input wire update_score,
    input wire [7:0] object_value,

    output reg [15:0] score
);

    always @(posedge clk) 
    begin
        if (reset)
            score <= 16'd0;
        else if (update_score)
            score <= score + object_value;
    end

endmodule


module countdown_timer 
(
    input wire clk,
    input wire reset,
    input wire running,
    input wire second_tick,

    output reg [5:0] seconds_left,
    output wire time_up
);

    always @(posedge clk) 
    begin
        if (reset)
            seconds_left <= 6'd45;
        else if (running && second_tick && seconds_left != 0)
            seconds_left <= seconds_left - 6'd1;
    end

    assign time_up = (seconds_left == 0);

endmodule




module hook_grid 
(
    input  wire [2:0] direction,
    input  wire [4:0] step,

    output reg signed [5:0] hook_col,
    output reg signed [5:0] hook_row,
    output reg        [4:0] max_step
);

    localparam [2:0] FAR_LEFT     = 3'd0;
    localparam [2:0] LEFT         = 3'd1;
    localparam [2:0] SLIGHT_LEFT  = 3'd2;
    localparam [2:0] DOWN         = 3'd3;
    localparam [2:0] SLIGHT_RIGHT = 3'd4;
    localparam [2:0] RIGHT        = 3'd5;
    localparam [2:0] FAR_RIGHT    = 3'd6;

    // Distances in grid cells. half_dist advances every other step.
    wire signed [5:0] dist_cells;
    wire signed [5:0] half_dist;

    assign dist_cells = $signed({1'b0, step}) + 6'sd2; // Keep the aiming rope visible at home.
    assign half_dist  = dist_cells >>> 1;

    always @(*) begin
        case (direction)
            FAR_LEFT: begin
                hook_col = -dist_cells;
                hook_row =  half_dist;
                max_step = 5'd17;
            end

            LEFT: begin
                hook_col = -dist_cells;
                hook_row =  dist_cells;
                max_step = 5'd17;
            end

            SLIGHT_LEFT: begin
                hook_col = -half_dist;
                hook_row =  dist_cells;
                max_step = 5'd22;
            end

            DOWN: begin
                hook_col = 6'sd0;
                hook_row = dist_cells;
                max_step = 5'd22;
            end

            SLIGHT_RIGHT: begin
                hook_col = half_dist;
                hook_row = dist_cells;
                max_step = 5'd22;
            end

            RIGHT: begin
                hook_col = dist_cells;
                hook_row = dist_cells;
                max_step = 5'd17;
            end

            FAR_RIGHT: begin
                hook_col = dist_cells;
                hook_row = half_dist;
                max_step = 5'd17;
            end

            default: begin
                hook_col = 6'sd0;
                hook_row = 6'sd0;
                max_step = 5'd0;
            end
        endcase
    end

endmodule



module level_data (
    input wire [3:0] object_id,
    output reg valid, is_rock,
    output reg signed [5:0] min_col, max_col, min_row, max_row,
    output reg [7:0] object_value
);
    // Inclusive grid-cell bounds. Each block intersects one of the seven rays.
    always @(*) begin
        valid = 1;
        case (object_id)
            4'd0: begin
                min_col = -8; max_col = -7; min_row = 3; max_row = 4;
                is_rock = 0; object_value = 30;
            end
            4'd1: begin
                min_col = -18; max_col = -16; min_row = 8; max_row = 10;
                is_rock = 1; object_value = 20;
            end
            4'd2: begin
                min_col = -13; max_col = -11; min_row = 11; max_row = 13;
                is_rock = 0; object_value = 60;
            end
            4'd3: begin
                min_col = -5; max_col = -4; min_row = 8; max_row = 9;
                is_rock = 1; object_value = 15;
            end
            4'd4: begin
                min_col = -10; max_col = -7; min_row = 17; max_row = 20;
                is_rock = 0; object_value = 100;
            end
            4'd5: begin
                min_col = 0; max_col = 0; min_row = 5; max_row = 5;
                is_rock = 0; object_value = 25;
            end
            4'd6: begin
                min_col = -1; max_col = 1; min_row = 16; max_row = 18;
                is_rock = 0; object_value = 70;
            end
            4'd7: begin
                min_col = 5; max_col = 6; min_row = 11; max_row = 13;
                is_rock = 0; object_value = 45;
            end
            4'd8: begin
                min_col = 7; max_col = 8; min_row = 7; max_row = 8;
                is_rock = 1; object_value = 15;
            end
            4'd9: begin
                min_col = 14; max_col = 16; min_row = 15; max_row = 17;
                is_rock = 0; object_value = 80;
            end
            4'd10: begin
                min_col = 15; max_col = 17; min_row = 7; max_row = 9;
                is_rock = 0; object_value = 75;
            end
            default: begin
                valid = 0; is_rock = 0; object_value = 0;
                min_col = 0; max_col = 0; min_row = 0; max_row = 0;
            end
        endcase
    end
endmodule

module collision_detector (
    input  wire signed [5:0] hook_col,
    input  wire signed [5:0] hook_row,
    input  wire        [10:0] object_available,

    output reg               hit,
    output reg         [3:0] hit_id
);

    wire [10:0] object_hit;

    // Check the hook tip against each object's rectangle.
    genvar i;
    generate
        for (i = 0; i < 11; i = i + 1) 
        begin
            localparam [3:0] OBJECT_ID = i;

            wire valid;
            wire signed [5:0] min_col, max_col;
            wire signed [5:0] min_row, max_row;

            level_data object_data (
                .object_id    (OBJECT_ID),
                .valid        (valid),
                .min_col      (min_col),
                .max_col      (max_col),
                .min_row      (min_row),
                .max_row      (max_row),
                .object_value ()
            );

            assign object_hit[i] = valid && object_available[i] &&
                                   (hook_col >= min_col) &&
                                   (hook_col <= max_col) &&
                                   (hook_row >= min_row) &&
                                   (hook_row <= max_row);
        end
    endgenerate

    // If objects overlap, pick the lowest matching ID.
    integer id;
    always @(*) begin
        hit    = 1'b0;
        hit_id = 4'd0;

        for (id = 0; id < 11; id = id + 1) begin
            if (object_hit[id] && !hit) begin
                hit    = 1'b1;
                hit_id = id[3:0];
            end
        end
    end

endmodule