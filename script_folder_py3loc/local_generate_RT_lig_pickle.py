import os
import itertools
import pickle
from Levenshtein import distance

HERE = os.path.dirname(os.path.abspath(__file__))
RT_bc_file = f"{HERE}/sci3/RT_384_bc.txt"
lig_bc_file = f"{HERE}/ligation_384_bc.txt"


# for accept a list of characters ["A", "C", "G", "T"] and a length generate all permutations
def combination_seqs(input_char, output_length):
    all_combine = list(
        map(
            lambda x: list(map(lambda x: "".join(x), set(itertools.permutations("".join(x))))),
            list(itertools.combinations_with_replacement(input_char, output_length)),
        )
    )
    return list(itertools.chain.from_iterable(all_combine))


def find_bc(seq, bc_list, mismatch_rate=1):
    # find if there is a matching barcode in the bc_list within mismatch_rate edit distance
    result = ""
    for bc in bc_list:
        mismatch = distance(bc, seq)
        if mismatch <= mismatch_rate:
            result = bc
            break
    return result


def find_lig_bc(x, lib_dic):
    if x in lib_dic.keys():
        return lib_dic[x]
    else:
        return x


# add "C" to 9bp ligation barcode
def add_c(x):
    if len(x) == 9:
        return x + "C"
    else:
        return x


def read_lines(path):
    with open(path, "r") as f:
        return [line.strip() for line in f]


# generate all possible sequences of 10bp
print("Generating all possible sequences...")
all_seq_10bp = combination_seqs(["A", "C", "G", "T", "N"], 10)

# RT
RT = read_lines(RT_bc_file)

print("Generating the dictionary for RT barcodes...")
all_seq_match = list(map(lambda x: find_bc(x, RT), all_seq_10bp))
rt_dic = dict(zip(all_seq_10bp, all_seq_match))

with open(f"{HERE}/sci3/RT_384_bc.pickle", "wb") as f:
    pickle.dump(rt_dic, f)  # keep default protocol (same as original)


# ligation
print("Generating the dictionary for ligation barcodes...")
lig = read_lines(lig_bc_file)

lib_bc_addC = list(map(lambda x: add_c(x), lig))
lib_dic = dict(zip(lib_bc_addC, lig))

all_seq_match = list(
    map(lambda x: find_lig_bc(find_bc(x, lib_bc_addC), lib_dic), all_seq_10bp)
)
lig_dic = dict(zip(all_seq_10bp, all_seq_match))

with open(f"{HERE}/sci3/lig_384_bc.pickle", "wb") as f:
    pickle.dump(lig_dic, f)  # keep default protocol (same as original)


# generate the simplified dictionary (pickle2)
# ligation
with open(f"{HERE}/sci3/lig_384_bc.pickle", "rb") as f:
    lig_dic_loaded = pickle.load(f)
lig_filter = {k: v for k, v in lig_dic_loaded.items() if v != ""}
with open(f"{HERE}/sci3/lig_384_bc.pickle2", "wb") as f:
    pickle.dump(lig_filter, f, protocol=2)

# RT
with open(f"{HERE}/sci3/RT_384_bc.pickle", "rb") as f:
    rt_dic_loaded = pickle.load(f)
RT_filter = {k: v for k, v in rt_dic_loaded.items() if v != ""}
with open(f"{HERE}/sci3/RT_384_bc.pickle2", "wb") as f:
    pickle.dump(RT_filter, f, protocol=2)
