module gold_miner_top #(
    parameter MOVE_CYCLES = 5_000_000,
    parameter SECOND_CYCLES = 100_000_000,
    parameter POPUP_CYCLES = 37_500_000,
    parameter DEBOUNCE_CYCLES = 1_000_000
)(
    input wire clk, BtnU, BtnD,
    output wire hSync, vSync,
    output wire [3:0] vgaR, vgaG, vgaB
);
    // Initialize into TITLE on power-up. Up resets, down starts/launches.
    (* ASYNC_REG = "TRUE" *) reg [1:0] reset_pipe = 2'b11;
    (* ASYNC_REG = "TRUE" *) reg [1:0] down_pipe = 0;
    always @(posedge clk) begin
        reset_pipe <= {reset_pipe[0], BtnU};
        down_pipe <= {down_pipe[0], BtnD};
    end
    wire reset = reset_pipe[1];
    reg down_stable, press;
    reg [19:0] debounce_count;
    always @(posedge clk) begin
        press <= 0;
        if (reset) begin
            down_stable <= 0;
            debounce_count <= 0;
        end else if (down_pipe[1] == down_stable)
            debounce_count <= 0;
        else if (debounce_count == DEBOUNCE_CYCLES-1) begin
            debounce_count <= 0;
            down_stable <= down_pipe[1];
            press <= down_pipe[1];
        end else
            debounce_count <= debounce_count + 1'b1;
    end

    wire title, finished, cleared, popup, playing, start_round, carrying, update_score;
    wire round_reset = reset || start_round;
    reg [23:0] move_count;
    reg [26:0] second_count;
    wire move_tick = move_count == MOVE_CYCLES-1;
    wire second_tick = second_count == SECOND_CYCLES-1;
    always @(posedge clk) begin
        if (round_reset || !playing) begin
            move_count <= 0;
            second_count <= 0;
        end else if (!popup) begin
            move_count <= move_tick ? 0 : move_count + 1'b1;
            second_count <= second_tick ? 0 : second_count + 1'b1;
        end
    end

    wire [3:0] state;
    wire [2:0] direction;
    wire [4:0] step, max_step;
    wire signed [5:0] hook_col, hook_row;
    wire hit, time_up;
    wire [3:0] hit_id, carried_id;
    wire [10:0] object_available;
    wire [7:0] object_value;
    wire [15:0] score;
    wire [5:0] seconds_left;

    wire hit_rock;
    level_data target (.object_id(hit_id), .is_rock(hit_rock), .valid(), .min_col(),
        .max_col(), .min_row(), .max_row(), .object_value());
    // Timeout takes priority over a delivery exactly at 45 seconds.
    wire expires_now = !popup && second_tick && seconds_left == 1;
    game_controller #(.POPUP_CYCLES(POPUP_CYCLES)) controller (
        .clk(clk), .reset(reset), .press(press), .move_tick(move_tick),
        .time_up(time_up || expires_now), .hit_rock(hit_rock), .hit(hit), .hit_id(hit_id), .max_step(max_step),
        .state(state), .direction(direction), .step(step),
        .object_available(object_available), .carried_id(carried_id),
        .title(title), .finished(finished), .cleared(cleared), .popup(popup), .playing(playing),
        .start_round(start_round), .carrying(carrying), .update_score(update_score)
    );
    hook_grid grid (.direction(direction), .step(step), .hook_col(hook_col),
                    .hook_row(hook_row), .max_step(max_step));
    collision_detector detector (.hook_col(hook_col), .hook_row(hook_row),
        .object_available(object_available), .hit(hit), .hit_id(hit_id));
    level_data held_object (.object_id(carried_id), .valid(), .min_col(),
        .max_col(), .min_row(), .max_row(), .object_value(object_value));
    score_counter points (.clk(clk), .reset(round_reset), .update_score(update_score),
        .object_value(object_value), .score(score));
    countdown_timer timer (.clk(clk), .reset(round_reset), .running(playing && !popup),
        .second_tick(second_tick), .seconds_left(seconds_left), .time_up(time_up));

    wire [9:0] pixel_x, pixel_y;
    wire video_on, text_on;
    wire [3:0] scene_r, scene_g, scene_b;
    vga_controller raster (.clk(clk), .reset(reset), .pixel_x(pixel_x), .pixel_y(pixel_y),
        .video_on(video_on), .hSync(hSync), .vSync(vSync));
    gold_renderer scene (.pixel_x(pixel_x), .pixel_y(pixel_y), .video_on(video_on),
        .hook_col(hook_col), .hook_row(hook_row), .object_available(object_available),
        .carrying(carrying), .carried_id(carried_id),
        .red(scene_r), .green(scene_g), .blue(scene_b));
    wire portrait_on;
    wire [11:0] portrait_color;
    miner_art portrait (.x(pixel_x), .y(pixel_y), .large_view(1'b1),
        .visible(portrait_on), .color(portrait_color));
    game_text labels (.clk(clk), .reset(reset), .pixel_x(pixel_x), .pixel_y(pixel_y),
        .title(title), .finished(finished), .cleared(cleared), .popup(popup),
        .object_value(object_value), .score(score), .seconds_left(seconds_left),
        .text_on(text_on));

    wire show_scene = playing && pixel_y >= 32;
    wire [11:0] color = text_on ? 12'hfff :
                        finished && portrait_on ? portrait_color :
                        show_scene ? {scene_r, scene_g, scene_b} : 12'h123;
    assign {vgaR,vgaG,vgaB} = video_on ? color : 12'h000;
endmodule
