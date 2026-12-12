"""Dump raw bytes around the delivery call."""

with open(r"E:\syed_moiz_ali\bitlogix\truereport\tools\qa\rem_gate_b6.py", "rb") as f:
    content = f.read().decode("utf-8")
idx = content.index("delivery_gated_403")
print(repr(content[idx - 400 : idx + 100]))
