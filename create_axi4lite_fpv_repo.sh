#!/usr/bin/env bash
# =============================================================================
# create_axi4lite_fpv_repo.sh
# Generates the AXI4-Lite FPV abstraction training repository from scratch.
#
#   ./create_axi4lite_fpv_repo.sh [--force] [--output DIR] [--no-lint]
#
# --force    replace an output directory that THIS generator created earlier
#            (the old one is renamed to DIR.bak.<time>, nothing is deleted)
# --output   output directory (default ./axi4lite_fpv_abstraction)
# --no-lint  skip the optional open-source syntax checks
#
# Needs: bash 4+, git, coreutils, sed, awk, grep. No internet, no Python.
# Optional: verilator 5.x (lint), tclsh (TCL completeness check).
# This script GENERATES files. It never runs JasperGold and proves nothing.
# =============================================================================
set -Eeuo pipefail

SELF="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/$(basename "${BASH_SOURCE[0]}")"
OUT="axi4lite_fpv_abstraction"
FORCE=0
LINT=1
STAGE="startup"

die() { echo "ERROR [stage: ${STAGE}]: $*" >&2; exit 1; }
trap 'echo "ERROR: generation failed in stage \"${STAGE}\" (line ${LINENO})" >&2' ERR

while [ $# -gt 0 ]; do
  case "$1" in
    --force)   FORCE=1 ;;
    --no-lint) LINT=0 ;;
    --output)  [ $# -ge 2 ] || die "--output needs a directory"; OUT="$2"; shift ;;
    -h|--help) sed -n '2,16p' "$SELF"; exit 0 ;;
    *) die "unknown option: $1" ;;
  esac
  shift
done

command -v git >/dev/null 2>&1 || die "git is required"
[ -f "$SELF" ] || die "run this script from a file (it commits a copy of itself)"

if [ -e "$OUT" ]; then
  [ "$FORCE" = 1 ] || die "'$OUT' already exists. Use --force to overwrite."
  [ -f "$OUT/.fpv_generated" ] || die "'$OUT' was not created by this generator; refusing to replace it"
  case "$SELF" in "$(cd "$OUT" && pwd)"/*) die "do not --force a directory containing the running script" ;; esac
  backup="${OUT%/}.bak.$(date +%Y%m%d%H%M%S).$$"
  mv -- "$OUT" "$backup"
  echo "previous output preserved in $backup"
fi
mkdir -p -- "$OUT"
cd -- "$OUT"
REPO="$(pwd)"

# Never let an enclosing repository or user hooks/signing affect generation.
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE || true
export GIT_AUTHOR_NAME="${GIT_AUTHOR_NAME:-FPV Training Generator}"
export GIT_AUTHOR_EMAIL="${GIT_AUTHOR_EMAIL:-fpv-training@example.invalid}"
export GIT_COMMITTER_NAME="${GIT_COMMITTER_NAME:-$GIT_AUTHOR_NAME}"
export GIT_COMMITTER_EMAIL="${GIT_COMMITTER_EMAIL:-$GIT_AUTHOR_EMAIL}"
# Set SOURCE_DATE_EPOCH to obtain identical commit hashes on every run.
if [ -n "${SOURCE_DATE_EPOCH:-}" ]; then
  export GIT_AUTHOR_DATE="@${SOURCE_DATE_EPOCH} +0000" GIT_COMMITTER_DATE="@${SOURCE_DATE_EPOCH} +0000"
fi
g() { git -c commit.gpgsign=false -c tag.gpgsign=false -c core.hooksPath=/dev/null -c core.autocrlf=false "$@"; }

VERILATOR_OK=0
if [ "$LINT" = 1 ] && command -v verilator >/dev/null 2>&1; then
  vmaj="$(verilator --version | awk '{print $2}' | cut -d. -f1)"
  [ "${vmaj:-0}" -ge 5 ] && VERILATOR_OK=1
fi
[ "$VERILATOR_OK" = 1 ] || echo "NOTE: verilator>=5 lint not available/disabled; SystemVerilog is NOT syntax-checked."

# w FILE  <<'EOF' ... : write a file, creating parent directories
w() { mkdir -p "$(dirname "$1")"; cat > "$1"; [ -s "$1" ] || die "empty file: $1"; }

# lint TOP [verilator args / files...]
lint() {
  [ "$VERILATOR_OK" = 1 ] || return 0
  local top="$1"; shift
  local log; log="$(mktemp)"
  if ! verilator --lint-only --assert -Wno-fatal -Iproperties --top-module "$top" "$@" >"$log" 2>&1; then
    cat "$log" >&2; die "lint failed for top $top"
  fi
  rm -f -- "${log:?}"
}

tcl_check() {
  command -v tclsh >/dev/null 2>&1 || return 0
  local f
  for f in "$@"; do
    printf 'set f [open {%s}]; if {![info complete [read $f]]} {exit 1}\n' "$f" | tclsh || die "incomplete TCL: $f"
  done
}

COMMITS=0
TRAILERS="Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01QTRcCQXTN3vvkKJiqiNMrV"
# commit "message" path...
commit() {
  local msg="$1"; shift
  local p f
  for p in "$@"; do
    [ -e "$p" ] || die "expected file/directory missing: $p"
  done
  while IFS= read -r f; do
    [ -s "$f" ] || die "empty file: $f"
    case "$f" in
      *.sh)  bash -n "$f" || die "shell syntax: $f" ;;
      *.tcl) tcl_check "$f" ;;
    esac
  done < <(find "$@" -type f)
  g add -- "$@"
  if g diff --cached --quiet; then die "refusing to create empty commit: $msg"; fi
  g commit -q -m "$msg" -m "$TRAILERS"
  COMMITS=$((COMMITS+1))
  printf '%02d %s %s\n' "$COMMITS" "$(g rev-parse --short HEAD)" "$msg" | tee -a .git/fpv_commit_record.txt
}

RTL_BASE="rtl/axi4lite_slave_registers.sv rtl/axi4lite_slave_good.sv"
PROT_BASE="properties/axi4lite_protocol_sva.sv properties/axi4lite_reset_properties.sv properties/axi4lite_fpv_top.sv"

# =============================================================================
STAGE="01 initialize"
# =============================================================================
g init -q
g symbolic-ref HEAD refs/heads/main
echo "generated by create_axi4lite_fpv_repo.sh" > .fpv_generated

w .gitignore <<'EOF'
# JasperGold projects, databases, logs
jgproject/
jgproject*/
jgsession*/
build/
obj_dir/
*.jdb
*.fpvdb
*.log
*.jou
*.key
# waveforms
*.vcd
*.fsdb
*.shm/
*.trn
*.dsn
# editors
*.swp
*.swo
*~
.vscode/
.idea/
.DS_Store
EOF

w README.md <<'EOF'
# AXI4-Lite FPV Abstraction Training

Repository under construction. The full guide arrives in the `docs:` commit.
EOF

cp -- "$SELF" create_axi4lite_fpv_repo.sh
chmod +x create_axi4lite_fpv_repo.sh
commit "chore: initialize AXI4-Lite FPV repository" .gitignore .fpv_generated README.md create_axi4lite_fpv_repo.sh

# =============================================================================
STAGE="02 RTL"
# =============================================================================
w rtl/axi4lite_slave_registers.sv <<'EOF'
// Storage and decode blocks of the AXI4-Lite slave. These module boundaries
// are the cutpoint / black-box boundaries used by the abstraction demos.

module axi4lite_addr_decoder #(
  parameter int unsigned NUM_WORDS = 4,
  parameter int unsigned IW = (NUM_WORDS > 1) ? $clog2(NUM_WORDS) : 1
) (
  input  logic [31:0]   addr,
  output logic          hit,
  output logic [IW-1:0] idx
);
  // Word addressed. addr[1:0] is ignored (byte lanes are chosen by WSTRB).
  assign hit = ({2'b00, addr[31:2]} < 32'(NUM_WORDS));
  assign idx = addr[2 +: IW];
endmodule

module axi4lite_regbank #(
  parameter int unsigned NUM_REGS = 4,
  parameter int unsigned IW = (NUM_REGS > 1) ? $clog2(NUM_REGS) : 1
) (
  input  logic          ACLK,
  input  logic          ARESETn,
  input  logic          wr_en,
  input  logic [IW-1:0] wr_idx,
  input  logic [31:0]   wr_data,
  input  logic [3:0]    wr_strb,
  input  logic [IW-1:0] rd_idx,
  output logic [31:0]   rd_data
);
  logic [31:0] regs [NUM_REGS];

  always_ff @(posedge ACLK or negedge ARESETn) begin
    if (!ARESETn) begin
      for (int r = 0; r < NUM_REGS; r++) regs[r] <= '0;
    end else if (wr_en) begin
      for (int b = 0; b < 4; b++)
        if (wr_strb[b]) regs[wr_idx][b*8 +: 8] <= wr_data[b*8 +: 8];
    end
  end

  assign rd_data = (32'(rd_idx) < 32'(NUM_REGS)) ? regs[rd_idx] : 32'h0;
endmodule
EOF

w rtl/axi4lite_slave_good.sv <<'EOF'
// Corrected reference AXI4-Lite slave.
//
// Architecture: SINGLE OUTSTANDING write and SINGLE OUTSTANDING read.
//   * AW and W are accepted independently, in either order or together.
//   * A write commits on the clock edge where the second of AW/W is accepted;
//     BVALID is high in the following cycle and held until BREADY.
//   * No new AW/W is accepted while BVALID is high.
//   * A read samples storage on the AR handshake edge; RVALID is high in the
//     following cycle and held until RREADY.
//   * Same-cycle write commit and read of the same word returns the OLD value.
//   * Word index >= NUM_WORDS: response SLVERR, no write, RDATA = 0.
//   * AxPROT is not implemented (see README limitations).

`ifndef REGBANK_MODULE
  `define REGBANK_MODULE axi4lite_regbank
`endif

module axi4lite_slave_if #(
  parameter int unsigned NUM_WORDS = 4,
  parameter int unsigned IW = (NUM_WORDS > 1) ? $clog2(NUM_WORDS) : 1
) (
  input  logic          ACLK,
  input  logic          ARESETn,
  input  logic          AWVALID,
  output logic          AWREADY,
  input  logic [31:0]   AWADDR,
  input  logic          WVALID,
  output logic          WREADY,
  input  logic [31:0]   WDATA,
  input  logic [3:0]    WSTRB,
  output logic          BVALID,
  input  logic          BREADY,
  output logic [1:0]    BRESP,
  input  logic          ARVALID,
  output logic          ARREADY,
  input  logic [31:0]   ARADDR,
  output logic          RVALID,
  input  logic          RREADY,
  output logic [31:0]   RDATA,
  output logic [1:0]    RRESP,
  // storage side
  output logic          wr_en,
  output logic [IW-1:0] wr_idx,
  output logic [31:0]   wr_data,
  output logic [3:0]    wr_strb,
  output logic [IW-1:0] rd_idx,
  input  logic [31:0]   rd_data
);
  localparam logic [1:0] OKAY = 2'b00, SLVERR = 2'b10;

  logic        aw_pend, w_pend;
  logic [31:0] awaddr_q, wdata_q;
  logic [3:0]  wstrb_q;

  assign AWREADY = ARESETn && !aw_pend && !BVALID;
  assign WREADY  = ARESETn && !w_pend  && !BVALID;
  assign ARREADY = ARESETn && !RVALID;

  wire aw_fire = AWVALID && AWREADY;
  wire w_fire  = WVALID  && WREADY;
  wire b_fire  = BVALID  && BREADY;
  wire ar_fire = ARVALID && ARREADY;
  wire r_fire  = RVALID  && RREADY;

  wire do_write = (aw_pend || aw_fire) && (w_pend || w_fire) && !BVALID;

  logic [31:0] wr_addr;
  logic        wr_hit, rd_hit;
  assign wr_addr = aw_pend ? awaddr_q : AWADDR;
  assign wr_data = w_pend  ? wdata_q  : WDATA;
  assign wr_strb = w_pend  ? wstrb_q  : WSTRB;

  axi4lite_addr_decoder #(.NUM_WORDS(NUM_WORDS)) u_wdec (.addr(wr_addr), .hit(wr_hit), .idx(wr_idx));
  axi4lite_addr_decoder #(.NUM_WORDS(NUM_WORDS)) u_rdec (.addr(ARADDR),  .hit(rd_hit), .idx(rd_idx));

  assign wr_en = do_write && wr_hit;

  always_ff @(posedge ACLK or negedge ARESETn) begin
    if (!ARESETn) begin
      aw_pend <= 1'b0; w_pend <= 1'b0;
      awaddr_q <= '0;  wdata_q <= '0; wstrb_q <= '0;
      BVALID <= 1'b0;  BRESP <= OKAY;
      RVALID <= 1'b0;  RRESP <= OKAY; RDATA <= '0;
    end else begin
      if (aw_fire) awaddr_q <= AWADDR;
      if (w_fire)  begin wdata_q <= WDATA; wstrb_q <= WSTRB; end

      if (do_write) begin
        aw_pend <= 1'b0;
        w_pend  <= 1'b0;
        BVALID  <= 1'b1;
        BRESP   <= wr_hit ? OKAY : SLVERR;
      end else begin
        if (aw_fire) aw_pend <= 1'b1;
        if (w_fire)  w_pend  <= 1'b1;
        if (b_fire)  BVALID  <= 1'b0;
      end

      if (ar_fire) begin
        RVALID <= 1'b1;
        RDATA  <= rd_hit ? rd_data : 32'h0;
        RRESP  <= rd_hit ? OKAY : SLVERR;
      end else if (r_fire) begin
        RVALID <= 1'b0;
      end
    end
  end
endmodule

module axi4lite_slave_good #(
  parameter int unsigned NUM_REGS = 4
) (
  input  logic        ACLK,
  input  logic        ARESETn,
  input  logic        AWVALID,
  output logic        AWREADY,
  input  logic [31:0] AWADDR,
  input  logic        WVALID,
  output logic        WREADY,
  input  logic [31:0] WDATA,
  input  logic [3:0]  WSTRB,
  output logic        BVALID,
  input  logic        BREADY,
  output logic [1:0]  BRESP,
  input  logic        ARVALID,
  output logic        ARREADY,
  input  logic [31:0] ARADDR,
  output logic        RVALID,
  input  logic        RREADY,
  output logic [31:0] RDATA,
  output logic [1:0]  RRESP
);
  localparam int unsigned IW = (NUM_REGS > 1) ? $clog2(NUM_REGS) : 1;
  logic          wr_en;
  logic [IW-1:0] wr_idx, rd_idx;
  logic [31:0]   wr_data, rd_data;
  logic [3:0]    wr_strb;

  axi4lite_slave_if #(.NUM_WORDS(NUM_REGS)) u_if (.*);
  `REGBANK_MODULE   #(.NUM_REGS(NUM_REGS))  u_regs (.*);
endmodule
EOF

w rtl/axi4lite_slave_memory.sv <<'EOF'
// AXI4-Lite slave backed by a word memory. The array is NOT reset: contents are
// unknown until written (this is deliberate, see abstraction/04).
`ifndef MEM_DEPTH
  `define MEM_DEPTH 256
`endif
`ifndef RAM_MODULE
  `define RAM_MODULE axi4lite_ram
`endif

module axi4lite_ram #(
  parameter int unsigned DEPTH = 256,
  parameter int unsigned IW = (DEPTH > 1) ? $clog2(DEPTH) : 1
) (
  input  logic          ACLK,
  input  logic          ARESETn,
  input  logic          wr_en,
  input  logic [IW-1:0] wr_idx,
  input  logic [31:0]   wr_data,
  input  logic [3:0]    wr_strb,
  input  logic [IW-1:0] rd_idx,
  output logic [31:0]   rd_data
);
  logic [31:0] mem [DEPTH];

  always_ff @(posedge ACLK) begin
    if (ARESETn && wr_en)
      for (int b = 0; b < 4; b++)
        if (wr_strb[b]) mem[wr_idx][b*8 +: 8] <= wr_data[b*8 +: 8];
  end

  assign rd_data = mem[rd_idx];
endmodule

module axi4lite_slave_memory #(
  parameter int unsigned DEPTH = `MEM_DEPTH   // power of two
) (
  input  logic        ACLK,
  input  logic        ARESETn,
  input  logic        AWVALID,
  output logic        AWREADY,
  input  logic [31:0] AWADDR,
  input  logic        WVALID,
  output logic        WREADY,
  input  logic [31:0] WDATA,
  input  logic [3:0]  WSTRB,
  output logic        BVALID,
  input  logic        BREADY,
  output logic [1:0]  BRESP,
  input  logic        ARVALID,
  output logic        ARREADY,
  input  logic [31:0] ARADDR,
  output logic        RVALID,
  input  logic        RREADY,
  output logic [31:0] RDATA,
  output logic [1:0]  RRESP
);
  localparam int unsigned IW = (DEPTH > 1) ? $clog2(DEPTH) : 1;
  logic          wr_en;
  logic [IW-1:0] wr_idx, rd_idx;
  logic [31:0]   wr_data, rd_data;
  logic [3:0]    wr_strb;

  axi4lite_slave_if #(.NUM_WORDS(DEPTH)) u_if (.*);
  `RAM_MODULE       #(.DEPTH(DEPTH))     u_ram (.*);
endmodule
EOF

lint axi4lite_slave_good $RTL_BASE
lint axi4lite_slave_memory $RTL_BASE rtl/axi4lite_slave_memory.sv
commit "feat: add synthesizable AXI4-Lite slave RTL" rtl
g tag v0.1-initial-rtl

# =============================================================================
STAGE="03 protocol assertions"
# =============================================================================
w properties/axi4lite_ports.svh <<'EOF'
// Observation port list shared by all checkers bound with .*
  input logic        ACLK,
  input logic        ARESETn,
  input logic        AWVALID,
  input logic        AWREADY,
  input logic [31:0] AWADDR,
  input logic        WVALID,
  input logic        WREADY,
  input logic [31:0] WDATA,
  input logic [3:0]  WSTRB,
  input logic        BVALID,
  input logic        BREADY,
  input logic [1:0]  BRESP,
  input logic        ARVALID,
  input logic        ARREADY,
  input logic [31:0] ARADDR,
  input logic        RVALID,
  input logic        RREADY,
  input logic [31:0] RDATA,
  input logic [1:0]  RRESP,
  input logic [31:0] sym_addr
EOF

w properties/axi4lite_protocol_sva.sv <<'EOF'
// Two modules on purpose:
//   axi4lite_master_assumptions : ONLY assume properties (environment contract)
//   axi4lite_protocol_sva       : ONLY assert properties (slave obligations)

