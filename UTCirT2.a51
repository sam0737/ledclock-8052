; LED Clock Latest Built

DSdq    equ     p3.5
DSclk   equ     p3.6
DSrst   equ     p3.7
T2CON   equ     0c8h
T2MOD   equ     0c9h
RCAP2L  equ     0cah
RCAP2H  equ     0cbh
TL2     equ     0cch
TH2     equ     0cdh
TR2     equ     T2CON.2
TF2     equ     T2CON.7

RawBufferAddr   equ     03fh ; Red:8 / Green:8
LEDBufferAddr   equ     04fh ; P0:8 / P1:8
RowScanPos      equ     03eh
RowScanMask     equ     03dh
ClockReload     equ     030h
StartOfClock    equ     030h
Year            equ     031h
Month           equ     032h
Day             equ     033h
Weekday         equ     034h
Hour            equ     035h
Minute          equ     036h
Second          equ     037h

LightTouch_Mode1CountDown    equ     028h
LightTouch_Mode2CountDown    equ     029h

DeB_Port        equ     P2
DeB_Mask        equ     00001111b
DeB_PState      equ     02ah
DeB_CountDown   equ     02bh
DeB_IgnoreMask  equ     02ch
DeB_NoChange_Value      equ     11110000b
DeB_Result      equ     02dh
DeB_ThisTurn    equ     02eh

ClockMode       equ     02fh
btn_ChangeMode  equ     00000110b       ; This is 0 = Active
btn_Next        equ     00001000b       ; These are 1 = Active
btn_Toggle      equ     00000100b
btn_Shift       equ     00000010b
btn_Clear       equ     00000001b


        org     0
        jmp     Init
; interrupts  (not used)       ;place interrupt routines at appropriate
                               ;memory locations
        org     03h            ;external interrupt 0
        reti
        org     0bh            ;timer 0 interrupt
        reti
        org     13h            ;external interrupt 1
        reti
        org     1bh            ;timer 1 interrupt
        reti
        org     23h            ;serial port interrupt
        reti

        org     2bh            ;timer 2 interrupt
        jmp     ReloadTheClock

        org     30h            ;locate beginning of rest of program
Init:
        mov     SP,#060h
        mov     DPTR,#LEDRowMapping

        mov     a,#0eeh
        call    DS_out_cmd          ; Start Conversion
        clr     DSrst

        ;RL      A
        ;jb      p3.2, Off
        mov     Year,#0
        mov     Month,#1
        mov     Day,#1
        mov     Hour,#0
        mov     Weekday,#1
        mov     Second,#0
        mov     Minute,#0
        mov     RawBufferAddr+1, #0
        mov     RawBufferAddr+2, #0
        mov     RawBufferAddr+3, #0
        mov     RawBufferAddr+4, #0
        mov     RawBufferAddr+5, #0
        mov     RawBufferAddr+6, #0
        mov     RawBufferAddr+7, #0
        mov     RawBufferAddr+8, #0

        mov     RawBufferAddr+9, #0
        mov     RawBufferAddr+10,#0
        mov     RawBufferAddr+11,#0
        mov     RawBufferAddr+12,#0
        mov     RawBufferAddr+13,#0
        mov     RawBufferAddr+14,#0
        mov     RawBufferAddr+15,#0
        mov     RawBufferAddr+16,#0

        mov     DeB_PState,#0ffh
        mov     DeB_IgnoreMask,#0
        mov     LightTouch_Mode1CountDown,#0
        mov     LightTouch_Mode2CountDown,#0

        call    RationalizeTheClock
        call    ProcessRawBuffer

        mov     ClockMode,#0
        mov     ClockReload,#20
        mov     RCAP2H,#03Ch        ; 3CB0h = 15536. 65535-15536+1=50000
        mov     RCAP2L,#0B0h        ; it takes 1/20 sec to reload once
        mov     TL2,#03Ch
        mov     TH2,#0b0h
        mov     T2MOD,#00000000b    ; set DCEN, clr T2OE
        mov     T2CON,#00000100b    ; set AutoReload. Clr others + Enable TR2
        mov     IE,#10100000b
        mov     IP,#00000000b

