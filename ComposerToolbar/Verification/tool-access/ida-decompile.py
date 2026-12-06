import os, ida_auto, ida_funcs, ida_hexrays, ida_nalt, ida_loader
ida_auto.auto_wait()
ea = 0x1d0b79e98
f = ida_funcs.get_func(ea)
lines = []
lines.append("IDB_INPUT=" + str(ida_nalt.get_input_file_path()))
lines.append("INPUT_SHA256=" + str(ida_nalt.get_input_file_path()))
if not f:
    lines.append("NO_FUNCTION_AT=" + hex(ea))
else:
    lines.append("FUNC_START=" + hex(f.start_ea))
    lines.append("FUNC_NAME=" + str(ida_funcs.get_func_name(f.start_ea)))
    cf = ida_hexrays.decompile(f.start_ea)
    lines.append("HEXRAYS_BEGIN")
    lines.append(str(cf) if cf else "DECOMP_FAILED")
    lines.append("HEXRAYS_END")
path = "/Users/user/Documents/ChatGPT/sloplang/ComposerToolbar/Verification/tool-access/06-ida-selected-pseudocode.txt"
with open(path, "w") as fh:
    fh.write("\n".join(lines) + "\n")
    fh.flush()
os._exit(0)
