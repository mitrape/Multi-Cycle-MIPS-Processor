`timescale 1ns / 1ps

module MulticycleMIPS_tb();

    reg clk;
    reg reset;

    
    initial begin
        clk = 0;
        forever #10 clk = ~clk;
    end

    
    initial begin
        reset = 1;
        #25 reset = 0;
    end

    
    MulticycleMIPS uut (
        .clk(clk),
        .reset(reset)
    );

    
    initial begin
        @(negedge reset);
        
        uut.instr_mem.Mem[0]  = 32'h00221820; 
        uut.instr_mem.Mem[1]  = 32'h00642822; 
        uut.instr_mem.Mem[2] = 32'h018E6824; 
        uut.instr_mem.Mem[3] = 32'h018F7025; 
        uut.instr_mem.Mem[4] = 32'h018F782A; 

        
        uut.instr_mem.Mem[5]  = 32'h8D270000; 
        uut.instr_mem.Mem[6]  = 32'hAD280004; 

        
        uut.instr_mem.Mem[7]  = 32'h112A0001; 
        uut.instr_mem.Mem[8]  = 32'h012B4820; 
    
        uut.instr_mem.Mem[9] = 32'h0800000B; 
        uut.instr_mem.Mem[10] = 32'h00AA8020; 
        uut.instr_mem.Mem[11] = 32'h002B6820; 
        



        
        uut.instr_mem.Mem[12] = 32'h46031140;  
        uut.instr_mem.Mem[13] = 32'h46052181;  
        uut.instr_mem.Mem[14] = 32'h460831C2;  

        
        uut.instr_mem.Mem[15] = 32'h016C50AB; 


       
       
       uut.instr_mem.Mem[16] = {6'b000000, 5'd17, 5'd18, 5'd19, 5'd0, 6'b100010};

       
       uut.instr_mem.Mem[17] = 32'hFFFFFFFF;
       

    end

    
    initial begin
        @(negedge reset);
        uut.data_mem.Mem[0] = 32'hDEADBEEF;
        uut.data_mem.Mem[1] = 32'hCAFEBABE;
    end

    
    initial begin
        @(negedge reset);
        uut.reg_file.Registers[1]  = 32'd10;
        uut.reg_file.Registers[2]  = 32'd5;
        uut.reg_file.Registers[3]  = 32'd20;
        uut.reg_file.Registers[4]  = 32'd15;
        uut.reg_file.Registers[9]  = 32'd0;
        uut.reg_file.Registers[10] = 32'd9;
        uut.reg_file.Registers[11] = 32'd1;
        uut.reg_file.Registers[12] = 32'd10; 
        uut.reg_file.Registers[13] = 32'd0;  
        uut.reg_file.Registers[14] = 32'd5;  
        uut.reg_file.Registers[15] = 32'd7;  
        uut.reg_file.Registers[16] = 32'd0;  
        uut.reg_file.Registers[17] = 32'h80000000; 
        uut.reg_file.Registers[18] = 32'd1;
        uut.reg_file.Registers[19] = 32'd0;         


        uut.fpu.fp_rf.fp_registers[2] = 32'h3FC00000; 
        uut.fpu.fp_rf.fp_registers[3] = 32'h40200000; 
        uut.fpu.fp_rf.fp_registers[4] = 32'h40400000; 
        uut.fpu.fp_rf.fp_registers[5] = 32'h40A00000; 
        uut.fpu.fp_rf.fp_registers[6] = 32'h40000000; 
        uut.fpu.fp_rf.fp_registers[8] = 32'h40600000; 
    end

    
    initial begin
        @(negedge reset);
        #40;

        repeat (4) @(posedge clk);
        $display("ADD $3 = %0d (Expected 15)", uut.reg_file.Registers[3]);

        repeat (4) @(posedge clk);
        $display("SUB $5 = %0d (Expected 0)", uut.reg_file.Registers[5]);

        repeat (4) @(posedge clk);
        $display("AND $13 = %d (Expected 0)", uut.reg_file.Registers[13]);

        repeat (4) @(posedge clk);
        $display("OR  $14 = %d (Expected 15)", uut.reg_file.Registers[14]); 

        repeat (4) @(posedge clk);
        $display("SLT $15 = %d (Expected 0)", uut.reg_file.Registers[15]); 

        repeat (5) @(posedge clk);
        $display("LW  $7 = %h (Expected DEADBEEF)", uut.reg_file.Registers[7]);

        uut.reg_file.Registers[8] = 32'hCAFEBABE;
        repeat (4) @(posedge clk);
        $display("SW Mem[1] = %h (Expected CAFEBABE)", uut.data_mem.Mem[1]);

        repeat (3) @(posedge clk);
        repeat (7) @(posedge clk);
        $display("ADD after BEQ: $9 = %d (Expected 1)", uut.reg_file.Registers[9]);

        repeat (3) @(posedge clk); 
        repeat (4) @(posedge clk); 

        $display("R16 (should remain 0 if jump succeeded) = %d", uut.reg_file.Registers[16]);
        $display("R13 (set by jump ADD $13, $1, $11) = %d (Expected 11)", uut.reg_file.Registers[13]);

        repeat (4) @(posedge clk);
        $display("FP ADD.S f5 = %h (Expected 40800000)", uut.fpu.fp_rf.fp_registers[5]);

        repeat (4) @(posedge clk);
        $display("FP SUB.S f6 = %h (Expected BF800000)", uut.fpu.fp_rf.fp_registers[6]);

        repeat (6) @(posedge clk);
        $display("FP MUL.S f7 = %h (Expected C0600000)", uut.fpu.fp_rf.fp_registers[7]);

        repeat (6) @(posedge clk);
        $display("MASO $10 = %h (Expected 00000001)", uut.reg_file.Registers[10]);


       
       
       repeat (2) @(posedge clk); 
       $display("After overflow‐SUB:");
       $display("PC after exception = %h (Expected 00000044)", uut.PC);
       $display("EXCEPTION Flag = %b", uut.exception_unit.exception);
       repeat (1) @(posedge clk);
       $display("Cause = %h (1 = overflow)",  uut.exception_unit.Cause);
       
        repeat (1) @(posedge clk);
        repeat (3) @(posedge clk); 
        $display("After Invalid Instruction:");
        $display("PC after exception = %h (Expected 80000180)", uut.PC);
        
        $display("EXCEPTION Flag = %b", uut.exception_unit.exception);
        repeat (1) @(posedge clk);
        $display("Cause = %h (2 = Invalid Instruction)",  uut.exception_unit.Cause);


        #20;
        $display("*****TEST COMPLETE*****");
        $finish;
    end

endmodule