LEDOutput:
        mov     RowScanPos,#8
        LEDOutputLoop:
            mov     A,RowScanPos
            movc    A,@A+DPTR
            mov     RowScanMask,A
            mov     A,RowScanPos
            add     A,#LEDBufferAddr
            mov     R0,A
            add     A,#8
            mov     R1,A
            mov     p2,#11001111b
            mov     p0,@R0
            mov     p1,@R1
            mov     p2,#10001111b
            mov     p1,RowScanMask
            mov     p2,#10101111b
            mov     p2,#00001111b
            call    Del_5ms


            mov     A,ClockMode
            orl     A,LightTouch_Mode1CountDown
            jnz     CheckButton
            jnb     p3.2,CheckButton
                ;       Light Button Pressed
                mov     LightTouch_Mode1CountDown,#210
                mov     LightTouch_Mode2CountDown,#100
                jmp     NoButton

            CheckButton:
            call    Debounce
            mov     A,DeB_Result
            xrl     A,#DeB_NoChange_Value
            jz      NoButton
                mov     A,ClockMode             ; =0 for Normal
                jz      Detect_ModeChange       ; 1-6 for Adjusting YMDHMS
                    ;       It's in Adjusting Mode
                    call    AdjustingClock
                    jmp     NoButton

                    Detect_ModeChange:
                    mov     A,DeB_Result        ; Check the Buttons
                    xrl     A,#btn_ChangeMode
                    jnz     NoButton
                        clr     TR2
                        mov     ClockMode,#1                ; ChangeMode Detected
                        orl     RawBufferAddr+1,#10000000b  ; The Mark Is Red
                        call    ProcessRawBuffer
                        jmp     NoButton

            NoButton:
            djnz    RowScanPos,LEDOutputLoop
            jmp     LEDOutput

            LEDOutputLoop_Shadow:
;Off:
;        mov     p2,#10000000b
;        CALL    Del_5ms
;        jmp     Loop

AdjustingClock:
        mov     A,R0
        push    acc

        mov     A,DeB_Result                    ; TryNext
        cpl     A
        anl     A,DeB_ThisTurn
        anl     A,#btn_Next
        jz      btn_TryToggle
            ; Next
            mov     A,ClockMode
            add     A,#RawBufferAddr            ; Clear Previous Mark
            mov     R0,A                        ; The Mark Is Red
            mov     A,#01111111b
            anl     A,@R0
            mov     @R0,A

            inc     ClockMode
            mov     A,ClockMode
            subb    A,#8
            jc      AdjustingClock_GoNext
                call    ProcessRawBuffer
                call    RationalizeTheClock
                setb    TR2                     ; All Done
                mov     ClockMode,#0
                jmp     AdjustingClock_Done
                
                AdjustingClock_GoNext:
                xrl     A,#0FCh                 ; -4 in Dec. = 4-8
                jnz     AdjustingClock_JustGoNext
                    inc     ClockMode           ; Skip the Weekdays
                AdjustingClock_JustGoNext:
                call    RationalizeTheClock
                mov     A,ClockMode
                add     A,#RawBufferAddr        ; The Mark Is Red
                mov     R0,A
                mov     A,#10000000b
                orl     A,@R0
                mov     @R0,A
                call    ProcessRawBuffer
                jmp     AdjustingClock_Done

        btn_TryToggle:
        mov     A,DeB_Result                    ; TryToggle
        cpl     A
        anl     A,DeB_ThisTurn
        anl     A,#btn_Toggle
        jz      btn_TryShift
            mov     A,#StartOfClock
            add     A,ClockMode
            mov     R0,A
            mov     A,@R0
            xrl     A,#00000001b
            mov     @R0,A
            call    ProcessRawBuffer
            jmp     AdjustingClock_Done

        btn_TryShift:
        mov     A,DeB_Result                    ; TryShift
        cpl     A
        anl     A,DeB_ThisTurn
        anl     A,#btn_Shift
        jz      btn_TryClear
            mov     A,#StartOfClock
            add     A,ClockMode
            mov     R0,A
            mov     A,@R0
            rl      A
            anl     A,#01111111b
            mov     @R0,A
            call    ProcessRawBuffer
            jmp     AdjustingClock_Done

        btn_TryClear:
        mov     A,DeB_Result                    ; TryClear
        cpl     A
        anl     A,DeB_ThisTurn
        anl     A,#btn_Clear
        jz      AdjustingClock_Done
            mov     A,#StartOfClock
            add     A,ClockMode
            mov     R0,A
            mov     A,@R0
            anl     A,#10000000b
            mov     @R0,A
            call    ProcessRawBuffer
            jmp     AdjustingClock_Done

        ;mov     RawBufferAddr+9,DeB_Result
        ;inc     RawBufferAddr+10
        ;call    ProcessRawBuffer

        AdjustingClock_Done:
        pop     acc
        mov     r0,A

        ret

