`timescale 1ns / 1ps


module gold_renderer (
    input wire [9:0] pixel_x, pixel_y,
    input wire video_on,
    input wire signed [5:0] hook_col, hook_row,
    input wire [10:0] object_available,
    input wire carrying,
    input wire [3:0] carried_id,
    output reg [3:0] red, green, blue
);

    localparam integer PIVOT_X = 320;
    localparam integer PIVOT_Y = 80;
    localparam integer CELL = 16;


    wire miner_on;
    wire [11:0] miner_color;
    miner_art miner (.x(pixel_x), .y(pixel_y), .large_view(1'b0),
        .visible(miner_on), .color(miner_color));

    integer px, py, hx, hy, col_i, row_i;
    integer rope_line_error;
    integer rope_dx, rope_dy;
    integer abs_rope_dx, abs_rope_dy;
    integer rope_tolerance;

    reg rope_on, hook_on;

    wire [10:0] object_on;
    wire [10:0] rock_pixel;
    wire carried_valid, carried_rock;
    wire signed [5:0] carried_min_col, carried_max_col;
    wire signed [5:0] carried_min_row, carried_max_row;

    integer carried_width, carried_height;
    reg carried_on;

    level_data carried_data (
        .object_id(carried_id), .is_rock(carried_rock), .valid(carried_valid),
        .min_col(carried_min_col), .max_col(carried_max_col),
        .min_row(carried_min_row), .max_row(carried_max_row),
        .object_value()
    );

    genvar i;
    generate
        for (i=0; i<11; i=i+1) begin : objects
            localparam [3:0] ID = i;
            wire valid, is_rock;
            wire signed [5:0] min_col, max_col, min_row, max_row;
            integer left_x, right_x, top_y, bottom_y;

            level_data data (
                .object_id(ID), .is_rock(is_rock), .valid(valid),
                .min_col(min_col), .max_col(max_col),
                .min_row(min_row), .max_row(max_row), .object_value()
            );

            always @(*) begin
                left_x = $signed(min_col);
                right_x = $signed(max_col);
                top_y = $signed(min_row);
                bottom_y = $signed(max_row);

                // A grid rectangle includes both its minimum and maximum cells.
                left_x = PIVOT_X + left_x * CELL;
                right_x = PIVOT_X + (right_x + 1) * CELL;
                top_y = PIVOT_Y + top_y * CELL;
                bottom_y = PIVOT_Y + (bottom_y + 1) * CELL;
            end

            assign object_on[i] = valid && object_available[i] &&
                (px >= left_x) && (px < right_x) &&
                (py >= top_y) && (py < bottom_y);

            assign rock_pixel[i] = object_on[i] && is_rock;
        end
    endgenerate

    always @(*) begin
        px = {1'b0, pixel_x};
        py = {1'b0, pixel_y};
        col_i = $signed(hook_col);
        row_i = $signed(hook_row);
        hx = PIVOT_X + col_i * CELL;
        hy = PIVOT_Y + row_i * CELL;

        // Distance-to-line test, bounded to the pivot-to-hook segment.
        // Scale the line tolerance with the dominant axis to keep the rope thin.
        rope_dx = hx - PIVOT_X;
        rope_dy = hy - PIVOT_Y;

        abs_rope_dx = (rope_dx < 0) ? -rope_dx : rope_dx;
        abs_rope_dy = (rope_dy < 0) ? -rope_dy : rope_dy;

        rope_tolerance = (abs_rope_dx > abs_rope_dy)
                        ? abs_rope_dx : abs_rope_dy;

        rope_line_error = (px - PIVOT_X) * rope_dy
                        - (py - PIVOT_Y) * rope_dx;

        rope_on = ((rope_dx != 0) || (rope_dy != 0)) &&
                (rope_line_error >= -rope_tolerance) &&
                (rope_line_error <=  rope_tolerance) &&
                (((px >= PIVOT_X) && (px <= hx)) ||
                ((px >= hx) && (px <= PIVOT_X))) &&
                (py >= PIVOT_Y) && (py <= hy);

        // Small U-shaped claw; collision logic uses its center (hx,hy).
        hook_on = (px >= hx-5) && (px <= hx+5) &&
                  (py >= hy-5) && (py <= hy+5) &&
                  ((px <= hx-3) || (px >= hx+3) || (py >= hy+3));

        carried_width = $signed(carried_max_col) - $signed(carried_min_col);
        carried_height = $signed(carried_max_row) - $signed(carried_min_row);

        carried_width = (carried_width + 1) * CELL;
        carried_height = (carried_height + 1) * CELL;

        carried_on = carrying && carried_valid &&
            (px >= hx-carried_width/2) && (px < hx+(carried_width+1)/2) &&
            (py >= hy+6) && (py < hy+6+carried_height);

        red=4'h0; green=4'h0; blue=4'h0;
        if (video_on) begin
            if (py < 100) begin
                red=4'h8; green=4'hC; blue=4'hF;
            end

            else begin
                red=4'h6; green=4'h3; blue=4'h1;
            end

            if (miner_on) {red,green,blue} = miner_color;
            if (px >= 311 && px <= PIVOT_X && py >= 77 && py <= PIVOT_Y)
                {red,green,blue} = 12'hdb9;

            if (object_on != 0) begin
                if (rock_pixel != 0) begin
                    red=4'h8; green=4'h8; blue=4'h8;
                end

                else begin
                    red=4'hF; green=4'hD; blue=4'h0;
                end
            end

            if (carried_on) begin
                if (carried_rock) begin
                    red=4'h8; green=4'h8; blue=4'h8;
                end

                else begin
                    red=4'hF; green=4'hD; blue=4'h0;
                end
            end

            if (rope_on || hook_on) begin
                red=4'hF; green=4'hF; blue=4'hF;
            end
        end
    end
endmodule


// Indexed sprite ROMs sampled from the playable preview (4 bits per pixel).
// The mine uses a 40x64 sprite; the final screen scales a 40x48 portrait by 4.
module miner_art(input wire [9:0] x,y, input wire large_view,
                 output wire visible, output reg [11:0] color);
    wire [9:0] dx = x - (large_view ? 10'd80 : 10'd274);
    wire [9:0] dy = y - (large_view ? 10'd144 : 10'd36);
    wire [5:0] col = large_view ? dx[7:2] : dx[5:0];
    wire [5:0] row = large_view ? dy[7:2] : dy[5:0];
    reg [159:0] pixels;
    always @(*) begin
        case ({large_view, row})
            7'd0: pixels = 160'h0000000000666666655666666660000000000000;
            7'd1: pixels = 160'h0000000000edddd66666dddddde0000000000000;
            7'd2: pixels = 160'h0000000000eddddd666ddddddde0000000000000;
            7'd3: pixels = 160'h0000000566d65555555555555556660000000000;
            7'd4: pixels = 160'h0000000d666433333334333332266d0000000000;
            7'd5: pixels = 160'h0000000ddd6223333333332222266e0000000000;
            7'd6: pixels = 160'h0006aa6655422233333333222334446660000000;
            7'd7: pixels = 160'h000aeed65433333333333333233342ddd0000000;
            7'd8: pixels = 160'h000deee65333333333332233333332ddd0000000;
            7'd9: pixels = 160'h000deddd6223333333333333333222ddd5000000;
            7'd10: pixels = 160'h000addddd223333333322333332222ddd5000000;
            7'd11: pixels = 160'h0006dddd623333333333222222222256d5000000;
            7'd12: pixels = 160'h0006ddddd33433333333322222222346e5000000;
            7'd13: pixels = 160'h000dddddd3666656666444266666666de5000000;
            7'd14: pixels = 160'h000deeeed6d66dddddd5556666ddddeee5000000;
            7'd15: pixels = 160'h14445eee62211ffff11eee611efff11444442000;
            7'd16: pixels = 160'h1444445444211ffff12444411efff11344422000;
            7'd17: pixels = 160'h1444444444211fffe12244411efff11222222000;
            7'd18: pixels = 160'h1444444334111ffee12234411efff11222222000;
            7'd19: pixels = 160'h1444433233444322242234444333242222442000;
            7'd20: pixels = 160'h1332233233344443222333444444444444222000;
            7'd21: pixels = 160'h1222223333344443223333444444444442222000;
            7'd22: pixels = 160'h1222222333344444223333344444444422221000;
            7'd23: pixels = 160'h0000001433432255434444444565444400000000;
            7'd24: pixels = 160'h0000001443322255544443444554444400000000;
            7'd25: pixels = 160'h0000001433322224665555545554444400000000;
            7'd26: pixels = 160'h0000000122222344455555554423342200000000;
            7'd27: pixels = 160'h0000000122222344444444433332222200000000;
            7'd28: pixels = 160'h0000000122224444443343444442222100000000;
            7'd29: pixels = 160'h0000000000144444333223344444400000000000;
            7'd30: pixels = 160'h0000000000144422222222222225500000000000;
            7'd31: pixels = 160'h0000005dccccc11111222411111ececce0000000;
            7'd32: pixels = 160'h0000000978c8751111142111111c9cb970000000;
            7'd33: pixels = 160'h0000005b89b776111111111111197bb976000000;
            7'd34: pixels = 160'h000789bb99b77711116dda1111b7799999bd0000;
            7'd35: pixels = 160'h0007cccccc7777711175165111777799ccce0000;
            7'd36: pixels = 160'h0007bccccc7777711177a7511177779bbcce0000;
            7'd37: pixels = 160'h00079cccccc777b111577711157777cbcccd0000;
            7'd38: pixels = 160'h0ecc89bbbbbc7776116659511798cbcb9998cce0;
            7'd39: pixels = 160'h0cb999bbbcbc777c117558515977cbbb999877c0;
            7'd40: pixels = 160'h0cccb9b9bb98777c1171cd5167877bbb999998c0;
            7'd41: pixels = 160'h0cccccb9bbb98777117c6aa17777bbbbbbbccce0;
            7'd42: pixels = 160'h0ccccbbbb9b99777017c5ca17779bbbbbbbccbe0;
            7'd43: pixels = 160'h0cbbbbb999b98877617c5be1777bbbbbbcbbb8d0;
            7'd44: pixels = 160'h0c888878bbbbbb9877287167779bbbbccb9777c0;
            7'd45: pixels = 160'h06666666ccccbbb87766766778bbbcccc6666660;
            7'd46: pixels = 160'h02222222cccccccc87816c1ccbbbccccb5222230;
            7'd47: pixels = 160'h02222222ccccccb987767979cccbcccc95222230;
            7'd48: pixels = 160'h02222222ccccbcb98757b56ccbbbcbbb96222230;
            7'd49: pixels = 160'h02222222ccbbb9999bc8cc79999999bbc6332230;
            7'd50: pixels = 160'h02222222c99bbbb999bccb988899bbbcc6322230;
            7'd51: pixels = 160'h02222222b78bbbbb999998889999bbbcc6322230;
            7'd52: pixels = 160'h133333228789bbb99888c9999999bbbcc5222230;
            7'd53: pixels = 160'h00000007789bbb99888889bbbbb999b950000000;
            7'd54: pixels = 160'h00000008789bb9998887888bbbb9b99960000000;
            7'd55: pixels = 160'h0000000c89999999877777789b9999988b000000;
            7'd56: pixels = 160'h0000000c888889999965556b898888888c000000;
            7'd57: pixels = 160'h0000000c88888999bc00000c88889889bc000000;
            7'd58: pixels = 160'h0000000c87788889bc00000c988888899c000000;
            7'd59: pixels = 160'h0000000c888877777c00000db99888888a000000;
            7'd60: pixels = 160'h0000000d998887777a00000eaca988888a000000;
            7'd61: pixels = 160'h0000000dddddaaaaad00000edddddaaadd000000;
            7'd62: pixels = 160'h0000000dddddaaaadd00000edddddaaadd000000;
            7'd63: pixels = 160'h0000000ddddddaaaad00000daaaddaaadd000000;
            7'd64: pixels = 160'h6666666666666666666664699abbbbabbbbbbbbd;
            7'd65: pixels = 160'h7766666666666666666664699aaaaaabbbbbbbbd;
            7'd66: pixels = 160'h66676646666666666666667aa9999abbbbbbbbbd;
            7'd67: pixels = 160'h666766666666666776666669977799999bbabbcd;
            7'd68: pixels = 160'h6667666666669cceeec974477667777779abbbcd;
            7'd69: pixels = 160'h76666646667ceeeeeeeffe746666667779abbcdd;
            7'd70: pixels = 160'h9766664679cccceeeeeefffc6466669999bbcddd;
            7'd71: pixels = 160'ha97776667888eec8888cceffc666667999abbccc;
            7'd72: pixels = 160'h99999669c8885333335888cefc44667799abbbbc;
            7'd73: pixels = 160'h9997767988533223333588ceff94666799abbbbc;
            7'd74: pixels = 160'h7976679853322222233358cefff6666799abbbbb;
            7'd75: pixels = 160'h7776669422222222233358eefff7446699aabbbb;
            7'd76: pixels = 160'h7766667222222222233358eefff9466679abbbbb;
            7'd77: pixels = 160'h7766664222222222233358ccfffc46666699abba;
            7'd78: pixels = 160'h77677642222222222222358cefff666667779999;
            7'd79: pixels = 160'h77796743232222222223558eefff666669777777;
            7'd80: pixels = 160'h779769632222222225e888ceeffc866667777666;
            7'd81: pixels = 160'h9977799422332222352288cccef8855777776666;
            7'd82: pixels = 160'h979979a425455522533255c8ceee555777766666;
            7'd83: pixels = 160'h99779ac544244332553335558eee855667766666;
            7'd84: pixels = 160'h99799a7555354332553323335cee855777666666;
            7'd85: pixels = 160'h97799942353332223332222338eec55867766666;
            7'd86: pixels = 160'h99997a42222222223532222358ee855879776667;
            7'd87: pixels = 160'h9997796222222222333832235cee858777776677;
            7'd88: pixels = 160'h999997932222222225c855338eee888777777779;
            7'd89: pixels = 160'h99999774222223323e8355548eeec88999777799;
            7'd90: pixels = 160'h999999952222333333335e538eeee87799977779;
            7'd91: pixels = 160'h999999982233332222358845cceee76a79977799;
            7'd92: pixels = 160'haa9aba9852333533333585588ceee24f99977799;
            7'd93: pixels = 160'haaabba999c853333223585888eee414ff9777779;
            7'd94: pixels = 160'haabbaa9aa998533333553588ceec114fff977799;
            7'd95: pixels = 160'habbbaaaaaa9985333333358ceff2117ffff97999;
            7'd96: pixels = 160'haaaaaaaaaaa99853322358ceff4111fdfffffb97;
            7'd97: pixels = 160'haaaaabbbbaa9aac854558ceee51114fdddffffff;
            7'd98: pixels = 160'haaaaabbbbaaabccc53588cc841111dddddfddfff;
            7'd99: pixels = 160'haaaabbbbaabbcc9c3233355511112fbdddfddddd;
            7'd100: pixels = 160'hbbbbbbbdbbbbbd9a2242333111117dddddfddddd;
            7'd101: pixels = 160'hbbbbbbbccdbdba97225232111111fbddddfddddd;
            7'd102: pixels = 160'hbbbdbabccdda99a7618831111114dbddddfddddd;
            7'd103: pixels = 160'hbbdbbbabda777a76a1131111111bdbdddddddddd;
            7'd104: pixels = 160'hdddbbbbb76697949d1111111112fadddbddddddd;
            7'd105: pixels = 160'hdddddda64677674d914e2111114fbdddbddddddd;
            7'd106: pixels = 160'hddddda444776646f2146711111bdddbdbddddddd;
            7'd107: pixels = 160'hdddda6446766679f1122441111fbbdddbddddddd;
            7'd108: pixels = 160'hbccda64476467aaf112fe41112fabbddddddddbb;
            7'd109: pixels = 160'hcccdba467666dabd112fb41116dbbabdddddddbb;
            7'd110: pixels = 160'hccbaad67777af9da1124b4111dddbabdfdddddbb;
            7'd111: pixels = 160'hccabbd6a979dd9d91124f4111fabbbbbdddddbbb;
            default: pixels = 0;
        endcase
    end
    wire [3:0] index = pixels[159 - 4*col -: 4];
    assign visible = dx < (large_view ? 160 : 40) && dy < (large_view ? 192 : 64)
                     && index != 0;
    always @(*) begin
        case ({large_view,index})
            5'd1: color = 12'hecb;
            5'd2: color = 12'hd96;
            5'd3: color = 12'hd96;
            5'd4: color = 12'hc96;
            5'd5: color = 12'ha86;
            5'd6: color = 12'h544;
            5'd7: color = 12'h335;
            5'd8: color = 12'h334;
            5'd9: color = 12'h234;
            5'd10: color = 12'h334;
            5'd11: color = 12'h234;
            5'd12: color = 12'h234;
            5'd13: color = 12'h333;
            5'd14: color = 12'h222;
            5'd15: color = 12'h000;
            5'd17: color = 12'hedd;
            5'd18: color = 12'hc97;
            5'd19: color = 12'ha75;
            5'd20: color = 12'h765;
            5'd21: color = 12'h654;
            5'd22: color = 12'h555;
            5'd23: color = 12'h544;
            5'd24: color = 12'h543;
            5'd25: color = 12'h443;
            5'd26: color = 12'h333;
            5'd27: color = 12'h333;
            5'd28: color = 12'h332;
            5'd29: color = 12'h223;
            5'd30: color = 12'h321;
            5'd31: color = 12'h111;
            default: color = 0;
        endcase
    end
endmodule
