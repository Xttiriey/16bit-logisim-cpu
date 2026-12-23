import sys

OPCODES = {
    "NOP": 0,
    "LDA": 1,
    "STA": 2,
    "ADD": 3,
    "SUB": 4,
    "JMP": 5,
    "JZ":  6,
}

input_file = sys.argv[1]
output_file = input_file.replace(".asm", ".hex")

with open(input_file, "r") as f:
    raw_lines = f.readlines()

labels = {}
instructions = []
addr = 0

for line in raw_lines:
    line = line.split(";")[0].strip()
    if not line:
        continue

    if ":" in line:
        label, line = line.split(":", 1)
        labels[label.strip()] = addr
        line = line.strip()
        if not line:
            continue

    instructions.append(line.split())
    addr += 1

hex_words = []

for parts in instructions:
    cmd = parts[0].upper()

    if cmd == "DATA":
        word = int(parts[1], 0) & 0xFFFF
    elif cmd == "NOP":
        word = 0
    else:
        opcode = OPCODES[cmd]
        arg = parts[1]
        operand = labels[arg] if arg in labels else int(arg, 0)
        word = (opcode << 12) | (operand & 0xFFF)

    hex_words.append(f"{word:04x}")

with open(output_file, "w") as f:
    f.write("v2.0 raw\n")
    f.write(" ".join(hex_words) + "\n")

print(f"Done! Saved {len(hex_words)} words to {output_file}")
