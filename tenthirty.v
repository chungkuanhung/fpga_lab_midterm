//================================================================
//   2026 FPGA Midterm -- tenthirty
//   author: NCHU EE lab716
//   date:2026.05.11
//   version:1.0
//   By vivado2019.1
//================================================================

module tenthirty(
    input clk,
    input rst_n, //negedge reset
    input btn_m, //bottom middle
    input btn_r, //bottom right
	input switch, //mode choose, 0/1 : simple/difficult
    output reg [7:0] seg7_sel,
    output reg [7:0] seg7,   //segment right
    output reg [7:0] seg7_l, //segment left
    output reg [2:0] led, // led[0] : player win, led[1] : dealer win, led[2] : done
	output reg led_mode // on: difficult, off: simple
);

//================================================================
//   PARAMETER
//================================================================
parameter IDLE     = 4'd0;
parameter INIT_P   = 4'd1;
parameter INIT_D   = 4'd2;
parameter INIT_DW  = 4'd3;
parameter P_TURN   = 4'd4;
parameter P_WAIT1  = 4'd5;
parameter P_WAIT2  = 4'd6;
parameter D_TURN   = 4'd7;
parameter D_WAIT1  = 4'd8;
parameter D_WAIT2  = 4'd9;
parameter CHECK    = 4'd10;
parameter OVER     = 4'd11;

//================================================================
//   d_clk
//================================================================
//frequency division
reg [24:0] counter; 
//running simulation can use dis_clk = counter[2], d_clk = counter[4];
//running simulation needs fast clock
wire dis_clk; //seg display clk, frequency faster than d_clk
wire d_clk  ;
//division clk

// Testbench 模擬用時脈
// assign dis_clk = counter[2]; 
// assign d_clk   = counter[4];

// 上板用時脈
assign dis_clk = counter[15]; 
assign d_clk   = counter[20]; 

//====== frequency division ======
always@(posedge clk or negedge rst_n) begin
    if(!rst_n) begin
        counter <= 0;
    end
    else begin
        counter <= counter + 1;
    end
end

//================================================================
//   REG/WIRE
//================================================================
//store segment display situation
reg [7:0] seg7_temp[0:7]; 
//display counter
reg [2:0] dis_cnt;
//LUT IO
reg  pip;
wire [3:0] number;
//total ,LSB is half-point
reg [5:0] total_player;
reg [5:0] total_dealer;

reg [3:0] current_state;
reg [3:0] next_state;

reg [2:0] round_num;
reg is_hard;
reg [3:0] hand_p [0:4];
reg [3:0] hand_d [0:4];
reg [2:0] cnt_p;
reg [2:0] cnt_d;

reg m_d1, m_d2;
reg r_d1, r_d2;
wire pulse_m = m_d1 & ~m_d2;
wire pulse_r = r_d1 & ~r_d2;

integer k;

//================================================================
//   FSM
//================================================================
always @(posedge d_clk or negedge rst_n) begin
    if (!rst_n) current_state <= IDLE;
    else current_state <= next_state;
end

always @(*) begin
    next_state = current_state;
    case (current_state)
        IDLE:    if (pulse_m) next_state = INIT_P;
        INIT_P:  next_state = INIT_D;
        INIT_D:  next_state = INIT_DW;
        INIT_DW: next_state = P_TURN;
        P_TURN: begin
            if (total_player > 21 || cnt_p == 5 || pulse_r) 
                next_state = D_TURN;
            else if (pulse_m) 
                next_state = P_WAIT1;
        end
        P_WAIT1: next_state = P_WAIT2;
        P_WAIT2: begin
            if (total_player + card_score(number, is_hard) > 21 || cnt_p == 4)
                next_state = D_TURN;
            else
                next_state = P_TURN;
        end
        D_TURN: begin
            if (total_dealer > 21 || cnt_d == 5 || pulse_r) 
                next_state = CHECK;
            else if (pulse_m) 
                next_state = D_WAIT1;
        end
        D_WAIT1: next_state = D_WAIT2;
        D_WAIT2: begin
            if (total_dealer + card_score(number, is_hard) > 21 || cnt_d == 4)
                next_state = CHECK;
            else
                next_state = D_TURN;
        end
        CHECK:   if (pulse_r) next_state = (round_num == 3) ? OVER : IDLE;
        OVER:    next_state = OVER;
        default: next_state = IDLE;
    endcase
end

