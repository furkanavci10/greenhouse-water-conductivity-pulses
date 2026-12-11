`timescale 1ns/1ps
module evidence_window_tb;
    reg clk=0,p_clk=0,running=1,valid=0,old_valid=0,old_ready=1;
    reg unplug=0,overload=0,watermark=0,restart=0,report_read=0;
    reg [7:0] generation=8'h03;
    reg [19:0] source_word=0,context_word=0;
    reg context_valid=0, reference_valid=0;
    reg [19:0] reference_word=0, health_word=0;
    reg [31:0] health_key=0;
    integer physical_context=-1, reference_at=-1, late_position=-1, last_old=-1;
    reg [5:0] pos=0;
    reg [11:0] value=0;
    reg negative=0;
    integer mode,t=0,src_accepted=0,pass_p=0,pass_n=0,new_n=0,next_p=0,held=0,stopped=0;
    integer i, correction_at=-1,cut=-1,seal=-1,restart_at=-1;
    reg [11:0] captured_pos7=0;
    always #10.416 clk=~clk;
    initial begin #4; forever #20.833 if(running)p_clk=~p_clk;end
    always @(posedge clk) begin
        t=t+1;
        if(!running)stopped=stopped+1;
        if(unplug || overload)begin
            if(health_key!==32'h3017 || health_word[5:0]!==6'd7) $finish_and_return(4);
            late_position=health_word[5:0];
            if(unplug)cut=t;
            if(overload)correction_at=t;
        end
        if(reference_valid) begin
            if(reference_word!=={8'h03,12'd315}) $finish_and_return(5);
            reference_at=t;
        end
        if(watermark)seal=t;
        if(restart)restart_at=t;
        if(old_valid && !old_ready)held=held+1;
    end
    always @(posedge p_clk)begin
      if(context_valid) begin
        if(context_word!==20'h03017 && context_word!==20'h04017) $finish_and_return(6);
        physical_context=t;
      end
      if(valid)begin
        if(source_word!=={negative,1'b0,pos,value} || physical_context<0) $finish_and_return(7);
        src_accepted=src_accepted+1;
        if(generation==3) begin
            last_old=t;
            if(negative)pass_n=pass_n+1;
            else begin
                pass_p=pass_p+1;
                if(pos==7)captured_pos7=value;
            end
        end else if(generation==4 && negative) new_n=new_n+1;
        else if(generation==4) next_p=next_p+1;
        else $finish_and_return(2);
      end
    end
    task sample;
        input is_negative;
        input [7:0] gen;
        input [5:0] n;
        input [11:0] adc;
        begin
            @(negedge p_clk);valid=1;negative=is_negative;generation=gen;pos=n;value=adc;
            source_word={is_negative,1'b0,n,adc};
            @(posedge p_clk);#1;
            @(negedge p_clk);valid=0;
        end
    endtask
    initial begin
        if(!$value$plusargs("evidence=%d",mode)) $finish_and_return(1);
        @(negedge p_clk);context_word=20'h03017;context_valid=1;
        @(negedge p_clk);context_valid=0;
        @(negedge clk);reference_word={8'h03,12'd315};reference_valid=1;
        @(negedge clk);reference_valid=0;
        for(i=0;i<11;i=i+1) sample(0,3,i,815+i);
        repeat(4) @(negedge clk);
        fork
            begin
                for(i=0;i<11;i=i+1)begin
                    sample(1,mode==2 && i>=8?4:3,i,392+i);
                    if(mode==2 && i==7)begin
                        running=0;
                        repeat(12) @(negedge clk);
                        running=1;
                        @(negedge p_clk);context_word=20'h04017;context_valid=1;
                        @(negedge p_clk);context_valid=0;
                    end
                end
            end
            begin
                if(mode==2)wait(!running);
                else wait(pass_n>=9);
                @(negedge clk);unplug=mode==2;overload=mode==1;
                health_key=32'h3017;health_word=20'd7;
                @(negedge clk);unplug=0;overload=0;
                old_valid=1;old_ready=0;report_read=1;
                repeat(20) @(negedge clk);old_valid=0;old_ready=1;report_read=0;
            end
            begin
                if(mode==1)wait(pass_n==11);
                else wait(pass_n==8 && cut>=0);
                repeat(5) @(negedge clk);watermark=1;
                @(negedge clk);watermark=0;
            end
        join
        repeat(3) @(negedge clk);
        restart=1;
        @(negedge clk);restart=0;
        @(negedge p_clk);context_word=20'h04017;context_valid=1;
        @(negedge p_clk);context_valid=0;
        for(i=0;i<10;i=i+1) sample(0,4,i,822+i);
        if(src_accepted!=32 || pass_p!=11 || held!=20 || captured_pos7!=822 ||
           next_p!=10 || restart_at<=seal || reference_at<0 || late_position!=7 ||
           seal<=last_old || seal-last_old>12 ||
           (mode==1 ? pass_n!=11 || new_n!=0 || correction_at<0 || stopped!=0 :
                      pass_n!=8 || new_n!=3 || cut<0 || stopped!=12))
            $finish_and_return(3);
        $display("conductivity case=%0d positive_old=%0d negative_old=%0d late_new_epoch_negative=%0d position7=%0d keyed_change_pos=%0d reference=%0d correction=%0d loss=%0d stopped=%0d old_report_held=%0d last_old_sample=%0d seal=%0d next_epoch_positive=%0d",
            mode,pass_p,pass_n,new_n,captured_pos7,late_position,reference_at,correction_at,cut,stopped,held,last_old,seal,next_p);
        $finish;
    end
endmodule