Debounce:
        push    ACC
        push    PSW
        push    00h
        orl     DeB_Port,#DeB_Mask
        mov     A,DeB_IgnoreMask
        cpl     A
        anl     A,DeB_Port
        anl     A,#DeB_Mask
        mov     00h,A
        mov     A,DeB_IgnoreMask
        cpl     A
        anl     A,DeB_PState
        anl     A,#DeB_Mask
        xrl     A,00h
        jz      DeB_NoChange
        ; Have Change
        mov     DeB_ThisTurn,A

        mov     A,DeB_IgnoreMask
        cpl     A
        anl     A,00h
        mov     00h,A

        mov     A,DeB_PState                ; Return the New Value
        anl     A,DeB_IgnoreMask
        orl     A,00h

        mov     DeB_Result,A
        mov     DeB_PState,A
        mov     DeB_CountDown,#50

        mov     A,DeB_ThisTurn              ; Update the Mask aginst Change
        orl     A,DeB_IgnoreMask
        mov     DeB_IgnoreMask,A
        jmp     DeB_Done
    DeB_NoChange:
        mov     DeB_Result,#DeB_NoChange_Value
        mov     A,DeB_CountDown
        jz      DeB_Done
        djnz    DeB_CountDown,DeB_Done
        mov     DeB_IgnoreMask,#0           ; CoolDown Finish
    DeB_Done:
        pop     00h
        pop     PSW
        pop     ACC
        ret

DS_out_cmd:                 ; Return: Acc - Return Value
        setb    DSrst
DS_out_data:
        push    00h
        push    PSW
        mov     00h,#8
DSoc_0:
        clr     DSclk
        rrc     A
        mov     DSdq,C
        setb    DSclk
        djnz    00h,DSoc_0
        pop     PSW
        pop     00h
        ret

DS_in_data:                 ; Input: Acc - Command
        push    00h
        push    PSW
        mov     00h,#8
DSid_0:
        clr     DSclk
        mov     C,DSdq
        setb    DSclk
        rrc     A
        djnz    00h,DSid_0
        pop     PSW
        pop     00h
        ret