always @(posedge d_clk or negedge rst_n) begin
    if (!rst_n) begin
        pip <= 0;
        cnt_p <= 0; cnt_d <= 0;
        is_hard <= 0; led_mode <= 0; round_num <= 0;
        for (k=0; k<5; k=k+1) begin
            hand_p[k] <= 0; hand_d[k] <= 0;
        end
    end else begin
        pip <= 0;
        case (current_state)
            IDLE: begin
                cnt_p <= 0; cnt_d <= 0;
                for (k=0; k<5; k=k+1) begin
                    hand_p[k] <= 0; hand_d[k] <= 0;
                end
                if (pulse_m) begin
                    pip <= 1;
                    is_hard <= switch; 
                    led_mode <= switch;
                end
            end
            INIT_P:  pip <= 1;
            INIT_D:  begin hand_p[0] <= number; cnt_p <= 1; end
            INIT_DW: begin hand_d[0] <= number; cnt_d <= 1; end
            P_TURN:  if (pulse_m && !(total_player > 21 || cnt_p == 5 || pulse_r)) pip <= 1;
            P_WAIT2: begin hand_p[cnt_p] <= number; cnt_p <= cnt_p + 1; end
            D_TURN:  if (pulse_m && !(total_dealer > 21 || cnt_d == 5 || pulse_r)) pip <= 1;
            D_WAIT2: begin hand_d[cnt_d] <= number; cnt_d <= cnt_d + 1; end
            CHECK:   if (pulse_r && round_num < 3) round_num <= round_num + 1;
        endcase
    end
end
					
//================================================================
//   DESIGN
//================================================================
always @(posedge d_clk or negedge rst_n) begin
    if (!rst_n) begin
        m_d1 <= 0; m_d2 <= 0;
        r_d1 <= 0; r_d2 <= 0;
    end else begin
        m_d1 <= btn_m; m_d2 <= m_d1;
        r_d1 <= btn_r; r_d2 <= r_d1;
    end
end

