// 640x480 active pixels, 800x525 total. A clock enable advances the
// raster at 25 MHz while all registers use the 100 MHz board clock.
module vga_controller (
    input wire clk, reset,
    output reg [9:0] pixel_x, pixel_y,
    output wire video_on, hSync, vSync
);
    reg [1:0] phase;
    always @(posedge clk) begin
        if (reset) begin
            phase <= 0;
            pixel_x <= 0;
            pixel_y <= 0;
        end else begin
            phase <= phase + 1'b1;
            if (phase == 3) begin
                if (pixel_x == 799) begin
                    pixel_x <= 0;
                    pixel_y <= pixel_y == 524 ? 0 : pixel_y + 1'b1;
                end else
                    pixel_x <= pixel_x + 1'b1;
            end
        end
    end
    assign video_on = pixel_x < 640 && pixel_y < 480;
    assign hSync = !(pixel_x >= 656 && pixel_x < 752);
    assign vSync = !(pixel_y >= 490 && pixel_y < 492);
endmodule
