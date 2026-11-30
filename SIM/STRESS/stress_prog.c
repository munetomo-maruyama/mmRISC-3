//---------------------------------------------------------------------------
// stress_prog.c : the core's side of tb_STRESS (SIM/STRESS): memory traffic
//                 that checks itself, while the bench drives DMA alongside
//
// M mode, no interrupts. Each round:
//   write  every word of region A (384 KB, three times the D$) in a strided order with
//          a value of its index and the round
//   read   them all back in another order and compare: 4 independent loads
//          an iteration, every fourth word loaded as a double (fld) and moved
//          to an integer register; every 16th word also an uncached read of
//          the peripheral RAM (as LiteEth's buffers are read) and a store into
//          a hot region (H, 32 KB, stays in the D$)
//   then   atomics on two words of region S (amoadd.d, an lr.d / sc.d loop: as spinlocks
//          do), cbo.zero of 16 lines of region Z (Linux's clear_page) read back as
//          zeros, and FP stores and loads (fsd / fld) of S (a context switch's)
//   and    a load of region C each iteration (the bench's DMA writes it meanwhile), and
//          every 16 words a context switch's FP save and restore (ctxsw: region T)
// The machine timer interrupts every 20,000 cycles or so (crt.S / crt_vm.S: the handler
// counts in the peripheral RAM's word 4 and sets the next).
// Progress goes to the peripheral RAM's word 0 every 2048 words (the bench's
// hang detector watches it); a wrong word stops the program with its address
// and value in words 1 and 2 (the bench reports it).
//---------------------------------------------------------------------------
#include <stdint.h>

#define A_BASE   0x80200000UL
#define A_WORDS  (384 * 1024 / 8)  /* three times the D$; the strides are prime to it */
#define H_BASE   0x80180000UL
#define H_WORDS  (32 * 1024 / 8)
#define S_BASE   0x80190000UL     // the atomics' counters and the FP words (no other store goes there)
#define C_BASE   0x80480000UL     // read by the core, written by the bench's DMA (not checked)
#define C_WORDS  (64 * 1024 / 8)
#define Z_BASE   0x80600000UL
#define Z_LINES  1024
#define PERI     ((volatile uint64_t *)0x12000000UL)
#define STRIDE_W 1543           // a prime: a strided walk visits every word
#define STRIDE_R 9973

static inline uint64_t val(uint64_t j, uint64_t r)
{
    return (j * 0x9e3779b97f4a7c15ULL) ^ (r * 0xd1b54a32d192ed03ULL) ^ 0x5555aaaa3333ccccULL;
}

static void fail(uint64_t a, uint64_t got)
{
    PERI[2] = got;
    PERI[1] = a;
    for (;;) ;
}

// a context switch's FP save and restore, as Linux's __fstate_save / __fstate_restore: 32 fsd
// and the fcsr (sw at 256) into the previous task's structure, then the next one's fcsr (lw
// at 256) and 32 fld. 64 structures a page apart from 0x8050_0e00 (region T, 256 KB: the
// stream through A evicts them between uses): the same page offset, other pages, so the
// load finds the store in the queue by its offset and waits for it to leave
#define T_BASE   0x80500e00UL
#define T_TASKS  64
static void ctxsw(uint64_t prev, uint64_t next)
{
    __asm__ volatile(
        "fsd f0, 0(%0)\n fsd f1, 8(%0)\n fsd f2, 16(%0)\n fsd f3, 24(%0)\n fsd f4, 32(%0)\n fsd f5, 40(%0)\n"
        "fsd f6, 48(%0)\n fsd f7, 56(%0)\n fsd f8, 64(%0)\n fsd f9, 72(%0)\n fsd f10, 80(%0)\n fsd f11, 88(%0)\n"
        "fsd f12, 96(%0)\n fsd f13, 104(%0)\n fsd f14, 112(%0)\n fsd f15, 120(%0)\n fsd f16, 128(%0)\n"
        "fsd f17, 136(%0)\n fsd f18, 144(%0)\n fsd f19, 152(%0)\n fsd f20, 160(%0)\n fsd f21, 168(%0)\n"
        "fsd f22, 176(%0)\n fsd f23, 184(%0)\n fsd f24, 192(%0)\n fsd f25, 200(%0)\n fsd f26, 208(%0)\n"
        "fsd f27, 216(%0)\n fsd f28, 224(%0)\n fsd f29, 232(%0)\n fsd f30, 240(%0)\n fsd f31, 248(%0)\n"
        "frcsr t0\n sw t0, 256(%0)\n"
        "lw t0, 256(%1)\n"
        "fld f0, 0(%1)\n fld f1, 8(%1)\n fld f2, 16(%1)\n fld f3, 24(%1)\n fld f4, 32(%1)\n fld f5, 40(%1)\n"
        "fld f6, 48(%1)\n fld f7, 56(%1)\n fld f8, 64(%1)\n fld f9, 72(%1)\n fld f10, 80(%1)\n fld f11, 88(%1)\n"
        "fld f12, 96(%1)\n fld f13, 104(%1)\n fld f14, 112(%1)\n fld f15, 120(%1)\n fld f16, 128(%1)\n"
        "fld f17, 136(%1)\n fld f18, 144(%1)\n fld f19, 152(%1)\n fld f20, 160(%1)\n fld f21, 168(%1)\n"
        "fld f22, 176(%1)\n fld f23, 184(%1)\n fld f24, 192(%1)\n fld f25, 200(%1)\n fld f26, 208(%1)\n"
        "fld f27, 216(%1)\n fld f28, 224(%1)\n fld f29, 232(%1)\n fld f30, 240(%1)\n fld f31, 248(%1)\n"
        "fscsr t0\n"
        : : "r"(prev), "r"(next) : "t0", "memory",
          "f0", "f1", "f2", "f3", "f4", "f5", "f6", "f7", "f8", "f9", "f10", "f11", "f12", "f13", "f14", "f15",
          "f16", "f17", "f18", "f19", "f20", "f21", "f22", "f23", "f24", "f25", "f26", "f27", "f28", "f29", "f30", "f31");
}