RationalizeTheClock:
        push    DPH
        push    DPL
        mov     A,Second
        mov     B,#60
        div     AB
        jz      RationalizeMinute
        mov     Second,B

        RationalizeMinute:
        mov     A,Minute
        mov     B,#60
        div     AB
        jz      RationalizeHour
        mov     Minute,B

        RationalizeHour:
        mov     A,Hour
        mov     B,#24
        div     AB
        jz      RationalizeMonth
        mov     Hour,B

        RationalizeMonth:
        mov     A,Month
        mov     B,#13
        div     AB
        jz      RationalizeYear
        mov     A,B
        jnz     RationalizeNonZeroMonth
        mov     B,#1
        RationalizeNonZeroMonth:
        mov     Month,B

        RationalizeYear:
        mov     A,Year
        mov     B,#100
        div     AB                              ; Assume Year = 2000 - 2099
        jz      RationalizeDay
        mov     Year,B

        RationalizeDay:
        mov     A,Month
        xrl     A,#2
        jz      RationalizeLeapYear             ; February?
            mov     DPTR,#DaysData
            mov     A,Month
            movc    A,@A+DPTR
            mov     B,A
            jmp     RationalizeLeapYear_End

            RationalizeLeapYear:
            mov     A,Year                  ; Assume Year = 2000 - 2099, 2000 is a Leap Year
            mov     B,#4
            div     AB
            mov     A,B
            jz      RationalizeIsLeapYear
                mov     B,29
                jmp     RationalizeLeapYear_End
                RationalizeIsLeapYear:
                mov     B,30
        RationalizeLeapYear_End:
        mov     A,Day
        div     AB
        jc      RationalizeWeekDay
        mov     A,B
        jnz     RationalizeNonZeroDay
        mov     B,#1
        RationalizeNonZeroDay:
        mov     Day,B

        RationalizeWeekDay:
        mov     A,Year                      ; Assume Year = 2000 - 2099, 2000 is a Leap Year
        mov     B,#4
        div     AB
        mov     ClockReload,A
        mov     A,B
        jnz     RationalizeWeekday_Leap
        mov     A,Month
        subb    A,#2
        jc      RationalizeWeekday_NoLeap
        RationalizeWeekday_Leap:
        inc     ClockReload
        RationalizeWeekday_NoLeap:

        mov     DPTR,#DaysBase
        mov     A,Month
        movc    A,@A+DPTR
        add     A,Day
        add     A,ClockReload
        add     A,#5                        ; Saturday On 1 Jan 2000
        add     A,Year
        mov     B,#7
        div     AB
        mov     A,B
        jz      Rationalize_Sunday
            mov     Weekday,B
            jmp     Rationalize_WeekdayEnd

            Rationalize_Sunday:
            mov     Weekday,#7
        Rationalize_WeekdayEnd:

        mov     ClockReload,#20
        pop     DPL
        pop     DPH
        ret

ReloadTheClock_Done_Shadow:
        jmp     ReloadTheClock_Done

ReloadTheClock_Finish_Shadow:
        mov     A,LightTouch_Mode1CountDown
        jz      ReloadTheClock_Finish_Exit
            dec     LightTouch_Mode2CountDown
            djnz     LightTouch_Mode1CountDown,ReloadTheClock_Finish_Exit
            mov     RawBufferAddr+1,#0
            mov     RawBufferAddr+2,#0
            mov     RawBufferAddr+3,#0
            mov     RawBufferAddr+4,#0
            mov     RawBufferAddr+5,#0
            mov     RawBufferAddr+6,#0
            mov     RawBufferAddr+7,#0
            mov     RawBufferAddr+9,#0
            mov     RawBufferAddr+10,#0
            mov     RawBufferAddr+11,#0
            mov     RawBufferAddr+12,#0
            mov     RawBufferAddr+13,#0
            mov     RawBufferAddr+14,#0
            mov     RawBufferAddr+15,#0
        ReloadTheClock_Finish_Exit:
        pop     PSW
        pop     ACC
        reti

