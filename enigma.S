#define __SFR_OFFSET 0
#include <avr/io.h>

.global main    ;Assembly main fonksiyondan başlatma

main:
SBI DDRB, 5     ; Ardunio Nano üzerindeki dahili LED pinini( PB5/D13 ) ÇIKIŞ yap

loop:
SBI PORTB, 5    ; D13 LED'i yak (5V)
CBI PORTB, 5    ; D13 LED'i söndür(0v)

RJMP loop       ; sonsuz döngüde başa dön