static void side(uint64_t n, uint64_t r)
{
    // atomics: an amoadd and an lr / sc increment of two words, checked against a count
    static uint64_t count = 0;
    volatile uint64_t *c0 = (volatile uint64_t *)S_BASE, *c1 = (volatile uint64_t *)(S_BASE + 64);
    uint64_t old, tmp, fail_sc;
    __asm__ volatile("amoadd.d %0, %2, (%1)" : "=r"(old) : "r"(c0), "r"(1UL) : "memory");
    __asm__ volatile("1: lr.d %0, (%2)\n addi %1, %0, 1\n sc.d %1, %1, (%2)\n bnez %1, 1b"
                     : "=&r"(old), "=&r"(fail_sc) : "r"(c1) : "memory");
    count++;
    if (*c0 != count) fail((uint64_t)c0, *c0);
    if (*c1 != count) fail((uint64_t)c1, *c1);
    // cbo.zero of 16 lines of Z, after writing them, then read back as zeros
    uint64_t base = Z_BASE + 64 * ((n >> 8) * 16 % Z_LINES);
    for (int k = 0; k < 16; k++) ((volatile uint64_t *)(base + 64 * k))[k & 7] = r + k;
    for (int k = 0; k < 16; k++) __asm__ volatile("cbo.zero (%0)" : : "r"(base + 64 * k) : "memory");
    for (int k = 0; k < 16; k++)
        for (int w = 0; w < 8; w++) {
            tmp = ((volatile uint64_t *)(base + 64 * k))[w];
            if (tmp != 0) fail(base + 64 * k + 8 * w, tmp);
        }
    // FP stores and loads of 8 words of H (as a context switch saves and restores)
    double d[8];
    volatile double *F = (volatile double *)(S_BASE + 128);
    for (int k = 0; k < 8; k++) F[k] = (double)(r * 8 + k);
    for (int k = 0; k < 8; k++) d[k] = F[k];
    for (int k = 0; k < 8; k++) if (d[k] != (double)(r * 8 + k)) fail((uint64_t)&F[k], (uint64_t)d[k]);
}

int main(void)
{
    volatile uint64_t *A = (volatile uint64_t *)A_BASE;
    volatile uint64_t *H = (volatile uint64_t *)H_BASE;
    uint64_t progress = 0, acc = 0;
    for (uint64_t r = 1; ; r++) {
        uint64_t j = 0;
        for (uint64_t n = 0; n < A_WORDS; n++) {
            A[j] = val(j, r);
            j += STRIDE_W; if (j >= A_WORDS) j -= A_WORDS;
            if ((n & 2047) == 2047) PERI[0] = ++progress;
        }
#ifdef VM
        // in S mode (vm.c): every other round region A is read through its alias, whose
        // lines sit in the D$'s set of another virtual index than the writes left them in
        volatile uint64_t *R = (r & 1) ? (volatile uint64_t *)0x90001000UL : A;
#else
        volatile uint64_t *R = A;
#endif
        j = 0;
        for (uint64_t n = 0; n < A_WORDS; n += 4) {
            uint64_t j1 = j + STRIDE_R;  if (j1 >= A_WORDS) j1 -= A_WORDS;
            uint64_t j2 = j1 + STRIDE_R; if (j2 >= A_WORDS) j2 -= A_WORDS;
            uint64_t j3 = j2 + STRIDE_R; if (j3 >= A_WORDS) j3 -= A_WORDS;
            uint64_t v0 = R[j], v1 = R[j1], v2 = R[j2], v3;
            double d;
            __asm__ volatile("fld %0, 0(%1)" : "=f"(d) : "r"(&R[j3]) : "memory");
            __asm__ volatile("fmv.x.d %0, %1" : "=r"(v3) : "f"(d));
            if (v0 != val(j, r))  fail(A_BASE + 8 * j, v0);
            if (v1 != val(j1, r)) fail(A_BASE + 8 * j1, v1);
            if (v2 != val(j2, r)) fail(A_BASE + 8 * j2, v2);
            if (v3 != val(j3, r)) fail(A_BASE + 8 * j3, v3);
            acc += ((volatile uint64_t *)C_BASE)[(n * 3) & (C_WORDS - 1)];
            if ((n & 15) == 0) {
                uint64_t k = 16 + ((n >> 4) & 63), pv = PERI[k];
                // the bench filled word k with k x 0x0101...01: an uncached load must get its own word
                // (a late answer once gave the next one the word before, LitexSystem/docs/BRINGUP.md 45)
                if (pv != k * 0x0101010101010101ULL) fail(0x12000000UL + 8 * k, pv);
                acc += pv;
                H[(n >> 4) & (H_WORDS - 1)] = acc + v0;
            }
            j = j3 + STRIDE_R; if (j >= A_WORDS) j -= A_WORDS;
            if ((n & 2047) == 2044) PERI[0] = ++progress;
            if ((n & 255) == 0) side(n, r);
            if ((n & 15) == 0) {
                uint64_t k = (n >> 4) % T_TASKS;
                ctxsw(T_BASE + 4096 * k, T_BASE + 4096 * ((k + 1) % T_TASKS));
            }
        }
        PERI[3] = r;
    }
}
