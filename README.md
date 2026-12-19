# MINI-ENIGMA LINK – Enigma + Mini-Bombe on 3 × DMC8 (Deeds)

Muammer Bora Dalçık · 23040102037 · Final report: [report/MiniEnigmaLink_Final_Report.pdf](report/MiniEnigmaLink_Final_Report.pdf)

Final project for the Microprocessors and Microcontrollers course. The system is simulated in Deeds-DcS with three DMC8 microcomputers. All software is written in DMC8 Assembly.

| Processor | Role | Technique |
|---|---|---|
| **CPU 1 – SENDER** | Letters are typed, encrypted with Enigma (rotors I-II-III, reflector B, double stepping) and the cipher text is sent | **Interrupt** (ENTER → Int7 → 0038h), **polling**, **two-way handshake** (DAV/ACK) |
| **CPU 2 – RECEIVER** | Receives the frame, checks it, decrypts it with the key and shows the text letter by letter on an LED matrix. If the key is unknown, sends the known word (crib) to the Bombe | **Handshake** (receiver side), **polling**, **asynchronous serial** (software UART) |
| **CPU 3 – MINI-BOMBE** | Finds the key without knowing it: first removes impossible crib positions, then tests candidate keys and sends the result back | **Asynchronous serial**, polling |

## Files

```
MiniEnigmaLink.pbs                  Deeds-DcS circuit (3 CPUs + switches + LED matrix displays + indicators)
sender.mc8 receiver.mc8 bombe.mc8   Deeds-McE projects (Enhanced header + source), loaded into DcS
sender.asm receiver.asm bombe.asm   the same sources without the header (also in asm/)
docs/       connection guide, design notes, demo card (Turkish)
report/     MiniEnigmaLink_Final_Report.pdf
test/       Python test bench (runs the 3 CPUs together)
```

## Running (Deeds-DcS)

1. Open `MiniEnigmaLink.pbs`. The `.mc8` projects are already loaded into the three CPUs (if needed: CPU Properties → Load Project).
2. Start the simulation (▷).
3. If the Bombe will be used, set the **LEFT ROTOR** switches now, before the clock runs.
4. Press **Ctrl+K** (Enable Clock Animation) and move the speed slider fully right. The instruction lines of the three CPUs start to move.
5. Esc stops the simulation.

### Displays

Texts appear as normal letters on three **LED matrix displays (8×64)**, 10 letters each:

| Display | Where | Shows |
|---|---|---|
| **PLAIN** (white) | under Sender | Last 9 typed letters + the **underlined** letter now selected on the switches (added when ENTER is pressed) |
| **CIPHER** (red) | under PLAIN | Last 10 encrypted letters |
| **TEXT** (white) | under Receiver | Decrypted text, 10-letter window (NEXT scrolls). Shows typed letters in KEY/CRIB mode |

Rotor and Bombe displays are hex: A=00 … Z=19. On the dip switches **the top switch is bit 0**.

### Letter codes (5 switches, top to bottom = bit0…bit4)

| Letter | Code | Hex | Letter | Code | Hex | Letter | Code | Hex |
|---|---|---|---|---|---|---|---|---|
| A | 00000 | 00 | J | 01001 | 09 | S | 10010 | 12 |
| B | 00001 | 01 | K | 01010 | 0A | T | 10011 | 13 |
| C | 00010 | 02 | L | 01011 | 0B | U | 10100 | 14 |
| D | 00011 | 03 | M | 01100 | 0C | V | 10101 | 15 |
| E | 00100 | 04 | N | 01101 | 0D | W | 10110 | 16 |
| F | 00101 | 05 | O | 01110 | 0E | X | 10111 | 17 |
| G | 00110 | 06 | P | 01111 | 0F | Y | 11000 | 18 |
| H | 00111 | 07 | Q | 10000 | 10 | Z | 11001 | 19 |
| I | 01000 | 08 | R | 10001 | 11 | space | 11010 | 1A (→ X) |

("Code" is written bit4…bit0 from left to right; on the switches bit0 is at the top.)

## Demo scenario

The message is a German weather report, as in history: `WETTERHEUTEKLAR` ("weather today clear", 15 letters), written without spaces. Switch settings letter by letter: `docs/DEMO_KARTI.md`.

1. **Encrypt.** The default key is **MBD** on both sides. Set the LETTER switches on the Sender; the selected letter appears underlined on PLAIN. If it is right, click ENTER **once**. The letter is added to PLAIN, its cipher appears on CIPHER and ROTOR L/M/R turn. Cipher text: `BHPEHNDDZKYUOBF`.
2. **Send.** Turn on SEND in BUTTONS. The Receiver's OK LED lights and TEXT shows `WETTERHEUT`; NEXT scrolls the window (`…EKLAR`).
3. **Bombe (as if the key were unknown).** On the Receiver turn CRIB on and off, enter `WETTER` with LETTER-R + ENTER (on-off) (it appears on TEXT), then turn CRIB on and off again to finish. With LEFT ROTOR = M (01100) + "known" (bit5), turn BOMBE on.
   - POSITIONS: number of places where the crib can be (9 in this example).
   - CAND L/M/R change quickly; when found they show **0C 01 03 = MBD**, the key goes back to the Receiver and TEXT shows the decrypted message (about 1 minute).
4. **False stop and continue.** A short crib can also fit a wrong key. If the text makes no sense, press BOMBE again: the search continues from the next key (like "stop → check → continue" on the real Bombe).

Long example: `WETTERBERICHTHEUTEKLARUNDSONNIG` (31 letters) → `BHPEHNWDFVSAQUGKJVBFKGOFXEMBTJI`.

## Test bench

The Python tools in `test/` check the programs independently of Deeds:

- `dmc8asm.py`: a small assembler that accepts only DMC8 instructions. It rejects JR, DJNZ, IM, RETI, EXX and block instructions.
- `sim.py`: runs the three CPUs together (Z80-compatible core, `pip install z80`), with ports wired exactly as in DcS.
- `enigma_ref.py`: reference Enigma. Key AAA: AAAAA → BDZGO; key MBD: HAVA → PIHG.
- `matrix_gen.py`: 5×7 font and LED matrix drawing routines (DRAW_CELL, DRAW_DIFF; only changed letters are redrawn).
- `clean.py`: removes comment decorations when building.
- `test1.py`, `test2.py`, `test3.py`, `test_mat.py`, `test_mem.py`: end-to-end scenarios, matrix contents, memory/ROM safety, Bombe and error cases (broken link, full buffer, no valid position).

```
cd test
pip install z80
python build.py      # src/ + Enigma core -> asm/
python test1.py
python test2.py MBD WETTERBERICHTHEUTEKLARUNDSONNIG WETTER 1
python test3.py
```

## References

- Enigma rotor wirings and notches: https://en.wikipedia.org/wiki/Enigma_rotor_details
- Enigma simulator used to check test messages: https://mckoss.com/enigma-simulator-js/
