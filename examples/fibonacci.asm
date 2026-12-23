; Compute N-th Fibonacci number (N = 10 -> F(10) = 55 = 0x0037)

LOOP:
    LDA N
    JZ  DONE    ; if N == 0, finish
    SUB ONE     ; N = N - 1
    STA N

    LDA A       ; NEXT = A + B
    ADD B
    STA NEXT

    LDA B       ; A = B
    STA A

    LDA NEXT    ; B = NEXT
    STA B

    JMP LOOP

DONE:
    JMP DONE    ; halt

N:    DATA 10   ; 0x00D (counter)
ONE:  DATA 1    ; 0x00E
A:    DATA 0    ; 0x00F (F(i) -> result 0x0037)
B:    DATA 1    ; 0x010 (F(i+1) -> 0x0059)
NEXT: DATA 0    ; 0x011 (temp)
