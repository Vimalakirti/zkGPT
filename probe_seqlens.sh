#!/bin/bash
set -e
BUILD_DIR="cmake-build-release"
SRC_MODELS="src/models.cpp"
SRC_MAIN="src/main_demo_llm.cpp"

/usr/bin/cmake --build ./${BUILD_DIR} --target demo_llm_run -- -j 6 2>&1 | tail -2

for SEQ in $(seq 35 64); do
    sed -i "s/len=[0-9]\+;/len=${SEQ};/" "${SRC_MODELS}"
    sed -i "s/range_prover range_prover(12, 12, 64, 768, 2304, [0-9]\+,/range_prover range_prover(12, 12, 64, 768, 2304, ${SEQ},/" "${SRC_MAIN}"
    /usr/bin/cmake --build ./${BUILD_DIR} --target demo_llm_run -- -j 6 2>&1 | tail -1
    
    OUTPUT=$(./${BUILD_DIR}/src/demo_llm_run 2>&1) && true
    if echo "${OUTPUT}" | grep -q "All verification passed"; then
        PROVER=$(echo "${OUTPUT}" | grep "Total Prover time:" | sed 's/.*: \(.*\)s/\1/')
        echo "seq_len=${SEQ}: PASS (${PROVER}s)"
    else
        ERR=$(echo "${OUTPUT}" | grep -E "Assertion|Verification fail|Segmentation" | head -1)
        echo "seq_len=${SEQ}: FAIL — ${ERR}"
    fi
done

sed -i "s/len=[0-9]\+;/len=4;/" "${SRC_MODELS}"
sed -i "s/range_prover range_prover(12, 12, 64, 768, 2304, [0-9]\+,/range_prover range_prover(12, 12, 64, 768, 2304, 4,/" "${SRC_MAIN}"