module axi4lite_master_assumptions (
`include "axi4lite_ports.svh"
);
  default clocking @(posedge ACLK); endclocking

  am_aw_hold: assume property (disable iff (!ARESETn)
    AWVALID && !AWREADY |=> AWVALID && $stable(AWADDR));
  am_w_hold: assume property (disable iff (!ARESETn)
    WVALID && !WREADY |=> WVALID && $stable(WDATA) && $stable(WSTRB));
  am_ar_hold: assume property (disable iff (!ARESETn)
    ARVALID && !ARREADY |=> ARVALID && $stable(ARADDR));
  am_reset_quiet: assume property (
    !ARESETn |-> !AWVALID && !WVALID && !ARVALID);
  // No assumption on BREADY/RREADY, on AW/W ordering, or on addresses.
endmodule

module axi4lite_protocol_sva (
`include "axi4lite_ports.svh"
);
  default clocking @(posedge ACLK); endclocking

  wire aw_fire = AWVALID && AWREADY;
  wire w_fire  = WVALID  && WREADY;
  wire b_fire  = BVALID  && BREADY;
  wire ar_fire = ARVALID && ARREADY;
  wire r_fire  = RVALID  && RREADY;

  // Accepted-but-not-yet-responded counts, saturating at 0 and 7.
  function automatic logic [2:0] upd(logic [2:0] c, logic inc, logic dec);
    if (inc && !dec && c != 3'd7) return c + 3'd1;
    if (dec && !inc && c != 3'd0) return c - 3'd1;
    return c;
  endfunction

  logic [2:0] aw_out, w_out, ar_out;
  always_ff @(posedge ACLK or negedge ARESETn) begin
    if (!ARESETn) begin
      aw_out <= '0; w_out <= '0; ar_out <= '0;
    end else begin
      aw_out <= upd(aw_out, aw_fire, b_fire);
      w_out  <= upd(w_out,  w_fire,  b_fire);
      ar_out <= upd(ar_out, ar_fire, r_fire);
    end
  end

  // VALID retention and response payload stability
  a_bvalid_hold:  assert property (disable iff (!ARESETn) BVALID && !BREADY |=> BVALID);
  a_bresp_stable: assert property (disable iff (!ARESETn) BVALID && !BREADY |=> $stable(BRESP));
  a_rvalid_hold:  assert property (disable iff (!ARESETn) RVALID && !RREADY |=> RVALID);
  a_rdata_stable: assert property (disable iff (!ARESETn) RVALID && !RREADY |=> $stable(RDATA));
  a_rresp_stable: assert property (disable iff (!ARESETn) RVALID && !RREADY |=> $stable(RRESP));

  // A response needs its request(s), accepted in an EARLIER cycle
  a_b_requires_aw: assert property (disable iff (!ARESETn) BVALID |-> aw_out != 0);
  a_b_requires_w:  assert property (disable iff (!ARESETn) BVALID |-> w_out  != 0);
  a_r_requires_ar: assert property (disable iff (!ARESETn) RVALID |-> ar_out != 0);

  // Design contract: single outstanding per direction (not an AXI rule)
  a_aw_single: assert property (disable iff (!ARESETn) aw_fire |-> aw_out == 0);
  a_w_single:  assert property (disable iff (!ARESETn) w_fire  |-> w_out  == 0);
  a_ar_single: assert property (disable iff (!ARESETn) ar_fire |-> ar_out == 0);

  // AXI response encodings: EXOKAY is not allowed in AXI4-Lite
  a_bresp_legal: assert property (disable iff (!ARESETn) BVALID |-> BRESP != 2'b01);
  a_rresp_legal: assert property (disable iff (!ARESETn) RVALID |-> RRESP != 2'b01);
endmodule
EOF

w properties/axi4lite_reset_properties.sv <<'EOF'
module axi4lite_reset_properties (
`include "axi4lite_ports.svh"
);
  default clocking @(posedge ACLK); endclocking
  // No "disable iff" here: these describe behaviour DURING reset.
  a_rst_bvalid: assert property (!ARESETn |-> !BVALID);
  a_rst_rvalid: assert property (!ARESETn |-> !RVALID);
  // Design contract (AXI does not require READY low in reset)
  a_rst_ready:  assert property (!ARESETn |-> !AWREADY && !WREADY && !ARREADY);
  // First cycle out of reset: nothing outstanding may survive
  a_rst_exit:   assert property ($rose(ARESETn) |-> !BVALID && !RVALID);
endmodule
EOF

w properties/axi4lite_fpv_top.sv <<'EOF'
// Formal harness. RESETn_tool is the reset given to the proof tool;
// mid_reset is a FREE input so reset can strike with transactions outstanding.
// sym_addr is a free signal used as a symbolic constant by the data checkers.
`ifndef DUT_MODULE
  `define DUT_MODULE axi4lite_slave_good
`endif

module axi4lite_fpv_top (
  input logic        ACLK,
  input logic        RESETn_tool,
  input logic        mid_reset,
  input logic        AWVALID,
  input logic [31:0] AWADDR,
  input logic        WVALID,
  input logic [31:0] WDATA,
  input logic [3:0]  WSTRB,
  input logic        BREADY,
  input logic        ARVALID,
  input logic [31:0] ARADDR,
  input logic        RREADY,
  input logic [31:0] sym_addr
);
  wire         ARESETn = RESETn_tool && !mid_reset;
  logic        AWREADY, WREADY, BVALID, ARREADY, RVALID;
  logic [1:0]  BRESP, RRESP;
  logic [31:0] RDATA;

  `DUT_MODULE u_dut (
    .ACLK, .ARESETn,
    .AWVALID, .AWREADY, .AWADDR,
    .WVALID, .WREADY, .WDATA, .WSTRB,
    .BVALID, .BREADY, .BRESP,
    .ARVALID, .ARREADY, .ARADDR,
    .RVALID, .RREADY, .RDATA, .RRESP
  );

  axi4lite_master_assumptions u_env   (.*);
  axi4lite_protocol_sva       u_proto (.*);
  axi4lite_reset_properties   u_rst   (.*);
endmodule
EOF

w jaspergold/setup.tcl <<'EOF'
# Common JasperGold FPV helpers. Run every script from the repository root.
# VERSION-DEPENDENT: command options differ between JasperGold releases.
# Check "help <command>" in your installation if a command is rejected.

set REPO [pwd]
if {![file exists $REPO/jaspergold/setup.tcl]} {
  error "run JasperGold from the repository root"
}
set RESDIR $REPO/build/results
file mkdir $RESDIR

set RTL_FILES   {rtl/axi4lite_slave_registers.sv rtl/axi4lite_slave_good.sv}
set PROT_FILES  {properties/axi4lite_protocol_sva.sv properties/axi4lite_reset_properties.sv properties/axi4lite_fpv_top.sv}
set PROG_FILES  {forward_progress/forward_progress_counter.sv forward_progress/forward_progress_properties.sv properties/axi4lite_forward_progress.sv}
set DATA_FILES  {data_integrity/symbolic_data_model.sv data_integrity/symbolic_data_properties.sv data_integrity/byte_strobe_properties.sv properties/axi4lite_data_integrity.sv}
set COV_FILES   {properties/axi4lite_coverage.sv}

set PROVE_LIMIT [expr {[info exists env(JG_TIME_LIMIT)] ? $env(JG_TIME_LIMIT) : "30m"}]

# fpv_load top files ?defines? ?extra elaborate args?
proc fpv_load {top files {defines {}} {elab {}}} {
  clear -all
  set dargs {}
  foreach d $defines { lappend dargs +define+$d }
  # one analyze call so that macros and bind statements are seen together
  eval analyze -sv12 +incdir+properties $dargs $files
  eval elaborate -top $top $elab
}

proc fpv_clock_reset {{clk ACLK} {rst RESETn_tool}} {
  clock $clk
  reset -expression "!$rst"
}

proc fpv_prove {} {
  global PROVE_LIMIT
  set_prove_time_limit $PROVE_LIMIT
  prove -all
}

proc fpv_match {name patterns} {
  foreach p $patterns {
    if {[string match "*.$p" $name] || $name eq $p} { return 1 }
  }
  return 0
}

# Compare actual tool statuses against expectations and write a status file.
#   cex         : assertion labels that MUST fail
#   unreachable : cover labels that MUST be unreachable
#   only        : if non-empty, judge just the expected-cex labels (bug runs)
# Writes build/results/<run>.status containing PASS or FAIL.
proc fpv_judge {run {cex {}} {unreachable {}} {only 0}} {
  global RESDIR
  set bad {}
  set seen {}
  set nassert 0
  set fh [open $RESDIR/$run.status w]
  foreach p [get_property_list -include {type {assert cover}}] {
    set type [string tolower [lindex [get_property_info $p -list type] 0]]
    set st   [string tolower [lindex [get_property_info $p -list status] 0]]
    puts $fh "# $type $st $p"
    if {$type eq "assert"} {
      incr nassert
      if {[fpv_match $p $cex]} {
        lappend seen $p
        if {$st ni {cex ar_cex}} { lappend bad "expected cex, got $st: $p" }
      } elseif {!$only && $st ne "proven"} {
        lappend bad "expected proven, got $st: $p"
      }
    } elseif {!$only && ![string match "*:precondition*" $p]} {
      if {[fpv_match $p $unreachable]} {
        if {$st ne "unreachable"} { lappend bad "expected unreachable, got $st: $p" }
      } elseif {$st ne "covered"} {
        lappend bad "expected covered, got $st: $p"
      }
    }
  }
  if {$nassert == 0} { lappend bad "no assertions found" }
  if {[llength $seen] < [llength $cex]} { lappend bad "some expected-cex labels were not found: $cex" }
  foreach b $bad { puts $fh "# MISMATCH $b" }
  set verdict [expr {[llength $bad] ? "FAIL" : "PASS"}]
  puts $fh $verdict
  close $fh
  report -summary
  report -results -file $RESDIR/$run.report -force
  puts "FPV_JUDGE $run : $verdict ([llength $bad] mismatches against expected results)"
  return $verdict
}
EOF

lint axi4lite_fpv_top $RTL_BASE $PROT_BASE
commit "feat: add AXI4-Lite protocol assertions" properties jaspergold/setup.tcl
g tag v0.2-protocol-fpv

# abs_run DIR RUNNAME BODY-from-stdin : writes abstraction/DIR/run.tcl
abs_run() {
  mkdir -p "abstraction/$1"
  { echo "# jg -fpv -batch -tcl abstraction/$1/run.tcl   (from repository root)"
    echo "source jaspergold/setup.tcl"
    cat; } > "abstraction/$1/run.tcl"
}

# =============================================================================
STAGE="04 COI reduction"
# =============================================================================
A=abstraction/01_coi_reduction
w $A/coi_noise_and_props.sv <<'EOF'
// "Noise": state that no AXI property depends on. It sits beside the DUT so we
// can compare a property whose cone includes it with properties whose cone
// does not.
module coi_noise (
`include "axi4lite_ports.svh"
);
  logic [31:0] cycle_cnt, lfsr, wr_beats;
  always_ff @(posedge ACLK or negedge ARESETn)
    if (!ARESETn) begin cycle_cnt <= '0; lfsr <= 32'h1; wr_beats <= '0; end
    else begin
      cycle_cnt <= cycle_cnt + 32'd1;
      lfsr      <= {lfsr[30:0], lfsr[31] ^ lfsr[21] ^ lfsr[1] ^ lfsr[0]};
      if (WVALID && WREADY) wr_beats <= wr_beats + 32'd1;
    end

  // Property whose cone is the noise only: the AXI logic is outside it.
  a_coi_lfsr_nonzero: assert property (@(posedge ACLK) disable iff (!ARESETn) lfsr != 32'h0);
endmodule

module coi_props (
`include "axi4lite_ports.svh"
);
  default clocking @(posedge ACLK); endclocking
  // Write response correctness: cone = write FSM + write decoder
  a_coi_bresp: assert property (disable iff (!ARESETn)
    BVALID && !BREADY |=> BVALID && $stable(BRESP));
  // Read response correctness: cone = read FSM + read data path
  a_coi_rresp: assert property (disable iff (!ARESETn)
    ARVALID && ARREADY |=> RVALID);
  // Register update correctness: cone = write FSM + decoder + register 0
  a_coi_reg0_update: assert property (disable iff (!ARESETn)
    AWVALID && AWREADY && WVALID && WREADY && AWADDR == 32'h0 && WSTRB == 4'hF
    |=> axi4lite_fpv_top.u_dut.u_regs.regs[0] == $past(WDATA));
endmodule

bind axi4lite_fpv_top coi_noise u_coi_noise (.*);
bind axi4lite_fpv_top coi_props u_coi_props (.*);
EOF
abs_run 01_coi_reduction <<'EOF'
fpv_load axi4lite_fpv_top [concat $RTL_FILES $PROT_FILES abstraction/01_coi_reduction/coi_noise_and_props.sv]
fpv_clock_reset
fpv_prove
fpv_judge abs01_coi
# VERSION-DEPENDENT: listing the cone of one property. Verify with
# "help get_design_info"; the GUI alternative is the property COI/design browser.
foreach p [get_property_list -include {name *a_coi_*}] {
  if {[catch {puts "COI flops of $p: [get_design_info -property $p -list flop]"} msg]} {
    puts "COI listing not supported with this syntax: $msg"
  }
}
EOF

# =============================================================================
# common README writer for the nine techniques
# =============================================================================
# readme DIR TITLE  (sections from stdin)
readme() { { echo "# $2"; echo; cat; echo; echo "Run (repository root): \`jg -fpv -batch -tcl abstraction/$1/run.tcl\`"; echo; echo "Proof results stated above are EXPECTED outcomes; confirm them in your tool run."; } > "abstraction/$1/README.md"; }

readme 01_coi_reduction "Cone of Influence (COI) Reduction" <<'EOF'
**Definition.** Only the logic that can affect a property's signals (transitive fan-in, including assumptions) needs to be in its proof.

**Motivation.** Unrelated counters, LFSRs and data paths inflate the nominal state space.

**Concrete model.** `rtl/axi4lite_slave_good.sv` plus 96 bits of noise state (`coi_noise`).

**Abstract model.** None to write: JasperGold applies COI automatically. The demo makes the cone visible.

**Properties.** `a_coi_bresp` (write response), `a_coi_rresp` (read response), `a_coi_reg0_update` (register update), `a_coi_lfsr_nonzero` (noise only).

**Assumptions.** The master assumptions of the harness. Assumptions that mention a signal pull that signal's logic into the cone.

**Expected.** All proven. The AXI property cones exclude `cycle_cnt`, `lfsr`; the LFSR property cone excludes the slave.

**Benefits.** Exact (sound and complete), free, automatic.

**Limitations.** Does not shrink logic that is structurally connected but functionally irrelevant (e.g. 32-bit WDATA in `a_coi_reg0_update`).

**Unsoundness.** None for the reduction itself. A hand-made "COI" done with stopat or black boxes is NOT COI and can add behaviour.

**Debugging / complexity comparison.** Compare per property: flop count in the cone, engine, runtime, trace bound reached. Do not quote a speed-up you did not measure. If an unexpected flop is in a cone, trace it in the schematic/driver view; a wide assumption is the usual cause.
EOF
lint axi4lite_fpv_top $RTL_BASE $PROT_BASE $A/coi_noise_and_props.sv
commit "feat: add COI reduction demonstration" $A

# =============================================================================
STAGE="05 cutpoint"
# =============================================================================
A=abstraction/02_cutpoint_abstraction
w $A/cutpoint_props.sv <<'EOF'
// Cutpoints (applied with stopat in run.tcl):
//   interface <- register bank      : u_dut.u_if.rd_data
//   interface <- address decoder    : u_dut.u_if.wr_hit
// Response generation is what remains and is what we prove.
module cutpoint_props (
`include "axi4lite_ports.svh"
);
  default clocking @(posedge ACLK); endclocking

  // Independent of the cut signals' values: survives any cut.
  a_cp_read_latency: assert property (disable iff (!ARESETn)
    ARVALID && ARREADY |=> RVALID);

  // Needs the register bank relation: fails when rd_data is free.
  a_cp_unwritten_reads_zero: assert property (disable iff (!ARESETn)
    ARVALID && ARREADY && ARADDR == 32'h0 &&
    axi4lite_fpv_top.u_dut.u_regs.regs[0] == 32'h0 |=> RDATA == 32'h0);

  // Needs the decoder relation: fails when wr_hit is free.
  a_cp_bresp_decode: assert property (disable iff (!ARESETn)
    AWVALID && AWREADY && WVALID && WREADY && AWADDR[31:2] < 30'd4
    |=> BRESP == 2'b00);
endmodule

bind axi4lite_fpv_top cutpoint_props u_cp (.*);
EOF
abs_run 02_cutpoint_abstraction <<'EOF'
set files [concat $RTL_FILES $PROT_FILES abstraction/02_cutpoint_abstraction/cutpoint_props.sv]
proc cp_load {files} {
  fpv_load axi4lite_fpv_top $files
}
# 1. concrete: everything proven
cp_load $files
fpv_clock_reset
fpv_prove
fpv_judge abs02a_concrete

# 2. unconstrained cutpoints: two spurious counterexamples expected
cp_load $files
stopat u_dut.u_if.rd_data
stopat u_dut.u_if.wr_hit
fpv_clock_reset
fpv_prove
fpv_judge abs02b_cut {a_cp_unwritten_reads_zero a_cp_bresp_decode}

# 3. cutpoints plus restored relations (guarantees of the cut blocks)
cp_load $files
stopat u_dut.u_if.rd_data
stopat u_dut.u_if.wr_hit
fpv_clock_reset
# These relations are the ASSERTIONS proven by abs02d below (assume/guarantee).
assume -name am_cp_rd0 {u_dut.u_if.rd_idx == 0 && u_dut.u_regs.regs[0] == 0 |-> u_dut.u_if.rd_data == 0}
assume -name am_cp_dec {u_dut.u_if.wr_hit == (u_dut.u_if.wr_addr[31:2] < 4)}
fpv_prove
fpv_judge abs02c_restored

# 4. discharge the assumed relations on the uncut design
cp_load $files
fpv_clock_reset
assert -name a_g_rd0 {u_dut.u_if.rd_idx == 0 && u_dut.u_regs.regs[0] == 0 |-> u_dut.u_if.rd_data == 0}
assert -name a_g_dec {u_dut.u_if.wr_hit == (u_dut.u_if.wr_addr[31:2] < 4)}
fpv_prove
fpv_judge abs02d_guarantee
EOF
readme 02_cutpoint_abstraction "Cutpoint Abstraction" <<'EOF'
**Definition.** Disconnect a signal from its driver and let it take any value in any cycle.

**Motivation.** Remove the logic behind the signal (decoder, register bank, wide arithmetic) while proving control behaviour.

**Concrete model.** The reference slave. **Abstract configuration.** `stopat u_dut.u_if.rd_data` (register bank / response boundary) and `stopat u_dut.u_if.wr_hit` (decoder / response boundary). The AXI interface / decoder boundary can be cut the same way at `u_dut.u_if.wr_addr`.

**Cutpoint signals and contracts.**

| Cutpoint | Free behaviour introduced | Restoring relation | Discharged by |
|---|---|---|---|
| `rd_data` | any read data | empty register 0 reads 0 | `a_g_rd0` |
| `wr_hit` | decode flips randomly | `wr_hit == (index < 4)` | `a_g_dec` |

**Properties and expected results.**

| Run | `a_cp_read_latency` | `a_cp_unwritten_reads_zero` | `a_cp_bresp_decode` |
|---|---|---|---|
| concrete | proven | proven | proven |
| cut, unconstrained | proven | CEX (spurious) | CEX (spurious) |
| cut + relations | proven | proven | proven |

**Assumptions.** Master assumptions; in run 3 the two restoring relations, each proven as an assertion in run 4. Never assume a relation you have not proven or justified.

**Benefits.** Large cone reduction; over-approximation, so a safety PROOF on the cut design holds on the original (provided the added assumptions are true of the original).

**Limitations.** Counterexamples may be spurious. Covers reached on a cut design may be unreachable in the real one. Liveness results need extra care.

**Unsoundness.** Only through the restoring assumptions: a wrong or circular assumption removes real behaviour.

**Debugging.** In the CEX, plot the cut signal and what its removed driver would have produced. If they differ, add the weakest relation that excludes that difference, prove it, rerun.
EOF
lint axi4lite_fpv_top $RTL_BASE $PROT_BASE $A/cutpoint_props.sv
commit "feat: add cutpoint abstraction demonstration" $A

# =============================================================================
STAGE="06 black box"
# =============================================================================
A=abstraction/03_blackbox_abstraction
w $A/regbank_abstract.sv <<'EOF'
// Behavioural replacement for axi4lite_regbank: exactly ONE register is kept
// (tracked_idx, a symbolic constant); every other read is arbitrary.
// tracked_idx and free_data are intentionally undriven: the formal tool treats
// them as free signals (a simulator would not).
module axi4lite_regbank_abstract #(
  parameter int unsigned NUM_REGS = 4,
  parameter int unsigned IW = (NUM_REGS > 1) ? $clog2(NUM_REGS) : 1
) (
  input  logic          ACLK,
  input  logic          ARESETn,
  input  logic          wr_en,
  input  logic [IW-1:0] wr_idx,
  input  logic [31:0]   wr_data,
  input  logic [3:0]    wr_strb,
  input  logic [IW-1:0] rd_idx,
  output logic [31:0]   rd_data
);
  logic [IW-1:0] tracked_idx;   // free, held stable by assumption
  logic [31:0]   free_data;     // free every cycle
  logic [31:0]   tracked_q;

  am_tracked_stable: assume property (@(posedge ACLK) 1'b1 |=> $stable(tracked_idx));

  always_ff @(posedge ACLK or negedge ARESETn)
    if (!ARESETn) tracked_q <= '0;
    else if (wr_en && wr_idx == tracked_idx)
      for (int b = 0; b < 4; b++)
        if (wr_strb[b]) tracked_q[b*8 +: 8] <= wr_data[b*8 +: 8];

  assign rd_data = (rd_idx == tracked_idx) ? tracked_q : free_data;
endmodule
EOF
w $A/blackbox_props.sv <<'EOF'
module blackbox_props (
`include "axi4lite_ports.svh"
);
  default clocking @(posedge ACLK); endclocking
  // Provable with a black-boxed register bank: depends on the interface only.
  a_bb_rvalid_after_ar: assert property (disable iff (!ARESETn)
    ARVALID && ARREADY |=> RVALID);
  // NOT safely provable with an arbitrary black box: depends on storage.
  logic never_written;
  always_ff @(posedge ACLK or negedge ARESETn)
    if (!ARESETn) never_written <= 1'b1;
    else if (WVALID && WREADY) never_written <= 1'b0;
  a_bb_reset_value: assert property (disable iff (!ARESETn)
    never_written && ARVALID && ARREADY && ARADDR == sym_addr && sym_addr < 32'd16
    |=> RDATA == 32'h0);
endmodule

bind axi4lite_fpv_top blackbox_props u_bb (.*);
EOF
abs_run 03_blackbox_abstraction <<'EOF'
set files [concat $RTL_FILES $PROT_FILES abstraction/03_blackbox_abstraction/regbank_abstract.sv abstraction/03_blackbox_abstraction/blackbox_props.sv]
# 1. pure black box: outputs arbitrary
fpv_load axi4lite_fpv_top $files {} {-bbox_m axi4lite_regbank}
fpv_clock_reset
assume -name am_sym_stable {##1 $stable(sym_addr)}
fpv_prove
fpv_judge abs03a_blackbox {a_bb_reset_value}

# 2. behavioural abstract model that preserves one symbolic register
fpv_load axi4lite_fpv_top $files {REGBANK_MODULE=axi4lite_regbank_abstract}
# make the intentionally undriven signals explicitly free
stopat u_dut.u_regs.tracked_idx
stopat u_dut.u_regs.free_data
fpv_clock_reset
assume -name am_sym_stable {##1 $stable(sym_addr)}
assume -name am_track {u_dut.u_regs.tracked_idx == sym_addr[3:2]}
fpv_prove
fpv_judge abs03b_behavioural
EOF
readme 03_blackbox_abstraction "Black-Box Abstraction" <<'EOF'
**Definition.** Remove a module's implementation. Its outputs become free unless a behavioural model or constraints replace it.

**Motivation.** Large register files, RAMs and third-party IP dominate state count.

**Concrete model.** `axi4lite_regbank`. **Abstract models.** (a) `elaborate -bbox_m axi4lite_regbank`; (b) `axi4lite_regbank_abstract`, one symbolic register kept exactly.

**Properties and expected results.**

| Property | black box | behavioural model |
|---|---|---|
| `a_bb_rvalid_after_ar` (interface only) | proven | proven |
| `a_bb_reset_value` (needs storage) | CEX, cannot be concluded | proven |

**Why arbitrary outputs mislead.** The CEX shows non-zero read data from a bank that was never written: impossible in the real design. In the other direction, a cover such as "read returns 0xDEADBEEF without a write" becomes reachable and means nothing. And any assumption added on black-box outputs to silence the CEX can hide a real bug inside the box, which is now verified by nobody.

**Assumptions.** `sym_addr` and `tracked_idx` stable and equal (model b).

**Benefits.** State removed entirely (4x32 flops to 32 here; far more for real memories).

**Limitations.** The box itself needs its own verification. The behavioural model must be shown to over-approximate the real block for the tracked behaviour.

**Unsoundness.** A behavioural model that is more restrictive than the RTL (e.g. cannot ever corrupt other registers when the property depends on that) gives false proofs.

**Debugging.** On a CEX, check whether the offending value originates at a box output. If yes, replay on the concrete design before blaming the DUT.
EOF
lint axi4lite_fpv_top $RTL_BASE $PROT_BASE $A/regbank_abstract.sv $A/blackbox_props.sv
lint axi4lite_fpv_top +define+REGBANK_MODULE=axi4lite_regbank_abstract $RTL_BASE $PROT_BASE $A/regbank_abstract.sv $A/blackbox_props.sv
commit "feat: add black-box abstraction demonstration" $A

# =============================================================================
STAGE="07 memory"
# =============================================================================
A=abstraction/04_memory_abstraction
w $A/ram_symbolic.sv <<'EOF'
// Symbolic-address memory: one word stored exactly (address chosen freely by
// the tool), all other words arbitrary. Contents are not reset, like the RAM.
module axi4lite_ram_symbolic #(
  parameter int unsigned DEPTH = 256,
  parameter int unsigned IW = (DEPTH > 1) ? $clog2(DEPTH) : 1
) (
  input  logic          ACLK,
  input  logic          ARESETn,
  input  logic          wr_en,
  input  logic [IW-1:0] wr_idx,
  input  logic [31:0]   wr_data,
  input  logic [3:0]    wr_strb,
  input  logic [IW-1:0] rd_idx,
  output logic [31:0]   rd_data
);
  logic [IW-1:0] tracked_idx;   // free symbolic constant
  logic [31:0]   free_data;     // free
  logic [31:0]   word_q;        // no reset: arbitrary until written

  am_tracked_stable: assume property (@(posedge ACLK) 1'b1 |=> $stable(tracked_idx));

  always_ff @(posedge ACLK)
    if (ARESETn && wr_en && wr_idx == tracked_idx)
      for (int b = 0; b < 4; b++)
        if (wr_strb[b]) word_q[b*8 +: 8] <= wr_data[b*8 +: 8];

  assign rd_data = (rd_idx == tracked_idx) ? word_q : free_data;
endmodule
EOF
w $A/mem_top.sv <<'EOF'
module mem_top (
  input logic        ACLK,
  input logic        RESETn_tool,
  input logic        mid_reset,
  input logic        AWVALID,
  input logic [31:0] AWADDR,
  input logic        WVALID,
  input logic [31:0] WDATA,
  input logic [3:0]  WSTRB,
  input logic        BREADY,
  input logic        ARVALID,
  input logic [31:0] ARADDR,
  input logic        RREADY,
  input logic [31:0] sym_addr
);
  wire         ARESETn = RESETn_tool && !mid_reset;
  logic        AWREADY, WREADY, BVALID, ARREADY, RVALID;
  logic [1:0]  BRESP, RRESP;
  logic [31:0] RDATA;

  axi4lite_slave_memory u_dut (
    .ACLK, .ARESETn,
    .AWVALID, .AWREADY, .AWADDR, .WVALID, .WREADY, .WDATA, .WSTRB,
    .BVALID, .BREADY, .BRESP, .ARVALID, .ARREADY, .ARADDR,
    .RVALID, .RREADY, .RDATA, .RRESP);

  axi4lite_master_assumptions u_env (.*);
  mem_props                   u_mem (.*);
endmodule
EOF
w $A/mem_props.sv <<'EOF'
`ifndef MEM_DEPTH
  `define MEM_DEPTH 256
`endif
// Reference for ONE symbolic word. "known" marks bytes written since reset;
// only known bytes may be compared (uninitialised memory is unconstrained).
module mem_props (
`include "axi4lite_ports.svh"
);
  default clocking @(posedge ACLK); endclocking

  am_sym_stable: assume property (1'b1 |=> $stable(sym_addr));
  am_sym_legal:  assume property (sym_addr[1:0] == 2'b00 && sym_addr[31:2] < 30'(`MEM_DEPTH));

  logic        aw_h, w_h;
  logic [31:0] aw_a, w_d;
  logic [3:0]  w_s, known, exp_known;
  logic [31:0] ref_d, exp_d;
  logic        chk;

  wire aw_fire = AWVALID && AWREADY, w_fire = WVALID && WREADY;
  wire ar_fire = ARVALID && ARREADY, r_fire = RVALID && RREADY;
  wire commit  = (aw_h || aw_fire) && (w_h || w_fire);
  wire [31:0] c_addr = aw_h ? aw_a : AWADDR;
  wire [31:0] c_data = w_h  ? w_d  : WDATA;
  wire [3:0]  c_strb = w_h  ? w_s  : WSTRB;
  wire c_sel = commit && c_addr[31:2] == sym_addr[31:2];

  always_ff @(posedge ACLK or negedge ARESETn)
    if (!ARESETn) begin
      aw_h <= 0; w_h <= 0; aw_a <= '0; w_d <= '0; w_s <= '0;
      known <= '0; ref_d <= '0; chk <= 0; exp_d <= '0; exp_known <= '0;
    end else begin
      if (aw_fire) aw_a <= AWADDR;
      if (w_fire)  begin w_d <= WDATA; w_s <= WSTRB; end
      aw_h <= commit ? 1'b0 : (aw_h || aw_fire);
      w_h  <= commit ? 1'b0 : (w_h  || w_fire);
      if (c_sel)
        for (int b = 0; b < 4; b++)
          if (c_strb[b]) begin ref_d[b*8 +: 8] <= c_data[b*8 +: 8]; known[b] <= 1'b1; end
      if (ar_fire) begin
        chk <= ARADDR[31:2] == sym_addr[31:2];
        exp_d <= ref_d; exp_known <= known;     // read-before-write on a tie
      end else if (r_fire) chk <= 0;
    end

  for (genvar b = 0; b < 4; b++) begin : g_lane
    a_mem_raw: assert property (disable iff (!ARESETn)
      RVALID && chk && exp_known[b] |-> RDATA[b*8 +: 8] == exp_d[b*8 +: 8]);
  end

  c_mem_partial_then_read: cover property (disable iff (!ARESETn) RVALID && chk && exp_known == 4'b0101);
  c_mem_full_read:         cover property (disable iff (!ARESETn) RVALID && chk && exp_known == 4'hF);
  c_mem_same_cycle_rw:     cover property (disable iff (!ARESETn) c_sel && ar_fire && ARADDR[31:2] == sym_addr[31:2]);
  c_mem_uninit_read:       cover property (disable iff (!ARESETn) RVALID && chk && exp_known == 4'h0);

`ifdef MEM_UNINIT_DEMO
  // WRONG on purpose: assumes memory powers up as zero. Expected CEX.
  a_mem_uninit_is_zero: assert property (disable iff (!ARESETn)
    RVALID && chk && exp_known == 4'h0 |-> RDATA == 32'h0);
`endif
endmodule
EOF
abs_run 04_memory_abstraction <<'EOF'
set files [concat $RTL_FILES rtl/axi4lite_slave_memory.sv properties/axi4lite_protocol_sva.sv abstraction/04_memory_abstraction/ram_symbolic.sv abstraction/04_memory_abstraction/mem_props.sv abstraction/04_memory_abstraction/mem_top.sv]
# 1. reduced representative memory (4 words)
fpv_load mem_top $files {MEM_DEPTH=4}
fpv_clock_reset
fpv_prove
fpv_judge abs04a_reduced

# 2. full 256-word address space with symbolic-address memory
fpv_load mem_top $files {MEM_DEPTH=256 RAM_MODULE=axi4lite_ram_symbolic}
# make the intentionally undriven signals explicitly free
stopat u_dut.u_ram.tracked_idx
stopat u_dut.u_ram.free_data
fpv_clock_reset
assume -name am_track {u_dut.u_ram.tracked_idx == sym_addr[9:2]}
fpv_prove
fpv_judge abs04b_symbolic

# 3. uninitialised memory: the wrong expectation must fail
fpv_load mem_top $files {MEM_DEPTH=4 MEM_UNINIT_DEMO}
fpv_clock_reset
fpv_prove
fpv_judge abs04c_uninit {a_mem_uninit_is_zero}
EOF
readme 04_memory_abstraction "Memory Abstraction" <<'EOF'
**Definition.** Replace a large array with a smaller or partial model that keeps the relations data proofs need.

**Motivation.** 256x32 bits is 8192 state bits; the data property concerns one word.

**Concrete model.** `axi4lite_slave_memory` with `axi4lite_ram`.

**Abstract models.** (a) reduced depth, `MEM_DEPTH=4`; (b) `axi4lite_ram_symbolic`: one word at a symbolic index, others arbitrary.

**Properties.** `a_mem_raw` per byte lane (read-after-write, partial write); covers for partial write, full read, same-cycle read/write (old value defined), uninitialised read.

**Memory initialisation.** The RAM is not reset. The reference marks bytes `known` once written since reset and compares only those. After a mid-run reset the reference forgets (conservative) although the RAM retains data.

**Assumptions.** `sym_addr` stable, aligned, in range; `tracked_idx` equal to it.

**Expected.** runs a and b: `a_mem_raw` proven, covers hit. Run c: `a_mem_uninit_is_zero` CEX (the expectation is wrong, not the DUT).

**Benefits.** (b) is independent of depth in state bits (the address logic still scales logarithmically).

**Limitations.** (a) cannot find bugs that need more words or high address bits (aliasing at word 128). (b) proves single-address properties only; ordering between two addresses needs two tracked words.

**Unsoundness.** (a) is an UNDER-approximation of the address space: it is not a proof for depth 256 without a separate argument (parametric symmetry, checked decoder). (b) over-approximates, so its safety proofs transfer, given the single-address property form.

**Debugging.** Confirm `tracked_idx == sym_addr` in the trace; a mismatch means the connecting assumption is missing and the CEX is spurious.
EOF
lint mem_top +define+MEM_DEPTH=4 $RTL_BASE rtl/axi4lite_slave_memory.sv properties/axi4lite_protocol_sva.sv $A/ram_symbolic.sv $A/mem_props.sv $A/mem_top.sv
lint mem_top +define+RAM_MODULE=axi4lite_ram_symbolic $RTL_BASE rtl/axi4lite_slave_memory.sv properties/axi4lite_protocol_sva.sv $A/ram_symbolic.sv $A/mem_props.sv $A/mem_top.sv
commit "feat: add memory abstraction demonstration" $A

# =============================================================================
STAGE="08 data"
# =============================================================================
A=abstraction/05_data_abstraction
w $A/data_class_model.sv <<'EOF'
// Abstract data domain: ZERO, ALL-ONES, OTHER  (NON-ZERO = ONES or OTHER).
// The abstract value of register 0 is a SET of possible classes, which makes
// partial writes sound: when unsure, the set grows.
module data_class_model (
`include "axi4lite_ports.svh"
);
  default clocking @(posedge ACLK); endclocking

  function automatic logic [2:0] cls(logic [31:0] d);   // {other, ones, zero}
    if (d == 32'h0)         return 3'b001;
    if (d == 32'hFFFF_FFFF) return 3'b010;
    return 3'b100;
  endfunction

  logic       aw_h, w_h;
  logic [31:0] aw_a, w_d;
  logic [3:0]  w_s;
  logic [2:0]  abs0, exp_set;
  logic        chk;

  wire aw_fire = AWVALID && AWREADY, w_fire = WVALID && WREADY;
  wire ar_fire = ARVALID && ARREADY;
  wire commit  = (aw_h || aw_fire) && (w_h || w_fire);
  wire [31:0] c_addr = aw_h ? aw_a : AWADDR;
  wire [31:0] c_data = w_h ? w_d : WDATA;
  wire [3:0]  c_strb = w_h ? w_s : WSTRB;

  always_ff @(posedge ACLK or negedge ARESETn)
    if (!ARESETn) begin
      aw_h <= 0; w_h <= 0; aw_a <= '0; w_d <= '0; w_s <= '0;
      abs0 <= 3'b001; chk <= 0; exp_set <= '0;
    end else begin
      if (aw_fire) aw_a <= AWADDR;
      if (w_fire)  begin w_d <= WDATA; w_s <= WSTRB; end
      aw_h <= commit ? 1'b0 : (aw_h || aw_fire);
      w_h  <= commit ? 1'b0 : (w_h  || w_fire);
      if (commit && c_addr[31:2] == 30'd0) begin
        if (c_strb == 4'hF)      abs0 <= cls(c_data);
        else if (c_strb != 4'h0) abs0 <= 3'b111;       // over-approximate
      end
      if (ar_fire) begin chk <= ARADDR[31:2] == 30'd0; exp_set <= abs0; end
      else if (RVALID && RREADY) chk <= 0;
    end

  a_da_class_sound: assert property (disable iff (!ARESETn)
    RVALID && chk |-> (cls(RDATA) & exp_set) != 3'b000);
  c_da_zero:  cover property (disable iff (!ARESETn) RVALID && chk && cls(RDATA) == 3'b001);
  c_da_ones:  cover property (disable iff (!ARESETn) RVALID && chk && cls(RDATA) == 3'b010);
  c_da_other: cover property (disable iff (!ARESETn) RVALID && chk && cls(RDATA) == 3'b100);
  c_da_precision_lost: cover property (disable iff (!ARESETn) RVALID && chk && exp_set == 3'b111);
endmodule

bind axi4lite_fpv_top data_class_model u_da (.*);
EOF
abs_run 05_data_abstraction <<'EOF'
set base [concat $RTL_FILES $PROT_FILES abstraction/05_data_abstraction/data_class_model.sv]
fpv_load axi4lite_fpv_top $base
fpv_clock_reset
fpv_prove
fpv_judge abs05a_class

# Data restricted to the representative values: smaller search, WEAKER claim.
fpv_load axi4lite_fpv_top $base
fpv_clock_reset
assume -name am_da_repr {WDATA inside {32'h0, 32'hFFFFFFFF, 32'hA5A5A5A5}}
fpv_prove
fpv_judge abs05b_restricted
EOF
readme 05_data_abstraction "Data Abstraction" <<'EOF'
**Definition.** Replace exact values by classes (zero, all ones, other; non-zero is the union of the last two).

**Motivation.** Control behaviour rarely depends on all 2^32 data values.

**Concrete model.** The slave's 32-bit data path. **Abstract model.** `data_class_model`: a 3-bit set of possible classes for register 0.

**Property.** `a_da_class_sound`: the class of the read data is within the predicted set.

**Assumptions.** Run a: none beyond the protocol. Run b restricts WDATA to three representatives; that is a CONSTRAINT (under-approximation), not an abstraction.

**Expected.** Proven in both; covers hit, including `c_da_precision_lost` (partial write makes the abstract value uninformative).

| Property | Data abstraction OK? |
|---|---|
| handshake, response retention, ordering | yes |
| reset value is zero | yes |
| zero strobe leaves value class unchanged | yes |
| byte-lane steering, WSTRB correctness | **no** - needs exact bits |
| read returns exactly the written word | **no** - use symbolic data (`data_integrity/`) |
| address decode | **no** |

**Benefits.** Small domain, readable counterexamples.

**Limitations.** Swapping two "other" values, reversing byte lanes, or returning the wrong register with the same class all pass.

**Unsoundness.** The set-valued model is sound but weak. Restricting inputs (run b) can hide data-dependent bugs entirely.

**Debugging.** If `a_da_class_sound` fails, compare `exp_set` with the concrete bytes; if the set is too small for a legal partial write, the transfer function is wrong.
EOF
lint axi4lite_fpv_top $RTL_BASE $PROT_BASE $A/data_class_model.sv
commit "feat: add data abstraction demonstration" $A

# =============================================================================
STAGE="09 FSM"
# =============================================================================
A=abstraction/06_fsm_abstraction
w $A/fsm_abstraction.sv <<'EOF'
// Concrete write-collection FSM. With FSM_BUG defined it has an illegal arc
// HAVE_AW -> HAVE_W (the accepted address is silently forgotten).
module wr_fsm_concrete (
  input  logic       ACLK,
  input  logic       ARESETn,
  input  logic       aw_fire,
  input  logic       w_fire,
  input  logic       b_fire,
  output logic [1:0] state
);
  localparam logic [1:0] IDLE = 2'd0, HAVE_AW = 2'd1, HAVE_W = 2'd2, RESP = 2'd3;
  always_ff @(posedge ACLK or negedge ARESETn)
    if (!ARESETn) state <= IDLE;
    else case (state)
      IDLE:    if (aw_fire && w_fire) state <= RESP;
               else if (aw_fire)      state <= HAVE_AW;
               else if (w_fire)       state <= HAVE_W;
      HAVE_AW: if (w_fire)            state <= RESP;
`ifdef FSM_BUG
               else if (aw_fire)      state <= HAVE_W;   // illegal arc
`endif
      HAVE_W:  if (aw_fire)           state <= RESP;
      default: if (b_fire)            state <= IDLE;
    endcase
endmodule

module fsm_abs_top (
  input logic ACLK,
  input logic RESETn_tool,
  input logic aw_fire,
  input logic w_fire,
  input logic b_fire
);
  default clocking @(posedge ACLK); endclocking
  wire ARESETn = RESETn_tool;
  logic [1:0] state;
  wr_fsm_concrete u_fsm (.*);

  // Grouped (abstract) view: HAVE_AW and HAVE_W merge into COLLECT
  typedef enum logic [1:0] {A_IDLE, A_COLLECT, A_RESP} astate_e;
  astate_e a;
  assign a = (state == 2'd0) ? A_IDLE : (state == 2'd3) ? A_RESP : A_COLLECT;

  // Environment: matches the READY behaviour of the slave. The second AW in
  // HAVE_AW is left legal on purpose so that the buggy arc is stimulated.
  am_resp:   assume property (state == 2'd3 |-> !aw_fire && !w_fire);
  am_b:      assume property (state != 2'd3 |-> !b_fire);
  am_have_w: assume property (state == 2'd2 |-> !w_fire);

  a_abs_idle:    assert property (disable iff (!ARESETn) a == A_IDLE    |=> a inside {A_IDLE, A_COLLECT, A_RESP});
  a_abs_collect: assert property (disable iff (!ARESETn) a == A_COLLECT |=> a inside {A_COLLECT, A_RESP});
  a_abs_resp:    assert property (disable iff (!ARESETn) a == A_RESP    |=> a inside {A_RESP, A_IDLE});

  a_con_have_aw: assert property (disable iff (!ARESETn) state == 2'd1 |=> state inside {2'd1, 2'd3});
  a_con_have_w:  assert property (disable iff (!ARESETn) state == 2'd2 |=> state inside {2'd2, 2'd3});

  c_fsm_aw_first: cover property (disable iff (!ARESETn) state == 2'd1 && w_fire);
  c_fsm_w_first:  cover property (disable iff (!ARESETn) state == 2'd2 && aw_fire);
endmodule
EOF
abs_run 06_fsm_abstraction <<'EOF'
set files abstraction/06_fsm_abstraction/fsm_abstraction.sv
fpv_load fsm_abs_top $files
fpv_clock_reset
fpv_prove
fpv_judge abs06a_good

fpv_load fsm_abs_top $files {FSM_BUG}
fpv_clock_reset
fpv_prove
# abstract (grouped) assertions still pass: only the concrete one fails
fpv_judge abs06b_hidden {a_con_have_aw}
EOF
readme 06_fsm_abstraction "FSM Abstraction" <<'EOF'
**Definition.** Merge states into groups and drop states a property cannot observe.

**Motivation.** Fewer states and simpler transition properties.

**Concrete model.** `wr_fsm_concrete` (IDLE, HAVE_AW, HAVE_W, RESP). **Abstract model.** IDLE, COLLECT, RESP.

```mermaid
stateDiagram-v2
  IDLE --> HAVE_AW: AW only
  IDLE --> HAVE_W: W only
  IDLE --> RESP: AW and W
  HAVE_AW --> RESP: W
  HAVE_W --> RESP: AW
  RESP --> IDLE: B handshake
  HAVE_AW --> HAVE_W: FSM_BUG (illegal)
```

**Properties.** Legal-transition preservation at both levels; illegal-transition detection at concrete level.

**Assumptions.** Responses only in RESP; no new request in RESP; no second W in HAVE_W.

**Removal of irrelevant states.** For a property about B-channel retention only RESP vs not-RESP matters; the read FSM is irrelevant and falls out of the cone.

**Expected.** Run a: all proven. Run b (`FSM_BUG`): `a_abs_*` still proven, `a_con_have_aw` CEX.

**Benefits.** Compact reachable-state argument.

**Limitations / unsoundness.** Any violation between two states of the same group is invisible. Group only states whose differences the property cannot distinguish, and keep a concrete-level check for intra-group arcs.

**Debugging.** Plot `state` and the grouped `a` together; an abstract stutter with a concrete change is where hidden bugs live.
EOF
lint fsm_abs_top $A/fsm_abstraction.sv
lint fsm_abs_top +define+FSM_BUG $A/fsm_abstraction.sv
commit "feat: add FSM abstraction demonstration" $A

# =============================================================================
STAGE="10 environment"
# =============================================================================
A=abstraction/07_environment_abstraction
w $A/env_overconstraint.sv <<'EOF'
// DELIBERATELY WRONG assumptions. Never include this in a sign-off run.
module env_overconstraint (
`include "axi4lite_ports.svh"
);
  default clocking @(posedge ACLK); endclocking
`ifdef OVERCONSTRAIN_BREADY
  // "the master is always ready" - removes all B backpressure
  am_bad_bready: assume property (disable iff (!ARESETn) BVALID |-> BREADY);
`endif
`ifdef OVERCONSTRAIN_AWW
  // "address and data always come together"
  am_bad_aww: assume property (disable iff (!ARESETn) AWVALID == WVALID);
`endif
  // Covers that expose the over-constraint
  c_env_b_backpressure: cover property (disable iff (!ARESETn) BVALID && !BREADY);
  c_env_aw_before_w:    cover property (disable iff (!ARESETn) AWVALID && AWREADY && !WVALID);
endmodule

bind axi4lite_fpv_top env_overconstraint u_oc (.*);
EOF
abs_run 07_environment_abstraction <<'EOF'
set oc abstraction/07_environment_abstraction/env_overconstraint.sv
set bug03 {rtl/axi4lite_slave_buggy.sv bugs/bug03_bvalid_not_held.sv}

# legal environment: the bug is found
fpv_load axi4lite_fpv_top [concat $RTL_FILES $bug03 $PROT_FILES $oc] {DUT_MODULE=bug03_bvalid_not_held}
fpv_clock_reset
fpv_prove
fpv_judge abs07a_legal_env {a_bvalid_hold} {} 1

# over-constrained: the same buggy slave now "passes" a_bvalid_hold
fpv_load axi4lite_fpv_top [concat $RTL_FILES $bug03 $PROT_FILES $oc] {DUT_MODULE=bug03_bvalid_not_held OVERCONSTRAIN_BREADY}
fpv_clock_reset
prove -all
set st [get_property_info axi4lite_fpv_top.u_proto.a_bvalid_hold -list status]
set cv [get_property_info axi4lite_fpv_top.u_oc.c_env_b_backpressure -list status]
set ok [expr {[string match -nocase *proven* $st] && [string match -nocase *unreachable* $cv]}]
set fh [open $RESDIR/abs07b_overconstrained.status w]
puts $fh "# a_bvalid_hold=$st cover=$cv"
puts $fh [expr {$ok ? "PASS" : "FAIL"}]
close $fh
EOF
readme 07_environment_abstraction "Environment Abstraction" <<'EOF'
**Definition.** Model the AXI master as the set of all behaviours satisfying assumptions.

**Motivation.** Replaces a master implementation with a more general one.

**Assumptions** (module `axi4lite_master_assumptions`, nothing else assumes anything):

| Assumption | Meaning |
|---|---|
| `am_aw_hold`, `am_w_hold`, `am_ar_hold` | VALID retention and payload stability under backpressure |
| `am_reset_quiet` | VALIDs low in reset |

Legal sequencing: AXI4-Lite lets AW and W arrive in any order and the slave back-pressures further requests, so no sequencing assumption is needed. **Assertions** live in separate modules and constrain nothing.

**Concrete model.** Any specific master. **Abstract model.** The free inputs plus the four assumptions.

**Over-constraint demonstration.**

| Run | `a_bvalid_hold` on bug03 | `c_env_b_backpressure` |
|---|---|---|
| legal environment | CEX (bug found) | covered |
| `OVERCONSTRAIN_BREADY` | proven (**false confidence**) | unreachable |

Also try `OVERCONSTRAIN_AWW` with `bugs/bug02_aw_w_ordering.sv`: the ordering bug disappears and `c_env_aw_before_w` becomes unreachable.

**Benefits.** Exhaustive master behaviour. **Limitations.** Assumptions are unverified here; prove them as assertions on the real master or at integration.

**Unsoundness.** Over-constraint hides bugs; under-constraint gives false failures.

**Debugging.** For a false failure find the illegal master behaviour in the CEX and add the narrowest assumption citing the protocol rule. After every new assumption rerun covers and conflict/vacuity analysis.
EOF
lint axi4lite_fpv_top $RTL_BASE $PROT_BASE $A/env_overconstraint.sv
lint axi4lite_fpv_top +define+OVERCONSTRAIN_BREADY +define+OVERCONSTRAIN_AWW $RTL_BASE $PROT_BASE $A/env_overconstraint.sv
commit "feat: add environment abstraction demonstration" $A

# =============================================================================
STAGE="11 transaction level"
# =============================================================================
A=abstraction/08_transaction_abstraction
w $A/txn_abstraction.sv <<'EOF'
// Only four events survive: write accepted / completed, read accepted /
// completed. Nothing here looks at VALID without READY.
module txn_abstraction (
`include "axi4lite_ports.svh"
);
  default clocking @(posedge ACLK); endclocking
  wire aw_fire = AWVALID && AWREADY, w_fire = WVALID && WREADY;
  wire b_fire = BVALID && BREADY, ar_fire = ARVALID && ARREADY, r_fire = RVALID && RREADY;

  logic aw_h, w_h, wr_open, rd_open;
  wire  wr_accepted  = (aw_h || aw_fire) && (w_h || w_fire);
  wire  wr_completed = b_fire;
  wire  rd_accepted  = ar_fire;
  wire  rd_completed = r_fire;

  always_ff @(posedge ACLK or negedge ARESETn)
    if (!ARESETn) begin aw_h <= 0; w_h <= 0; wr_open <= 0; rd_open <= 0; end
    else begin
      aw_h <= wr_accepted ? 1'b0 : (aw_h || aw_fire);
      w_h  <= wr_accepted ? 1'b0 : (w_h  || w_fire);
      wr_open <= wr_accepted || (wr_open && !wr_completed);
      rd_open <= rd_accepted || (rd_open && !rd_completed);
    end

  a_txn_wr_order:  assert property (disable iff (!ARESETn) wr_completed |-> wr_open);
  a_txn_rd_order:  assert property (disable iff (!ARESETn) rd_completed |-> rd_open);
  a_txn_wr_single: assert property (disable iff (!ARESETn) wr_accepted |-> !wr_open);
  a_txn_rd_single: assert property (disable iff (!ARESETn) rd_accepted |-> !rd_open);
  c_txn_wr: cover property (disable iff (!ARESETn) wr_completed);
  c_txn_rd: cover property (disable iff (!ARESETn) rd_completed);
endmodule

bind axi4lite_fpv_top txn_abstraction u_txn (.*);
EOF
abs_run 08_transaction_abstraction <<'EOF'
set t abstraction/08_transaction_abstraction/txn_abstraction.sv
fpv_load axi4lite_fpv_top [concat $RTL_FILES $PROT_FILES $t]
fpv_clock_reset
fpv_prove
fpv_judge abs08a_good

# bug03 (BVALID dropped under backpressure): cycle-level fails at once. At
# transaction level the ordering properties stay proven; the loss shows only
# indirectly, if the master later issues another write.
fpv_load axi4lite_fpv_top [concat $RTL_FILES rtl/axi4lite_slave_buggy.sv bugs/bug03_bvalid_not_held.sv $PROT_FILES $t] {DUT_MODULE=bug03_bvalid_not_held}
fpv_clock_reset
fpv_prove
set bad 0
set fh [open $RESDIR/abs08b_hidden.status w]
foreach {p want} {u_proto.a_bvalid_hold cex u_txn.a_txn_wr_order proven u_txn.a_txn_rd_order proven u_txn.a_txn_rd_single proven u_txn.a_txn_wr_single cex} {
  set st [string tolower [lindex [get_property_info axi4lite_fpv_top.$p -list status] 0]]
  puts $fh "# $p expected=$want got=$st"
  if {![string match *$want $st]} { set bad 1 }
}
puts $fh [expr {$bad ? "FAIL" : "PASS"}]
close $fh
EOF
readme 08_transaction_abstraction "Transaction-Level Abstraction" <<'EOF'
**Definition.** Reason about accepted and completed transactions instead of per-cycle channel signals.

**Motivation.** Shorter, intent-level properties that survive pipeline changes.

**Concrete model.** Cycle-level channels checked by `u_proto`. **Abstract model.** `txn_abstraction` (four events).

**Properties.** Completion only for an open transaction; at most one open per direction.

**Assumptions.** Master assumptions.

**Expected.** Reference: all proven. bug03: `a_bvalid_hold` (cycle level) CEX immediately; transaction-level ordering stays proven; `a_txn_wr_single` fails only later, when a second write is accepted while the lost one is still open (a longer trace pointing at the wrong place).

| Bug class | Visible at transaction level? |
|---|---|
| BVALID/RVALID dropped before READY | not at the faulty cycle; only indirectly if another request follows |
| payload glitch during backpressure, restored before handshake | no |
| response that never arrives | no, unless a progress property is added |
| response with no request, duplicate completion | yes |

**Benefits.** Small monitors, easy review. **Limitations.** Blind to timing and handshake legality.

**Unsoundness.** Concluding "protocol verified" from transaction-level proofs is wrong; they are a different, weaker specification.

**Debugging.** On a transaction-level CEX, step down to the channel signals at the cycle of the offending event.
EOF
lint axi4lite_fpv_top $RTL_BASE $PROT_BASE $A/txn_abstraction.sv
commit "feat: add transaction-level abstraction demonstration" $A
g tag v0.3-abstraction

# =============================================================================
STAGE="12 counters and forward progress"
# =============================================================================
w forward_progress/forward_progress_counter.sv <<'EOF'
// Counter-based transaction monitor. Every update uses real handshakes only.
//  *_acc / *_done : free-running modulo 2^CW (differences stay correct across wrap)
//  *_out          : outstanding counts, saturating at 0 and 7
//  *_wait         : cycles a response has been owed but not yet VALID
module fp_counter #(parameter int unsigned CW = 4) (
  input  logic          ACLK,
  input  logic          ARESETn,
  input  logic          aw_fire, w_fire, b_fire, ar_fire, r_fire,
  input  logic          bvalid, rvalid,
  output logic [CW-1:0] aw_acc, w_acc, wr_asm, b_done, ar_acc, r_done,
  output logic [2:0]    aw_out, w_out, ar_out,
  output logic          pair_open,
  output logic          wr_assemble,
  output logic [3:0]    wr_wait, rd_wait
);
  // Simultaneous inc and dec leave the count unchanged.
  function automatic logic [2:0] upd(logic [2:0] c, logic inc, logic dec);
    if (inc && !dec && c != 3'd7) return c + 3'd1;
    if (dec && !inc && c != 3'd0) return c - 3'd1;
    return c;
  endfunction

  // A write is assembled when both halves have been accepted (in any order).
  assign wr_assemble = !pair_open && (aw_out != 0 || aw_fire) && (w_out != 0 || w_fire);

  always_ff @(posedge ACLK or negedge ARESETn)
    if (!ARESETn) begin
      aw_acc <= '0; w_acc <= '0; wr_asm <= '0; b_done <= '0; ar_acc <= '0; r_done <= '0;
      aw_out <= '0; w_out <= '0; ar_out <= '0; pair_open <= 0; wr_wait <= '0; rd_wait <= '0;
    end else begin
      aw_acc <= aw_acc + CW'(aw_fire);
      w_acc  <= w_acc  + CW'(w_fire);
      ar_acc <= ar_acc + CW'(ar_fire);
      wr_asm <= wr_asm + CW'(wr_assemble);
      b_done <= b_done + CW'(b_fire);
      r_done <= r_done + CW'(r_fire);
      aw_out <= upd(aw_out, aw_fire, b_fire);
      w_out  <= upd(w_out,  w_fire,  b_fire);
      ar_out <= upd(ar_out, ar_fire, r_fire);
      pair_open <= wr_assemble || (pair_open && !b_fire);
      if (pair_open && !bvalid)       wr_wait <= (wr_wait == 4'hF) ? wr_wait : wr_wait + 4'd1;
      else                            wr_wait <= '0;
      if (ar_out != 0 && !rvalid)     rd_wait <= (rd_wait == 4'hF) ? rd_wait : rd_wait + 4'd1;
      else                            rd_wait <= '0;
    end
endmodule
EOF
w forward_progress/forward_progress_properties.sv <<'EOF'
`ifndef FP_MAX_LAT
  `define FP_MAX_LAT 2
`endif
module fp_properties (
`include "axi4lite_ports.svh"
);
  default clocking @(posedge ACLK); endclocking
  localparam int unsigned CW = 4;
  localparam logic [3:0] MAX_LAT = `FP_MAX_LAT;

  wire aw_fire = AWVALID && AWREADY, w_fire = WVALID && WREADY, b_fire = BVALID && BREADY;
  wire ar_fire = ARVALID && ARREADY, r_fire = RVALID && RREADY;

  logic [CW-1:0] aw_acc, w_acc, wr_asm, b_done, ar_acc, r_done;
  logic [2:0]    aw_out, w_out, ar_out;
  logic          pair_open, wr_assemble;
  logic [3:0]    wr_wait, rd_wait;

  fp_counter #(.CW(CW)) u_cnt (.bvalid(BVALID), .rvalid(RVALID), .*);

  // ---- BOUNDED progress (safety): VALID within MAX_LAT cycles -------------
  a_wr_bounded: assert property (disable iff (!ARESETn) pair_open && !BVALID |-> wr_wait < MAX_LAT);
  a_rd_bounded: assert property (disable iff (!ARESETn) ar_out != 0 && !RVALID |-> rd_wait < MAX_LAT);

  // ---- no premature / unrequested response --------------------------------
  a_b_needs_pair: assert property (disable iff (!ARESETn) BVALID |-> pair_open);
  a_r_needs_req:  assert property (disable iff (!ARESETn) RVALID |-> ar_out != 0);

  // ---- no duplicate response (single outstanding) -------------------------
  a_no_dup_b: assert property (disable iff (!ARESETn) b_fire |=> !BVALID);
  a_no_dup_r: assert property (disable iff (!ARESETn) r_fire |=> !RVALID);

  // ---- no lost transaction: conservation between counters -----------------
  a_wr_conserve: assert property (disable iff (!ARESETn) CW'(wr_asm - b_done) == CW'(pair_open));
  a_rd_conserve: assert property (disable iff (!ARESETn) CW'(ar_acc - r_done) == CW'(ar_out));

  // ---- counter health: outstanding limits, no overflow/underflow ----------
  a_aw_out_bound: assert property (disable iff (!ARESETn) aw_out <= 3'd1);
  a_w_out_bound:  assert property (disable iff (!ARESETn) w_out  <= 3'd1);
  a_ar_out_bound: assert property (disable iff (!ARESETn) ar_out <= 3'd1);

  // ---- covers -------------------------------------------------------------
  c_fp_aw_then_w:  cover property (disable iff (!ARESETn) aw_out != 0 && w_out == 0 && w_fire);
  c_fp_w_then_aw:  cover property (disable iff (!ARESETn) w_out != 0 && aw_out == 0 && aw_fire);
  c_fp_aw_with_w:  cover property (disable iff (!ARESETn) aw_fire && w_fire);
  c_fp_b_stall:    cover property (disable iff (!ARESETn) BVALID && !BREADY);
  c_fp_r_stall:    cover property (disable iff (!ARESETn) RVALID && !RREADY);
  c_fp_wrap:       cover property (disable iff (!ARESETn) b_done == 4'hF && b_fire);
  c_fp_simul_inc_dec: cover property (disable iff (!ARESETn) ar_fire && b_fire);

`ifdef FPV_LIVENESS
  // ---- UNBOUNDED progress (liveness). Fairness is about the MASTER only. ---
 `ifndef FP_NO_BREADY_FAIRNESS
  am_fair_bready: assume property (disable iff (!ARESETn) BVALID |-> s_eventually BREADY);
 `endif
  am_fair_rready: assume property (disable iff (!ARESETn) RVALID |-> s_eventually RREADY);
  am_fair_wdata:  assume property (disable iff (!ARESETn) aw_out != 0 && w_out == 0 |-> s_eventually WVALID);
  am_fair_waddr:  assume property (disable iff (!ARESETn) w_out != 0 && aw_out == 0 |-> s_eventually AWVALID);

  a_live_bvalid:    assert property (disable iff (!ARESETn) pair_open  |-> s_eventually BVALID);
  a_live_bdone:     assert property (disable iff (!ARESETn) pair_open  |-> s_eventually b_fire);
  a_live_aw_to_b:   assert property (disable iff (!ARESETn) aw_out != 0 |-> s_eventually b_fire);
  a_live_w_to_b:    assert property (disable iff (!ARESETn) w_out  != 0 |-> s_eventually b_fire);
  a_live_ar_to_r:   assert property (disable iff (!ARESETn) ar_out != 0 |-> s_eventually r_fire);
  a_live_aw_accept: assert property (disable iff (!ARESETn) AWVALID |-> s_eventually AWREADY);
  a_live_w_accept:  assert property (disable iff (!ARESETn) WVALID  |-> s_eventually WREADY);
  a_live_ar_accept: assert property (disable iff (!ARESETn) ARVALID |-> s_eventually ARREADY);
`endif
endmodule

bind axi4lite_fpv_top fp_properties u_fp (.*);
EOF
w properties/axi4lite_forward_progress.sv <<'EOF'
// Acceptance progress: an idle slave must not withhold READY (design contract).
module axi4lite_forward_progress (
`include "axi4lite_ports.svh"
);
  default clocking @(posedge ACLK); endclocking
  logic aw_h, w_h;
  always_ff @(posedge ACLK or negedge ARESETn)
    if (!ARESETn) begin aw_h <= 0; w_h <= 0; end
    else begin
      aw_h <= (aw_h || (AWVALID && AWREADY)) && !(BVALID && BREADY);
      w_h  <= (w_h  || (WVALID  && WREADY )) && !(BVALID && BREADY);
    end
  a_aw_ready_idle: assert property (disable iff (!ARESETn) !aw_h && !BVALID |-> AWREADY);
  a_w_ready_idle:  assert property (disable iff (!ARESETn) !w_h  && !BVALID |-> WREADY);
  a_ar_ready_idle: assert property (disable iff (!ARESETn) !RVALID |-> ARREADY);
endmodule

bind axi4lite_fpv_top axi4lite_forward_progress u_accept (.*);
EOF
w forward_progress/README.md <<'EOF'
# Counter-Based Forward-Progress Verification

## Counters (`forward_progress_counter.sv`)
| Counter | Increment | Decrement |
|---|---|---|
| `aw_acc`, `w_acc`, `ar_acc` | `aw_fire`, `w_fire`, `ar_fire` | never (modulo wrap) |
| `wr_asm` | write assembled (both halves accepted) | never |
| `b_done`, `r_done` | `b_fire`, `r_fire` | never |
| `aw_out`, `w_out` | `aw_fire`, `w_fire` | `b_fire` |
| `ar_out` | `ar_fire` | `r_fire` |
| `wr_wait`, `rd_wait` | response owed and not VALID | reset to 0 otherwise |

Simultaneous increment and decrement leave an outstanding count unchanged.
Free-running counters may wrap: only their modular difference is used.
Outstanding counters saturate, and `*_out_bound` fails long before saturation, so a wrap can never fake a healthy count.
All counters clear on reset: a transaction cancelled by reset is not owed a response.
Single-outstanding constraint: `aw_out`, `w_out`, `ar_out` <= 1 (asserted, not assumed).

## Bounded vs unbounded
| | Bounded | Unbounded (liveness) |
|---|---|---|
| Claim | BVALID/RVALID within `FP_MAX_LAT` (default 2) cycles of the request handshakes | eventually |
| Kind | safety, finite CEX | liveness, lasso CEX |
| Fairness | none | master eventually supplies the other half and raises READY |
| Defines | default | `+define+FPV_LIVENESS` |

The bound is on **VALID**, which the slave controls. The **handshake** also needs BREADY/RREADY: a master that holds them low for ever makes completion impossible, and no slave can fix that. Run `FP_NO_BREADY_FAIRNESS` to see `a_live_bdone` fail with a lasso that keeps BREADY low.
A bounded proof is not a liveness proof with a different engine: it is a stronger claim about latency, true only because this design has a fixed latency.

## Scenarios
AW before W `c_fp_aw_then_w`; W before AW `c_fp_w_then_aw`; together `c_fp_aw_with_w`; backpressure `c_fp_b_stall`, `c_fp_r_stall`; lost `a_wr_conserve` + `a_wr_bounded`; duplicate `a_no_dup_b/r`; premature or unrequested `a_b_needs_pair`, `a_r_needs_req`.

## Debug examples
* bug16 (W after AW dropped): `a_wr_bounded` fails; in the trace `pair_open=1`, `wr_wait` climbs, BVALID stays 0.
* bug11 (duplicate B): `a_no_dup_b`; BVALID high again in the cycle after `b_fire`.
* bug28 (response counter wraps): `a_bvalid_hold`; BVALID falls with BREADY still low.

## Expected outcomes (confirm in your tool)
Reference slave: all bounded assertions proven, all covers hit; all `a_live_*` proven with fairness; `a_live_bdone` CEX without BREADY fairness.
EOF
w forward_progress/run.tcl <<'EOF'
source jaspergold/setup.tcl
set files [concat $RTL_FILES $PROT_FILES $PROG_FILES]

# 1. bounded progress, reset free to strike at any time
fpv_load axi4lite_fpv_top $files
fpv_clock_reset
fpv_prove
fpv_judge fp_bounded

# 2. liveness with master fairness; no mid-run reset
fpv_load axi4lite_fpv_top $files {FPV_LIVENESS}
fpv_clock_reset
assume -name am_no_midreset {!mid_reset}
fpv_prove
fpv_judge fp_liveness

# 3. remove BREADY fairness: completion cannot be guaranteed
fpv_load axi4lite_fpv_top $files {FPV_LIVENESS FP_NO_BREADY_FAIRNESS}
fpv_clock_reset
assume -name am_no_midreset {!mid_reset}
fpv_prove
fpv_judge fp_no_fairness {a_live_bdone} {} 1
EOF

A=abstraction/09_counter_based_abstraction
w $A/counter_abstraction.sv <<'EOF'
// Concrete: answer exactly LAT cycles after a request (deep counter).
// Abstract (CNT_ABSTRACT): the counter becomes the 2-valued phase IDLE/WAIT and
// the completion cycle is chosen freely (go).
`ifndef CNT_LAT
  `define CNT_LAT 200
`endif
module cnt_top (
  input logic ACLK,
  input logic RESETn_tool,
  input logic req,
  input logic go
);
  default clocking @(posedge ACLK); endclocking
  wire ARESETn = RESETn_tool;
  localparam int unsigned LAT = `CNT_LAT;
  localparam int unsigned W = $clog2(LAT + 4);
  logic busy, resp;
  wire accept = req && !busy;

`ifdef CNT_ABSTRACT
  wire finish = busy && go;
`else
  logic [W-1:0] cnt;
  wire finish = busy && cnt == W'(LAT - 1);
  always_ff @(posedge ACLK or negedge ARESETn)
    if (!ARESETn) cnt <= '0;
    else cnt <= (busy && !finish) ? cnt + W'(1) : '0;
`endif

  always_ff @(posedge ACLK or negedge ARESETn)
    if (!ARESETn) begin busy <= 0; resp <= 0; end
    else begin
      busy <= accept || (busy && !finish);
      resp <= finish;
    end

  logic [W-1:0] age;   // monitor
  always_ff @(posedge ACLK or negedge ARESETn)
    if (!ARESETn) age <= '0;
    else if (!busy || finish) age <= '0;
    else if (age != '1) age <= age + W'(1);

  a_cnt_resp_needs_req: assert property (disable iff (!ARESETn) resp |-> $past(busy));
`ifndef CNT_LIVENESS
  a_cnt_bounded:        assert property (disable iff (!ARESETn) busy |-> age < W'(LAT));
`endif
`ifndef CNT_ABSTRACT
  // Helper invariant relating monitor and design counters (aids induction)
  a_cnt_helper: assert property (disable iff (!ARESETn) busy |-> age == cnt);
`endif
`ifdef CNT_LIVENESS
 `ifdef CNT_ABSTRACT
  am_fair_go: assume property (disable iff (!ARESETn) busy |-> s_eventually go);
 `endif
  a_cnt_live: assert property (disable iff (!ARESETn) accept |=> s_eventually resp);
`endif
  c_cnt_resp: cover property (disable iff (!ARESETn) resp);
endmodule
EOF
abs_run 09_counter_based_abstraction <<'EOF'
set f abstraction/09_counter_based_abstraction/counter_abstraction.sv
# concrete: deep counter
fpv_load cnt_top $f
fpv_clock_reset
fpv_prove
fpv_judge abs09a_concrete

# abstract: safety kept, exact latency lost (spurious CEX on a_cnt_bounded)
fpv_load cnt_top $f {CNT_ABSTRACT}
fpv_clock_reset
fpv_prove
fpv_judge abs09b_abstract {a_cnt_bounded}

# abstract liveness under fairness on go
fpv_load cnt_top $f {CNT_ABSTRACT CNT_LIVENESS}
fpv_clock_reset
fpv_prove
fpv_judge abs09c_live
# VERSION-DEPENDENT alternative on the concrete model (see "help abstract"):
#   abstract -counter cnt
EOF
readme 09_counter_based_abstraction "Counter-Based Abstraction" <<'EOF'
**Definition.** Replace a counter's exact value by a few classes (here zero / non-zero) with nondeterministic movement between them.

**Motivation.** Deep counters force deep traces: reaching the response needs about LAT cycles.

**Concrete model.** `cnt_top` with an 8-bit counter (LAT=200). **Abstract model.** `+define+CNT_ABSTRACT`.

**Abstraction relation.** alpha(busy=0) = IDLE; alpha(busy=1, cnt=k), 0<=k<LAT = WAIT. Each concrete step is an abstract step with `go = (cnt == LAT-1)`.

**State reduction.** The design counter's 8 flops disappear (the demo monitor `age` remains for comparison).

**Properties and expected.**

| Property | concrete | abstract |
|---|---|---|
| `a_cnt_resp_needs_req` | proven | proven |
| `a_cnt_bounded` | proven (may need the helper) | CEX, spurious |
| `a_cnt_live` | not run | proven only with `am_fair_go` |

**Assumptions.** None for safety; `am_fair_go` for abstract liveness. The fairness is justified by the concrete property that `cnt` reaches LAT-1.

**Benefits.** Short traces, small state. **Limitations.** All timing information is gone. **Unsoundness.** Fairness on `go` assumes the very progress you may have wanted to prove: discharge it on the concrete counter.

**Debugging.** If an abstract CEX needs `go` earlier or later than the counter allows, it is spurious; refine with a counter saturating at the value that matters.

Counters as transaction accounting for the AXI slave are shown in `forward_progress/`.
EOF
lint axi4lite_fpv_top $RTL_BASE $PROT_BASE forward_progress/forward_progress_counter.sv forward_progress/forward_progress_properties.sv properties/axi4lite_forward_progress.sv
lint cnt_top $A/counter_abstraction.sv
lint cnt_top +define+CNT_ABSTRACT $A/counter_abstraction.sv
commit "feat: add counter-based forward progress verification" forward_progress properties/axi4lite_forward_progress.sv $A

# =============================================================================
STAGE="13 spurious counterexamples"
# =============================================================================
S=spurious_counterexample
w $S/concrete_model.sv <<'EOF'
// Concrete write channel. SP_BUG=1 injects a GENUINE bug (response after AW only).
`ifndef SP_BUG
  `define SP_BUG 0
`endif
module sp_concrete #(parameter bit BUG = `SP_BUG) (
  input  logic ACLK, ARESETn, AWVALID, WVALID, BREADY,
  output logic AWREADY, WREADY, BVALID,
  output logic aw_taken, w_taken, commit
);
  assign AWREADY = ARESETn && !aw_taken && !BVALID;
  assign WREADY  = ARESETn && !w_taken  && !BVALID;
  wire aw_fire = AWVALID && AWREADY, w_fire = WVALID && WREADY;
  wire have_aw = aw_taken || aw_fire, have_w = w_taken || w_fire;
  assign commit = !BVALID && have_aw && (have_w || BUG);
  always_ff @(posedge ACLK or negedge ARESETn)
    if (!ARESETn) begin aw_taken <= 0; w_taken <= 0; BVALID <= 0; end
    else begin
      aw_taken <= !commit && have_aw;
      w_taken  <= !commit && have_w;
      BVALID   <= commit || (BVALID && !BREADY);
    end
endmodule

// The property, written against handshakes only, shared by every model.
module sp_observer (
  input logic ACLK, ARESETn, aw_fire, w_fire, b_fire, BVALID
);
  logic seen_aw, seen_w;
  always_ff @(posedge ACLK or negedge ARESETn)
    if (!ARESETn) begin seen_aw <= 0; seen_w <= 0; end
    else begin
      seen_aw <= !b_fire && (seen_aw || aw_fire);
      seen_w  <= !b_fire && (seen_w  || w_fire);
    end
  a_bvalid_needs_both: assert property (@(posedge ACLK) disable iff (!ARESETn) BVALID |-> seen_aw && seen_w);
  c_bvalid:            cover  property (@(posedge ACLK) disable iff (!ARESETn) b_fire);
endmodule

module sp_concrete_top (input logic ACLK, RESETn_tool, AWVALID, WVALID, BREADY);
  wire ARESETn = RESETn_tool;
  logic AWREADY, WREADY, BVALID, aw_taken, w_taken, commit;
  sp_concrete u_c (.*);
  sp_observer u_obs (.ACLK, .ARESETn, .aw_fire(AWVALID && AWREADY), .w_fire(WVALID && WREADY),
                     .b_fire(BVALID && BREADY), .BVALID);
endmodule
EOF
w $S/abstract_model.sv <<'EOF'
// Counter abstraction: only the NUMBER of accepted halves is remembered.
// READY and the response cycle are free, so the model over-approximates.
module sp_abstract (
  input  logic ACLK, ARESETn, AWVALID, WVALID, BREADY,
  input  logic ready_aw, ready_w, go,
  output logic AWREADY, WREADY, BVALID,
  output logic [1:0] cnt
);
  assign AWREADY = ARESETn && !BVALID && ready_aw;
  assign WREADY  = ARESETn && !BVALID && ready_w;
  wire aw_fire = AWVALID && AWREADY, w_fire = WVALID && WREADY;
  wire [2:0] sum = 3'(cnt) + 3'(aw_fire) + 3'(w_fire);
  wire [1:0] nxt = (sum > 3'd2) ? 2'd2 : sum[1:0];
  wire commit = !BVALID && nxt != 2'd0 && go;       // which half? forgotten
  always_ff @(posedge ACLK or negedge ARESETn)
    if (!ARESETn) begin cnt <= '0; BVALID <= 0; end
    else begin
      cnt    <= commit ? 2'd0 : nxt;
      BVALID <= commit || (BVALID && !BREADY);
    end
endmodule

module sp_abstract_top (input logic ACLK, RESETn_tool, AWVALID, WVALID, BREADY, ready_aw, ready_w, go);
  wire ARESETn = RESETn_tool;
  logic AWREADY, WREADY, BVALID;
`ifdef SP_REFINED
  sp_refined u_a (.*);
`else
  logic [1:0] cnt;
  sp_abstract u_a (.*);
`endif
  sp_observer u_obs (.ACLK, .ARESETn, .aw_fire(AWVALID && AWREADY), .w_fire(WVALID && WREADY),
                     .b_fire(BVALID && BREADY), .BVALID);
endmodule
EOF
w $S/refinement_example.sv <<'EOF'
// Refinement: remember WHICH halves arrived. READY and timing remain free.
module sp_refined (
  input  logic ACLK, ARESETn, AWVALID, WVALID, BREADY,
  input  logic ready_aw, ready_w, go,
  output logic AWREADY, WREADY, BVALID
);
  logic f_aw, f_w;
  assign AWREADY = ARESETn && !BVALID && ready_aw;
  assign WREADY  = ARESETn && !BVALID && ready_w;
  wire have_aw = f_aw || (AWVALID && AWREADY), have_w = f_w || (WVALID && WREADY);
  wire commit = !BVALID && have_aw && have_w && go;
  always_ff @(posedge ACLK or negedge ARESETn)
    if (!ARESETn) begin f_aw <= 0; f_w <= 0; BVALID <= 0; end
    else begin
      f_aw   <= !commit && have_aw;
      f_w    <= !commit && have_w;
      BVALID <= commit || (BVALID && !BREADY);
    end
endmodule
EOF
w $S/counter_based_spurious_check.sv <<'EOF'
// 1. Simulation relation: both abstractions can follow every concrete step
//    when their free inputs are chosen from the concrete signals.
module sp_check_top (input logic ACLK, RESETn_tool, AWVALID, WVALID, BREADY);
  default clocking @(posedge ACLK); endclocking
  wire ARESETn = RESETn_tool;
  logic AWREADY, WREADY, BVALID, aw_taken, w_taken, commit;
  sp_concrete u_c (.*);

  logic a_awr, a_wr, a_bv, r_awr, r_wr, r_bv;
  logic [1:0] a_cnt;
  sp_abstract u_a (.ACLK, .ARESETn, .AWVALID, .WVALID, .BREADY,
                   .ready_aw(AWREADY), .ready_w(WREADY), .go(commit),
                   .AWREADY(a_awr), .WREADY(a_wr), .BVALID(a_bv), .cnt(a_cnt));
  sp_refined  u_r (.ACLK, .ARESETn, .AWVALID, .WVALID, .BREADY,
                   .ready_aw(AWREADY), .ready_w(WREADY), .go(commit),
                   .AWREADY(r_awr), .WREADY(r_wr), .BVALID(r_bv));

  a_sim_abs_outputs: assert property (disable iff (!ARESETn) a_awr == AWREADY && a_wr == WREADY && a_bv == BVALID);
  a_sim_abs_state:   assert property (disable iff (!ARESETn) a_cnt == 2'(aw_taken) + 2'(w_taken));
  a_sim_ref_outputs: assert property (disable iff (!ARESETn) r_awr == AWREADY && r_wr == WREADY && r_bv == BVALID);
  a_sim_ref_state:   assert property (disable iff (!ARESETn) u_r.f_aw == aw_taken && u_r.f_w == w_taken);
endmodule

// 2. Replay: drive the CONCRETE model with the master-side stimulus of the
//    abstract counterexample (one AW, never any W). Edit the two assigns to
//    replay a different trace from your tool.
module sp_replay_top (input logic ACLK, RESETn_tool);
  default clocking @(posedge ACLK); endclocking
  wire ARESETn = RESETn_tool;
  logic [3:0] step;
  always_ff @(posedge ACLK or negedge ARESETn)
    if (!ARESETn) step <= '0;
    else if (step != 4'hF) step <= step + 4'd1;

  wire AWVALID = (step == 4'd1);
  wire WVALID  = 1'b0;
  wire BREADY  = 1'b0;
  logic AWREADY, WREADY, BVALID, aw_taken, w_taken, commit;
  sp_concrete u_c (.*);

  a_replay_no_bvalid:    assert property (disable iff (!ARESETn) !BVALID);
  c_replay_aw_accepted:  cover  property (disable iff (!ARESETn) AWVALID && AWREADY);
  c_replay_end:          cover  property (disable iff (!ARESETn) step == 4'hF);
endmodule
EOF
w $S/run.tcl <<'EOF'
source jaspergold/setup.tcl
set d spurious_counterexample
set files [list $d/concrete_model.sv $d/abstract_model.sv $d/refinement_example.sv $d/counter_based_spurious_check.sv]
# 1. abstract model: counterexample expected
fpv_load sp_abstract_top $files
fpv_clock_reset
fpv_prove
fpv_judge sp1_abstract {a_bvalid_needs_both}
# inspect:  visualize -violation -property sp_abstract_top.u_obs.a_bvalid_needs_both -new_window
# 2. replay that stimulus on the concrete model: bad state not reached
fpv_load sp_replay_top $files
fpv_clock_reset
fpv_prove
fpv_judge sp2_replay
# 3. concrete model, all stimuli: property proven
fpv_load sp_concrete_top $files
fpv_clock_reset
fpv_prove
fpv_judge sp3_concrete
# 4. abstraction is an over-approximation (simulation relation)
fpv_load sp_check_top $files
fpv_clock_reset
fpv_prove
fpv_judge sp4_relation
# 5. refined abstraction: proven
fpv_load sp_abstract_top $files {SP_REFINED}
fpv_clock_reset
fpv_prove
fpv_judge sp5_refined
# 6. contrast: a GENUINE bug. Same property, CEX replays on the concrete model.
fpv_load sp_replay_top $files {SP_BUG=1}
fpv_clock_reset
fpv_prove
fpv_judge sp6_genuine {a_replay_no_bvalid}
EOF
w $S/README.md <<'EOF'
# Spurious Counterexample Detection and Refinement

```mermaid
flowchart LR
  A[Prove on abstract model] -->|CEX| B[Replay stimulus on concrete]
  B -->|bad state reached| C[Genuine bug: fix RTL]
  B -->|not reached| D[Spurious for this trace]
  D --> E[Add the missing relation] --> A
  A -->|proven| F[Transfers to concrete via simulation relation]
```

## Models
| File | State | Free choices |
|---|---|---|
| `concrete_model.sv` | `aw_taken`, `w_taken`, `BVALID` | none |
| `abstract_model.sv` | `cnt` in {0,1,2}, `BVALID` | `ready_aw`, `ready_w`, `go` |
| `refinement_example.sv` | `f_aw`, `f_w`, `BVALID` | same |

## Abstraction relation
Let concrete state c = (a, w, b) and abstract state s = (n, b'). Define R(c, s) iff n = a + w and b' = b.
Over-approximation: initially R holds; for every concrete step c -> c' with inputs i there is a choice (`ready_aw`, `ready_w`, `go`) = (AWREADY, WREADY, commit) and an abstract step s -> s' with the same visible outputs and R(c', s'). `a_sim_abs_*` check exactly this. Hence every concrete trace is an abstract trace, so a safety property proven on the abstract model holds on the concrete one. The converse is false.

## Abstract failure (illustrative trace, not tool output)
| cycle | AWVALID | WVALID | ready_aw | go | cnt | BVALID | seen_aw | seen_w |
|---|---|---|---|---|---|---|---|---|
| 1 | 1 | 0 | 1 | 1 | 0 | 0 | 0 | 0 |
| 2 | 0 | 0 | - | - | 0 | **1** | 1 | 0 |

`a_bvalid_needs_both` fails in cycle 2.

## Concrete replay
Same master stimulus on `sp_concrete` (`sp_replay_top`): `aw_taken` becomes 1, `have_w` stays false, `commit` is 0, BVALID stays 0. `c_replay_aw_accepted` shows the replay really consumed the AW, so the pass is not vacuous. Why impossible: concrete `commit` requires `have_aw && have_w`; the counter cannot express that.

Replaying one trace only dismisses that trace. The stronger statement is `sp3_concrete`: the property is proven on the concrete model, so EVERY abstract CEX to it is spurious.

## Refinement
Split `cnt` into `f_aw`, `f_w` and require both. Refined state still maps onto concrete state (`a_sim_ref_*`), READY and timing remain free, and `a_bvalid_needs_both` is expected proven (`sp5_refined`). Refinement removes behaviour from the abstraction while keeping all concrete behaviour; adding an unjustified assumption instead could remove real behaviour.

## Not every CEX is spurious
With `SP_BUG=1` the concrete model itself answers after AW alone. The identical replay now reaches BVALID (`sp6_genuine`): genuine bug, fix the RTL, do not refine.

| Question | Spurious | Genuine |
|---|---|---|
| Replays on concrete? | no | yes |
| Depends on a free/cut signal doing something the driver cannot? | yes | no |
| Action | refine abstraction | fix RTL or the property |

## Counterexample replay with your own trace
1. `visualize -violation -property <name> -new_window` and note the master inputs per cycle.
2. Edit the `AWVALID/WVALID/BREADY` assigns in `sp_replay_top`.
3. Rerun `sp2_replay`. (Waveform export commands are release dependent.)

Run: `jg -fpv -batch -tcl spurious_counterexample/run.tcl`
EOF
SPF="$S/concrete_model.sv $S/abstract_model.sv $S/refinement_example.sv $S/counter_based_spurious_check.sv"
for t in sp_abstract_top sp_concrete_top sp_check_top sp_replay_top; do lint $t $SPF; done
lint sp_abstract_top +define+SP_REFINED $SPF
commit "feat: add spurious counterexample detection and refinement" $S

# =============================================================================
STAGE="14 symbolic data integrity"
# =============================================================================
D=data_integrity
w $D/symbolic_data_model.sv <<'EOF'
// Independent reference model for the register at the symbolic address.
// It observes ONLY master payloads and handshake events; it never reads RDATA,
// BRESP or any internal DUT signal.
// Timing contract: a write takes effect on the edge that accepts the second of
// AW/W; a read observes the value before the edge that accepts AR.
module axi4lite_ref_model (
  input  logic        ACLK, ARESETn,
  input  logic        aw_fire, w_fire, ar_fire, r_fire,
  input  logic [31:0] AWADDR, WDATA, ARADDR, sym_addr,
  input  logic [3:0]  WSTRB,
  output logic [31:0] ref_data,     // modelled register content
  output logic [31:0] exp_rdata,    // expectation for the read in flight
  output logic        chk_read,     // read in flight targets sym_addr
  output logic        sel_commit,   // a write to sym_addr takes effect now
  output logic [3:0]  commit_strb
);
  logic        aw_h, w_h;
  logic [31:0] aw_a, w_d, exp_next;
  logic [3:0]  w_s;
  wire commit = (aw_h || aw_fire) && (w_h || w_fire);
  wire [31:0] c_addr = aw_h ? aw_a : AWADDR;
  wire [31:0] c_data = w_h ? w_d : WDATA;
  assign commit_strb = w_h ? w_s : WSTRB;
  assign sel_commit  = commit && c_addr[31:2] == sym_addr[31:2];

  always_comb begin
    exp_next = ref_data;
    if (sel_commit)
      for (int i = 0; i < 4; i++)
        if (commit_strb[i]) exp_next[i*8 +: 8] = c_data[i*8 +: 8];
  end

  always_ff @(posedge ACLK or negedge ARESETn)
    if (!ARESETn) begin
      aw_h <= 0; w_h <= 0; aw_a <= '0; w_d <= '0; w_s <= '0;
      ref_data <= '0; exp_rdata <= '0; chk_read <= 0;
    end else begin
      if (aw_fire) aw_a <= AWADDR;
      if (w_fire)  begin w_d <= WDATA; w_s <= WSTRB; end
      aw_h <= !commit && (aw_h || aw_fire);
      w_h  <= !commit && (w_h  || w_fire);
      ref_data <= exp_next;
      if (ar_fire) begin
        chk_read  <= ARADDR[31:2] == sym_addr[31:2];
        exp_rdata <= ref_data;
      end else if (r_fire) chk_read <= 0;
    end
endmodule
EOF
w $D/symbolic_data_properties.sv <<'EOF'
module symbolic_data_properties (
`include "axi4lite_ports.svh"
);
  default clocking @(posedge ACLK); endclocking
  localparam int unsigned NUM_REGS = 4;

  // Symbolic constant: any legal word address, fixed for the whole trace.
  am_sym_stable: assume property (1'b1 |=> $stable(sym_addr));
  am_sym_legal:  assume property (sym_addr[1:0] == 2'b00 && sym_addr[31:2] < 30'(NUM_REGS));
  // Write address, data, strobe and read address are unconstrained.

  logic [31:0] ref_data, exp_rdata;
  logic        chk_read, sel_commit;
  logic [3:0]  commit_strb;
  axi4lite_ref_model u_ref (.aw_fire(AWVALID && AWREADY), .w_fire(WVALID && WREADY),
    .ar_fire(ARVALID && ARREADY), .r_fire(RVALID && RREADY), .*);

  a_sym_rdata:     assert property (disable iff (!ARESETn) RVALID && chk_read |-> RDATA == exp_rdata);
  a_sym_rresp:     assert property (disable iff (!ARESETn) RVALID && chk_read |-> RRESP == 2'b00);
  a_sym_stall:     assert property (disable iff (!ARESETn) RVALID && chk_read && !RREADY |=> $stable(RDATA));

  logic wrote_sym, wrote_other_after;
  always_ff @(posedge ACLK or negedge ARESETn)
    if (!ARESETn) begin wrote_sym <= 0; wrote_other_after <= 0; end
    else begin
      if (sel_commit) wrote_sym <= 1;
      if (wrote_sym && AWVALID && AWREADY && AWADDR[31:2] != sym_addr[31:2]) wrote_other_after <= 1;
    end
  c_sym_raw:          cover property (disable iff (!ARESETn) wrote_sym && RVALID && chk_read && RDATA != 32'h0);
  c_sym_other_addr:   cover property (disable iff (!ARESETn) wrote_other_after && RVALID && chk_read);
  c_sym_read_stalled: cover property (disable iff (!ARESETn) RVALID && chk_read && !RREADY);
  c_sym_rw_same_edge: cover property (disable iff (!ARESETn) sel_commit && ARVALID && ARREADY && ARADDR[31:2] == sym_addr[31:2]);
endmodule

bind axi4lite_fpv_top symbolic_data_properties u_data (.*);
EOF
w $D/byte_strobe_properties.sv <<'EOF'
module byte_strobe_properties (
`include "axi4lite_ports.svh"
);
  default clocking @(posedge ACLK); endclocking
  logic [31:0] ref_data, exp_rdata;
  logic        chk_read, sel_commit;
  logic [3:0]  commit_strb;
  axi4lite_ref_model u_ref (.aw_fire(AWVALID && AWREADY), .w_fire(WVALID && WREADY),
    .ar_fire(ARVALID && ARREADY), .r_fire(RVALID && RREADY), .*);

  for (genvar i = 0; i < 4; i++) begin : g_lane
    a_lane: assert property (disable iff (!ARESETn)
      RVALID && chk_read |-> RDATA[i*8 +: 8] == exp_rdata[i*8 +: 8]);
  end

  logic [3:0] last_strb;
  logic       have_wr, rd_after;
  always_ff @(posedge ACLK or negedge ARESETn)
    if (!ARESETn) begin last_strb <= '0; have_wr <= 0; rd_after <= 0; end
    else begin
      if (sel_commit) begin last_strb <= commit_strb; have_wr <= 1; end
      if (ARVALID && ARREADY) rd_after <= have_wr && ARADDR[31:2] == sym_addr[31:2];
    end
  wire seen = RVALID && chk_read && rd_after;
  c_strb_full:    cover property (disable iff (!ARESETn) seen && last_strb == 4'b1111);
  c_strb_partial: cover property (disable iff (!ARESETn) seen && last_strb == 4'b0011);
  c_strb_single:  cover property (disable iff (!ARESETn) seen && last_strb == 4'b0100);
  c_strb_multi:   cover property (disable iff (!ARESETn) seen && last_strb == 4'b1010);
  c_strb_zero:    cover property (disable iff (!ARESETn) seen && last_strb == 4'b0000);
endmodule

bind axi4lite_fpv_top byte_strobe_properties u_strb (.*);
EOF
w properties/axi4lite_data_integrity.sv <<'EOF'
// Response-code integrity for ANY address (supported or not).
module axi4lite_data_integrity (
`include "axi4lite_ports.svh"
);
  default clocking @(posedge ACLK); endclocking
  localparam int unsigned NUM_REGS = 4;
  logic        aw_h, w_h, wr_ok, rd_ok;
  logic [31:0] aw_a;
  wire aw_fire = AWVALID && AWREADY, w_fire = WVALID && WREADY, ar_fire = ARVALID && ARREADY;
  wire commit = (aw_h || aw_fire) && (w_h || w_fire);
  wire [31:0] c_addr = aw_h ? aw_a : AWADDR;

  always_ff @(posedge ACLK or negedge ARESETn)
    if (!ARESETn) begin aw_h <= 0; w_h <= 0; aw_a <= '0; wr_ok <= 0; rd_ok <= 0; end
    else begin
      if (aw_fire) aw_a <= AWADDR;
      aw_h <= !commit && (aw_h || aw_fire);
      w_h  <= !commit && (w_h  || w_fire);
      if (commit)  wr_ok <= c_addr[31:2] < 30'(NUM_REGS);
      if (ar_fire) rd_ok <= ARADDR[31:2] < 30'(NUM_REGS);
    end

  a_bresp_correct: assert property (disable iff (!ARESETn) BVALID |-> BRESP == (wr_ok ? 2'b00 : 2'b10));
  a_rresp_correct: assert property (disable iff (!ARESETn) RVALID |-> RRESP == (rd_ok ? 2'b00 : 2'b10));
  a_unsupported_rdata: assert property (disable iff (!ARESETn) RVALID && !rd_ok |-> RDATA == 32'h0);
  c_unsupported_wr: cover property (disable iff (!ARESETn) BVALID && !wr_ok);
  c_unsupported_rd: cover property (disable iff (!ARESETn) RVALID && !rd_ok);
endmodule

bind axi4lite_fpv_top axi4lite_data_integrity u_resp (.*);
EOF
w $D/README.md <<'EOF'
# Symbolic Data Integrity

**Symbolic address.** `sym_addr` is a free input held stable (`am_sym_stable`) and restricted to a legal word (`am_sym_legal`). One proof covers every register.

**Symbolic data and strobes.** AWADDR, WDATA, WSTRB, ARADDR are unconstrained, so the tool explores all values at once.

**Reference model** (`symbolic_data_model.sv`): built only from handshakes and master payloads.

```systemverilog
for (int i = 0; i < 4; i++)
  if (WSTRB[i]) expected_data[i*8 +: 8] = WDATA[i*8 +: 8];
```

**Sampling.** The model updates on the same edge as the design contract (second of AW/W accepted). An AR on that edge samples the OLD value. The contract is stricter than AXI, which only orders a read after a write once the B handshake has happened; relax `exp_rdata` if your design commits later.

**End to end.** Expected data comes from what the master sent; the comparison is with what the master receives. Never feed DUT outputs into the model.

| Case | Cover |
|---|---|
| full word | `c_strb_full` |
| partial | `c_strb_partial` |
| single byte | `c_strb_single` |
| multiple bytes | `c_strb_multi` |
| zero strobe | `c_strb_zero` |
| read after write | `c_sym_raw` |
| different address in between | `c_sym_other_addr` |
| read under backpressure | `c_sym_read_stalled` |

Response codes for all addresses: `properties/axi4lite_data_integrity.sv`.

**Expected** (reference slave): all assertions proven, all covers hit. bug08/21 fail `a_sym_rdata` / `g_lane[*].a_lane`.

Run: `jg -fpv -batch -tcl jaspergold/run_data_integrity.tcl`
EOF
DATA_SV="$D/symbolic_data_model.sv $D/symbolic_data_properties.sv $D/byte_strobe_properties.sv properties/axi4lite_data_integrity.sv"
lint axi4lite_fpv_top $RTL_BASE $PROT_BASE $DATA_SV
commit "feat: add symbolic data integrity verification" $D properties/axi4lite_data_integrity.sv
g tag v0.4-progress-and-integrity

# =============================================================================
STAGE="15 bug injection"
# =============================================================================
# id|module|spec items / title|primary assertion|abstraction that exposes or hides it|root cause|counterexample|corrected behaviour
w bugs/bug_manifest.txt <<'EOF'
01|bug01_aw_w_handshake|Incorrect AWREADY: stays high while an address is pending|a_aw_single|visible: protocol, counters|AWREADY ignores aw_pend|AW accepted, no W yet, second AW accepted and overwrites the first|AWREADY = !aw_pend && !BVALID
02|bug02_aw_w_ordering|Assumes AW and W arrive together|a_wr_bounded|hidden by over-constraint AWVALID==WVALID|write commits only when aw_fire and w_fire coincide|AW alone then W alone: both accepted, never any B|buffer each half and commit when both are held
03|bug03_bvalid_not_held|BVALID deasserted before BREADY|a_bvalid_hold|hidden at transaction level and by BREADY over-constraint|BVALID is a one-cycle pulse|BREADY low in the BVALID cycle, BVALID falls|hold BVALID until b_fire
04|bug04_rvalid_not_held|RVALID deasserted before RREADY|a_rvalid_hold|hidden at transaction level|RVALID is a one-cycle pulse|RREADY low in the RVALID cycle, RVALID falls|hold RVALID until r_fire
05|bug05_read_write_address_mismatch|Incorrect address decoding between write and read|a_sym_rdata|needs exact data and address; data classes may miss it|write index taken from address bits [4:3]|write word 1, read word 1, old value returned|both paths decode bits [3:2]
06|bug06_wrong_bresp|Incorrect BRESP|a_bresp_correct|needs response relation; lost if response block is cut|partial-strobe writes answered SLVERR|supported address, WSTRB=0001, BRESP=SLVERR|BRESP depends on address decode only
07|bug07_wrong_rdata|Incorrect RDATA|a_sym_rdata|may survive data-class abstraction|read index has bit 0 inverted|write word 0, read word 0, word 1 returned|read the decoded word
08|bug08_wstrb_ignored|WSTRB ignored|a_sym_rdata|needs exact bytes|all four lanes always written|WSTRB=0000 changes the register|write only strobed lanes
09|bug09_simultaneous_read_write|Simultaneous read/write: read response dropped|a_rd_bounded|visible: counters|RVALID not set when a write commits on the AR edge|AR accepted on a write-commit edge, no R ever|read and write paths are independent
10|bug10_reset_behavior|Incorrect reset behaviour|a_rst_bvalid|invisible if reset is only applied initially and not checked|BVALID reset value is 1|during reset BVALID is high|clear BVALID in reset
11|bug11_duplicate_write|Duplicate B response|a_no_dup_b|visible: counters, transaction level|B response replayed once after b_fire|one write, two B handshakes|clear BVALID on b_fire
12|bug12_dropped_transaction|Transaction dropped under backpressure|a_wr_bounded|visible: counters|W beat accepted during a stalled read is discarded|RVALID stalled, W accepted, never any B|store every accepted beat
13|bug13_response_without_request|RVALID without AR|a_r_requires_ar|visible at transaction level|a write commit also raises RVALID|write with no read, RVALID rises|only AR handshake raises RVALID
14|bug14_handshake_without_ready|Incorrect VALID/READY accounting|a_r_requires_ar|hidden if the environment forbids back-to-back AR|response generated from ARVALID without ARREADY|ARVALID held during r_fire (ARREADY low) produces another R|count only ARVALID && ARREADY
15|bug15_wready_pending|Incorrect WREADY: stays high while data is pending|a_w_single|visible: protocol, counters|WREADY ignores w_pend|two W beats accepted before AW|WREADY = !w_pend && !BVALID
16|bug16_w_dropped|AW accepted but W dropped|a_wr_bounded|looks legal in a grouped FSM|W arriving after AW is not recorded|AW, later W, no B|commit when the second half arrives
17|bug17_aw_dropped|W accepted but AW dropped|a_wr_bounded|looks legal in a grouped FSM|AW arriving after W is not recorded|W, later AW, no B|commit when the second half arrives
18|bug18_bvalid_premature|BVALID generated prematurely|a_b_requires_w|abstract counter of halves cannot prove it|response raised on AW alone|AW only, BVALID high|require both halves
19|bug19_b_missing|Missing B response|a_wr_bounded|invisible to safety-only transaction properties|no response for zero-strobe writes|WSTRB=0000 write never answered|respond to every accepted write
20|bug20_wrong_rresp|Incorrect RRESP|a_rresp_correct|needs exact address|last register answers SLVERR|read word 3 returns SLVERR|RRESP depends on decode hit
21|bug21_byte_lane|Incorrect byte-lane update|a_sym_rdata|hidden by data classes for full-word writes|strobe bits applied in reverse order|WSTRB=0001 updates byte 3|strobe i controls byte i
22|bug22_read_after_write|Read-after-write corruption|a_sym_rdata|needs cycle accuracy|storage updated one cycle after the B handshake|AR right after b_fire returns old value|commit no later than the response
23|bug23_same_addr_rw|Same-address read/write mishandled|a_sym_rdata|needs symbolic address and data|read forwards raw WDATA ignoring strobes|partial write and read of same word on one edge|return the pre-write value
24|bug24_payload_sample|Payload changes during VALID backpressure corrupt the buffer|a_sym_rdata|needs exact data|W buffer follows WVALID without WREADY|W buffered, next W waits, AW arrives, newer data written|sample payload only on handshake
25|bug25_rdata_unstable|Response payload changes during backpressure|a_rdata_stable|hidden at transaction level if restored|RDATA follows live storage while RVALID|read stalled while the same word is written|register RDATA at AR handshake
26|bug26_reset_outstanding|Outstanding transaction mishandled during reset|a_b_requires_aw|needs a free mid-run reset|aw_pend not cleared by reset|AW accepted, reset, W alone gets a response|reset clears all transaction state
27|bug27_counter_off_by_one|Outstanding counter off by one|a_ar_single|visible: counters|up to two reads admitted instead of one|second AR accepted while first R pending|ARREADY only with zero outstanding
28|bug28_counter_overflow|Counter overflow loses responses|a_bvalid_hold|counter abstraction must keep wrap behaviour|2-bit pending-B counter without admission limit|four writes with BREADY low wrap the count to zero|limit admission to counter capacity
29|bug29_counter_underflow|Counter underflow creates responses|a_b_requires_aw|saturating abstract counters hide it|count decrements on BREADY without BVALID|BREADY high while idle, count wraps to 3|decrement only on b_fire
30|bug30_accept_twice|One read request served twice|a_no_dup_r|visible: counters|request replayed after the first R handshake|one AR, two R handshakes|one response per AR handshake
31|bug31_unsupported_addr|Incorrect unsupported-address handling|a_bresp_correct|hidden if addresses are constrained to the legal range|decoder ignores upper address bits|write to 0x10 aliases word 0 and returns OKAY|full-width range check, SLVERR
EOF

w rtl/axi4lite_slave_buggy.sv <<'EOF'
// Bug-injection variant of the reference slave. NEVER the default DUT.
// Parameter BUG selects one fault (numbers = bugs/bug_manifest.txt).
// BUG=0 behaves like the reference.
module axi4lite_slave_buggy #(
  parameter int BUG = 0,
  parameter int unsigned NUM_REGS = 4
) (
  input  logic        ACLK,
  input  logic        ARESETn,
  input  logic        AWVALID,
  output logic        AWREADY,
  input  logic [31:0] AWADDR,
  input  logic        WVALID,
  output logic        WREADY,
  input  logic [31:0] WDATA,
  input  logic [3:0]  WSTRB,
  output logic        BVALID,
  input  logic        BREADY,
  output logic [1:0]  BRESP,
  input  logic        ARVALID,
  output logic        ARREADY,
  input  logic [31:0] ARADDR,
  output logic        RVALID,
  input  logic        RREADY,
  output logic [31:0] RDATA,
  output logic [1:0]  RRESP
);
  localparam logic [1:0] OKAY = 2'b00, SLVERR = 2'b10;

  logic        aw_pend, w_pend, bvalid_r, rvalid_r;
  logic [31:0] awaddr_q, wdata_q, araddr_q, rdata_r;
  logic [3:0]  wstrb_q;
  logic [31:0] regs [NUM_REGS];
  logic [1:0]  bcnt, rcnt;
  logic        dup_b, dup_r, late_en;
  logic [1:0]  late_idx;
  logic [31:0] late_data;
  logic [3:0]  late_strb;

  assign BVALID = (BUG == 28 || BUG == 29) ? (bcnt != 2'd0) : bvalid_r;
  assign RVALID = rvalid_r;

  wire block_b = BVALID && BUG != 28;
  assign AWREADY = ARESETn && (!aw_pend || BUG == 1)  && !block_b;
  assign WREADY  = ARESETn && (!w_pend  || BUG == 15) && !block_b;
  assign ARREADY = ARESETn && (BUG == 27 ? rcnt <= 2'd1 : !RVALID);

  wire aw_fire = AWVALID && AWREADY;
  wire w_fire  = WVALID  && WREADY;
  wire b_fire  = BVALID  && BREADY;
  wire ar_fire = ARVALID && ARREADY;
  wire r_fire  = RVALID  && RREADY;

  // which accepted beats are actually recorded
  wire aw_take = aw_fire && !(BUG == 17 && w_pend);
  wire w_take  = w_fire  && !(BUG == 16 && aw_pend) && !(BUG == 12 && RVALID && !RREADY);
  wire have_aw = aw_pend || aw_take;
  wire have_w  = w_pend  || w_take;

  logic do_write;
  always_comb begin
    do_write = have_aw && have_w && !block_b;
    if (BUG == 2)  do_write = aw_fire && w_fire && !block_b;
    if (BUG == 18) do_write = have_aw && !block_b;
  end

  wire [31:0] wr_addr = aw_pend ? awaddr_q : AWADDR;
  wire [31:0] wr_data = w_pend  ? wdata_q  : WDATA;
  wire [3:0]  wr_strb = w_pend  ? wstrb_q  : WSTRB;
  wire wr_hit = (BUG == 31) ? 1'b1 : ({2'b00, wr_addr[31:2]} < 32'(NUM_REGS));
  wire rd_hit = ({2'b00, ARADDR[31:2]} < 32'(NUM_REGS));
  wire [1:0] wr_idx = (BUG == 5) ? wr_addr[4:3] : wr_addr[3:2];
  wire [1:0] rd_idx = (BUG == 7) ? (ARADDR[3:2] ^ 2'b01) : ARADDR[3:2];

  logic [3:0] eff_strb;
  always_comb begin
    eff_strb = wr_strb;
    if (BUG == 8)  eff_strb = 4'hF;
    if (BUG == 21) eff_strb = {wr_strb[0], wr_strb[1], wr_strb[2], wr_strb[3]};
  end

  logic [31:0] rd_val;
  always_comb begin
    rd_val = regs[rd_idx];
    if (BUG == 23 && do_write && wr_hit && wr_idx == rd_idx) rd_val = wr_data;
    if (!rd_hit) rd_val = 32'h0;
  end

  assign RDATA = (BUG == 25 && rvalid_r && araddr_q[31:4] == 28'h0) ? regs[araddr_q[3:2]] : rdata_r;

  wire rd_start = ar_fire && !(BUG == 9 && do_write);

  always_ff @(posedge ACLK or negedge ARESETn) begin
    if (!ARESETn) begin
      if (BUG != 26) aw_pend <= 1'b0;
      w_pend <= 1'b0; awaddr_q <= '0; wdata_q <= '0; wstrb_q <= '0; araddr_q <= '0;
      bvalid_r <= (BUG == 10); BRESP <= OKAY;
      rvalid_r <= 1'b0; rdata_r <= '0; RRESP <= OKAY;
      bcnt <= '0; rcnt <= '0; dup_b <= 0; dup_r <= 0;
      late_en <= 0; late_idx <= '0; late_data <= '0; late_strb <= '0;
      for (int r = 0; r < NUM_REGS; r++) regs[r] <= '0;
    end else begin
      // ---- write halves
      if (aw_take) awaddr_q <= AWADDR;
      if (w_take || (BUG == 24 && w_pend && WVALID)) begin wdata_q <= WDATA; wstrb_q <= WSTRB; end
      aw_pend <= !do_write && have_aw;
      w_pend  <= !do_write && have_w;

      // ---- storage
      if (BUG == 22) begin
        if (do_write && wr_hit) begin late_idx <= wr_idx; late_data <= wr_data; late_strb <= eff_strb; end
        late_en <= b_fire && BRESP == OKAY;
        if (late_en)
          for (int b = 0; b < 4; b++)
            if (late_strb[b]) regs[late_idx][b*8 +: 8] <= late_data[b*8 +: 8];
      end else if (do_write && wr_hit) begin
        for (int b = 0; b < 4; b++)
          if (eff_strb[b]) regs[wr_idx][b*8 +: 8] <= wr_data[b*8 +: 8];
      end

      // ---- write response
      if (do_write && !(BUG == 19 && wr_strb == 4'h0)) begin
        bvalid_r <= 1'b1;
        BRESP <= !wr_hit ? SLVERR : (BUG == 6 && wr_strb != 4'hF) ? SLVERR : OKAY;
      end else if (b_fire || BUG == 3) begin
        bvalid_r <= 1'b0;
      end
      if (BUG == 11) begin
        dup_b <= b_fire && !dup_b;
        if (b_fire && !dup_b)  bvalid_r <= 1'b1;
        else if (b_fire)       bvalid_r <= 1'b0;
      end
      if (BUG == 28) bcnt <= bcnt + 2'(do_write) - 2'(b_fire);
      if (BUG == 29) bcnt <= bcnt + 2'(do_write) - 2'(BREADY);

      // ---- read channel
      if (rd_start) begin
        rvalid_r <= 1'b1;
        araddr_q <= ARADDR;
        rdata_r  <= rd_val;
        RRESP    <= !rd_hit ? SLVERR : (BUG == 20 && rd_idx == 2'd3) ? SLVERR : OKAY;
      end else if (r_fire || BUG == 4) begin
        rvalid_r <= 1'b0;
      end
      if (BUG == 13 && do_write) rvalid_r <= 1'b1;
      if (BUG == 14 && r_fire && ARVALID) rvalid_r <= 1'b1;
      if (BUG == 30) begin
        dup_r <= r_fire && !dup_r;
        if (r_fire && !dup_r) rvalid_r <= 1'b1;
      end
      rcnt <= rcnt + 2'(ar_fire) - 2'(r_fire && rcnt != 2'd0);
    end
  end
endmodule
EOF

while IFS='|' read -r id mod title prop absn root cex fix; do
  w "bugs/$mod.sv" <<EOF
// Bug $id: $title
// Violated assertion : $prop   (expected: counterexample)
// Root cause         : $root
// Counterexample     : $cex
// Corrected behaviour: $fix  (see rtl/axi4lite_slave_good.sv)
// Abstraction note   : $absn
module $mod (
  input  logic        ACLK,    input  logic        ARESETn,
  input  logic        AWVALID, output logic        AWREADY, input  logic [31:0] AWADDR,
  input  logic        WVALID,  output logic        WREADY,  input  logic [31:0] WDATA,
  input  logic [3:0]  WSTRB,
  output logic        BVALID,  input  logic        BREADY,  output logic [1:0]  BRESP,
  input  logic        ARVALID, output logic        ARREADY, input  logic [31:0] ARADDR,
  output logic        RVALID,  input  logic        RREADY,  output logic [31:0] RDATA,
  output logic [1:0]  RRESP
);
  axi4lite_slave_buggy #(.BUG($((10#$id)))) u_buggy (.*);
endmodule
EOF
done < bugs/bug_manifest.txt
nbugs="$(wc -l < bugs/bug_manifest.txt)"
[ "$nbugs" -eq 31 ] || die "expected 31 bugs, found $nbugs"

ALL_CHK="forward_progress/forward_progress_counter.sv forward_progress/forward_progress_properties.sv properties/axi4lite_forward_progress.sv $DATA_SV"
while IFS='|' read -r id mod rest; do
  lint axi4lite_fpv_top +define+DUT_MODULE=$mod $RTL_BASE rtl/axi4lite_slave_buggy.sv "bugs/$mod.sv" $PROT_BASE $ALL_CHK
done < bugs/bug_manifest.txt
commit "test: add AXI4-Lite bug injection scenarios" bugs rtl/axi4lite_slave_buggy.sv
g tag v0.5-bug-injection

# =============================================================================
STAGE="16 JasperGold scripts"
# =============================================================================
cat >> jaspergold/setup.tcl <<'EOF'

# Leave the tool only for top-level batch runs started by the Makefile.
proc fpv_exit {} {
  global env
  if {![info exists ::FPV_NESTED] && [info exists env(JG_BATCH)]} { exit -force }
}
EOF
w jaspergold/run_protocol.tcl <<'EOF'
source jaspergold/setup.tcl
fpv_load axi4lite_fpv_top [concat $RTL_FILES $PROT_FILES]
fpv_clock_reset
fpv_prove
fpv_judge protocol
fpv_exit
EOF
w jaspergold/run_forward_progress.tcl <<'EOF'
source forward_progress/run.tcl
source jaspergold/setup.tcl
fpv_exit
EOF
w jaspergold/run_data_integrity.tcl <<'EOF'
source jaspergold/setup.tcl
fpv_load axi4lite_fpv_top [concat $RTL_FILES $PROT_FILES $DATA_FILES]
fpv_clock_reset
fpv_prove
fpv_judge data_integrity
fpv_exit
EOF
w jaspergold/run_abstraction.tcl <<'EOF'
# Runs all nine abstraction demos and the spurious-counterexample flow.
foreach s [concat [lsort [glob abstraction/*/run.tcl]] spurious_counterexample/run.tcl] {
  puts "=== $s"
  source $s
}
source jaspergold/setup.tcl
fpv_exit
EOF
w jaspergold/run_bug_injection.tcl <<'EOF'
# Each bug is run on its own. Environment variable BUG=07 selects one.
source jaspergold/setup.tcl
set fh [open bugs/bug_manifest.txt]
set lines [split [string trim [read $fh]] "\n"]
close $fh
set results {}
foreach line $lines {
  lassign [split $line "|"] id mod title prop
  if {[info exists env(BUG)] && $env(BUG) ne "" && $env(BUG) ne $id} continue
  puts "=== bug $id : $title (expect cex on $prop)"
  set files [concat $RTL_FILES rtl/axi4lite_slave_buggy.sv bugs/$mod.sv $PROT_FILES $PROG_FILES $DATA_FILES]
  if {[catch {
    fpv_load axi4lite_fpv_top $files [list DUT_MODULE=$mod]
    fpv_clock_reset
    fpv_prove
    set v [fpv_judge $mod [list $prop] {} 1]
  } msg]} {
    puts "ERROR in $mod: $msg"
    set v FAIL
  }
  lappend results "$id $mod $prop $v"
}
puts "=== bug injection summary (PASS = the expected counterexample was found)"
puts [join $results "\n"]
set fh [open $RESDIR/bug_summary.txt w]
puts $fh [join $results "\n"]
close $fh
fpv_exit
EOF
w jaspergold/run_all.tcl <<'EOF'
# Baseline regression of the corrected slave: protocol, progress, data.
set FPV_NESTED 1
source jaspergold/run_protocol.tcl
source jaspergold/run_forward_progress.tcl
source jaspergold/run_data_integrity.tcl
unset FPV_NESTED
fpv_exit
EOF
w jaspergold/inspect.tcl <<'EOF'
# Interactive helpers. In a GUI session, after any run_*.tcl:
#   source jaspergold/inspect.tcl ; show_failures
proc show_failures {} {
  foreach p [get_property_list -include {status {cex ar_cex}}] { puts "FAILED: $p" }
}
proc show_open {} {
  foreach p [get_property_list -include {status {undetermined unknown}}] {
    puts "OPEN: $p"
    # VERSION-DEPENDENT detail query; verify with "help get_property_info"
    catch {puts "  max analysed bound: [get_property_info $p -list min_length]"}
  }
}
proc show_trace {p} { visualize -violation -property $p -new_window }
proc show_cover {p} { visualize -property $p -new_window }
EOF
commit "feat: add JasperGold formal execution scripts" jaspergold

# =============================================================================
STAGE="17 coverage and vacuity"
# =============================================================================
w properties/axi4lite_coverage.sv <<'EOF'
module axi4lite_coverage (
`include "axi4lite_ports.svh"
);
  default clocking @(posedge ACLK); endclocking
  wire aw_fire = AWVALID && AWREADY, w_fire = WVALID && WREADY, b_fire = BVALID && BREADY;
  wire ar_fire = ARVALID && ARREADY, r_fire = RVALID && RREADY;
  logic        aw_h, w_h, rd_h, wrote;
  logic [31:0] last_wa;
  always_ff @(posedge ACLK or negedge ARESETn)
    if (!ARESETn) begin aw_h <= 0; w_h <= 0; rd_h <= 0; wrote <= 0; last_wa <= '0; end
    else begin
      aw_h <= !b_fire && (aw_h || aw_fire);
      w_h  <= !b_fire && (w_h  || w_fire);
      rd_h <= ar_fire || (rd_h && !r_fire);
      if (aw_fire) last_wa <= AWADDR;
      if (b_fire && BRESP == 2'b00) wrote <= 1;
    end
  logic busy_q;                       // deliberately NOT reset
  always_ff @(posedge ACLK) busy_q <= aw_h || w_h || rd_h;

  c_aw_hs:        cover property (disable iff (!ARESETn) aw_fire);
  c_w_hs:         cover property (disable iff (!ARESETn) w_fire);
  c_aw_before_w:  cover property (disable iff (!ARESETn) aw_h && !w_h && w_fire);
  c_w_before_aw:  cover property (disable iff (!ARESETn) w_h && !aw_h && aw_fire);
  c_aw_w_same:    cover property (disable iff (!ARESETn) aw_fire && w_fire);
  c_b_resp:       cover property (disable iff (!ARESETn) b_fire);
  c_b_stall:      cover property (disable iff (!ARESETn) BVALID && !BREADY);
  c_ar_hs:        cover property (disable iff (!ARESETn) ar_fire);
  c_r_resp:       cover property (disable iff (!ARESETn) r_fire);
  c_r_stall:      cover property (disable iff (!ARESETn) RVALID && !RREADY);
  c_raw:          cover property (disable iff (!ARESETn) wrote && ar_fire && ARADDR == last_wa);
  c_partial_wr:   cover property (disable iff (!ARESETn) w_fire && WSTRB != 4'h0 && WSTRB != 4'hF);
  c_simul_rw:     cover property (disable iff (!ARESETn) ar_fire && w_fire);
  c_reset_idle:        cover property ($fell(ARESETn) && !busy_q);
  c_reset_outstanding: cover property ($fell(ARESETn) && busy_q);

`ifndef VERILATOR
 `ifdef COV_NAIVE
  // The textbook-looking property. FALSE for a legal slave (W may be late),
  // yet it "passes" if AWVALID never occurs.
  a_vac_naive: assert property (disable iff (!ARESETn) AWVALID && AWREADY |-> ##[1:5] BVALID);
 `endif
  // Correct version: counted from the edge where BOTH halves are held.
  a_resp_after_pair: assert property (disable iff (!ARESETn)
    (aw_h || aw_fire) && (w_h || w_fire) && !BVALID |-> ##[1:5] BVALID);
`endif
`ifdef VACUITY_DEMO
  am_vac_no_aw: assume property (!AWVALID);   // antecedent can never occur
`endif
endmodule

bind axi4lite_fpv_top axi4lite_coverage u_cov (.*);
EOF
w jaspergold/run_coverage.tcl <<'EOF'
source jaspergold/setup.tcl
set files [concat $RTL_FILES $PROT_FILES $COV_FILES]

# 1. functional cover points on the reference slave: all must be reachable
fpv_load axi4lite_fpv_top $files
fpv_clock_reset
fpv_prove
fpv_judge cov_functional

# 2. vacuity: the naive property is "proven" and its cover is unreachable
fpv_load axi4lite_fpv_top $files {COV_NAIVE VACUITY_DEMO}
fpv_clock_reset
prove -all
set a [get_property_info axi4lite_fpv_top.u_cov.a_vac_naive -list status]
set c [get_property_info axi4lite_fpv_top.u_cov.c_aw_hs -list status]
set ok [expr {[string match -nocase *proven* $a] && [string match -nocase *unreachable* $c]}]
set fh [open $RESDIR/cov_vacuity.status w]
puts $fh "# a_vac_naive=$a c_aw_hs=$c"
puts $fh [expr {$ok ? "PASS" : "FAIL"}]
close $fh
report -summary

# 3. same property without the bad assumption: it was never true
fpv_load axi4lite_fpv_top $files {COV_NAIVE}
fpv_clock_reset
fpv_prove
fpv_judge cov_naive_real {a_vac_naive}

# 4. tool coverage. VERSION- AND LICENCE-DEPENDENT: check "help check_cov".
#    Failures here are reported and do not change the verdicts above.
if {[catch {
  clear -all
  check_cov -init -type all
  eval analyze -sv12 +incdir+properties [concat $RTL_FILES $PROT_FILES $PROG_FILES $DATA_FILES $COV_FILES]
  elaborate -top axi4lite_fpv_top
  fpv_clock_reset
  fpv_prove
  check_cov -measure
  check_cov -report -force -file $RESDIR/coverage.report
} msg]} {
  puts "COVERAGE APP STEP NOT COMPLETED (adapt to your release): $msg"
}
fpv_exit
EOF
lint axi4lite_fpv_top $RTL_BASE $PROT_BASE properties/axi4lite_coverage.sv
commit "feat: add formal coverage and vacuity checks" properties/axi4lite_coverage.sv jaspergold/run_coverage.tcl

# =============================================================================
STAGE="18 documentation"
# =============================================================================
w docs/axi4lite_protocol.md <<'EOF'
# AXI4-Lite protocol, as verified here

| Channel | Master drives | Slave drives | Fire |
|---|---|---|---|
| AW | AWVALID, AWADDR | AWREADY | `aw_fire` |
| W | WVALID, WDATA, WSTRB | WREADY | `w_fire` |
| B | BREADY | BVALID, BRESP | `b_fire` |
| AR | ARVALID, ARADDR | ARREADY | `ar_fire` |
| R | RREADY | RVALID, RDATA, RRESP | `r_fire` |

Rules checked:
1. Once VALID is high it stays high, with stable payload, until the handshake.
2. A source must not wait for READY before raising VALID; READY may wait for VALID.
3. AW and W are independent: any order, or the same cycle.
4. BVALID only after both the AW and W handshakes; RVALID only after the AR handshake.
5. VALIDs are low during reset.
6. AXI4-Lite has no bursts, no IDs, and no EXOKAY. Responses: OKAY 00, SLVERR 10, DECERR 11.

```mermaid
sequenceDiagram
  participant M as Master
  participant S as Slave
  M->>S: W (data first is legal)
  M->>S: AW
  S-->>M: B (held until BREADY)
  M->>S: AR
  S-->>M: R (held until RREADY)
```

Design contract of this slave, stricter than AXI: single outstanding per direction; READY low in reset; response VALID one cycle after the last request handshake; SLVERR for word index >= NUM_REGS.
Not implemented: AWPROT/ARPROT.
EOF

w docs/jaspergold_commands.md <<'EOF'
# JasperGold execution

**Status: these scripts were generated, not executed in JasperGold.** Command options vary by release. Lines marked VERSION-DEPENDENT need checking with `help <command>`.

## Setup
* A licensed Cadence Jasper installation with the FPV App; the coverage step additionally needs the coverage app licence available at your site.
* Put `jg` on PATH or set `JG=/path/to/jg`. The licence server is normally given by `CDS_LIC_FILE` or `LM_LICENSE_FILE` (site specific).
* Optional: `JG_TIME_LIMIT` (default `30m`), `JG_FLAGS` (default `-fpv -batch`).

## Commands
| Task | Make | Direct |
|---|---|---|
| baseline regression | `make formal` | `jg -fpv -batch -tcl jaspergold/run_all.tcl` |
| protocol and reset | `make protocol` | `jg -fpv -batch -tcl jaspergold/run_protocol.tcl` |
| forward progress | `make progress` | `jg -fpv -batch -tcl jaspergold/run_forward_progress.tcl` |
| data integrity | `make integrity` | `jg -fpv -batch -tcl jaspergold/run_data_integrity.tcl` |
| abstractions + spurious CEX | `make abstraction` | `jg -fpv -batch -tcl jaspergold/run_abstraction.tcl` |
| one abstraction | | `jg -fpv -batch -tcl abstraction/02_cutpoint_abstraction/run.tcl` |
| bug injection | `make bugs` (one: `make bugs BUG=08`) | `BUG=08 jg -fpv -batch -tcl jaspergold/run_bug_injection.tcl` |
| coverage and vacuity | `make coverage` | `jg -fpv -batch -tcl jaspergold/run_coverage.tcl` |

`run_all.tcl` is the baseline of the corrected slave. `make all` adds lint, abstractions, bugs and coverage.

Each judged run writes `build/results/<run>.status`; the last line is PASS only if the tool statuses equal the expected ones. Make fails if a status file is missing or not PASS.

## Interactive debug
```tcl
source jaspergold/run_protocol.tcl            ;# in a GUI session (jg -fpv)
source jaspergold/inspect.tcl
show_failures
report -summary
get_property_list -include {status {cex ar_cex}}
get_property_info <property> -list status
visualize -violation -property <property> -new_window
visualize -property <cover> -new_window
show_open                                     ;# undetermined + bounds
```

## Abstraction commands used
| Command | Use | Note |
|---|---|---|
| `stopat <signal>` | cutpoint | |
| `elaborate -bbox_m <module>` | black box | |
| `assume -name n {expr}` / `assert -name n {expr}` | restore / discharge relations | |
| `abstract -counter <sig>` | tool counter abstraction | VERSION-DEPENDENT, mentioned only |
| `check_cov -init/-measure/-report` | coverage app | VERSION- and licence-dependent |
| `get_design_info` | cone listing | VERSION-DEPENDENT |

## Convergence checklist
1. Read the bound reached for undetermined properties; compare with the sequential depth needed.
2. Cover first: an unreachable or very deep cover explains a lot.
3. Try another engine set (`set_engine_mode`, options release dependent) and a longer `set_prove_time_limit`.
4. Split properties; remove unrelated assumptions; prove helper invariants and use them (assume-guarantee).
5. Abstract: symbolic address, cutpoint, counter abstraction. Re-check every CEX for spuriousness.
EOF

w docs/coverage_and_vacuity.md <<'EOF'
# Coverage and vacuity

## Assertion coverage
| Question | How |
|---|---|
| Activated? | precondition cover of each implication assertion (created by the tool) |
| Succeeded / failed? | `proven` / `cex` status |
| Antecedent unreachable? | precondition or explicit cover `unreachable` |
| Vacuous pass? | proven AND antecedent unreachable |

## Functional coverage (`properties/axi4lite_coverage.sv`)
`c_aw_hs, c_w_hs, c_aw_before_w, c_w_before_aw, c_aw_w_same, c_b_resp, c_b_stall, c_ar_hs, c_r_resp, c_r_stall, c_raw, c_partial_wr, c_simul_rw, c_reset_idle, c_reset_outstanding`

## The vacuity demonstration
```systemverilog
a_vac_naive: assert property (@(posedge ACLK) AWVALID && AWREADY |-> ##[1:5] BVALID);
```
| Run | Assumption | `a_vac_naive` | `c_aw_hs` |
|---|---|---|---|
| `cov_vacuity` | `!AWVALID` | proven (vacuous) | unreachable |
| `cov_naive_real` | legal master | CEX: W can be arbitrarily late | covered |

So the "pass" was worth nothing, and the property was wrong as written. The correct form counts from the edge where both halves are held (`a_resp_after_pair`).

An assertion pass says no trace violates it under the assumptions. If assumptions or design make the antecedent impossible, nothing was checked. Review: covers, precondition covers, assumption conflicts, and proof core / formal coverage.

## Proof coverage
`report -summary`; `get_property_list -include {status proven}` (also `cex`, `undetermined`, `unreachable`); bounds for undetermined properties; `check_cov` for stimuli/checker coverage where licensed (VERSION-DEPENDENT). State-space statistics shown in engine logs differ by release.
EOF

{ cat forward_progress/README.md; cat <<'EOF'

## Run
`make progress` or `jg -fpv -batch -tcl jaspergold/run_forward_progress.tcl`
EOF
} > docs/forward_progress.md
cp spurious_counterexample/README.md docs/spurious_counterexamples.md
cp data_integrity/README.md docs/symbolic_data_integrity.md

{ echo "# Abstraction techniques"
  echo
  cat <<'EOF'
| Technique | Direction | Safety proof transfers? | CEX may be spurious? |
|---|---|---|---|
| COI | exact | yes | no |
| Cutpoint / black box | over-approximation | yes (if added assumptions are true) | yes |
| Reduced memory depth | under-approximation | **no**, without extra argument | no |
| Symbolic memory word | over-approximation for single-address properties | yes | yes |
| Set-valued data classes | over-approximation | yes, for class properties only | yes |
| Input restriction | under-approximation | no | no |
| FSM grouping (monitor view) | weaker property | only the grouped claim | no |
| Environment assumptions | defines the legal space | only if assumptions are true | when too weak |
| Transaction level | weaker property | only the transaction claim | no |
| Counter abstraction with free completion | over-approximation | yes | yes |
EOF
  for f in abstraction/*/README.md; do echo; sed 's/^# /## /' "$f"; done
} > docs/abstraction_techniques.md

{ echo "# Common AXI4-Lite bugs: bug / property / abstraction map"
  echo
  echo "Expected result of every row: counterexample on the named assertion (other assertions may fail too). Not yet confirmed in JasperGold."
  echo
  echo "| Bug | File | Fault | Assertion | Abstraction visibility |"
  echo "|---|---|---|---|---|"
  while IFS='|' read -r id mod title prop absn root cex fix; do
    echo "| $id | \`bugs/$mod.sv\` | $title | \`$prop\` | $absn |"
  done < bugs/bug_manifest.txt
  echo
  echo "## Required scenario list to bug number"
  echo
  echo "1:01 2:15 3:02 4:16 5:17 6:03 7:18 8:11 9:19 10:04 11:13 12:07 13:06 14:20 15:08 16:21 17:22 18:05 19:23 20:09 21:14 22:24 23:25 24:10 25:26 26:27 27:28 28:29 29:30 30:12 31:31"
  while IFS='|' read -r id mod title prop absn root cex fix; do
    printf '\n## Bug %s: %s\n\n* Buggy RTL: `bugs/%s.sv` (`BUG=%d` in `rtl/axi4lite_slave_buggy.sv`)\n* Assertion: `%s`\n* Expected failure / counterexample: %s\n* Root cause: %s\n* Corrected behaviour: %s\n' \
      "$id" "$title" "$mod" "$((10#$id))" "$prop" "$cex" "$root" "$fix"
  done < bugs/bug_manifest.txt
} > docs/common_axi_bugs.md

w docs/interview_questions.md <<'EOF'
# Interview questions and answers

**1. Why can BVALID not depend only on AWVALID?** A response needs both the AW and W handshakes; they are independent channels.

**2. Why must a source not wait for READY before VALID?** The destination may wait for VALID before READY: mutual waiting deadlocks.

**3. Assumption versus assertion?** Assumptions restrict the environment; assertions are obligations of the design. One block's assumption should be another's assertion.

**4. What is over-constraint and how do you find it?** Assumptions excluding legal behaviour. Find it with covers, conflict/vacuity checks, review, and proving the assumptions on the neighbour.

**5. Safety versus liveness?** Safety has a finite counterexample; liveness needs an infinite one (a loop) and usually fairness.

**6. Is `##[1:5]` liveness?** No, it is bounded, therefore safety.

**7. Can a slave guarantee that a write completes?** No. It can guarantee BVALID; completion needs BREADY.

**8. What is a vacuous pass?** An implication proven because its antecedent never occurs.

**9. COI versus cutpoint?** COI removes logic that cannot matter (exact). A cutpoint removes logic that may matter and frees the signal (over-approximation).

**10. A cutpoint run fails. Next step?** Check whether the free signal did something its driver cannot; if so add and PROVE the missing relation. Otherwise it is a real bug.

**11. A cutpoint run proves. Done?** Yes for safety, provided any added assumptions are true; covers on that model prove nothing about reachability.

**12. How do you verify a large memory?** Symbolic address: track one arbitrary word; plus separate checks of decode and ordering as needed.

**13. Does a proof with a 4-deep memory cover 256?** Not by itself. It needs a symmetry/parametric argument and checked address logic.

**14. Why a reference model independent of DUT outputs?** Otherwise the DUT's error becomes the expectation (circular).

**15. How do you handle read and write of the same address in one cycle?** Define it (here: old value), model it, cover it.

**16. What is CEGAR?** Prove on an abstraction; if a CEX is spurious, refine the abstraction to remove it; repeat.

**17. How do you show a CEX is spurious?** Replay on the concrete model, or prove the property on the concrete model; and show the abstraction relation.

**18. Does replaying one trace prove all CEXs spurious?** No, only that trace.

**19. Why can transaction-level proofs miss BVALID retention bugs?** There is no event in the cycle where VALID is wrongly dropped.

**20. Why use saturating or modular counters in monitors?** To keep overflow from hiding errors: assert the bound, use modular difference only where bounded.

**21. How to handle simultaneous increment and decrement?** Net change zero; write it explicitly.

**22. What should happen to counters on reset?** Clear them: reset cancels outstanding transactions. Make reset free mid-run to test this.

**23. Property undetermined at bound 60. Options?** Check required depth, helper invariants, abstraction, engine choice, decomposition. A bound is not a proof.

**24. What is assume-guarantee, and its trap?** Assume a relation in one proof and assert it in another; circular reasoning without a well-founded order is unsound.

**25. FSM grouping risk?** Illegal arcs between states in one group disappear.
EOF

w expected_results/expected_passes.md <<'EOF'
# Expected passes (illustrative until you run the tool)
Reference slave `axi4lite_slave_good`:
* protocol: every `u_proto.a_*` and `u_rst.a_*` proven
* progress: every `u_fp.a_*`, `u_accept.a_*` proven; `a_live_*` proven with fairness
* data: `u_data.a_sym_*`, `u_strb.g_lane[*].a_lane`, `u_resp.a_*` proven
* spurious flow: `sp2_replay`, `sp3_concrete`, `sp4_relation`, `sp5_refined` all proven
* abstractions: see each `abstraction/*/README.md`
EOF
{ cat <<'EOF'
# Expected failures (illustrative until you run the tool)

| Run | Property expected to fail | Kind |
|---|---|---|
| abs02b_cut | a_cp_unwritten_reads_zero, a_cp_bresp_decode | spurious |
| abs03a_blackbox | a_bb_reset_value | inconclusive (box) |
| abs04c_uninit | a_mem_uninit_is_zero | wrong expectation |
| abs06b_hidden | a_con_have_aw | genuine (injected) |
| abs07a_legal_env | a_bvalid_hold | genuine (bug03) |
| abs08b_hidden | a_bvalid_hold, a_txn_wr_single | genuine (bug03) |
| abs09b_abstract | a_cnt_bounded | spurious |
| fp_no_fairness | a_live_bdone | missing fairness (master stalls) |
| sp1_abstract | a_bvalid_needs_both | spurious |
| sp6_genuine | a_replay_no_bvalid | genuine |
| cov_naive_real | a_vac_naive | wrong property |
EOF
  while IFS='|' read -r id mod title prop rest; do echo "| $mod | $prop | genuine (injected) |"; done < bugs/bug_manifest.txt
} > expected_results/expected_failures.md
w expected_results/expected_coverage.md <<'EOF'
# Expected coverage (illustrative until you run the tool)
* `cov_functional`: all `c_*` in `u_cov` covered; `a_resp_after_pair` proven.
* `cov_vacuity`: `a_vac_naive` proven, `c_aw_hs` unreachable.
* `abs07b_overconstrained`: `c_env_b_backpressure` unreachable.
* Tool coverage percentages are not predicted here; read them from your own report.
EOF

w docs/git_history.md <<'EOF'
# Git history

## Stages
| # | Commit | Purpose |
|---|---|---|
| 1 | chore: initialize AXI4-Lite FPV repository | ignore rules, generator |
| 2 | feat: add synthesizable AXI4-Lite slave RTL | reference RTL |
| 3 | feat: add AXI4-Lite protocol assertions | environment, protocol, reset, harness, tool helpers |
| 4-11 | feat: add ... demonstration | abstractions 01-08 |
| 12 | feat: add counter-based forward progress verification | counters, liveness, abstraction 09 |
| 13 | feat: add spurious counterexample detection and refinement | CEGAR flow |
| 14 | feat: add symbolic data integrity verification | reference model |
| 15 | test: add AXI4-Lite bug injection scenarios | 31 faults |
| 16 | feat: add JasperGold formal execution scripts | run scripts |
| 17 | feat: add formal coverage and vacuity checks | coverage |
| 18 | docs: add comprehensive FPV abstraction training guide | documentation |
| 19 | build: add Makefile and repository execution workflow | workflow |
| 20 | test: add final repository consistency checks | checks, random sanity test |

## Tags
`v0.1-initial-rtl` (2), `v0.2-protocol-fpv` (3), `v0.3-abstraction` (11; the ninth abstraction arrives in 12), `v0.4-progress-and-integrity` (14), `v0.5-bug-injection` (15), `v1.0-complete` (20).

## Branches
`bug-demo/aw-w-handshake` (bug01), `bug-demo/bvalid-retention` (bug03), `bug-demo/rvalid-retention` (bug04), `bug-demo/wstrb-integrity` (bug08), `bug-demo/read-after-write` (bug22), `bug-demo/response-generation` (bug13). Each changes only the default `DUT_MODULE` in the harness and the RTL file list. `main` keeps the corrected slave. On a bug branch `make protocol`/`make integrity` are expected to report mismatches.

## Commands
```bash
git log --oneline --decorate --graph
git status
git show --stat HEAD
git diff v0.1-initial-rtl..v1.0-complete
git checkout <commit-hash>       # inspect a historical stage (detached HEAD)
git switch main
git tag --list
git diff v0.2-protocol-fpv..v0.3-abstraction -- abstraction    # compare abstraction stages
git switch bug-demo/bvalid-retention && make protocol          # run a demonstration
git switch main                                                # revert the demonstration
git restore --source=main -- properties jaspergold             # discard local experiments
```
Commits record development steps only. They are not evidence that any proof ran or passed.
EOF

# ---- main README, assembled from the per-topic files -------------------------
sec() { printf '\n## %s\n\n' "$1"; }
inc() { sed -e '1{/^# /d}' -e 's/^## /### /' "$1"; }
{
cat <<'EOF'
# AXI4-Lite FPV Abstraction Training (JasperGold)

> **Proof status.** The generator writes files. It does not run JasperGold. Every proof outcome in this repository is an EXPECTED result until your own tool run produces `build/results/*.status`.

## 1. Project overview
A single-outstanding AXI4-Lite slave with protocol, reset, progress, data-integrity and coverage properties, nine abstraction demonstrations, a spurious-counterexample refinement flow and 31 injected bugs.

## 2. Learning objectives
Write sound environments; choose abstractions and state their direction (over/under-approximation); tell spurious from genuine counterexamples; use counters and symbolic data; detect vacuity.

## 3. Prerequisites
SystemVerilog, SVA basics, bash, git, make. JasperGold FPV for proofs. Optional: Verilator 5 (lint, random sanity test), tclsh.

## 4. JasperGold installation and setup
Installation is site specific (Cadence installer and licence). Ensure `jg` is on PATH or set `JG=`, and the licence variable your site uses (`CDS_LIC_FILE` / `LM_LICENSE_FILE`). See `docs/jaspergold_commands.md`.

```bash
make help
make lint        # open-source syntax check only
make formal      # JasperGold baseline
make all         # everything
```

Suggested learning order: RTL, `make protocol`, `make bugs BUG=03`, abstractions 01-08, `make progress`, spurious flow, `make integrity`, `make coverage`, `make all`, `scripts/check_repo.sh --final`.

## 5. Repository architecture
```mermaid
flowchart TB
  M[free master inputs] --> H[properties/axi4lite_fpv_top.sv]
  H --> D[DUT: rtl/ or bugs/]
  ENV[master assumptions] --- H
  CHK[bound checkers: protocol, reset, progress, data, coverage] --- H
  J[jaspergold/*.tcl] --> H
  J --> R[build/results/*.status]
```
| Directory | Content |
|---|---|
| `rtl/` | reference, memory-backed and bug-injection RTL |
| `properties/` | harness, assumptions, assertions, covers |
| `abstraction/` | nine demos, each with models, `run.tcl`, README |
| `forward_progress/`, `spurious_counterexample/`, `data_integrity/` | major demonstrations |
| `bugs/` | 31 variants and manifest |
| `jaspergold/`, `scripts/`, `sim_sanity/` | execution |
| `docs/`, `expected_results/` | reading material |
EOF
sec "6. AXI4-Lite protocol"; inc docs/axi4lite_protocol.md
cat <<'EOF'

## 7. RTL architecture
```mermaid
flowchart LR
  AW --> BUF[aw_pend / w_pend buffers]
  W --> BUF
  BUF --> DEC[write decoder] --> RB[register bank]
  BUF --> B[BVALID / BRESP]
  AR --> RDEC[read decoder] --> RB
  RB --> R[RVALID / RDATA / RRESP]
```
`axi4lite_slave_if` (channels), `axi4lite_addr_decoder`, `axi4lite_regbank` or `axi4lite_ram`. **Single outstanding** write and read. Asynchronous reset clears all transaction state and registers (not the RAM). `NUM_REGS` is configurable on the RTL; the checkers and harness assume the default 4 (change their `NUM_REGS` too).

## 8. FPV methodology
1. Environment first: only master rules are assumed. 2. Covers before trusting proofs. 3. Safety, then progress. 4. Abstract only when needed, and record the direction. 5. Triage every counterexample. 6. Inject bugs to show the checkers can fail.
EOF
n=9
for f in abstraction/*/README.md; do
  sec "$n. $(sed -n '1s/^# //p' "$f")"
  echo "Implementation: \`$(dirname "$f")/\`."
  inc "$f"; n=$((n+1))
done
sec "18. Forward-progress verification"; inc forward_progress/README.md
cat <<'EOF'

## 19. Spurious counterexample detection
The abstract write channel remembers only how many halves arrived, so it can respond after AW alone. Full flow below and in `spurious_counterexample/README.md`.

## 20. Counterexample replay
`sp_replay_top` drives the concrete model with the abstract trace's master stimulus and checks that the bad state is not reached, with a cover proving the stimulus was consumed.

## 21. Abstraction refinement
EOF
inc spurious_counterexample/README.md
sec "22. Symbolic data integrity"; inc data_integrity/README.md
sec "23. AXI4-Lite bug scenarios"
sed -n '/^| Bug |/,/^$/p' docs/common_axi_bugs.md
cat <<'EOF'
Details per bug: `docs/common_axi_bugs.md`.

## 24. SVA explanations
```systemverilog
// retention: if stalled now, still valid next cycle
a_bvalid_hold: assert property (@(posedge ACLK) disable iff (!ARESETn) BVALID && !BREADY |=> BVALID);
// causality: response only if a request was accepted earlier
a_r_requires_ar: assert property (@(posedge ACLK) disable iff (!ARESETn) RVALID |-> ar_out != 0);
// bounded progress (safety)
a_wr_bounded: assert property (@(posedge ACLK) disable iff (!ARESETn) pair_open && !BVALID |-> wr_wait < MAX_LAT);
// liveness (needs fairness on BREADY)
a_live_bdone: assert property (@(posedge ACLK) disable iff (!ARESETn) pair_open |-> s_eventually (BVALID && BREADY));
// symbolic constant
am_sym_stable: assume property (@(posedge ACLK) 1'b1 |=> $stable(sym_addr));
```
`|->` checks in the same cycle, `|=>` in the next. Reset properties deliberately have no `disable iff`.
EOF
sec "25. JasperGold TCL commands"; inc docs/jaspergold_commands.md
cat <<'EOF'

## 26. Formal coverage
Run `make coverage`. Cover list and inspection commands are in the next section and `docs/coverage_and_vacuity.md`.

## 27. Vacuity checking
EOF
inc docs/coverage_and_vacuity.md
cat <<'EOF'

## 28. Proof debugging
| Symptom | First checks |
|---|---|
| unexpected CEX | reset applied? illegal master behaviour? free/cut signal? symbolic assumption connected? |
| everything proves quickly | covers reachable? assumption conflict? right DUT loaded? |
| undetermined | bound versus needed depth; helper invariant; abstraction |
| cover unreachable | assumption too strong or genuinely dead logic |
| liveness lasso | which master signal is starved? is that fairness legitimate? |

## 29. Expected results
`expected_results/`. These are predictions, not tool output.

## 30. Interview questions and answers
EOF
inc docs/interview_questions.md
cat <<'EOF'

## 31. Limitations and assumptions
* No JasperGold run has been made by the generator; syntax of release-dependent commands may need adjustment.
* AxPROT omitted; single outstanding per direction; one clock; checkers assume NUM_REGS=4.
* The data reference encodes the design's commit timing, which is stricter than AXI ordering.
* The abstract memory/register models contain intentionally undriven signals; the run scripts free them with `stopat`. A simulator would tie them off.
* Verilator lint and the random sanity test are not formal proofs.
* Reduced-depth memory and restricted-data runs are under-approximations.
* Convergence benefits of the abstractions are not quantified; measure them in your environment.

## 32. Git development history
See `docs/git_history.md` (`git log --oneline --decorate --graph`).
EOF
} > README.md
for i in $(seq 1 32); do grep -q "^## $i\. " README.md || die "README section $i missing"; done
commit "docs: add comprehensive FPV abstraction training guide" README.md docs expected_results

# =============================================================================
STAGE="19 Makefile and workflow"
# =============================================================================
w scripts/run_jg.sh <<'EOF'
#!/usr/bin/env bash
# usage: run_jg.sh NAME TCL STATUS...   Runs JasperGold, keeps the log, then
# requires every named status file to end in PASS. No tool, no success.
set -uo pipefail
cd "$(dirname "$0")/.."
name="$1"; tcl="$2"; shift 2
JG="${JG:-jg}"; JG_FLAGS="${JG_FLAGS:--fpv -batch}"
if ! command -v "$JG" >/dev/null 2>&1; then
  echo "ERROR: JasperGold executable '$JG' not found. Nothing was proven. Set JG=/path/to/jg." >&2
  exit 2
fi
mkdir -p build/logs build/results build/jg
stamp="$(date +%Y%m%d_%H%M%S)_$$"
log="build/logs/${name}_${stamp}.log"
# invalidate old verdicts so a skipped run cannot look successful
for s in "$@"; do
  if [ -f "build/results/$s.status" ]; then mv -f "build/results/$s.status" "build/results/$s.status.prev"; fi
done
# VERSION-DEPENDENT: -proj keeps the project database under build/
JG_BATCH=1 "$JG" $JG_FLAGS -proj "build/jg/${name}_${stamp}" -tcl "$tcl" </dev/null 2>&1 | tee "$log"
rc=${PIPESTATUS[0]}
fail=0
[ "$rc" -eq 0 ] || { echo "ERROR: JasperGold exited with $rc" >&2; fail=1; }
for s in "$@"; do
  f="build/results/$s.status"
  if [ ! -f "$f" ]; then echo "NOT RUN : $s" >&2; fail=1
  elif [ "$(tail -n 1 "$f")" != "PASS" ]; then echo "MISMATCH: $s (see $f)" >&2; fail=1
  else echo "as expected: $s"; fi
done
echo "log: $log"
exit $fail
EOF
w scripts/lint.sh <<'EOF'
#!/usr/bin/env bash
# Open-source syntax/elaboration check (Verilator >= 5). NOT a proof.
set -euo pipefail
cd "$(dirname "$0")/.."
command -v verilator >/dev/null 2>&1 || { echo "ERROR: verilator not found; lint SKIPPED" >&2; exit 2; }
l() {
  local top="$1" out; shift
  echo "lint $top $*" | cut -c1-90
  out="$(verilator --lint-only --assert -Wno-fatal -Iproperties --top-module "$top" "$@" 2>&1)" || { echo "$out" >&2; exit 1; }
}
RTL="rtl/axi4lite_slave_registers.sv rtl/axi4lite_slave_good.sv"
PROT="properties/axi4lite_protocol_sva.sv properties/axi4lite_reset_properties.sv properties/axi4lite_fpv_top.sv"
CHK="forward_progress/forward_progress_counter.sv forward_progress/forward_progress_properties.sv properties/axi4lite_forward_progress.sv data_integrity/symbolic_data_model.sv data_integrity/symbolic_data_properties.sv data_integrity/byte_strobe_properties.sv properties/axi4lite_data_integrity.sv properties/axi4lite_coverage.sv"
l axi4lite_fpv_top $RTL $PROT $CHK
l axi4lite_slave_memory $RTL rtl/axi4lite_slave_memory.sv
while IFS='|' read -r id mod rest; do
  l axi4lite_fpv_top "+define+DUT_MODULE=$mod" $RTL rtl/axi4lite_slave_buggy.sv "bugs/$mod.sv" $PROT $CHK
done < bugs/bug_manifest.txt
a=abstraction
l axi4lite_fpv_top $RTL $PROT $a/01_coi_reduction/*.sv
l axi4lite_fpv_top $RTL $PROT $a/02_cutpoint_abstraction/*.sv
l axi4lite_fpv_top $RTL $PROT $a/03_blackbox_abstraction/*.sv
l mem_top $RTL rtl/axi4lite_slave_memory.sv properties/axi4lite_protocol_sva.sv $a/04_memory_abstraction/*.sv
l axi4lite_fpv_top $RTL $PROT $a/05_data_abstraction/*.sv
l fsm_abs_top $a/06_fsm_abstraction/*.sv
l axi4lite_fpv_top $RTL $PROT $a/07_environment_abstraction/*.sv
l axi4lite_fpv_top $RTL $PROT $a/08_transaction_abstraction/*.sv
l cnt_top $a/09_counter_based_abstraction/*.sv
for t in sp_abstract_top sp_concrete_top sp_check_top sp_replay_top; do l $t spurious_counterexample/*.sv; done
echo "LINT OK (syntax only, no formal result)"
EOF
printf '%s\n' \
'JG       ?= jg' \
'JG_FLAGS ?= -fpv -batch' \
'export JG JG_FLAGS' \
'RUN      := scripts/run_jg.sh' \
'BUG      ?=' \
'ABS_RUNS := abs01_coi abs02a_concrete abs02b_cut abs02c_restored abs02d_guarantee abs03a_blackbox abs03b_behavioural abs04a_reduced abs04b_symbolic abs04c_uninit abs05a_class abs05b_restricted abs06a_good abs06b_hidden abs07a_legal_env abs07b_overconstrained abs08a_good abs08b_hidden abs09a_concrete abs09b_abstract abs09c_live sp1_abstract sp2_replay sp3_concrete sp4_relation sp5_refined sp6_genuine' \
'FP_RUNS  := fp_bounded fp_liveness fp_no_fairness' \
'BUG_RUNS  = $(shell awk -F"|" -v b="$(BUG)" '"'"'b=="" || $$1==b {print $$2}'"'"' bugs/bug_manifest.txt)' \
'' \
'.PHONY: help lint sim-sanity check formal protocol progress integrity abstraction bugs coverage all clean' \
'' \
'help:' \
'	@echo "targets: lint formal protocol progress integrity abstraction bugs [BUG=NN] coverage all sim-sanity check clean"' \
'	@echo "JG=$(JG)  JG_FLAGS=$(JG_FLAGS)"' \
'lint:' \
'	scripts/lint.sh' \
'sim-sanity:' \
'	sim_sanity/run.sh' \
'check:' \
'	scripts/check_repo.sh' \
'formal:' \
'	$(RUN) formal jaspergold/run_all.tcl protocol $(FP_RUNS) data_integrity' \
'protocol:' \
'	$(RUN) protocol jaspergold/run_protocol.tcl protocol' \
'progress:' \
'	$(RUN) progress jaspergold/run_forward_progress.tcl $(FP_RUNS)' \
'integrity:' \
'	$(RUN) integrity jaspergold/run_data_integrity.tcl data_integrity' \
'abstraction:' \
'	$(RUN) abstraction jaspergold/run_abstraction.tcl $(ABS_RUNS)' \
'bugs:' \
'	@test -n "$(BUG_RUNS)" || { echo "unknown BUG=$(BUG)"; exit 1; }' \
'	BUG=$(BUG) $(RUN) bugs jaspergold/run_bug_injection.tcl $(BUG_RUNS)' \
'coverage:' \
'	$(RUN) coverage jaspergold/run_coverage.tcl cov_functional cov_vacuity cov_naive_real' \
'all: lint formal abstraction bugs coverage' \
'clean:' \
'	rm -rf ./build/jg ./build/results ./build/sim' \
'	@echo "logs kept in build/logs"' > Makefile
chmod +x scripts/*.sh
if command -v make >/dev/null 2>&1; then make -s help >/dev/null || die "Makefile does not parse"; fi
commit "build: add Makefile and repository execution workflow" Makefile scripts

# =============================================================================
STAGE="20 final consistency checks"
# =============================================================================
w sim_sanity/tb_random.sv <<'EOF'
// Random legal-master SIMULATION used only to sanity check that the checkers
// compile, stay quiet on the reference slave and can fire on injected bugs.
// This is NOT formal verification and proves nothing.
module tb_random;
  logic ACLK = 0, RESETn_tool = 0, mid_reset = 0;
  logic AWVALID = 0, WVALID = 0, BREADY = 0, ARVALID = 0, RREADY = 0;
  logic [31:0] AWADDR = 0, WDATA = 0, ARADDR = 0, sym_addr = 0;
  logic [3:0]  WSTRB = 0;
  axi4lite_fpv_top top (.*);
  always #5 ACLK = ~ACLK;

  bit aw_done, w_done, ar_done;
  always @(posedge ACLK) begin
    aw_done <= AWVALID && top.AWREADY;
    w_done  <= WVALID  && top.WREADY;
    ar_done <= ARVALID && top.ARREADY;
  end

  function automatic logic [31:0] raddr();
    int k = $urandom_range(0, 11);
    if (k < 8)  return 32'(k % 4) * 4;
    if (k == 8) return 32'h10;
    if (k == 9) return 32'h14;
    if (k == 10) return 32'h100;
    return sym_addr;
  endfunction
  function automatic logic [31:0] rdata();
    int k = $urandom_range(0, 5);
    if (k == 0) return 32'h0;
    if (k == 1) return 32'hFFFF_FFFF;
    return $urandom();
  endfunction

  int cycles = 40000, seed_sym = 0, bp = 0;
  initial begin
    void'($value$plusargs("SYM=%d", seed_sym));
    sym_addr = 32'(seed_sym % 4) * 4;
    repeat (4) @(negedge ACLK);
    RESETn_tool = 1;
    for (int c = 0; c < cycles; c++) begin
      @(negedge ACLK);
      if (c % 64 == 0) bp = $urandom_range(0, 2);
      mid_reset = ($urandom_range(0, 199) == 0);
      if (mid_reset) begin AWVALID = 0; WVALID = 0; ARVALID = 0; end
      else begin
        if (!AWVALID || aw_done) begin AWVALID = ($urandom_range(0, 2) == 0); AWADDR = raddr(); end
        if (!WVALID || w_done) begin
          WVALID = ($urandom_range(0, 2) == 0); WDATA = rdata(); WSTRB = 4'($urandom_range(0, 15));
        end
        if (!ARVALID || ar_done) begin ARVALID = ($urandom_range(0, 2) == 0); ARADDR = raddr(); end
      end
      BREADY = (bp == 0) ? ($urandom_range(0, 15) == 0) : ($urandom_range(0, bp) != 0);
      RREADY = (bp == 1) ? ($urandom_range(0, 15) == 0) : ($urandom_range(0, 1) != 0);
    end
    $display("SIM_DONE");
    $finish;
  end
endmodule
EOF
w sim_sanity/run.sh <<'EOF'
#!/usr/bin/env bash
# Random-simulation sanity test (Verilator >= 5 with C++ compiler). NOT formal.
#   sim_sanity/run.sh            reference + all 31 bugs
#   sim_sanity/run.sh 08         reference + one bug
# Build products stay under build/sim (git-ignored; "make clean" removes them).
set -euo pipefail
cd "$(dirname "$0")/.."
command -v verilator >/dev/null 2>&1 || { echo "ERROR: verilator not found; sanity test SKIPPED" >&2; exit 2; }
RTL="rtl/axi4lite_slave_registers.sv rtl/axi4lite_slave_good.sv"
CHK="properties/axi4lite_protocol_sva.sv properties/axi4lite_reset_properties.sv properties/axi4lite_fpv_top.sv forward_progress/forward_progress_counter.sv forward_progress/forward_progress_properties.sv properties/axi4lite_forward_progress.sv data_integrity/symbolic_data_model.sv data_integrity/symbolic_data_properties.sv data_integrity/byte_strobe_properties.sv properties/axi4lite_data_integrity.sv properties/axi4lite_coverage.sv"
out=build/sim; mkdir -p "$out"
one() { # name [extra verilator args]
  local name="$1"; shift
  local d="$out/$name"
  verilator --binary --timing --assert -Wno-fatal -Iproperties --top-module tb_random -j 0 \
    --Mdir "$d" -o sim "$@" $RTL $CHK sim_sanity/tb_random.sv >"$d.build.log" 2>&1 || { cat "$d.build.log"; return 1; }
  : > "$d.log"
  local s
  for s in 0 1 2 3; do
    "$d/sim" "+SYM=$s" "+verilator+seed+$((s+11))" "+verilator+error+limit+100000000" >"$d.seed$s.log" 2>&1 || true
    grep -q SIM_DONE "$d.seed$s.log" || { echo "$name: simulation did not finish, see $d.seed$s.log"; return 1; }
  done
  cat "$d".seed[0-3].log > "$d.log"
}
fired() { grep -E "Assertion failed" "$1" | grep -oE "\ba[m]?_[a-z0-9_]+" | sort -u | tr '\n' ' ' || true; }
rc=0
one reference || exit 1
if grep -q "Assertion failed" "$out/reference.log"; then
  echo "reference : UNEXPECTED  $(fired "$out/reference.log")"; rc=1
else echo "reference : quiet (no assertion or assumption violated)"; fi
while IFS='|' read -r id mod title prop rest; do
  [ $# -eq 0 ] || [ "$1" = "$id" ] || continue
  one "$mod" "+define+DUT_MODULE=$mod" rtl/axi4lite_slave_buggy.sv "bugs/$mod.sv" </dev/null || { rc=1; continue; }
  if grep -qE "Assertion failed.*\b$prop\b" "$out/$mod.log"; then echo "$mod : target $prop fired"
  else echo "$mod : target $prop DID NOT fire; fired: $(fired "$out/$mod.log")"; rc=1; fi
  if grep -qE "Assertion failed.*\bam_" "$out/$mod.log"; then echo "$mod : testbench broke an assumption"; rc=1; fi
done < bugs/bug_manifest.txt
echo "random simulation sanity only; not a formal result"
exit $rc
EOF
w scripts/check_repo.sh <<'EOF'
#!/usr/bin/env bash
# Repository consistency checks. --final additionally requires clean tree + tags.
set -uo pipefail
cd "$(dirname "$0")/.."
rc=0
bad() { echo "CHECK FAILED: $*" >&2; rc=1; }
req="README.md Makefile .gitignore create_axi4lite_fpv_repo.sh
rtl/axi4lite_slave_good.sv rtl/axi4lite_slave_buggy.sv rtl/axi4lite_slave_memory.sv rtl/axi4lite_slave_registers.sv
properties/axi4lite_protocol_sva.sv properties/axi4lite_forward_progress.sv properties/axi4lite_data_integrity.sv properties/axi4lite_reset_properties.sv properties/axi4lite_coverage.sv
forward_progress/forward_progress_counter.sv forward_progress/forward_progress_properties.sv forward_progress/README.md
spurious_counterexample/abstract_model.sv spurious_counterexample/concrete_model.sv spurious_counterexample/counter_based_spurious_check.sv spurious_counterexample/refinement_example.sv spurious_counterexample/README.md
data_integrity/symbolic_data_model.sv data_integrity/symbolic_data_properties.sv data_integrity/byte_strobe_properties.sv data_integrity/README.md
jaspergold/setup.tcl jaspergold/run_all.tcl jaspergold/run_protocol.tcl jaspergold/run_forward_progress.tcl jaspergold/run_data_integrity.tcl jaspergold/run_abstraction.tcl jaspergold/run_coverage.tcl jaspergold/run_bug_injection.tcl
expected_results/expected_passes.md expected_results/expected_failures.md expected_results/expected_coverage.md
docs/abstraction_techniques.md docs/axi4lite_protocol.md docs/forward_progress.md docs/spurious_counterexamples.md docs/symbolic_data_integrity.md docs/common_axi_bugs.md docs/jaspergold_commands.md docs/coverage_and_vacuity.md docs/interview_questions.md docs/git_history.md"
for f in $req; do [ -s "$f" ] || bad "missing $f"; done
for i in 01_coi_reduction 02_cutpoint_abstraction 03_blackbox_abstraction 04_memory_abstraction 05_data_abstraction 06_fsm_abstraction 07_environment_abstraction 08_transaction_abstraction 09_counter_based_abstraction; do
  [ -s "abstraction/$i/README.md" ] && [ -s "abstraction/$i/run.tcl" ] || bad "abstraction/$i incomplete"
done
while IFS='|' read -r id mod title prop rest; do
  [ -s "bugs/$mod.sv" ] || bad "missing bugs/$mod.sv"
  grep -rqE "\b$prop *:" properties forward_progress data_integrity || bad "bug $id: assertion $prop not defined"
done < bugs/bug_manifest.txt
# every repository path named in a TCL script must exist
for p in $(grep -rhoE "(rtl|properties|abstraction|forward_progress|data_integrity|spurious_counterexample|bugs|jaspergold)/[A-Za-z0-9_/]+\.(sv|tcl|txt)" --include='*.tcl' jaspergold abstraction forward_progress spurious_counterexample | sort -u); do
  [ -f "$p" ] || bad "referenced file does not exist: $p"
done
if [ "${1:-}" = "--final" ]; then
  want="chore: initialize AXI4-Lite FPV repository
feat: add synthesizable AXI4-Lite slave RTL
feat: add AXI4-Lite protocol assertions
feat: add COI reduction demonstration
feat: add cutpoint abstraction demonstration
feat: add black-box abstraction demonstration
feat: add memory abstraction demonstration
feat: add data abstraction demonstration
feat: add FSM abstraction demonstration
feat: add environment abstraction demonstration
feat: add transaction-level abstraction demonstration
feat: add counter-based forward progress verification
feat: add spurious counterexample detection and refinement
feat: add symbolic data integrity verification
test: add AXI4-Lite bug injection scenarios
feat: add JasperGold formal execution scripts
feat: add formal coverage and vacuity checks
docs: add comprehensive FPV abstraction training guide
build: add Makefile and repository execution workflow
test: add final repository consistency checks"
  [ "$(git log --reverse --format=%s main | head -n 20)" = "$want" ] || bad "mandatory commit sequence differs"
  for t in v0.1-initial-rtl v0.2-protocol-fpv v0.3-abstraction v0.4-progress-and-integrity v0.5-bug-injection v1.0-complete; do
    git rev-parse -q --verify "refs/tags/$t" >/dev/null || bad "missing tag $t"
  done
  [ -z "$(git status --porcelain)" ] || bad "working tree not clean"
  git ls-files --error-unmatch create_axi4lite_fpv_repo.sh >/dev/null 2>&1 || bad "generator not committed"
  git grep -q '`define DUT_MODULE axi4lite_slave_good' main -- properties/axi4lite_fpv_top.sv || bad "main DUT not corrected"
  git grep -qE '^set RTL_FILES.*buggy' main -- jaspergold/setup.tcl && bad "buggy RTL in main default file list"
fi
[ $rc -eq 0 ] && echo "repository consistency checks passed (no formal result implied)"
exit $rc
EOF
chmod +x scripts/check_repo.sh sim_sanity/run.sh
{ echo; echo "## Commit hashes recorded during this generation (stages 1-19)"; echo; echo '```'; cat .git/fpv_commit_record.txt; echo '```'
  echo "The hash of commit 20 cannot be contained in itself; see \`git log -1\`."; } >> docs/git_history.md
scripts/check_repo.sh >/dev/null || die "consistency checks failed"
if [ "$VERILATOR_OK" = 1 ]; then scripts/lint.sh >/dev/null || die "full lint failed"; fi
commit "test: add final repository consistency checks" scripts/check_repo.sh sim_sanity docs/git_history.md
g tag v1.0-complete

# =============================================================================
STAGE="bug demonstration branches"
# =============================================================================
branch_demo() { # branch module
  g switch -q -c "$1" main
  sed -i "s/\`define DUT_MODULE axi4lite_slave_good/\`define DUT_MODULE $2/" properties/axi4lite_fpv_top.sv
  sed -i "s#^set RTL_FILES .*#set RTL_FILES   {rtl/axi4lite_slave_registers.sv rtl/axi4lite_slave_good.sv rtl/axi4lite_slave_buggy.sv bugs/$2.sv}#" jaspergold/setup.tcl
  grep -q "DUT_MODULE $2" properties/axi4lite_fpv_top.sv || die "branch edit failed for $1"
  g add properties/axi4lite_fpv_top.sv jaspergold/setup.tcl
  g commit -q -m "demo: make $2 the default DUT on this branch" -m "$TRAILERS"
  g switch -q main
}
branch_demo bug-demo/aw-w-handshake      bug01_aw_w_handshake
branch_demo bug-demo/bvalid-retention    bug03_bvalid_not_held
branch_demo bug-demo/rvalid-retention    bug04_rvalid_not_held
branch_demo bug-demo/wstrb-integrity     bug08_wstrb_ignored
branch_demo bug-demo/read-after-write    bug22_read_after_write
branch_demo bug-demo/response-generation bug13_response_without_request

# =============================================================================
STAGE="final git validation"
# =============================================================================
scripts/check_repo.sh --final || die "final validation failed"
echo
g log --oneline --decorate main
echo
g tag --list
g branch --list
echo
echo "Repository generated: $REPO"
echo "JasperGold was NOT run. Next: cd $OUT && make help"
