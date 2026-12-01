// Fixed 3x5 glyphs scaled to 12x20 pixels. Each line has 16 character slots.
module game_text (
    input wire clk, reset, title, finished, cleared, popup,
    input wire [7:0] object_value,
    input wire [9:0] pixel_x, pixel_y,
    input wire [15:0] score,
    input wire [5:0] seconds_left,
    output wire text_on
);
    // Convert a snapshot of the score to decimal over 16 clocks.
    reg [15:0] binary_shift;
    reg [19:0] work_digits, score_digits;
    reg [4:0] bits_left;
    reg [19:0] adjusted;
    integer i;
    always @(*) begin
        adjusted = work_digits;
        for (i = 0; i < 5; i = i + 1)
            if (work_digits[4*i +: 4] >= 5)
                adjusted[4*i +: 4] = work_digits[4*i +: 4] + 4'd3;
    end
    wire [19:0] next_digits = {adjusted[18:0], binary_shift[15]};
    always @(posedge clk) begin
        if (reset) begin
            score_digits <= 0;
            bits_left <= 0;
            binary_shift <= 0;
            work_digits <= 0;
        end else if (bits_left == 0) begin
            binary_shift <= score;
            work_digits <= 0;
            bits_left <= 16;
        end else begin
            binary_shift <= binary_shift << 1;
            work_digits <= next_digits;
            bits_left <= bits_left - 1'b1;
            if (bits_left == 1)
                score_digits <= next_digits;
        end
    end

    function [7:0] digit;
        input [3:0] value;
        begin digit = "0" + value; end
    endfunction
    wire [39:0] score_chars = {digit(score_digits[19:16]), digit(score_digits[15:12]),
        digit(score_digits[11:8]), digit(score_digits[7:4]), digit(score_digits[3:0])};
    wire [15:0] time_chars = {digit(seconds_left / 10), digit(seconds_left % 10)};

    wire [5:0] elapsed_seconds = 6'd45 - seconds_left;
    wire [15:0] finish_chars = {digit(elapsed_seconds / 10), digit(elapsed_seconds % 10)};
    wire [23:0] point_chars = object_value >= 100 ? {digit(object_value / 100),
        digit((object_value / 10) % 10), digit(object_value % 10)} :
        {digit(object_value / 10), digit(object_value % 10), " "};

    reg [127:0] line_text;
    reg [9:0] left, top;
    always @(*) begin
        left = 200;
        top = 202;
        line_text = "                ";
        if (finished) begin
            left = 304;
            if (cleared && pixel_y < 194) begin
                top = 156;
                line_text = "CONGRATULATIONS ";
            end else if (pixel_y < 242) begin
                top = 208;
                line_text = {"SCORE ", score_chars, "     "};
            end else if (cleared) begin
                top = 254;
                line_text = {"TIME ", finish_chars, " S       "};
            end
        end else if (title) begin
            if (pixel_y < 235) line_text = "GOLD MINER      ";
            else begin
                top = 244;
                line_text = "PRESS DOWN      ";
            end
        end else if (popup && pixel_y >= 48 && pixel_y < 68) begin
            left = 340;
            top = 48;
            line_text = {"+", point_chars, "            "};
        end else begin
            top = 6;
            if (pixel_x < 320) begin
                left = 16;
                line_text = {"SCORE ", score_chars, "     "};
            end else begin
                left = 480;
                line_text = {"TIME ", time_chars, "         "};
            end
        end
    end
    wire [9:0] x = pixel_x - left;
    wire [9:0] y = pixel_y - top;
    wire [7:0] character = line_text[127 - 8*x[7:4] -: 8];
    reg [14:0] glyph;
    always @(*) begin
        case (character)
            "+": glyph = 15'b000_010_111_010_000;
            "U": glyph = 15'b101_101_101_101_111;
            "0": glyph = 15'b111_101_101_101_111;
            "1": glyph = 15'b010_110_010_010_111;
            "2": glyph = 15'b111_001_111_100_111;
            "3": glyph = 15'b111_001_111_001_111;
            "4": glyph = 15'b101_101_111_001_001;
            "5": glyph = 15'b111_100_111_001_111;
            "6": glyph = 15'b111_100_111_101_111;
            "7": glyph = 15'b111_001_010_010_010;
            "8": glyph = 15'b111_101_111_101_111;
            "9": glyph = 15'b111_101_111_001_111;
            "A": glyph = 15'b010_101_111_101_101;
            "C": glyph = 15'b111_100_100_100_111;
            "D": glyph = 15'b110_101_101_101_110;
            "E": glyph = 15'b111_100_110_100_111;
            "F": glyph = 15'b111_100_110_100_100;
            "G": glyph = 15'b111_100_101_101_111;
            "I": glyph = 15'b111_010_010_010_111;
            "L": glyph = 15'b100_100_100_100_111;
            "M": glyph = 15'b101_111_111_101_101;
            "N": glyph = 15'b101_111_111_111_101;
            "O": glyph = 15'b111_101_101_101_111;
            "P": glyph = 15'b110_101_110_100_100;
            "R": glyph = 15'b110_101_110_101_101;
            "S": glyph = 15'b111_100_111_001_111;
            "T": glyph = 15'b111_010_010_010_010;
            "W": glyph = 15'b101_101_111_111_101;
            default: glyph = 0;
        endcase
    end
    assign text_on = x < 256 && y < 20 && x[3:2] < 3 &&
                     glyph[14 - 3*y[4:2] - x[3:2]];
endmodule
