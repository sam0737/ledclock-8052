# A binary LED clock from 2002

I built this clock in 2002 around an Atmel AT89C52, an 8052-family microcontroller. Its face is an 8×8 red/green LED matrix. Each row shows one number in binary, so you can read the date, the time, and the room temperature straight down the face.

![Component side of the hand-built LED clock board, showing the AT89C52 and four pushbuttons](clock-board.jpg)

## Cantonese demo

https://github.com/user-attachments/assets/b0ccb1cc-287c-41e5-89e6-61dd8194de8a

## Reading the clock

The demo shows the clock on Sunday, December 1, 2002. About six seconds into the recording, the face reads as follows. A `1` is a lit LED. The rightmost column is the least significant bit.

| Row, top to bottom | LEDs | Reading |
| --- | --- | --- |
| Year | `00000010` | 02 (2002) |
| Month | `00001100` | 12 |
| Day | `00000001` | 1 |
| Weekday | `00000111` | 7 (Sunday) |
| Hour | `00010011` | 19 |
| Minute | `00001111` | 15 |
| Second | `00001011` | 11 |
| Temperature | `00111000` | 28 °C |

In the recording I read down the rows, count the seconds from 12 through 16, and finish with the temperature. On the bottom row the rightmost LED is worth half a degree, so the binary value 56 means 28 °C.

## Firmware

[UTCirT2.a51](UTCirT2.a51) is the original 8051-family assembly source. Timer 2 interrupts twenty times a second. The firmware counts those ticks, advances the calendar, calculates the weekday, and reads the temperature sensor every five seconds. The main loop scans the eight LED rows and checks the controls. A separate input labelled “Light Button” in the source briefly switches the display to hour and minute digits.

The surviving source file is dated March 15, 2003. The recording shows the clock running in December 2002.

## Archive recording

[Download the lossless AV1 and FLAC copy](clock-demo-2002-12-01.mkv) at the original 320×240 resolution with 32 kHz stereo narration.