ReloadTheClock:
        push    ACC
        push    PSW
        clr     TF2
        dec     ClockReload
        mov     A,ClockReload
        jnz     ReloadTheClock_Finish_Shadow
            push    DPL
            push    DPH
            push    B

            inc     Second
            mov     A,Second
            subb    A,#60
            jc      ReloadTheClock_Done_Shadow
            mov     Second,#0

            inc     Minute
            mov     A,Minute
            subb    A,#60
            jc      ReloadTheClock_Done_Shadow
            mov     Minute,#0

            inc     Hour
            mov     A,Hour
            subb    A,#24
            jc      ReloadTheClock_Done_Shadow
            mov     Hour,#0

            inc     Day
            mov     A,Month
            xrl     A,#2
            jz      CheckLeapYear               ; February?
                mov     DPTR,#DaysData
                mov     A,Month
                movc    A,@A+DPTR
                mov     ClockReload,A           ; reuse the byte as buffer
                jmp     CheckLeapYear_End
                CheckLeapYear:
                mov     A,Year                  ; Assume Year = 2000 - 2099, 2000 is a Leap Year
                mov     B,#4
                div     AB
                mov     A,B
                jz      CheckIsLeapYear
                    mov     ClockReload,29
                    jmp     CheckLeapYear_End
                    CheckIsLeapYear:
                    mov     ClockReload,30
            CheckLeapYear_End:
            mov     A,Day
            subb    A,ClockReload
            jc      ReloadTheClock_Done
            mov     Day,#1

            inc     Month
            mov     A,Month
            subb    A,#13
            jc      ReloadTheClock_Done
            mov     Month,#1

            inc     Year
            mov     A,Year
            subb    A,#100                      ; Assume Year = 2000 - 2099, 2000 is a Leap Year
            jc      ReloadTheClock_Done
            mov     Year,#0

        ReloadTheClock_Done:
            mov     A,Year                      ; Assume Year = 2000 - 2099, 2000 is a Leap Year
            mov     B,#4
            div     AB
            mov     ClockReload,A
            mov     A,B
            jnz     Weekday_Leap
            mov     A,Month
            subb    A,#2
            jc      Weekday_NoLeap
            Weekday_Leap:
            inc     ClockReload
            Weekday_NoLeap:
            mov     DPTR,#DaysBase
            mov     A,Month
            movc    A,@A+DPTR
            add     A,Day
            add     A,ClockReload
            add     A,#5                        ; Saturday On 1 Jan 2000
            add     A,Year
            mov     B,#7
            div     AB
            mov     A,B
            jz      ReloadTheClock_Sunday
                mov     Weekday,B
                jmp     ReloadTheClock_WeekdayEnd

                ReloadTheClock_Sunday:
                mov     Weekday,#7
            ReloadTheClock_WeekdayEnd:

            mov     A,Second
            mov     B,#5
            div     AB
            mov     A,B
            jnz     ReloadTheClock_NoTemp

            mov     A,#0AAh             ; Read Temp
            call    DS_out_cmd
            call    DS_in_data          ; LSB
            mov     RawBufferAddr+8,A
            anl     A,#00000001b
            mov     RawBufferAddr+16,A
            call    DS_in_data          ; MSB
            clr     DSrst
            mov     A,#0EEh             ; Start Conversion
            call    DS_out_cmd
            clr     DSrst

            ReloadTheClock_NoTemp:
            pop     B
            pop     DPH
            pop     DPL
            mov     ClockReload,#20
            call    ProcessRawBuffer

    ReloadTheClock_Finish:
        pop     PSW
        pop     ACC
        reti

Del_500ms:
        MOV     R5,#5
Delayl: MOV     R6,#250
del_l1: MOV     R7,#199
del_l2: DJNZ    R7,del_l2
        DJNZ    R6,del_l1
        DJNZ    R5,Delayl
        RET

Del_5ms:
        MOV     R6,#25
del_1:  MOV     R7,#30
del_2:  DJNZ    R7,del_2
        DJNZ    R6,del_1
        RET

