// Shared single-outstanding Avalon master; included inside a testbench module.
  task bus_write(input logic [15:0] addr, input logic [31:0] data, input logic [3:0] be);
    integer n;
    logic accepted, responded;
    accepted = 0; responded = 0; n = 0;
    @( negedge clk ); avalon.address = addr[15:2]; avalon.writedata = data;
    avalon.byteenable = be; avalon.write = 1;
    while( !accepted ) begin
      #1;
      if( avalon.writeresponsevalid ) begin
        check(avalon.response == 0, "write response OK"); responded = 1;
      end
      if( !avalon.waitrequest )
        accepted = 1;
      @( posedge clk );@( negedge clk );
      n++; if( n > 20 )$fatal(1, "write acceptance timeout");
    end
    avalon.write = 0; avalon.byteenable = 4'hf;
    while( !responded ) begin
      #1;
      if( avalon.writeresponsevalid ) begin
        check(avalon.response == 0, "delayed write response OK"); responded = 1;
      end
      if( !responded ) begin @( posedge clk );@( negedge clk ); end
      n++; if( n > 30 )$fatal(1, "write response timeout");
    end
  endtask
  task bus_read(input logic [15:0] addr, output logic [31:0] data);
    integer n;
    logic accepted, responded;
    accepted = 0; responded = 0; n = 0;
    @( negedge clk ); avalon.address = addr[15:2]; avalon.read = 1;
    while( !accepted ) begin
      #1;
      if( avalon.readdatavalid ) begin
        data = avalon.readdata; check(avalon.response == 0, "read response OK"); responded = 1;
      end
      if( !avalon.waitrequest )
        accepted = 1;
      @( posedge clk );@( negedge clk );
      n++; if( n > 20 )$fatal(1, "read acceptance timeout");
    end
    avalon.read = 0;
    while( !responded ) begin
      #1;
      if( avalon.readdatavalid ) begin
        data = avalon.readdata; check(avalon.response == 0, "delayed read response OK"); responded = 1;
      end
      if( !responded ) begin @( posedge clk );@( negedge clk ); end
      n++; if( n > 30 )$fatal(1, "read response timeout");
    end
    // For delayed external data, keep this edge for the responder to commit.
    if( dut.u_regs.external_pending ) begin @( posedge clk );@( negedge clk ); end
  endtask
