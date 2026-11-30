# trap.S : tb_STRESS's machine trap handler and timer (both programs): the timer's
# interrupt is counted in the peripheral RAM's word 4 and the next set 200 ticks on
# (CLINT_TICK_DIV 100: 20,000 cycles); an exception stops the program with mcause and
# mepc in the report words 2 and 1. It pushes below the interrupted sp (no red zone).
    .text
    .globl timer_next
timer_next:                         # (t0, t1)
    li      t0, 0x0200bff8
    ld      t1, 0(t0)
    addi    t1, t1, 200
    li      t0, 0x02004000
    sd      t1, 0(t0)
    ret

    .globl trap_m
    .align  4
trap_m:
    addi    sp, sp, -32
    sd      t0, 0(sp)
    sd      t1, 8(sp)
    sd      ra, 16(sp)
    csrr    t0, mcause
    bgez    t0, 9f                  # an exception: stop
    li      t0, 0x12000020
    ld      t1, 0(t0)
    addi    t1, t1, 1
    sd      t1, 0(t0)
    call    timer_next
    ld      t0, 0(sp)
    ld      t1, 8(sp)
    ld      ra, 16(sp)
    addi    sp, sp, 32
    mret
9:  li      t0, 0x12000000
    csrr    t1, mcause
    sd      t1, 16(t0)
    csrr    t1, mepc
    li      ra, 1
    slli    ra, ra, 63
    or      t1, t1, ra
    sd      t1, 8(t0)
2:  j       2b