ProcessRawBuffer:
        push    DPL
        push    DPH
        push    ACC
        mov     A,R0
        push    ACC
        mov     a,R1
        push    ACC
        push    02h
        mov     a,R5
        push    ACC
        ; Have to be Exclusive!
        mov     A,LightTouch_Mode1CountDown
        jnz     ProcessRawBuffer_LightTouch

            ;ProcessRawBuffer_Normal
            mov     A,RawBufferAddr+1
            anl     A,#10000000b
            orl     A,Year
            mov     RawBufferAddr+1,A
            mov     A,RawBufferAddr+2
            anl     A,#10000000b
            orl     A,Month
            mov     RawBufferAddr+2,A
            mov     A,RawBufferAddr+3
            anl     A,#10000000b
            orl     A,Day
            mov     RawBufferAddr+3,A
            mov     A,RawBufferAddr+4
            anl     A,#10000000b
            orl     A,Weekday
            mov     RawBufferAddr+4,A
            mov     A,RawBufferAddr+5
            anl     A,#10000000b
            orl     A,Hour
            mov     RawBufferAddr+5,A
            mov     A,RawBufferAddr+6
            anl     A,#10000000b
            orl     A,Minute
            mov     RawBufferAddr+6,A
            mov     A,RawBufferAddr+7
            anl     A,#10000000b
            orl     A,Second
            mov     RawBufferAddr+7,A
            mov     RawBufferAddr+9,#0
            mov     RawBufferAddr+10,#0
            mov     RawBufferAddr+11,#0
            mov     RawBufferAddr+12,#0
            mov     RawBufferAddr+13,#0
            mov     RawBufferAddr+14,#0
            mov     RawBufferAddr+15,#0
            jmp     ProcessRawBuffer_ToVideoMemory

            ProcessRawBuffer_LightTouch:
            mov     DPTR,#Digits4x7
            mov     A,LightTouch_Mode2CountDown
            jb      Acc.7,LightTouch_Minute
            mov     A,Hour
            mov     B,#10
            div     AB
            mov     02h,B
            mov     R1,A
            mov     R0,#RawBufferAddr+7
            mov     R5,#7
            LightTouch_LowHour:
            mov     B,#7
            mov     A,02h
            mul     AB
            add     A,R5
            movc    A,@A+DPTR
            mov     @R0,A
            dec     R0
            djnz    R5,LightTouch_LowHour

            mov     R0,#RawBufferAddr+7
            mov     R5,#7
            LightTouch_HighHour:
            mov     B,#7
            mov     A,R1
            mul     AB
            add     A,R5
            movc    A,@A+DPTR
            swap    A
            orl     A,@R0
            mov     @R0,A
            dec     R0
            djnz    R5,LightTouch_HighHour
            mov     RawBufferAddr+9,#0
            mov     RawBufferAddr+10,#0
            mov     RawBufferAddr+11,#0
            mov     RawBufferAddr+12,#0
            mov     RawBufferAddr+13,#0
            mov     RawBufferAddr+14,#0
            mov     RawBufferAddr+15,#0
            jmp     ProcessRawBuffer_ToVideoMemory

            LightTouch_Minute:
            mov     A,Minute
            mov     B,#10
            div     AB
            mov     02h,B
            mov     R1,A
            mov     R0,#RawBufferAddr+15
            mov     R5,#7
            LightTouch_LowMinute:
            mov     B,#7
            mov     A,02h
            mul     AB
            add     A,R5
            movc    A,@A+DPTR
            mov     @R0,A
            dec     R0
            djnz    R5,LightTouch_LowMinute

            mov     R0,#RawBufferAddr+15
            mov     R5,#7
            LightTouch_HighMinute:
            mov     B,#7
            mov     A,R1
            mul     AB
            add     A,R5
            movc    A,@A+DPTR
            swap    A
            orl     A,@R0
            mov     @R0,A
            dec     R0
            djnz    R5,LightTouch_HighMinute
            mov     RawBufferAddr+1,#0
            mov     RawBufferAddr+2,#0
            mov     RawBufferAddr+3,#0
            mov     RawBufferAddr+4,#0
            mov     RawBufferAddr+5,#0
            mov     RawBufferAddr+6,#0
            mov     RawBufferAddr+7,#0

        ProcessRawBuffer_ToVideoMemory:
        mov     R5,#8
        BufferRowLoop:
            mov     A,R5
            add     A,#RawBufferAddr
            mov     R0,A
            add     A,#8
            mov     R1,A
    ; Attention: the Col of the LED is counted from Left To Right
    ;            while the Bit is from Right To Left
    ;P0: 7  6  5  4  3  2  1  0
    ;    5G 5R 6G 6R 7G 7R 8G 8R
    ;P1: 7  6  5  4  3  2  1  0
    ;    1G 1R 2G 2R 3G 3R 4G 4R
    ;    8+ 7+ 6+ 5+ 1+ 2+ 3+ 4+
            mov     A,@R0
            anl     A,#00000001b
            rr      A
            mov     RawBufferAddr,A ;1xxxxxxx
            mov     A,@R1
            anl     A,#00000001b
            orl     RawBufferAddr,A ;1xxxxxx1

            mov     A,@R0
            anl     A,#00000010b
            orl     A,RawBufferAddr
            rr      A
            mov     RawBufferAddr,A ;11xxxxx2

            mov     A,@R1
            anl     A,#00000010b
            orl     RawBufferAddr,A ;11xxxx22

            mov     A,@R0
            anl     A,#00000100b
            orl     A,RawBufferAddr
            rr      A
            mov     RawBufferAddr,A ;211xxx32

            mov     A,@R1
            anl     A,#00000100b
            orl     RawBufferAddr,A ;211xx332

            mov     A,@R0
            anl     A,#00001000b
            orl     A,RawBufferAddr
            rr      A
            mov     RawBufferAddr,A ;2211x433

            mov     A,@R1
            anl     A,#00001000b
            orl     A,RawBufferAddr ;22114433
            rr      A
            rr      A
            rr      A
            rr      A
            cpl     A
            mov     RawBufferAddr,A ;44332211

            mov     A,R5
            add     A,#LEDBufferAddr
            mov     R1,A
            mov     @R1,RawBufferAddr



            mov     A,R5
            add     A,#RawBufferAddr
            add     A,#8
            mov     R1,A

    ;P0: 7  6  5  4  3  2  1  0
    ;    5G 5R 6G 6R 7G 7R 8G 8R
    ;P1: 7  6  5  4  3  2  1  0
    ;    1G 1R 2G 2R 3G 3R 4G 4R
    ;    8+ 7+ 6+ 5+ 1+ 2+ 3+ 4+
            mov     A,@R0
            anl     A,#00010000b
            rr      A
            mov     RawBufferAddr,A ;xxxx5xxx
            mov     A,@R1
            anl     A,#00010000b
            orl     RawBufferAddr,A ;xxx5xxx

            mov     A,@R0
            anl     A,#00100000b
            orl     A,RawBufferAddr
            rr      A
            mov     RawBufferAddr,A ;xxx655xx

            mov     A,@R1
            anl     A,#00100000b
            orl     RawBufferAddr,A ;xx6655xx

            mov     A,@R0
            anl     A,#01000000b
            orl     A,RawBufferAddr
            rr      A
            mov     RawBufferAddr,A ;xx76655x

            mov     A,@R1
            anl     A,#01000000b
            orl     RawBufferAddr,A ;x776655x

            mov     A,@R0
            anl     A,#10000000b
            orl     A,RawBufferAddr
            rr      A
            mov     RawBufferAddr,A ;x8776655

            mov     A,@R1
            anl     A,#10000000b
            orl     A,RawBufferAddr ;88776655
            cpl     A
            mov     RawBufferAddr,A ;88776655

            mov     A,R5
            add     A,#(LEDBufferAddr+8)
            mov     R1,A
            mov     @R1,RawBufferAddr

        djnz    R5,BufferRowLoopShadow
        pop     acc
        mov     R5,A
        pop     02h
        pop     acc
        mov     R1,A
        pop     acc
        mov     R0,A
        pop     acc
        pop     DPH
        pop     DPL
        ret
        BufferRowLoopShadow:
        jmp     BufferRowLoop

