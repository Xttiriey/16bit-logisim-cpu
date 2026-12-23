; Multiply A * B using repeated addition (6 * 4 = 24 = 0x0018)

LOOP:
    LDA B       ; load counter B
    JZ  DONE    ; if B == 0, finish
    SUB ONE     ; B = B - 1
    STA B

    LDA RES     ; RES = RES + A
    ADD A
    STA RES
    JMP LOOP    ; next iteration

DONE:
    JMP DONE    ; halt

A:   DATA 6     ; 0x009
B:   DATA 4     ; 0x00A (counter, drops to 0)
ONE: DATA 1     ; 0x00B
RES: DATA 0     ; 0x00C (result -> 0x0018)
