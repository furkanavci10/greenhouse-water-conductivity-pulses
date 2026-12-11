`timescale 1ns/1ps
module triple_wire_tb;
    reg clk=0, reset=1, tx_valid=0, reply_valid=0, connection=1;
    reg[31:0] tx=0,reply=0;
    wire ready, full;
    wire[31:0] digest;
    wire[2:0] word_index;
    reg[31:0] commands[0:63], replies[0:55], capture[0:7];
    integer t=0,mode,i,idx=0,lost=0,pos_seen=-1,neg_seen=-1,ref_seen=-1;
    integer published=-1,queried=-1,new_probe=-1;
    bridge_probe socket(clk,reset,tx_valid,ready,tx,full,digest,word_index);
    always #10.416 clk=~clk;
    always @(posedge clk) begin
        t=t+1;
        if(reply_valid && !connection)lost=lost+1;
        if(reply_valid && connection)begin
            capture[idx]=reply;idx=idx+1;
            if(idx==8)begin
                if(capture[1]!==11)$finish_and_return(2);
                case(capture[2])
                    101: if(capture[3]!==32'h3017)$finish_and_return(3);
                    102: if(capture[3]==32'h3017 && capture[0][15] && capture[5]==822) pos_seen=t;
                    103: if(capture[3]==32'h3017 && capture[0][15] && capture[5]==401) neg_seen=t;
                    104: if(capture[3]==32'h3017 && capture[0][15] && capture[5]==315) ref_seen=t;
                    105: if(capture[3]==32'h3017 && capture[5]==104) published=t;
                    106: if(capture[3]==32'h3017 && capture[5]==105) queried=t;
                    107: if(capture[3]==32'h4017) new_probe=t;
                    default:$finish_and_return(4);
                endcase
                idx=0;
            end
        end
    end
    task send;
        input integer frame;
        integer i;
        begin
            for(i=0;i<8;i=i+1)begin
                @(negedge clk);tx_valid=1;tx=commands[frame*8+i];
            end
            @(negedge clk);tx_valid=0;
        end
    endtask
    task answer;
        input integer frame;
        integer i;
        begin
            for(i=0;i<8;i=i+1)begin
                @(negedge clk);reply_valid=1;reply=replies[frame*8+i];
            end
            @(negedge clk);reply_valid=0;
        end
    endtask
    initial begin
        if(!$value$plusargs("triple=%d",mode))$finish_and_return(1);
        $readmemh("build/triple-cmds.mem",commands);
        $readmemh("data/triple-reply.mem",replies);
        for(i=0;i<8;i=i+1)
            if(commands[24+i]!==commands[32+i])$finish_and_return(5);
        repeat(3)@(negedge clk);reset=0;
        send(0);answer(0);
        send(1);answer(1);
        send(2);answer(2);
        send(3);
        if(mode==2)connection=0;
        answer(3);
        if(mode==2)begin
            if(ref_seen!=-1 || lost!=8 || published!=-1)$finish_and_return(6);
            repeat(10)@(negedge clk);connection=1;
            send(4);answer(3);
        end
        send(5);answer(4);
        send(6);answer(5);
        send(7);answer(6);
        if(!(pos_seen<neg_seen && neg_seen<ref_seen && ref_seen<published && published<queried && queried<new_probe))
            $finish_and_return(7);
        $display("three proofs case=%0d pos=%0d neg=%0d lost_ref_words=%0d ref_end=%0d consume=%0d query_same=%0d next_probe=%0d",
            mode,pos_seen,neg_seen,lost,ref_seen,published,queried,new_probe);
        $finish;
    end
endmodule