LEDRowMapping:
        db      0ffh
        db      00001000b,00000100b,00000010b,00000001b
        db      00010000b,00100000b,01000000b,10000000b

DaysData:
        ;       If Day>=DaysData then Day=1
        db      0ffh
        db      32,29,32,31,32,31,32,31,32,31,32,31

DaysBase:
        db      0ffh
        db      0,3,3,6,1,4,6,2,5,0,3,5

Digits4x7:
        db      0ffh
        db      0110b,1001b,1001b,1001b,1001b,1001b,0110b   ;0
        db      0010b,0110b,0010b,0010b,0010b,0010b,1111b   ;1
        db      0110b,1001b,1001b,0010b,0100b,1000b,1111b   ;2
        db      0110b,1001b,0001b,0110b,0001b,1001b,0110b   ;3
        db      0010b,0110b,1010b,1010b,1111b,0010b,0010b   ;4
        db      1111b,1000b,1110b,0001b,0001b,1001b,0110b   ;5
        db      0110b,1001b,1000b,1110b,1001b,1001b,0110b   ;6
        db      1111b,1001b,0001b,0001b,0010b,0010b,0010b   ;7
        db      0110b,1001b,1001b,0110b,1001b,1001b,0110b   ;8
        db      0110b,1001b,1001b,0111b,0001b,1001b,0110b   ;9
        db      0,3,3,6,1,4,6,2,5,0,3,5
        end