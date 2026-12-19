# Referans Enigma I (rotor I-II-III soldan saga, Reflector B, ring AAA, plugboard yok)
A = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ'
R = {'I': 'EKMFLGDQVZNTOWYHXUSPAIBRCJ', 'II': 'AJDKSIRUXBLHWTMCQGZNPYFVOE',
     'III': 'BDFHJLCPRTXVZNYEIWGAKMUSQO'}
NOTCH = {'I': 'Q', 'II': 'E', 'III': 'V'}
REF_B = 'YRUHQSLDPXNGOKMIEBFZCWVJAT'
ORDER = ('I', 'II', 'III')

def step(pos):
    l, m, r = pos
    if A[m] == NOTCH[ORDER[1]]:          # cift adim
        l = (l + 1) % 26; m = (m + 1) % 26
    elif A[r] == NOTCH[ORDER[2]]:
        m = (m + 1) % 26
    r = (r + 1) % 26
    return [l, m, r]

def fwd(w, c, p): return (A.index(w[(c + p) % 26]) - p) % 26
def bwd(w, c, p): return (w.index(A[(c + p) % 26]) - p) % 26

def enc_letter(c, pos):
    l, m, r = pos
    c = fwd(R[ORDER[2]], c, r); c = fwd(R[ORDER[1]], c, m); c = fwd(R[ORDER[0]], c, l)
    c = A.index(REF_B[c])
    c = bwd(R[ORDER[0]], c, l); c = bwd(R[ORDER[1]], c, m); c = bwd(R[ORDER[2]], c, r)
    return c

def crypt(text, key):
    pos = [A.index(k) for k in key]; out = ''
    for ch in text:
        pos = step(pos); out += A[enc_letter(A.index(ch), pos)]
    return out

if __name__ == '__main__':
    print(crypt('HAVA', 'MBD'), crypt('AAAAA', 'AAA'))
