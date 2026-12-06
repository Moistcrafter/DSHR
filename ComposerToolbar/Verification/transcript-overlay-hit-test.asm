sub_1d0be27c4:
0x1d0be27c4:  ff c3 00 d1   sub	sp, sp, #0x30
0x1d0be27c8:  f4 4f 01 a9   stp	x20, x19, [sp, #0x10]
0x1d0be27cc:  fd 7b 02 a9   stp	fp, lr, [sp, #0x20]
0x1d0be27d0:  fd 83 00 91   add	fp, sp, #0x20
0x1d0be27d4:  f3 03 00 aa   mov	x19, x0
0x1d0be27d8:  08 77 29 d0   adrp	x8, 0x223ac4000
0x1d0be27dc:  08 a9 47 f9   ldr	x8, [x8, #0xf50]
0x1d0be27e0:  e0 23 00 a9   stp	x0, x8, [sp]
0x1d0be27e4:  68 ad 33 f0   adrp	x8, 0x238191000
0x1d0be27e8:  01 59 2d 91   add	x1, x8, #0xb56
0x1d0be27ec:  e0 03 00 91   mov	x0, sp
0x1d0be27f0:  5e a5 26 94   bl	0x1d158bd68
0x1d0be27f4:  30 a5 26 94   bl	0x1d158bcb4
0x1d0be27f8:  1f 00 13 eb   cmp	x0, x19
0x1d0be27fc:  61 00 00 54   b.ne	0x1d0be2808
0x1d0be2800:  6c a5 26 94   bl	0x1d158bdb0
0x1d0be2804:  00 00 80 d2   mov	x0, #0
0x1d0be2808:  fd 7b 42 a9   ldp	fp, lr, [sp, #0x20]
0x1d0be280c:  f4 4f 41 a9   ldp	x20, x19, [sp, #0x10]
0x1d0be2810:  ff c3 00 91   add	sp, sp, #0x30
0x1d0be2814:  22 a5 26 14   b	0x1d158bc9c