function [5:0] card_score;
    input [3:0] c;
    input h_mode;
    begin
        if (c == 4'd0) card_score = 6'd0;
        else if (c < 4'd11) card_score = {1'b0, c, 1'b0};
        else if (c == 4'd13) card_score = 6'd1;
        else card_score = h_mode ? 6'd20 : 6'd1;
    end
endfunction

always @(*) begin
    total_player = card_score(hand_p[0], is_hard) + card_score(hand_p[1], is_hard) +
                   card_score(hand_p[2], is_hard) + card_score(hand_p[3], is_hard) +
                   card_score(hand_p[4], is_hard);
                   
    total_dealer = card_score(hand_d[0], is_hard) + card_score(hand_d[1], is_hard) +
                   card_score(hand_d[2], is_hard) + card_score(hand_d[3], is_hard) +
                   card_score(hand_d[4], is_hard);
end

function [7:0] num2seg;
    input [3:0] val;
    begin
        case(val)
            0: num2seg = 8'h3F; 1: num2seg = 8'h06; 2: num2seg = 8'h5B;
            3: num2seg = 8'h4F; 4: num2seg = 8'h66; 5: num2seg = 8'h6D;
            6: num2seg = 8'h7D; 7: num2seg = 8'h07; 8: num2seg = 8'h7F;
            9: num2seg = 8'h6F; default: num2seg = 8'h01;
        endcase
    end
endfunction

function [7:0] card2seg;
    input [3:0] val;
    begin
        case(val)
            1: card2seg = 8'h06; 2: card2seg = 8'h5B; 3: card2seg = 8'h4F;
            4: card2seg = 8'h66; 5: card2seg = 8'h6D; 6: card2seg = 8'h7D;
            7: card2seg = 8'h07; 8: card2seg = 8'h7F; 9: card2seg = 8'h6F;
            10:card2seg = 8'h3F; 11:card2seg = 8'h1E; 12:card2seg = 8'hBF;
            13:card2seg = 8'h76; default: card2seg = 8'h01;
        endcase
    end
endfunction

wire [5:0] act_score = (current_state >= D_TURN && current_state <= D_WAIT2) ? total_dealer : total_player;
wire [3:0] s_tens = (act_score >> 1) / 10;
wire [3:0] s_ones = (act_score >> 1) % 10;
wire       s_dot  = act_score[0];

//seg7_temp
always @(*) begin
    seg7_temp[0] = 8'h01; seg7_temp[1] = 8'h01; seg7_temp[2] = 8'h01; seg7_temp[3] = 8'h01;
    seg7_temp[4] = 8'h01; seg7_temp[5] = 8'h01; seg7_temp[6] = 8'h01; seg7_temp[7] = 8'h01;

    if (current_state == IDLE) begin
        seg7_temp[7] = 8'h3F; 
        seg7_temp[6] = 8'h3F; 
    end
    else if (current_state >= INIT_P && current_state <= D_WAIT2) begin
        seg7_temp[7] = num2seg(s_tens);
        seg7_temp[6] = num2seg(s_ones);
        seg7_temp[5] = s_dot ? 8'h80 : 8'h01;

        if (current_state >= D_TURN && current_state <= D_WAIT2) begin
            if (cnt_d > 0) seg7_temp[0] = card2seg(hand_d[0]);
            if (cnt_d > 1) seg7_temp[1] = card2seg(hand_d[1]);
            if (cnt_d > 2) seg7_temp[2] = card2seg(hand_d[2]);
            if (cnt_d > 3) seg7_temp[3] = card2seg(hand_d[3]);
            if (cnt_d > 4) seg7_temp[4] = card2seg(hand_d[4]);
        end else begin
            if (cnt_p > 0) seg7_temp[0] = card2seg(hand_p[0]);
            if (cnt_p > 1) seg7_temp[1] = card2seg(hand_p[1]);
            if (cnt_p > 2) seg7_temp[2] = card2seg(hand_p[2]);
            if (cnt_p > 3) seg7_temp[3] = card2seg(hand_p[3]);
            if (cnt_p > 4) seg7_temp[4] = card2seg(hand_p[4]);
        end
    end
    else if (current_state == CHECK || current_state == OVER) begin
        seg7_temp[7] = num2seg((total_dealer >> 1) / 10);
        seg7_temp[6] = num2seg((total_dealer >> 1) % 10);
        seg7_temp[5] = total_dealer[0] ? 8'h80 : 8'h01;
        seg7_temp[2] = num2seg((total_player >> 1) / 10);
        seg7_temp[1] = num2seg((total_player >> 1) % 10);
        seg7_temp[0] = total_player[0] ? 8'h80 : 8'h01;
    end
end

//================================================================
//   LED
//================================================================
always @(*) begin
    led = 3'b000;
    if (current_state == OVER) 
        led = 3'b100;
    else if (current_state == CHECK) begin
        if (total_player > 21) led = 3'b010;
        else if (total_dealer > 21) led = 3'b001;
        else if (total_player > total_dealer) led = 3'b001;
        else led = 3'b010;
    end
end

//#################### Don't revise the code below ############################## 

//================================================================
//   SEGMENT
//================================================================

//display counter 
always@(posedge dis_clk or negedge rst_n) begin
    if(!rst_n) begin
        dis_cnt <= 0;
    end
    else begin
        dis_cnt <= (dis_cnt >= 7) ? 0 : (dis_cnt + 1);
    end
end

always @(posedge dis_clk or negedge rst_n) begin 
    if(!rst_n) begin
        seg7 <= 8'b0000_0001;
    end 
    else begin
        if(!dis_cnt[2]) begin
            seg7 <= seg7_temp[dis_cnt];
        end
    end
end

always @(posedge dis_clk or negedge rst_n) begin 
    if(!rst_n) begin
        seg7_l <= 8'b0000_0001;
    end 
    else begin
        if(dis_cnt[2]) begin
            seg7_l <= seg7_temp[dis_cnt];
        end
    end
end

always@(posedge dis_clk or negedge rst_n) begin
    if(!rst_n) begin
        seg7_sel <= 8'b11111111;
    end
    else begin
        case(dis_cnt)
            0 : seg7_sel <= 8'b00000001;
            1 : seg7_sel <= 8'b00000010;
            2 : seg7_sel <= 8'b00000100;
            3 : seg7_sel <= 8'b00001000;
            4 : seg7_sel <= 8'b00010000;
            5 : seg7_sel <= 8'b00100000;
            6 : seg7_sel <= 8'b01000000;
            7 : seg7_sel <= 8'b10000000;
            default : seg7_sel <= 8'b11111111;
        endcase
    end
end

//================================================================
//   LUT
//================================================================
 
lut inst_LUT (.clk(d_clk), .rst_n(rst_n), .pip(pip), .number(number));


endmodule